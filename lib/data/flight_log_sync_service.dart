import 'dart:convert';

import 'package:http/http.dart' as http;

import 'flight_library_io.dart';
import 'flight_recorder.dart';
import 'parabeacon_account_service.dart';
import 'parabeacon_server_config.dart';
import 'user_agent_settings.dart';

/// Outcome of an "Export to ParaBeacon Server" run.
class FlightLogSyncResult {
  const FlightLogSyncResult({
    required this.uploaded,
    required this.alreadySynced,
    required this.removed,
    required this.syncedLocalIds,
  });

  /// Flight records uploaded by this run.
  final int uploaded;

  /// Local records that were already stored on the server.
  final int alreadySynced;

  /// Stale server records (no longer present locally) that were pruned.
  final int removed;

  /// [FlightTrack.localId]s that are confirmed on the server after this run.
  final Set<String> syncedLocalIds;

  /// Total local records known to be on the server after this run.
  int get total => uploaded + alreadySynced;
}

/// Thrown when a server build cannot accept a single-record upload because it
/// cannot report its flight index: the only transfer it understands replaces
/// the whole library, which would drop every other record.
class FlightLogSingleUploadUnsupported implements Exception {
  const FlightLogSingleUploadUnsupported();

  @override
  String toString() => 'Single-flight upload is not supported by this server.';
}

class FlightLogServerImportResult {
  const FlightLogServerImportResult({
    required this.added,
    required this.skipped,
    required this.failed,
  });

  final int added;
  final int skipped;
  final int failed;
}

/// Identifies a stored flight record the same way the server does: its start
/// time (UTC, epoch milliseconds — the precision stored in the flight JSON)
/// plus its point count.
class _FlightIdentity {
  const _FlightIdentity(this.startedAtMs, this.pointCount);

  factory _FlightIdentity.of(FlightTrack track) => _FlightIdentity(
    track.startTime.toUtc().millisecondsSinceEpoch,
    track.pointCount,
  );

  final int startedAtMs;
  final int pointCount;

  @override
  bool operator ==(Object other) =>
      other is _FlightIdentity &&
      other.startedAtMs == startedAtMs &&
      other.pointCount == pointCount;

  @override
  int get hashCode => Object.hash(startedAtMs, pointCount);
}

class FlightLogSyncService {
  FlightLogSyncService({
    ParaBeaconAccountService? accountService,
    this._authorizationHeaders,
    http.Client? client,
    Uri? endpoint,
  }) : _accountService = accountService ?? ParaBeaconAccountService.instance,
       _client = UserAgentHttpClient(innerClient: client),
       _endpointOverride = endpoint;

  static final FlightLogSyncService instance = FlightLogSyncService();
  static const _maxSnapshotTracks = 500;
  static const _maxSyncDeletes = 500;
  static const _identityPageSize = 500;
  static const _maxFlightArchiveBytes = 24 * 1024 * 1024;
  static const _maxSnapshotArchiveBytes = 512 * 1024 * 1024;
  static const _pageSize = 10;
  static const _requestTimeout = Duration(seconds: 120);
  static final _uuidPattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  final ParaBeaconAccountService _accountService;
  final Future<Map<String, String>> Function()? _authorizationHeaders;
  final http.Client _client;
  final Uri? _endpointOverride;
  Uri get _endpoint =>
      _endpointOverride ??
      ParaBeaconServerConfig.apiBaseUri.resolve('/api/v1/flight-logs');

  Uri get _syncSessionsEndpoint =>
      _endpoint.replace(path: '${_endpoint.path}/syncs');

  Uri get _identitiesEndpoint =>
      _endpoint.replace(path: '${_endpoint.path}/identities');

  /// Uploads only the flight records the server does not have yet and prunes
  /// the server records that no longer exist locally.
  ///
  /// The server identifies a record by (start time, point count), so the
  /// lightweight identity listing is enough to compute the delta: a flight is
  /// re-uploaded only when it is new or was re-recorded/trimmed.
  Future<FlightLogSyncResult> syncTracks(List<FlightTrack> tracks) async {
    final unique = <_FlightIdentity, FlightTrack>{};
    for (final track in tracks) {
      unique.putIfAbsent(_FlightIdentity.of(track), () => track);
    }

    final serverIdentities = await _fetchServerIdentities();
    if (serverIdentities == null) {
      // Older server without the identity listing: fall back to the full
      // snapshot upload so exporting keeps working.
      return _syncSnapshot(unique);
    }

    final pending = <FlightTrack>[
      for (final entry in unique.entries)
        if (!serverIdentities.contains(entry.key)) entry.value,
    ];
    var stale = <_FlightIdentity>[
      for (final identity in serverIdentities)
        if (!unique.containsKey(identity)) identity,
    ];
    if (stale.length > _maxSyncDeletes) {
      stale = stale.take(_maxSyncDeletes).toList();
    }
    if (pending.isEmpty && stale.isEmpty) {
      return FlightLogSyncResult(
        uploaded: 0,
        alreadySynced: unique.length,
        removed: 0,
        syncedLocalIds: {for (final track in unique.values) track.localId},
      );
    }

    var snapshotBytes = 0;
    var uploaded = 0;
    var offset = 0;
    do {
      final end = offset + _maxSnapshotTracks < pending.length
          ? offset + _maxSnapshotTracks
          : pending.length;
      final chunk = pending.sublist(offset, end);
      offset += chunk.length;
      final lastChunk = offset >= pending.length;
      final syncId = await _beginSyncSession(chunk.length, incremental: true);
      for (var index = 0; index < chunk.length; index++) {
        snapshotBytes += await _uploadFlightPackage(
          syncId,
          index,
          chunk[index],
        );
        if (snapshotBytes > _maxSnapshotArchiveBytes) {
          throw const FormatException(
            'The flight library is too large to sync.',
          );
        }
      }
      final synced = await _commitSyncSession(
        syncId,
        deleteIdentities: lastChunk ? stale : const [],
      );
      if (synced != chunk.length) {
        throw const FormatException('ParaBeacon Server sync count mismatch.');
      }
      uploaded += chunk.length;
    } while (offset < pending.length);

    return FlightLogSyncResult(
      uploaded: uploaded,
      alreadySynced: unique.length - uploaded,
      removed: stale.length,
      syncedLocalIds: {for (final track in unique.values) track.localId},
    );
  }

  /// Uploads exactly one record and leaves the rest of the server library
  /// untouched, for the "upload this flight" action in the flight details.
  ///
  /// No-op when the server already holds the record. Throws
  /// [FlightLogSingleUploadUnsupported] on a server that cannot report its
  /// flight index.
  Future<void> uploadTrack(FlightTrack track) async {
    final identities = await _fetchServerIdentities();
    if (identities == null) throw const FlightLogSingleUploadUnsupported();
    if (identities.contains(_FlightIdentity.of(track))) return;
    final syncId = await _beginSyncSession(1, incremental: true);
    await _uploadFlightPackage(syncId, 0, track);
    final synced = await _commitSyncSession(syncId, deleteIdentities: const []);
    if (synced != 1) {
      throw const FormatException('ParaBeacon Server sync count mismatch.');
    }
  }

  /// Full-snapshot upload used when the server does not expose the identity
  /// listing. The server replaces the account's library with what is sent.
  Future<FlightLogSyncResult> _syncSnapshot(
    Map<_FlightIdentity, FlightTrack> unique,
  ) async {
    final snapshot = List<FlightTrack>.of(unique.values);
    if (snapshot.length > _maxSnapshotTracks) {
      throw ArgumentError.value(
        snapshot.length,
        'tracks',
        'Too many flight records to synchronize.',
      );
    }
    final syncId = await _beginSyncSession(snapshot.length, incremental: false);
    var snapshotBytes = 0;
    for (var index = 0; index < snapshot.length; index++) {
      snapshotBytes += await _uploadFlightPackage(
        syncId,
        index,
        snapshot[index],
      );
      if (snapshotBytes > _maxSnapshotArchiveBytes) {
        throw const FormatException('The flight library is too large to sync.');
      }
    }
    final synced = await _commitSyncSession(syncId, deleteIdentities: const []);
    if (synced != snapshot.length) {
      throw const FormatException('ParaBeacon Server sync count mismatch.');
    }
    return FlightLogSyncResult(
      uploaded: synced,
      alreadySynced: 0,
      removed: 0,
      syncedLocalIds: {for (final track in snapshot) track.localId},
    );
  }

  /// Checks [tracks] against the server library without uploading anything.
  ///
  /// Returns `localId → status` for every track, or null when the server
  /// cannot report the flight index at all (older server build). Throws when
  /// the request itself fails, so callers can surface the failure.
  Future<Map<String, ParaBeaconFlightSyncStatus>?> resolveStatuses(
    List<FlightTrack> tracks,
  ) async {
    if (tracks.isEmpty) return const {};
    final identities = await _fetchServerIdentities();
    if (identities == null) return null;
    return {
      for (final track in tracks)
        track.localId: identities.contains(_FlightIdentity.of(track))
            ? ParaBeaconFlightSyncStatus.synced
            : ParaBeaconFlightSyncStatus.notSynced,
    };
  }

  /// Fetches the server's stored flight identities, or null when the server
  /// does not support the lightweight listing.
  Future<Set<_FlightIdentity>?> _fetchServerIdentities() async {
    final identities = <_FlightIdentity>{};
    final seenCursors = <String>{};
    String? cursor;
    while (true) {
      final uri = _identitiesEndpoint.replace(
        queryParameters: {'limit': '$_identityPageSize', 'cursor': ?cursor},
      );
      final response = await _client
          .get(uri, headers: await _headers())
          .timeout(_requestTimeout);
      if (response.statusCode == 404 || response.statusCode == 405) {
        return null;
      }
      final payload = _decodeResponse(response, endpoint: uri);
      final entries = payload['flights'];
      if (entries is! List) {
        throw const FormatException(
          'Invalid ParaBeacon Server flight index response.',
        );
      }
      for (final entry in entries) {
        if (entry is! Map<String, dynamic>) {
          throw const FormatException(
            'Invalid ParaBeacon Server flight index entry.',
          );
        }
        final startedAtMs = entry['started_at_ms'];
        final pointCount = entry['point_count'];
        if (startedAtMs is! num || pointCount is! num) {
          throw const FormatException(
            'Invalid ParaBeacon Server flight identity.',
          );
        }
        identities.add(
          _FlightIdentity(startedAtMs.toInt(), pointCount.toInt()),
        );
      }
      final nextCursor = payload['next_cursor'];
      if (nextCursor is! String || nextCursor.isEmpty) break;
      if (!seenCursors.add(nextCursor)) {
        throw const FormatException('Invalid flight index pagination cursor.');
      }
      cursor = nextCursor;
    }
    return identities;
  }

  Future<String> _beginSyncSession(
    int expectedCount, {
    required bool incremental,
  }) async {
    final response = await _client
        .post(
          _syncSessionsEndpoint,
          headers: await _headers(),
          body: jsonEncode({
            'expected_count': expectedCount,
            if (incremental) 'incremental': true,
          }),
        )
        .timeout(_requestTimeout);
    final payload = _decodeResponse(response, endpoint: _syncSessionsEndpoint);
    final syncId = payload['sync_id'];
    if (syncId is! String || !_uuidPattern.hasMatch(syncId)) {
      throw const FormatException('Invalid ParaBeacon Server sync session.');
    }
    return syncId;
  }

  Future<int> _uploadFlightPackage(
    String syncId,
    int index,
    FlightTrack track,
  ) async {
    final package = await FlightLibraryIO.instance.buildFlightPackageInWorker(
      track,
    );
    if (package.isEmpty || package.length > _maxFlightArchiveBytes) {
      throw const FormatException('A flight package is too large to sync.');
    }
    final endpoint = _syncSessionsEndpoint.replace(
      path:
          '${_syncSessionsEndpoint.path}/${Uri.encodeComponent(syncId)}/flights/$index',
    );
    final response = await _client
        .put(
          endpoint,
          headers: {...await _headers(), 'Content-Type': 'application/zip'},
          body: package,
        )
        .timeout(_requestTimeout);
    final payload = _decodeResponse(response, endpoint: endpoint);
    final archiveId = payload['archive_id'];
    if (payload['accepted'] != true ||
        archiveId is! String ||
        !_uuidPattern.hasMatch(archiveId)) {
      throw const FormatException(
        'Invalid ParaBeacon Server flight archive response.',
      );
    }
    return package.length;
  }

  Future<int> _commitSyncSession(
    String syncId, {
    required List<_FlightIdentity> deleteIdentities,
  }) async {
    final commitEndpoint = _syncSessionsEndpoint.replace(
      path:
          '${_syncSessionsEndpoint.path}/${Uri.encodeComponent(syncId)}/commit',
    );
    final commitResponse = await _client
        .post(
          commitEndpoint,
          headers: await _headers(),
          body: jsonEncode({
            'delete_identities': [
              for (final identity in deleteIdentities)
                {
                  'started_at_ms': identity.startedAtMs,
                  'point_count': identity.pointCount,
                },
            ],
          }),
        )
        .timeout(_requestTimeout);
    final commitPayload = _decodeResponse(
      commitResponse,
      endpoint: commitEndpoint,
    );
    return _readCount(commitPayload['synced']);
  }

  Future<FlightLogServerImportResult> importTracks() async {
    final recorder = FlightRecorder.instance;
    final existing = recorder.tracks;
    final imported = <FlightTrack>[];
    var skipped = 0;
    var failed = 0;
    String? cursor;
    final seenCursors = <String>{};

    while (true) {
      final uri = _endpoint.replace(
        queryParameters: {'limit': '$_pageSize', 'cursor': ?cursor},
      );
      final response = await _client
          .get(uri, headers: await _headers())
          .timeout(_requestTimeout);
      final payload = _decodeResponse(response);
      final entries = payload['flights'];
      if (entries is! List) {
        throw const FormatException('Invalid flight log response.');
      }
      for (final entry in entries) {
        if (entry is! Map<String, dynamic> ||
            entry['flight'] is! Map<String, dynamic>) {
          failed++;
          continue;
        }
        final track = FlightTrack.fromJson(
          Map<String, dynamic>.from(entry['flight'] as Map),
        );
        if (track == null) {
          failed++;
          continue;
        }
        if (_isDuplicate(track, existing) || _isDuplicate(track, imported)) {
          skipped++;
          continue;
        }
        // The record came from the server, so it is known to be synchronized.
        track
          ..paraBeaconSyncStatus = ParaBeaconFlightSyncStatus.synced
          ..paraBeaconSyncedAt = DateTime.now().toUtc();
        imported.add(track);
      }

      final nextCursor = payload['next_cursor'];
      if (nextCursor is! String || nextCursor.isEmpty) break;
      if (!seenCursors.add(nextCursor)) {
        throw const FormatException('Invalid flight log pagination cursor.');
      }
      cursor = nextCursor;
    }

    if (imported.isNotEmpty) recorder.importTracks(imported);
    return FlightLogServerImportResult(
      added: imported.length,
      skipped: skipped,
      failed: failed,
    );
  }

  Future<Map<String, String>> _headers() async {
    final authorization = _authorizationHeaders;
    final authHeaders = authorization == null
        ? await _accountService.authorizationHeaders()
        : await authorization();
    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      ...authHeaders,
    };
  }

  Map<String, dynamic> _decodeResponse(
    http.Response response, {
    Uri? endpoint,
  }) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw http.ClientException(
        'ParaBeacon Server returned HTTP ${response.statusCode}.',
        endpoint ?? _endpoint,
      );
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid ParaBeacon Server response.');
    }
    return decoded;
  }

  int _readCount(Object? value) {
    if (value is! int || value < 0) {
      throw const FormatException('Invalid ParaBeacon Server response.');
    }
    return value;
  }

  bool _isDuplicate(FlightTrack track, List<FlightTrack> records) {
    for (final record in records) {
      final difference = track.startTime
          .difference(record.startTime)
          .inMilliseconds
          .abs();
      if (difference <= 5000 && track.pointCount == record.pointCount) {
        return true;
      }
    }
    return false;
  }
}
