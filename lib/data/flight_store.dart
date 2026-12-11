import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'flight_recorder.dart';
import 'flight_timestamp.dart';

/// Persists and restores completed [FlightTrack]s via [SharedPreferences].
///
/// Each flight is stored under its own key (`pb.track.v1.<localId>`) with a
/// small index (`pb.tracks.index.v1`) listing the ids newest-first, together
/// with each flight's summary. Splitting the library keeps a save from
/// re-serializing one huge string: only flights whose payload actually changed
/// are rewritten, and deleting one flight no longer rewrites the rest.
///
/// The full track is stored — summary statistics *and* the per-sample data —
/// so a completed flight can still be replayed after an app restart. Tracks
/// whose samples have been deleted persist as summary-only (their `samples`
/// array is simply omitted). Writes are debounced so a burst of changes (bulk
/// delete, etc.) results in a single write.
///
/// Index version 2 also carries each flight's summary, so [load] rebuilds the
/// whole list from the index alone. The per-sample payloads are parsed only
/// when a flight is opened ([loadSamples]): decoding every stored sample on
/// startup took seconds with a long flight log, which left the Flights screen
/// showing "no flights" until the decode finished.
///
/// Releases up to 0.1.29 stored the whole library as one `pb.tracks.v1` blob;
/// [load] reads that blob when no index exists and migrates it in place.
class FlightStore {
  FlightStore._();
  static final FlightStore instance = FlightStore._();

  /// Legacy single-blob key, still read to migrate older installs.
  static const _kLegacyTracksKey = 'pb.tracks.v1';

  static const _kIndexKey = 'pb.tracks.index.v1';
  static const _kTrackKeyPrefix = 'pb.track.v1.';

  /// Current serialized shape. v2 adds per-sample track data, v3 stores
  /// timestamps as Unix epoch seconds, and v4 stores them as milliseconds.
  /// Earlier payloads remain readable through the compatible timestamp parser.
  static const _schemaVersion = 4;

  /// Version of the per-flight layout (index + one key per flight).
  /// 2 adds the per-flight summaries to the index.
  static const _indexVersion = 2;

  Timer? _debounce;

  static String trackKey(String localId) => '$_kTrackKeyPrefix$localId';

  /// Loads the persisted flights, newest first (matching the in-memory order
  /// used by [FlightRecorder.tracks]).
  ///
  /// The returned tracks carry their summary statistics only; read their
  /// per-sample data with [loadSamples]. Returns an empty list when nothing is
  /// stored or the payload is corrupt.
  Future<List<FlightTrack>> load() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final index = _decodeIndex(sp.getString(_kIndexKey));
      if (index != null) {
        final summaries = index.summaries;
        if (summaries != null) return _loadSummaries(summaries);
        // Index version 1 listed the ids only. Decode the payloads this once,
        // then rewrite the index with their summaries.
        final tracks = _loadIndexed(sp, index.ids);
        await _writeIndex(sp, tracks);
        return tracks;
      }

      final tracks = _decodeLegacy(sp.getString(_kLegacyTracksKey));
      if (tracks == null) return const [];
      // First run after the update: spread the old blob over per-flight keys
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
  Future<bool> loadSamples(FlightTrack track) async {
    if (track.hasSamples) return true;
    try {
      final sp = await SharedPreferences.getInstance();
      final raw = sp.getString(trackKey(track.localId));
      if (raw == null || raw.isEmpty) return false;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return false;
      final samples = FlightTrack.samplesFromJson(decoded['samples']);
      if (samples.isEmpty) return false;
      track.attachSamples(samples);
      return true;
    } catch (_) {
      return false;
    }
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
      final raw = sp.getString(trackKey(id));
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
  /// every flight payload), or 0 when nothing is stored. Storage errors are
  /// propagated to the caller.
  Future<int> storageSizeBytes() async {
    final sp = await SharedPreferences.getInstance();
    final index = _decodeIndex(sp.getString(_kIndexKey));
    if (index == null) {
      final raw = sp.getString(_kLegacyTracksKey);
      if (raw == null || raw.isEmpty) return 0;
      return utf8.encode(raw).length;
    }
    var total = utf8.encode(sp.getString(_kIndexKey) ?? '').length;
    for (final id in index.ids) {
      final raw = sp.getString(trackKey(id));
      if (raw != null) total += utf8.encode(raw).length;
    }
    return total;
  }

  /// Schedules a debounced save of the given flight summaries.
  void save(
    List<FlightTrack> tracks, {
    Duration debounce = const Duration(milliseconds: 400),
  }) {
    _debounce?.cancel();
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

  Future<void> _writeNow(List<FlightTrack> tracks) async {
    try {
      final sp = await SharedPreferences.getInstance();
      final payloads = <String, String>{};
      // Flights whose samples are still stored on disk but not in memory (the
      // list restored only their summaries) keep their payload untouched.
      final keepsPayload = <String>{};
      for (final track in tracks) {
        if (track.samples.isNotEmpty) {
          try {
            payloads[track.localId] = jsonEncode(track.toJson());
          } catch (_) {
            // Abort the whole write rather than dropping this flight from the
            // library: the previous payloads stay intact.
            return;
          }
          keepsPayload.add(track.localId);
        } else if (track.samplesPendingRestore) {
          keepsPayload.add(track.localId);
        }
      }

      for (final entry in payloads.entries) {
        final key = trackKey(entry.key);
        // Skip flights whose payload did not change since the last save.
        if (sp.getString(key) == entry.value) continue;
        await sp.setString(key, entry.value);
      }

      // Flights that left the log - or whose samples were deleted - lose their
      // key. Keys of flights that were restored from disk but not opened yet
      // are kept.
      for (final key in sp.getKeys().toList()) {
        if (!key.startsWith(_kTrackKeyPrefix)) continue;
        if (keepsPayload.contains(key.substring(_kTrackKeyPrefix.length))) {
          continue;
        }
        await sp.remove(key);
      }

      await _writeIndex(sp, tracks);
      // The index is authoritative now; the old monolithic key is dead weight.
      if (sp.containsKey(_kLegacyTracksKey)) {
        await sp.remove(_kLegacyTracksKey);
      }
    } catch (_) {
      // Best-effort persistence; ignore storage failures.
    }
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
