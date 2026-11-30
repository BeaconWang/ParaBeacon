import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:parabeacon/data/sensors/qnh_report.dart';
import 'package:parabeacon/data/sensors/qnh_service.dart';

/// Payload captured from `GET https://airspace.xcontest.org/weather/qnh_metar/46/7`.
const String _livePayload = '''
{"lat":46.0,"lon":7.0,"pressure":1028.1,
 "name":"METAR LSGS 300320Z AUTO VRB01KT 9999 SCT065 OVC085 03/00 Q1028",
 "timestamp":"2026-11-30T03:49:03Z"}
''';

QnhService _serviceWith(
  Future<http.Response> Function(http.Request request) handler,
) => QnhService(client: MockClient(handler));

void main() {
  test('parses the upstream WeatherStationReport payload', () async {
    final service = _serviceWith((_) async => http.Response(_livePayload, 200));

    final report = await service.fetchNearest(latitude: 46.0, longitude: 7.0);

    expect(report.qnhHpa, closeTo(1028.1, 0.01));
    expect(report.stationCode, 'LSGS');
    expect(report.shortStation, 'LSGS');
    expect(report.source, QnhSource.metar);
    expect(report.rawMetar, contains('METAR LSGS'));
    expect(report.observedAt, isNotNull);
    expect(report.latitude, 46.0);
    expect(report.longitude, 7.0);
  });

  test('builds the XCTrack path with no query string or auth header', () async {
    Uri? seen;
    Map<String, String>? headers;
    final service = _serviceWith((request) async {
      seen = request.url;
      headers = request.headers;
      return http.Response(_livePayload, 200);
    });

    await service.fetchNearest(latitude: 46.0, longitude: -7.5);

    expect(seen!.host, 'airspace.xcontest.org');
    expect(seen!.path, '/weather/qnh_metar/46.0000/-7.5000');
    expect(seen!.query, isEmpty);
    expect(headers!.containsKey('authorization'), isFalse);
  });

  test(
    'falls back to qnh_place when the METAR lookup has no station',
    () async {
      final paths = <String>[];
      final service = _serviceWith((request) async {
        paths.add(request.url.path);
        if (request.url.path.contains('qnh_metar')) {
          return http.Response('', 404);
        }
        return http.Response(
          jsonEncode({
            'lat': 46.0,
            'lon': 7.0,
            'pressure': 1019.4,
            'name': 'Interlaken',
            'timestamp': '2026-11-30T04:00:00Z',
          }),
          200,
        );
      });

      final report = await service.fetchNearest(latitude: 46.0, longitude: 7.0);

      expect(paths, hasLength(2));
      expect(paths.first, contains('qnh_metar'));
      expect(paths.last, contains('qnh_place'));
      expect(report.qnhHpa, closeTo(1019.4, 0.01));
      expect(report.source, QnhSource.place);
      expect(report.stationCode, isNull);
    },
  );

  test(
    'parses the Q group when the service omits the reduced pressure',
    () async {
      final service = _serviceWith(
        (_) async => http.Response(
          jsonEncode({
            'name': 'METAR EGLL 121150Z 24012KT 9999 SCT025 12/08 Q1013',
            'timestamp': '2026-11-30T11:50:00Z',
          }),
          200,
        ),
      );

      final report = await service.fetchNearest(
        latitude: 51.47,
        longitude: -0.46,
      );

      expect(report.qnhHpa, 1013);
      expect(report.stationCode, 'EGLL');
    },
  );

  test('accepts a numeric string pressure', () async {
    final service = _serviceWith(
      (_) async => http.Response(
        jsonEncode({'pressure': '1009.8', 'name': 'LSGS'}),
        200,
      ),
    );

    final report = await service.fetchNearest(latitude: 46.0, longitude: 7.0);
    expect(report.qnhHpa, closeTo(1009.8, 0.01));
  });

  test('throws noStation when neither lookup has data', () async {
    final service = _serviceWith((_) async => http.Response('', 404));

    await expectLater(
      service.fetchNearest(latitude: 0, longitude: 0),
      throwsA(
        isA<QnhFetchException>().having(
          (e) => e.failure,
          'failure',
          QnhFailure.noStation,
        ),
      ),
    );
  });

  test('throws badResponse on malformed JSON', () async {
    final service = _serviceWith((_) async => http.Response('<html>', 200));

    await expectLater(
      service.fetchNearest(latitude: 46, longitude: 7),
      throwsA(
        isA<QnhFetchException>().having(
          (e) => e.failure,
          'failure',
          QnhFailure.badResponse,
        ),
      ),
    );
  });

  test('throws badResponse on an implausible pressure', () async {
    final service = _serviceWith(
      (_) async =>
          http.Response(jsonEncode({'pressure': 42, 'name': 'X'}), 200),
    );

    await expectLater(
      service.fetchNearest(latitude: 46, longitude: 7),
      throwsA(
        isA<QnhFetchException>().having(
          (e) => e.failure,
          'failure',
          QnhFailure.badResponse,
        ),
      ),
    );
  });

  test('throws network when the request cannot be made', () async {
    final service = _serviceWith(
      (_) async => throw const SocketExceptionStub(),
    );

    await expectLater(
      service.fetchNearest(latitude: 46, longitude: 7),
      throwsA(
        isA<QnhFetchException>().having(
          (e) => e.failure,
          'failure',
          QnhFailure.network,
        ),
      ),
    );
  });

  test('throws network on timeout', () async {
    final service = QnhService(
      client: MockClient((_) => Completer<http.Response>().future),
      timeout: const Duration(milliseconds: 10),
    );

    await expectLater(
      service.fetchNearest(latitude: 46, longitude: 7),
      throwsA(
        isA<QnhFetchException>().having(
          (e) => e.failure,
          'failure',
          QnhFailure.network,
        ),
      ),
    );
  });

  test('throws noFix for non-finite coordinates', () async {
    final service = _serviceWith((_) async => http.Response(_livePayload, 200));

    await expectLater(
      service.fetchNearest(latitude: double.nan, longitude: 7),
      throwsA(
        isA<QnhFetchException>().having(
          (e) => e.failure,
          'failure',
          QnhFailure.noFix,
        ),
      ),
    );
  });
}

/// Minimal stand-in for `dart:io`'s `SocketException` (kept out of the test so
/// it also runs on the web test runner).
class SocketExceptionStub implements Exception {
  const SocketExceptionStub();
  @override
  String toString() => 'SocketException: no route to host';
}
