import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'flight_recorder.dart';
import 'flight_timestamp.dart';

/// One recording recovered from an interrupted journal file.
///
/// [trackJson] is a full [FlightTrack.toJson] payload (summary + samples), so it
/// can be handed straight back to [FlightTrack.fromJson], which re-folds the
/// samples and rebuilds every statistic exactly as live recording did.
class JournaledRecording {
  const JournaledRecording({
    required this.localId,
    required this.trackJson,
    required this.pointCount,
    required this.lastSampleTime,
    required this.file,
  });

  final String localId;
  final Map<String, dynamic> trackJson;
  final int pointCount;
  final DateTime? lastSampleTime;
  final File file;
}

/// Append-only, crash-safe journal of the flight currently being recorded.
///
/// The in-memory [FlightTrack] is only persisted when a flight *ends*
/// ([FlightStore] writes the whole library on completion), so a device that
/// powers off mid-flight - a dead battery is the common case - used to lose the
/// entire recording. This journal closes that gap:
///
///  * one JSONL file per recording, written to the application support
///    directory (never [SharedPreferences], which rewrites the whole payload);
///  * a `header` line with the track summary, one `sample` line per recorded
///    point, and (optionally) a trailing `end` line;
///  * appends are buffered and flushed every [flushInterval] or every
///    [flushEverySamples] points, so a power cut loses at most a few seconds;
///  * a torn final line is simply skipped when parsing, so even a half-written
///    file stays recoverable.
///
/// The file is deleted once the recording is completed normally. Any file still
/// on disk at startup therefore represents an interrupted flight and can be
/// offered back to the pilot.
class FlightJournal {
  FlightJournal({Future<Directory> Function()? supportDirectory})
    : _supportDirectory = supportDirectory ?? getApplicationSupportDirectory;

  /// The shared instance used by [FlightRecorder].
  static final FlightJournal instance = FlightJournal();

  /// Per-line schema version.
  static const int schemaVersion = 1;

  /// How often buffered samples are pushed to disk while recording.
  static const Duration flushInterval = Duration(seconds: 3);

  /// Push to disk early when this many samples are buffered.
  static const int flushEverySamples = 10;

  static const String _directoryName = 'recording_journal';
  static const String _fileSuffix = '.journal.jsonl';

  final Future<Directory> Function() _supportDirectory;

  String? _activeLocalId;
  File? _file;
  StringBuffer _pending = StringBuffer();
  int _pendingCount = 0;
  bool _disabled = false;

  /// When the buffer was last handed to the writer. Time based flushing is
  /// driven by [append] (no background timer): samples arrive about once a
  /// second, so the interval check runs often enough and no timer is left
  /// behind when the app goes away.
  DateTime? _lastFlushAt;

  /// Serializes all file writes so appends, truncating rewrites and deletes
  /// can never interleave.
  Future<void> _writeTail = Future<void>.value();

  /// Whether a journal is currently being written for a live recording.
  bool get hasActiveRecording => _activeLocalId != null;

  /// The local id of the journal currently being written, if any.
  String? get activeLocalId => _activeLocalId;

  Future<Directory> journalDirectory() async {
    final support = await _supportDirectory();
    final dir = Directory(p.join(support.path, _directoryName));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Starts (or resumes) the journal for [track].
  ///
  /// Writing the current in-memory samples up front makes the journal
  /// self-healing: a resumed recording (quick relaunch after a touch-and-go)
  /// rewrites the file with every sample recorded so far, so nothing that only
  /// ever lived in memory is lost if the device dies later.
  Future<void> begin(FlightTrack track) async {
    // Never carry a previous session's buffered tail into the new file: the
    // header rewrite below would otherwise be followed by foreign samples.
    // (The previous recording has always been flushed by `finish` by now.)
    _pending = StringBuffer();
    _pendingCount = 0;
    await flush();
    _disabled = false;
    _activeLocalId = track.localId;
    _file = null;

    final buffer = StringBuffer()
      ..writeln(
        jsonEncode({
          'v': schemaVersion,
          'k': 'h',
          't': track.toSummaryJson(),
        }),
      );
    for (final sample in track.samples) {
      buffer.writeln(
        jsonEncode({'v': schemaVersion, 'k': 's', 'd': sample.toJson()}),
      );
    }

    try {
      final file = File(
        p.join(
          (await journalDirectory()).path,
          '${_safeName(track.localId)}$_fileSuffix',
        ),
      );
      await _enqueue(() async {
        await file.writeAsString(buffer.toString(), flush: true);
      });
      if (_activeLocalId == track.localId) _file = file;
      // Samples that arrived while the journal file was being opened are still
      // buffered; write them now so `begin` returns with everything durable.
      await flush();
    } catch (_) {
      // Best effort: recording continues even when the journal can't be
      // written (e.g. storage full or unavailable on this platform).
      _disabled = true;
      _file = null;
    }
  }

  /// Buffers [sample] for the active journal. Cheap: no I/O unless the buffer
  /// reached [flushEverySamples].
  void append(FlightSample sample) {
    if (_activeLocalId == null || _disabled) return;
    try {
      _pending.writeln(
        jsonEncode({'v': schemaVersion, 'k': 's', 'd': sample.toJson()}),
      );
    } catch (_) {
      return;
    }
    _pendingCount++;
    final lastFlush = _lastFlushAt;
    final due =
        _pendingCount >= flushEverySamples ||
        lastFlush == null ||
        DateTime.now().difference(lastFlush) >= flushInterval;
    if (due) unawaited(flush());
  }

  /// Pushes buffered samples to disk. Safe to call at any time (e.g. when the
  /// app is backgrounded).
  Future<void> flush() {
    final file = _file;
    // Keep the buffer while the journal file is still being opened (and drop
    // nothing at all when writes are unavailable): `begin` flushes it as soon
    // as it is ready.
    if (_pending.isEmpty || file == null) return _writeTail;
    final buffer = _pending.toString();
    _pending = StringBuffer();
    _pendingCount = 0;
    if (_disabled) return _writeTail;
    _lastFlushAt = DateTime.now();
    return _enqueue(() async {
      await file.writeAsString(buffer, mode: FileMode.append, flush: true);
    });
  }

  /// Flushes and removes the journal for [localId]: the recording is complete,
  /// so it no longer needs crash protection.
  Future<void> finish(String localId) {
    final flushed = flush();
    final file = _file;
    final wasActive = _activeLocalId == localId;
    _activeLocalId = null;
    _file = null;
    _disabled = false;
    if (!wasActive || file == null) return flushed;
    _writeTail = flushed.then((_) async {
      try {
        if (await file.exists()) await file.delete();
      } catch (_) {
        // Leaving a stale journal behind is harmless: recovery skips flights
        // that are already in the log.
      }
    });
    return _writeTail;
  }

  /// Deletes the journal for [localId] without flushing (used when the
  /// recovered data is explicitly discarded).
  Future<void> discard(String localId) async {
    if (_activeLocalId == localId) {
      _pending = StringBuffer();
      _pendingCount = 0;
      _activeLocalId = null;
      _file = null;
    }
    try {
      final file = File(
        p.join(
          (await journalDirectory()).path,
          '${_safeName(localId)}$_fileSuffix',
        ),
      );
      await _enqueue(() async {
        if (await file.exists()) await file.delete();
      });
    } catch (_) {
      // Ignore: a leftover file is retried on the next start.
    }
  }

  /// Scans the journal directory for interrupted recordings, newest first.
  ///
  /// Files that parse to no usable samples (or whose header is corrupt) are
  /// left untouched so a future version could still salvage them.
  Future<List<JournaledRecording>> recoverable() async {
    final dir = await journalDirectory();
    final List<FileSystemEntity> entries;
    try {
      entries = await dir.list().toList();
    } catch (_) {
      return const [];
    }

    final recordings = <JournaledRecording>[];
    for (final entry in entries) {
      if (entry is! File || !entry.path.endsWith(_fileSuffix)) continue;
      final recording = await _parse(entry);
      if (recording != null) recordings.add(recording);
    }
    recordings.sort((a, b) {
      final aTime = a.lastSampleTime;
      final bTime = b.lastSampleTime;
      if (aTime == null || bTime == null) {
        return bTime == null ? 0 : 1;
      }
      return bTime.compareTo(aTime);
    });
    return recordings;
  }

  Future<JournaledRecording?> _parse(File file) async {
    final String contents;
    try {
      contents = await file.readAsString();
    } catch (_) {
      return null;
    }

    Map<String, dynamic>? header;
    final samples = <Map<String, dynamic>>[];
    DateTime? lastSampleTime;

    for (final line in const LineSplitter().convert(contents)) {
      if (line.trim().isEmpty) continue;
      Map<String, dynamic> decoded;
      try {
        final value = jsonDecode(line);
        if (value is! Map<String, dynamic>) continue;
        decoded = value;
      } catch (_) {
        // Torn write (power cut mid-line): skip it and keep the rest.
        continue;
      }
      final version = (decoded['v'] as num?)?.toInt();
      if (version != null && version > schemaVersion) return null;
      switch (decoded['k']) {
        case 'h':
          final track = decoded['t'];
          if (track is Map<String, dynamic>) header = track;
          break;
        case 's':
          final sample = decoded['d'];
          if (sample is Map<String, dynamic>) {
            samples.add(sample);
            final t = parseFlightTimestamp(sample['t']);
            if (t != null) lastSampleTime = t;
          }
          break;
      }
    }

    if (header == null || samples.isEmpty) return null;
    final localId = header['localId'];
    final trackJson = <String, dynamic>{
      ...header,
      'samples': samples,
    };
    // A single point can't be replayed or exported, so treat it as unusable but
    // keep the file around (see [recoverable]).
    if (samples.length < 2) return null;

    return JournaledRecording(
      localId: localId is String && localId.isNotEmpty
          ? localId
          : p.basename(file.path).replaceAll(_fileSuffix, ''),
      trackJson: trackJson,
      pointCount: samples.length,
      lastSampleTime: lastSampleTime,
      file: file,
    );
  }

  Future<void> _enqueue(Future<void> Function() task) {
    _writeTail = _writeTail.then((_) async {
      try {
        await task();
      } catch (_) {
        // Journal writes must never surface to the recording path.
      }
    });
    return _writeTail;
  }

  static String _safeName(String localId) =>
      localId.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_');
}
