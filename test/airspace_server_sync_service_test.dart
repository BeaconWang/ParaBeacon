import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:parabeacon/data/airspace_editor_store.dart';
import 'package:parabeacon/data/airspace_server_sync_service.dart';

const _openAir = '''
* Server airspace dataset
AC D
AN Example danger area
AL SFC
AH 1200m AMSL
DP 46.5200 N 6.6300 E
DP 46.5200 N 6.6500 E
DP 46.5100 N 6.6500 E
AC R
AN Restricted zone
AL SFC
AH FL 100
DP 46.4000 N 6.5000 E
DP 46.4000 N 6.5200 E
DP 46.3900 N 6.5200 E
''';

AirspaceServerSyncService _service(
  Future<http.Response> Function(http.Request request) handler,
) {
  return AirspaceServerSyncService(
    client: MockClient(handler),
    endpoint: Uri.https('test.example', '/api/v1/airspace'),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('downloads and parses the public current airspace file', () async {
    final requests = <http.Request>[];
    final service = _service((request) async {
      requests.add(request);
      return http.Response(_openAir, 200);
    });

    final library = await service.fetchCurrentLibrary();

    expect(requests.single.method, 'GET');
    expect(requests.single.url.path, '/api/v1/airspace');
    // The endpoint is public: no account token is attached.
    expect(requests.single.headers.containsKey('Authorization'), isFalse);
    expect(library, isNotNull);
    expect(library!.skipped, 0);
    expect(library.entries, hasLength(2));
    expect(library.entries.first.name, 'Example danger area');
    expect(library.entries.first.airspaceClass, AirspaceClass.danger);
    expect(library.entries.last.airspaceClass, AirspaceClass.restricted);
    expect(library.entries.last.ceilingRef, AirspaceAltitudeRef.flightLevel);
  });

  test('returns null when the server has no published file', () async {
    final service = _service(
      (_) async => http.Response('airspace file not found', 404),
    );

    expect(await service.fetchCurrentLibrary(), isNull);
  });

  test('counts unusable records instead of failing the download', () async {
    final service = _service(
      (_) async =>
          http.Response('AC D\nAN No geometry\nAL SFC\nAH 1000m AMSL', 200),
    );

    final library = await service.fetchCurrentLibrary();

    expect(library, isNotNull);
    expect(library!.entries, isEmpty);
    expect(library.isEmpty, isTrue);
    expect(library.skipped, 1);
  });

  test('decodes a UTF-8 byte-order mark', () async {
    final bytes = <int>[0xef, 0xbb, 0xbf, ...utf8.encode(_openAir)];
    final service = _service(
      (_) async => http.Response.bytes(Uint8List.fromList(bytes), 200),
    );

    final library = await service.fetchCurrentLibrary();

    expect(library!.entries, hasLength(2));
    expect(library.skipped, 0);
  });

  test('surfaces non-2xx responses as client exceptions', () async {
    final service = _service((_) async => http.Response('boom', 500));

    await expectLater(
      service.fetchCurrentLibrary(),
      throwsA(isA<http.ClientException>()),
    );
  });
}
