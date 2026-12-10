import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'flight_recorder.dart';

/// Persists and restores completed [FlightTrack]s via [SharedPreferences].
///
/// Each flight is stored under its own key (`pb.track.v1.<localId>`) with a
/// small index (`pb.tracks.index.v1`) listing the ids newest-first. Splitting
/// the library keeps a save from re-serializing one huge string: only flights
/// whose payload actually changed are rewritten, and deleting one flight no
/// longer rewrites the rest.
///
/// The full track is stored — summary statistics *and* the per-sample data —
/// so a completed flight can still be replayed after an app restart. Tracks
/// whose samples have been deleted persist as summary-only (their `samples`
/// array is simply omitted). Writes are debounced so a burst of changes (bulk
/// delete, etc.) results in a single write.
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
  static const _indexVersion = 1;

  Timer? _debounce;

  static String trackKey(String localId) => '$_kTrackKeyPrefix$localId';

  /// Loads all persisted flights, newest first (matching the in-memory order
  /// used by [FlightRecorder.tracks]). Returns an empty list when nothing is
  /// stored or the payload is corrupt.
  Future<List<FlightTrack>> load() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final ids = _decodeIndex(sp.getString(_kIndexKey));
      if (ids != null) return _loadIndexed(sp, ids);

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

  List<String>? _decodeIndex(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final version = (decoded['version'] as num?)?.toInt() ?? 0;
      if (version != _indexVersion) return null;
      final ids = decoded['ids'];
      if (ids is! List) return null;
      return [
        for (final id in ids)
          if (id is String) id,
      ];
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
    final ids = _decodeIndex(sp.getString(_kIndexKey));
    if (ids == null) {
      final raw = sp.getString(_kLegacyTracksKey);
      if (raw == null || raw.isEmpty) return 0;
      return utf8.encode(raw).length;
    }
    var total = utf8.encode(sp.getString(_kIndexKey) ?? '').length;
    for (final id in ids) {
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
      final ids = <String>[];
      final payloads = <String, String>{};
      for (final track in tracks) {
        try {
          payloads[track.localId] = jsonEncode(track.toJson());
        } catch (_) {
          // Abort the whole write rather than dropping this flight from the
          // library: the previous payloads stay intact.
          return;
        }
        ids.add(track.localId);
      }

      for (final entry in payloads.entries) {
        final key = trackKey(entry.key);
        // Skip flights whose payload did not change since the last save.
        if (sp.getString(key) == entry.value) continue;
        await sp.setString(key, entry.value);
      }

      // Flights that are no longer in the log lose their key.
      final staleKeys = sp
          .getKeys()
          .where(
            (key) =>
                key.startsWith(_kTrackKeyPrefix) &&
                !payloads.containsKey(key.substring(_kTrackKeyPrefix.length)),
          )
          .toList();
      for (final key in staleKeys) {
        await sp.remove(key);
      }

      final index = jsonEncode({'version': _indexVersion, 'ids': ids});
      if (sp.getString(_kIndexKey) != index) {
        await sp.setString(_kIndexKey, index);
      }
      // The index is authoritative now; the old monolithic key is dead weight.
      if (sp.containsKey(_kLegacyTracksKey)) {
        await sp.remove(_kLegacyTracksKey);
      }
    } catch (_) {
      // Best-effort persistence; ignore storage failures.
    }
  }
}
