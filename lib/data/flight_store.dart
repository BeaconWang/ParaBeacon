import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'flight_recorder.dart';
import 'flight_timestamp.dart';

/// Persists and restores completed [FlightTrack]s.
///
/// A small index (`pb.tracks.index.v1`) in shared preferences lists the flight
/// ids newest-first together with each flight's summary, so the Flights screen
/// is rebuilt without touching per-sample data. Each flight's samples then live
/// in their own file under `<application support>/flights`, written only when
/// the samples change.
///
/// The payloads used to sit in shared preferences, one `pb.track.v1.<id>` entry
/// per flight. That store is serialized as a whole on every write and read as a
/// whole on startup, so a library of long flights turned every unrelated
/// preference (a theme, a unit, the simulator switch) into a multi-megabyte
/// file write on the UI thread. [load] moves such payloads into the files on
/// first run.
///
/// Payload files hold only the `samples` array: the summary statistics and the
/// per-flight metadata are already in the index, so a metadata edit rewrites
/// the index (kilobytes) and never the samples (megabytes). A flight whose
/// samples were deleted persists as a summary-only record and has no file.
///
/// Releases up to 0.1.29 stored the whole library as one `pb.tracks.v1` blob;
/// [load] reads that blob when no index exists and migrates it in place.
class FlightStore {
  FlightStore._();
  static final FlightStore instance = FlightStore._();

  /// Legacy single-blob key, still read to migrate older installs.
  static const _kLegacyTracksKey = 'pb.tracks.v1';

  static const _kIndexKey = 'pb.tracks.index.v1';

  /// Per-flight payload keys used before the file-backed layout; still read to
  /// migrate older installs.
  static const _kTrackKeyPrefix = 'pb.track.v1.';

  /// Current serialized shape. v2 adds per-sample track data, v3 stores
  /// timestamps as Unix epoch seconds, and v4 stores them as milliseconds.
  /// Earlier payloads remain readable through the compatible timestamp parser.
  static const _schemaVersion = 4;

  /// Version of the per-flight payload file.
  static const _payloadVersion = 1;

  /// Version of the index layout. 2 adds the per-flight summaries.
  static const _indexVersion = 2;

  static const _payloadDirectoryName = 'flights';
  static const _payloadSuffix = '.json';

  /// Snapshot of the preferences taken before the payload migration rewrites
  /// them, so an interrupted migration cannot lose the index or the settings.
  static const _preferencesBackupName = 'preferences.backup.json';

  Timer? _debounce;

  Future<Directory> Function() _supportDirectory =
      getApplicationSupportDirectory;
  Future<Directory>? _payloadDirectory;

  /// Fingerprint of the samples each track was last written with, so a save
  /// only rewrites the flights whose samples actually changed.
  final Map<String, String> _written = <String, String>{};

  /// Serializes file and preference writes: a debounced save, a flush and the
  /// preference migration must never interleave.
  Future<void> _pending = Future<void>.value();

  /// Widget tests use Flutter's fake clock; a debounced real file write started
  /// by `pumpAndSettle` cannot complete once pumping stops. Tests persist only
  /// through explicit [flush] calls, while production always keeps this on.
  bool _debouncedWritesEnabled = true;

  /// File name of [localId]'s payload. Ids are opaque strings, so the name is
  /// their URL-safe base64 form.
  @visibleForTesting
  static String payloadFileName(String localId) =>
      '${base64Url.encode(utf8.encode(localId)).replaceAll('=', '')}'
      '$_payloadSuffix';

  /// Redirects the payload files for tests. Passing null restores the
  /// application support directory and forgets what was written. Debounced
  /// writes are disabled by default under a custom directory because Flutter
  /// widget tests use a fake clock; a store unit test can enable them explicitly.
  @visibleForTesting
  Future<void> useSupportDirectoryForTesting(
    Future<Directory> Function()? supportDirectory, {
    bool enableDebouncedWrites = false,
  }) async {
    // A recorder notification may have left a debounced save behind. Do not
    // let it write through a directory selected by the next test.
    _debounce?.cancel();
    _debounce = null;
    try {
      await _pending;
    } catch (_) {
      // The new isolated store must still be usable after a failed old write.
    }
    _supportDirectory = supportDirectory ?? getApplicationSupportDirectory;
    _debouncedWritesEnabled = supportDirectory == null || enableDebouncedWrites;
    _payloadDirectory = null;
    _written.clear();
  }

  /// Loads the persisted flights, newest first (matching the in-memory order
  /// used by [FlightRecorder.tracks]).
  ///
  /// The returned tracks carry their summary statistics only; read their
  /// per-sample data with [loadSamples]. Returns an empty list when nothing is
  /// stored or the payload is corrupt.
  Future<List<FlightTrack>> load() async {
    try {
      final sp = await SharedPreferences.getInstance();
      // Finish a preference migration that was interrupted after the store was
      // cleared but before its entries were put back.
      await _restorePreferencesBackup(sp);
      final index = _decodeIndex(sp.getString(_kIndexKey));
      if (index != null) {
        final summaries = index.summaries;
        if (summaries != null) {
          // Move payloads left in preferences into the files before anything
          // else writes them again; the list itself does not wait for it.
          unawaited(_migratePreferencePayloads(sp));
          return _loadSummaries(summaries);
        }
        // Index version 1 listed the ids only. Decode the payloads this once,
        // then rewrite the index with their summaries.
        final tracks = _loadIndexed(sp, index.ids);
        await _writeNow(tracks);
        return tracks;
      }

      final tracks = _decodeLegacy(sp.getString(_kLegacyTracksKey));
      if (tracks == null) return const [];
      // First run after the update: spread the old blob over per-flight files
      // so later saves only touch the flights that changed.
      await _writeNow(tracks);
      return tracks;
    } catch (_) {
      // Corrupt / incompatible data: start with an empty log rather than
      // crashing. The user can always start fresh.
      return const [];
    }
  }

  /// Reads the per-sample payload of [track] back from storage and attaches it.
  ///
  /// Returns false when the payload is gone (the samples were deleted) or
  /// unreadable, leaving [track] as a summary-only record.
  Future<bool> loadSamples(FlightTrack track) {
    if (track.hasSamples) return Future<bool>.value(true);
    // File reads share the write queue: a cold-start migration and the eager
    // newest-flight read can otherwise target the same temporary file.
    return _serialized(() async {
      // Another caller queued ahead of this one may already have attached it.
      if (track.hasSamples) return true;
      try {
        final raw = await _readPayload(track.localId);
        if (raw == null || raw.isEmpty) return false;
        final decoded = jsonDecode(raw);
        if (decoded is! Map<String, dynamic>) return false;
        final samples = FlightTrack.samplesFromJson(decoded['samples']);
        if (samples.isEmpty) return false;
        track.attachSamples(samples);
        // These samples now match the file, so a later metadata save leaves it
        // alone instead of re-encoding megabytes.
        _written[track.localId] = _samplesFingerprint(track);
        return true;
      } catch (_) {
        return false;
      }
    });
  }

  /// Reads the payload of [localId], moving a preference entry written by an
  /// earlier build into the payload file the first time it is needed.
  Future<String?> _readPayload(String localId) async {
    final file = await _payloadFile(localId);
    if (await file.exists()) return file.readAsString();
    final sp = await SharedPreferences.getInstance();
    final legacyKey = '$_kTrackKeyPrefix$localId';
    final raw = sp.getString(legacyKey);
    if (raw == null || raw.isEmpty) return null;
    // Keep the previous payload intact during migration. loadSamples reads its
    // samples field directly, and avoiding a decode/re-encode keeps this
    // one-time path from freezing the UI on a multi-megabyte flight.
    await _writePayloadFile(file, raw);
    // The bulk migration drops every old payload with one preference-store
    // rewrite. Removing this key here would rewrite the still-huge store.
    return raw;
  }

  List<FlightTrack> _loadSummaries(List<Map<String, dynamic>> summaries) {
    final tracks = <FlightTrack>[];
    for (final summary in summaries) {
      final track = FlightTrack.fromSummaryJson(summary);
      if (track == null) continue;
      track.markSamplesPendingRestore();
      tracks.add(track);
    }
    return tracks;
  }

  List<FlightTrack> _loadIndexed(SharedPreferences sp, List<String> ids) {
    final tracks = <FlightTrack>[];
    for (final id in ids) {
      final raw = sp.getString('$_kTrackKeyPrefix$id');
      if (raw == null || raw.isEmpty) continue;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) continue;
      final track = FlightTrack.fromJson(decoded);
      if (track != null) tracks.add(track);
    }
    return tracks;
  }

  _StoredIndex? _decodeIndex(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final version = (decoded['version'] as num?)?.toInt() ?? 0;
      final idsJson = decoded['ids'];
      if (idsJson is! List) return null;
      final ids = [
        for (final id in idsJson)
          if (id is String) id,
      ];
      if (version >= 2) {
        final summariesJson = decoded['summaries'];
        final summaries = <Map<String, dynamic>>[];
        if (summariesJson is List) {
          for (final summary in summariesJson) {
            if (summary is Map<String, dynamic>) summaries.add(summary);
          }
        }
        // The summaries are written with the ids; a mismatch means a partial
        // write, so fall back to reading the payloads instead of dropping
        // flights.
        if (summaries.length == ids.length) {
          return _StoredIndex(ids: ids, summaries: summaries);
        }
      }
      if (version == 1) return _StoredIndex(ids: ids);
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Parses the legacy monolithic payload, or null when there is nothing to
  /// migrate. Accepts current and older schemas: v1 stored summaries, v2 added
  /// the `samples` array, v3 used Unix seconds, and v4 uses Unix milliseconds.
  List<FlightTrack>? _decodeLegacy(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final version = (decoded['version'] as num?)?.toInt() ?? 0;
      if (version < 1 || version > _schemaVersion) return null;
      final tracksJson = decoded['tracks'];
      if (tracksJson is! List) return null;

      final tracks = <FlightTrack>[];
      for (final t in tracksJson) {
        if (t is! Map<String, dynamic>) continue;
        final track = FlightTrack.fromJson(t);
        if (track != null) tracks.add(track);
      }
      return tracks;
    } catch (_) {
      return null;
    }
  }

  /// Returns the UTF-8 byte length of the persisted flight library (index plus
  /// every payload file), or 0 when nothing is stored. Storage errors are
  /// propagated to the caller.
  Future<int> storageSizeBytes() async {
    final sp = await SharedPreferences.getInstance();
    var total = utf8.encode(sp.getString(_kIndexKey) ?? '').length;
    final legacy = sp.getString(_kLegacyTracksKey);
    if (legacy != null) total += utf8.encode(legacy).length;
    // During the first-run move both copies briefly exist, so count both: this
    // method reports the actual bytes currently occupied, not the steady state.
    for (final key in sp.getKeys()) {
      if (!key.startsWith(_kTrackKeyPrefix)) continue;
      final payload = sp.getString(key);
      if (payload != null) total += utf8.encode(payload).length;
    }
    final dir = await _payloadDir();
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      if (!p.basename(entity.path).endsWith(_payloadSuffix)) continue;
      try {
        total += await entity.length();
      } catch (_) {
        // A file that disappeared mid-count simply does not count.
      }
    }
    return total;
  }

  /// Schedules a debounced save of the given flight summaries and the samples
  /// they carry.
  void save(
    List<FlightTrack> tracks, {
    Duration debounce = const Duration(milliseconds: 400),
  }) {
    _debounce?.cancel();
    if (!_debouncedWritesEnabled) {
      _debounce = null;
      return;
    }
    // Snapshot the caller's list so a subsequent mutation before the debounce
    // fires can't produce a torn write.
    final snapshot = List<FlightTrack>.of(tracks);
    _debounce = Timer(debounce, () => _writeNow(snapshot));
  }

  /// Writes immediately, cancelling any pending debounced save.
  Future<void> flush(List<FlightTrack> tracks) async {
    _debounce?.cancel();
    _debounce = null;
    await _writeNow(List<FlightTrack>.of(tracks));
  }

  Future<void> _writeNow(List<FlightTrack> tracks) =>
      _serialized(() => _write(tracks));

  Future<T> _serialized<T>(Future<T> Function() action) {
    final result = _pending.then<T>(
      (_) => action(),
      onError: (_, _) => action(),
    );
    _pending = result.then<void>((_) {}, onError: (_, _) {});
    return result;
  }

  Future<void> _write(List<FlightTrack> tracks) async {
    try {
      final sp = await SharedPreferences.getInstance();
      final dir = await _payloadDir();

      final written = <String>{};
      final known = <String>{};
      for (final track in tracks) {
        final id = track.localId;
        known.add(id);
        if (track.samples.isEmpty) continue;
        final fingerprint = _samplesFingerprint(track);
        if (_written[id] == fingerprint) continue;
        final file = File(p.join(dir.path, payloadFileName(id)));
        await _writePayloadFile(file, _payloadJson(track));
        _written[id] = fingerprint;
        written.add(id);
      }
      _written.removeWhere((id, _) => !known.contains(id));

      // The index is authoritative and small; write it before the preference
      // payloads are dropped so an interrupted save can never strand a flight.
      await _writeIndex(sp, tracks);

      // Flights that left the log, or whose samples were deleted, lose their
      // file. Files of flights restored from disk but not opened yet are kept.
      final keepFiles = <String>{
        for (final track in tracks)
          if (track.samples.isNotEmpty || track.samplesPendingRestore)
            payloadFileName(track.localId),
      };
      await for (final entity in dir.list()) {
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        if (!name.endsWith(_payloadSuffix)) continue;
        if (keepFiles.contains(name)) continue;
        try {
          await entity.delete();
        } catch (_) {
          // A file that cannot be removed is retried by the next save.
        }
      }

      // Preference payloads of the previous layout are dead weight now. Only
      // the ones whose flight still waits for its files are left to the
      // migration.
      for (final key in sp.getKeys().toList()) {
        if (!key.startsWith(_kTrackKeyPrefix)) continue;
        final id = key.substring(_kTrackKeyPrefix.length);
        if (known.contains(id) && !written.contains(id)) continue;
        await sp.remove(key);
      }

      // The index is authoritative now; the old monolithic key is dead weight.
      if (sp.containsKey(_kLegacyTracksKey)) {
        await sp.remove(_kLegacyTracksKey);
      }
    } catch (_) {
      // Best-effort persistence; ignore storage failures.
    }
  }

  /// Moves payloads stored as `pb.track.v1.<id>` preferences into the payload
  /// files, then rewrites preferences without them.
  ///
  /// The payload files are written first: only when every flight is safe on
  /// disk is the preference store cleared. Its entries are snapshotted to a
  /// file for the same reason - a single `remove` per flight would re-serialize
  /// the whole (then still huge) store once per flight.
  Future<void> _migratePreferencePayloads(SharedPreferences sp) async {
    final payloadKeys = [
      for (final key in sp.getKeys())
        if (key.startsWith(_kTrackKeyPrefix)) key,
    ];
    if (payloadKeys.isEmpty) return;
    await _serialized(() async {
      try {
        final dir = await _payloadDir();
        for (final key in payloadKeys) {
          final raw = sp.getString(key);
          if (raw == null || raw.isEmpty) continue;
          final id = key.substring(_kTrackKeyPrefix.length);
          final file = File(p.join(dir.path, payloadFileName(id)));
          if (await file.exists()) continue;
          // Copy the old payload verbatim. It has the same `samples` field as
          // the file layout, and skipping a JSON round trip prevents a large
          // library migration from monopolising the UI isolate.
          await _writePayloadFile(file, raw);
        }
        final backup = <String, Object>{};
        for (final key in sp.getKeys()) {
          if (key.startsWith(_kTrackKeyPrefix)) continue;
          final value = sp.get(key);
          if (value != null) backup[key] = value;
        }
        final backupFile = File(p.join(dir.path, _preferencesBackupName));
        await backupFile.writeAsString(jsonEncode(backup), flush: true);
        if (!await sp.clear()) return;
        var restored = true;
        for (final entry in backup.entries) {
          if (!await _restorePreference(sp, entry.key, entry.value)) {
            restored = false;
          }
        }
        if (restored) await backupFile.delete();
      } catch (_) {
        // Preferences still hold the payloads; the next start retries.
      }
    });
  }

  /// Puts back the preference entries a migration snapshotted before clearing
  /// the store, then deletes the snapshot.
  Future<void> _restorePreferencesBackup(SharedPreferences sp) async {
    try {
      final dir = await _payloadDir();
      final backupFile = File(p.join(dir.path, _preferencesBackupName));
      if (!await backupFile.exists()) return;
      final decoded = jsonDecode(await backupFile.readAsString());
      if (decoded is! Map<String, dynamic>) {
        await backupFile.delete();
        return;
      }
      var restored = true;
      for (final entry in decoded.entries) {
        if (!await _restorePreference(sp, entry.key, entry.value)) {
          restored = false;
        }
      }
      if (restored) await backupFile.delete();
    } catch (_) {
      // Leave the snapshot in place for the next start.
    }
  }

  Future<bool> _restorePreference(
    SharedPreferences sp,
    String key,
    Object value,
  ) async {
    if (value is bool) return sp.setBool(key, value);
    if (value is int) return sp.setInt(key, value);
    if (value is double) return sp.setDouble(key, value);
    if (value is String) return sp.setString(key, value);
    if (value is List) {
      return sp.setStringList(key, [for (final item in value) '$item']);
    }
    return false;
  }

  /// Writes the index: the flight ids newest-first plus each flight's summary,
  /// so the list can be rebuilt without decoding any per-sample payload.
  Future<void> _writeIndex(
    SharedPreferences sp,
    List<FlightTrack> tracks,
  ) async {
    final summaries = <Map<String, dynamic>>[];
    final ids = <String>[];
    for (final track in tracks) {
      ids.add(track.localId);
      final summary = track.toSummaryJson();
      // The summary is all a restored record has, so make sure it carries an
      // end time: fall back to the last sample (as the payload round-trip
      // does) and then to the start for a record without samples.
      summary['endTime'] ??= track.hasSamples
          ? flightTimestampMilliseconds(track.samples.last.time)
          : summary['startTime'];
      summaries.add(summary);
    }
    final index = jsonEncode({
      'version': _indexVersion,
      'ids': ids,
      'summaries': summaries,
    });
    if (sp.getString(_kIndexKey) != index) {
      await sp.setString(_kIndexKey, index);
    }
  }

  Future<Directory> _payloadDir() =>
      _payloadDirectory ??= _resolvePayloadDirectory();

  Future<Directory> _resolvePayloadDirectory() async {
    final support = await _supportDirectory();
    final dir = Directory(p.join(support.path, _payloadDirectoryName));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<File> _payloadFile(String localId) async {
    final dir = await _payloadDir();
    return File(p.join(dir.path, payloadFileName(localId)));
  }

  /// Writes [payload] through a temporary file so a reader never sees half a
  /// flight.
  static Future<void> _writePayloadFile(File file, String payload) async {
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(payload, flush: true);
    await temp.rename(file.path);
  }

  /// `length:first:last` of the samples, which changes whenever samples are
  /// appended, replaced or cleared - the only ways the payload can change.
  static String _samplesFingerprint(FlightTrack track) {
    final samples = track.samples;
    return '${samples.length}:'
        '${samples.first.time.microsecondsSinceEpoch}:'
        '${samples.last.time.microsecondsSinceEpoch}';
  }

  static String _payloadJson(FlightTrack track) => jsonEncode({
    'version': _payloadVersion,
    'samples': [for (final sample in track.samples) sample.toJson()],
  });
}

/// The persisted flight index: ids newest-first and, from version 2 on, one
/// summary payload per id.
class _StoredIndex {
  const _StoredIndex({required this.ids, this.summaries});

  final List<String> ids;

  /// Per-flight summaries in the same order as [ids]; null for an index
  /// written before version 2, whose payloads still have to be decoded.
  final List<Map<String, dynamic>>? summaries;
}
