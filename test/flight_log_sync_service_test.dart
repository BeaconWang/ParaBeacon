import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:parabeacon/data/flight_log_sync_service.dart';
import 'package:parabeacon/data/flight_recorder.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const syncId = '7b8752b8-b790-4c49-960f-5d98d44b73ea';
  const endpoint = '/api/v1/flight-logs';
  final first = FlightTrack(startTime: DateTime.utc(2026, 1, 1))
    ..endTime = DateTime.utc(2026, 1, 1, 1);
  final second = FlightTrack(startTime: DateTime.utc(2026, 1, 2))
    ..endTime = DateTime.utc(2026, 1, 2, 1);

  Map<String, Object?> identityOf(FlightTrack track) => {
    'id': '00000000-0000-4000-8000-000000000002',
    'started_at_ms': track.startTime.toUtc().millisecondsSinceEpoch,
    'point_count': track.pointCount,
  };

  Map<String, String> headers() => {'Authorization': 'Bearer test-token'};

  test('uploads only the flights the server is missing', () async {
    final requests = <http.Request>[];
    final service = FlightLogSyncService(
      client: MockClient((request) async {
        requests.add(request);
        expect(request.headers['Authorization'], 'Bearer test-token');
        final path = request.url.path;
        if (request.method == 'GET' && path == '$endpoint/identities') {
          expect(request.url.queryParameters['limit'], '500');
          return http.Response(
            jsonEncode({
              'flights': [identityOf(first)],
              'next_cursor': '',
            }),
            200,
          );
        }
        if (request.method == 'POST' && path == '$endpoint/syncs') {
          expect(jsonDecode(request.body), {
            'expected_count': 1,
            'incremental': true,
          });
          return http.Response(jsonEncode({'sync_id': syncId}), 201);
        }
        if (request.method == 'PUT') {
          expect(path, '$endpoint/syncs/$syncId/flights/0');
          expect(request.headers['Content-Type'], 'application/zip');
          final archive = ZipDecoder().decodeBytes(request.bodyBytes);
          expect(archive.files.single.name, 'flight.json');
          expect(
            jsonDecode(utf8.decode(archive.files.single.content as List<int>)),
            second.toJson(includeLocalState: false),
          );
          return http.Response(
            jsonEncode({
              'accepted': true,
              'flight_index': 0,
              'archive_id': '00000000-0000-4000-8000-000000000001',
            }),
            200,
          );
        }
        expect(request.method, 'POST');
        expect(path, '$endpoint/syncs/$syncId/commit');
        expect(jsonDecode(request.body), {'delete_identities': []});
        return http.Response(jsonEncode({'synced': 1}), 200);
      }),
      authorizationHeaders: () async => headers(),
      endpoint: Uri.https('test.example', endpoint),
    );

    final result = await service.syncTracks([first, second]);

    expect(result.uploaded, 1);
    expect(result.alreadySynced, 1);
    expect(result.removed, 0);
    expect(result.syncedLocalIds, {first.localId, second.localId});
    expect(requests.map((request) => request.url.path), [
      '$endpoint/identities',
      '$endpoint/syncs',
      '$endpoint/syncs/$syncId/flights/0',
      '$endpoint/syncs/$syncId/commit',
    ]);
  });

  test('prunes server records that no longer exist locally', () async {
    final stale = FlightTrack(startTime: DateTime.utc(2025, 12, 1))
      ..endTime = DateTime.utc(2025, 12, 1, 1);
    final commitBodies = <Map<String, dynamic>>[];
    final service = FlightLogSyncService(
      client: MockClient((request) async {
        final path = request.url.path;
        if (request.method == 'GET' && path == '$endpoint/identities') {
          return http.Response(
            jsonEncode({
              'flights': [identityOf(first), identityOf(stale)],
              'next_cursor': '',
            }),
            200,
          );
        }
        if (request.method == 'POST' && path == '$endpoint/syncs') {
          expect(jsonDecode(request.body), {
            'expected_count': 0,
            'incremental': true,
          });
          return http.Response(jsonEncode({'sync_id': syncId}), 201);
        }
        expect(path, '$endpoint/syncs/$syncId/commit');
        commitBodies.add(jsonDecode(request.body) as Map<String, dynamic>);
        return http.Response(jsonEncode({'synced': 0}), 200);
      }),
      authorizationHeaders: () async => headers(),
      endpoint: Uri.https('test.example', endpoint),
    );

    final result = await service.syncTracks([first]);

    expect(result.uploaded, 0);
    expect(result.alreadySynced, 1);
    expect(result.removed, 1);
    expect(commitBodies.single['delete_identities'], [
      {
        'started_at_ms': stale.startTime.toUtc().millisecondsSinceEpoch,
        'point_count': stale.pointCount,
      },
    ]);
  });

  test('skips the transfer entirely when nothing changed', () async {
    var requests = 0;
    final service = FlightLogSyncService(
      client: MockClient((request) async {
        requests++;
        return http.Response(
          jsonEncode({
            'flights': [identityOf(first)],
            'next_cursor': '',
          }),
          200,
        );
      }),
      authorizationHeaders: () async => headers(),
      endpoint: Uri.https('test.example', endpoint),
    );

    final result = await service.syncTracks([first]);

    expect(requests, 1);
    expect(result.uploaded, 0);
    expect(result.alreadySynced, 1);
    expect(result.removed, 0);
  });

  test('falls back to a full snapshot when the server has no index', () async {
    final requests = <http.Request>[];
    final service = FlightLogSyncService(
      client: MockClient((request) async {
        requests.add(request);
        final path = request.url.path;
        if (request.method == 'GET' && path == '$endpoint/identities') {
          return http.Response('not found', 404);
        }
        if (request.method == 'POST' && path == '$endpoint/syncs') {
          expect(jsonDecode(request.body), {'expected_count': 1});
          return http.Response(jsonEncode({'sync_id': syncId}), 201);
        }
        if (request.method == 'PUT') {
          return http.Response(
            jsonEncode({
              'accepted': true,
              'flight_index': 0,
              'archive_id': '00000000-0000-4000-8000-000000000001',
            }),
            200,
          );
        }
        expect(path, '$endpoint/syncs/$syncId/commit');
        return http.Response(jsonEncode({'synced': 1}), 200);
      }),
      authorizationHeaders: () async => headers(),
      endpoint: Uri.https('test.example', endpoint),
    );

    final result = await service.syncTracks([first]);

    expect(result.uploaded, 1);
    expect(result.alreadySynced, 0);
    expect(requests.map((request) => request.method), [
      'GET',
      'POST',
      'PUT',
      'POST',
    ]);
  });

  test('uploads each large flight as its own bounded ZIP package', () async {
    final metadataChunk = List<String>.filled(5 * 1024, 'x').join();
    final largeMetadata = List<String>.filled(1024, metadataChunk).join();
    final tracks = [
      FlightTrack(startTime: DateTime.utc(2026, 1, 1))
        ..endTime = DateTime.utc(2026, 1, 1, 1)
        ..pilotName = largeMetadata,
      FlightTrack(startTime: DateTime.utc(2026, 1, 2))
        ..endTime = DateTime.utc(2026, 1, 2, 1)
        ..pilotName = largeMetadata,
    ];
    var archiveCount = 0;
    final service = FlightLogSyncService(
      client: MockClient((request) async {
        final path = request.url.path;
        if (request.method == 'GET' && path == '$endpoint/identities') {
          return http.Response(
            jsonEncode({'flights': [], 'next_cursor': ''}),
            200,
          );
        }
        if (path.endsWith('/syncs') && request.method == 'POST') {
          expect(jsonDecode(request.body), {
            'expected_count': 2,
            'incremental': true,
          });
          return http.Response(jsonEncode({'sync_id': syncId}), 201);
        }
        if (path.endsWith('/commit')) {
          return http.Response(jsonEncode({'synced': 2}), 200);
        }
        expect(request.method, 'PUT');
        expect(request.headers['Content-Type'], 'application/zip');
        expect(request.bodyBytes.length, lessThan(24 * 1024 * 1024));
        final pathIndex = int.parse(path.split('/').last);
        expect(pathIndex, archiveCount);
        final archive = ZipDecoder().decodeBytes(request.bodyBytes);
        expect(archive.files.single.name, 'flight.json');
        archiveCount++;
        return http.Response(
          jsonEncode({
            'accepted': true,
            'flight_index': pathIndex,
            'archive_id':
                '00000000-0000-4000-8000-${archiveCount.toString().padLeft(12, '0')}',
          }),
          200,
        );
      }),
      authorizationHeaders: () async => headers(),
      endpoint: Uri.https('test.example', endpoint),
    );

    final result = await service.syncTracks(tracks);

    expect(result.uploaded, 2);
    expect(archiveCount, 2);
  });

  test('uploads one compressed archive for each flight record', () async {
    final tracks = [
      for (var index = 0; index < 51; index++)
        FlightTrack(
          startTime: DateTime.utc(2026, 1, 1).add(Duration(minutes: index)),
        )..endTime = DateTime.utc(2026, 1, 1, 1).add(Duration(minutes: index)),
    ];
    var archiveCount = 0;
    final service = FlightLogSyncService(
      client: MockClient((request) async {
        final path = request.url.path;
        if (request.method == 'GET' && path == '$endpoint/identities') {
          return http.Response(
            jsonEncode({'flights': [], 'next_cursor': ''}),
            200,
          );
        }
        if (path.endsWith('/syncs') && request.method == 'POST') {
          expect(jsonDecode(request.body), {
            'expected_count': 51,
            'incremental': true,
          });
          return http.Response(jsonEncode({'sync_id': syncId}), 201);
        }
        if (path.endsWith('/commit')) {
          return http.Response(jsonEncode({'synced': 51}), 200);
        }
        expect(request.method, 'PUT');
        final index = int.parse(path.split('/').last);
        expect(index, archiveCount);
        expect(path, endsWith('/flights/$index'));
        expect(request.headers['Content-Type'], 'application/zip');
        final archive = ZipDecoder().decodeBytes(request.bodyBytes);
        expect(archive.files, hasLength(1));
        expect(archive.files.single.name, 'flight.json');
        archiveCount++;
        return http.Response(
          jsonEncode({
            'accepted': true,
            'flight_index': index,
            'archive_id':
                '00000000-0000-4000-8000-${archiveCount.toString().padLeft(12, '0')}',
          }),
          200,
        );
      }),
      authorizationHeaders: () async => headers(),
      endpoint: Uri.https('test.example', endpoint),
    );

    final result = await service.syncTracks(tracks);

    expect(result.uploaded, 51);
    expect(archiveCount, 51);
  });

  test(
    'sends and commits an explicit empty snapshot on older servers',
    () async {
      final requests = <http.Request>[];
      final service = FlightLogSyncService(
        client: MockClient((request) async {
          requests.add(request);
          if (request.url.path.endsWith('/identities')) {
            return http.Response('not found', 404);
          }
          if (request.url.path.endsWith('/syncs')) {
            expect(request.method, 'POST');
            expect(jsonDecode(request.body), {'expected_count': 0});
            return http.Response(jsonEncode({'sync_id': syncId}), 201);
          }
          expect(request.method, 'POST');
          expect(request.url.path, '$endpoint/syncs/$syncId/commit');
          return http.Response(jsonEncode({'synced': 0}), 200);
        }),
        authorizationHeaders: () async => headers(),
        endpoint: Uri.https('test.example', endpoint),
      );

      final result = await service.syncTracks(const []);

      expect(result.uploaded, 0);
      expect(requests, hasLength(3));
    },
  );

  test('resolves each record against the server index', () async {
    final service = FlightLogSyncService(
      client: MockClient((request) async {
        expect(request.url.path, '$endpoint/identities');
        return http.Response(
          jsonEncode({
            'flights': [identityOf(first)],
            'next_cursor': '',
          }),
          200,
        );
      }),
      authorizationHeaders: () async => headers(),
      endpoint: Uri.https('test.example', endpoint),
    );

    final statuses = await service.resolveStatuses([first, second]);

    expect(statuses, {
      first.localId: ParaBeaconFlightSyncStatus.synced,
      second.localId: ParaBeaconFlightSyncStatus.notSynced,
    });
  });

  test('leaves the status unresolved when the server has no index', () async {
    final service = FlightLogSyncService(
      client: MockClient((request) async => http.Response('not found', 404)),
      authorizationHeaders: () async => headers(),
      endpoint: Uri.https('test.example', endpoint),
    );

    expect(await service.resolveStatuses([first]), isNull);
  });

  test('uploads a single record without pruning the library', () async {
    final requests = <http.Request>[];
    final service = FlightLogSyncService(
      client: MockClient((request) async {
        requests.add(request);
        final path = request.url.path;
        if (request.method == 'GET' && path == '$endpoint/identities') {
          return http.Response(
            jsonEncode({
              'flights': [identityOf(first)],
              'next_cursor': '',
            }),
            200,
          );
        }
        if (request.method == 'POST' && path == '$endpoint/syncs') {
          expect(jsonDecode(request.body), {
            'expected_count': 1,
            'incremental': true,
          });
          return http.Response(jsonEncode({'sync_id': syncId}), 201);
        }
        if (request.method == 'PUT') {
          expect(path, '$endpoint/syncs/$syncId/flights/0');
          return http.Response(
            jsonEncode({
              'accepted': true,
              'flight_index': 0,
              'archive_id': '00000000-0000-4000-8000-000000000001',
            }),
            200,
          );
        }
        expect(path, '$endpoint/syncs/$syncId/commit');
        expect(jsonDecode(request.body), {'delete_identities': []});
        return http.Response(jsonEncode({'synced': 1}), 200);
      }),
      authorizationHeaders: () async => headers(),
      endpoint: Uri.https('test.example', endpoint),
    );

    await service.uploadTrack(second);

    expect(requests.map((request) => request.method), [
      'GET',
      'POST',
      'PUT',
      'POST',
    ]);
  });

  test('skips a single-record upload the server already holds', () async {
    var requests = 0;
    final service = FlightLogSyncService(
      client: MockClient((request) async {
        requests++;
        return http.Response(
          jsonEncode({
            'flights': [identityOf(first)],
            'next_cursor': '',
          }),
          200,
        );
      }),
      authorizationHeaders: () async => headers(),
      endpoint: Uri.https('test.example', endpoint),
    );

    await service.uploadTrack(first);

    expect(requests, 1);
  });

  test('refuses a single-record upload when the server has no index', () {
    final service = FlightLogSyncService(
      client: MockClient((request) async => http.Response('not found', 404)),
      authorizationHeaders: () async => headers(),
      endpoint: Uri.https('test.example', endpoint),
    );

    expect(
      () => service.uploadTrack(first),
      throwsA(isA<FlightLogSingleUploadUnsupported>()),
    );
  });
}
