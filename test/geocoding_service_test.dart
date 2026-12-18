import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:parabeacon/data/geocoding_service.dart';
import 'package:parabeacon/data/weather_service.dart';

void main() {
  group('GeocodingService.search (Windy search server)', () {
    test('calls /search/v4.1 with location, normalized path and params', () async {
      Uri? requested;
      final service = GeocodingService.withClient(
        MockClient((req) async {
          requested = req.url;
          return http.Response(
            jsonEncode({
              'header': {'type': 'search'},
              'data': [
                {
                  'id': 'R7444',
                  'lat': 48.8534951,
                  'lon': 2.3483915,
                  'title': 'Paris',
                  'type': 'city',
                  'cc': 'fr',
                  'country': 'France',
                  'region': 'Paris',
                  'state': 'Ile-de-France',
                },
                {
                  'id': 'N257763716',
                  'lat': 43.193234,
                  'lon': -80.384281,
                  'title': 'Paris',
                  'type': 'town',
                  'cc': 'ca',
                  'country': 'Canada',
                  'state': 'Ontario',
                },
                {
                  'id': 'surf-break-3932',
                  'lat': 1.93598,
                  'lon': -157.495,
                  'title': 'Paris',
                  'type': 'surf',
                  'cc': 'ki',
                  'country': 'Kiribati',
                  'state': 'Line Islands',
                },
              ],
            }),
            200,
          );
        }),
      );

      final results = await service.search(
        '  Paris / France ',
        language: 'fr',
        lat: 50.1234,
        lon: 10.5678,
      );

      expect(requested, isNotNull);
      expect(requested!.host, 'node.windy.com');
      expect(
        requested!.path,
        '/search/v4.1/50.123/10.568/Paris%20%20%20France',
      );
      expect(requested!.queryParameters, {'lang': 'fr', 'size': '13'});

      expect(results.length, 3);
      expect(results[0].name, 'Paris');
      expect(results[0].lat, closeTo(48.8534951, 1e-9));
      expect(results[0].lon, closeTo(2.3483915, 1e-9));
      expect(results[0].displayName, 'France');
      expect(results[1].displayName, 'Canada');
      expect(results[2].displayName, 'Kiribati');
    });

    test('maps unsupported language to en', () async {
      Uri? requested;
      final service = GeocodingService.withClient(
        MockClient((req) async {
          requested = req.url;
          return http.Response(
            jsonEncode({'header': {'type': 'search'}, 'data': []}),
            200,
          );
        }),
      );
      await service.search('x', language: 'xx');
      expect(requested!.queryParameters['lang'], 'en');
    });

    test('returns empty list for blank query without a request', () async {
      var calls = 0;
      final service = GeocodingService.withClient(
        MockClient((req) async {
          calls++;
          return http.Response('{}', 200);
        }),
      );
      expect(await service.search('   '), isEmpty);
      expect(calls, 0);
    });

    test('throws network error on non-200 and bad response on bad payload',
        () async {
      final failing = GeocodingService.withClient(
        MockClient((req) async => http.Response('nope', 503)),
      );
      await expectLater(
        failing.search('Paris'),
        throwsA(
          isA<WeatherException>().having(
            (e) => e.error,
            'error',
            WeatherError.network,
          ),
        ),
      );

      final bad = GeocodingService.withClient(
        MockClient((req) async => http.Response('[]', 200)),
      );
      await expectLater(
        bad.search('Paris'),
        throwsA(
          isA<WeatherException>().having(
            (e) => e.error,
            'error',
            WeatherError.badResponse,
          ),
        ),
      );
    });

    test('skips entries without usable title/coordinates', () async {
      final service = GeocodingService.withClient(
        MockClient((req) async {
          return http.Response(
            jsonEncode({
              'data': [
                {'title': 'No coords'},
                {'lat': 100, 'lon': 10, 'title': 'Bad lat'},
                {'lat': 10, 'lon': 10, 'title': ''},
                {'lat': '46.5', 'lon': '6.6', 'title': 'Good'},
              ],
            }),
            200,
          );
        }),
      );
      final results = await service.search('x');
      expect(results.length, 1);
      expect(results.single.name, 'Good');
    });
  });

  group('GeocodingService.reverseName (Windy reverse server)', () {
    Future<String?> reverseWith(Map<String, dynamic> payload) {
      final service = GeocodingService.withClient(
        MockClient((req) async {
          final url = req.url;
          expect(url.host, 'node.windy.com');
          expect(url.path, '/reverse/v3/46.520/6.632/10');
          expect(url.queryParameters['lang'], 'en');
          return http.Response(jsonEncode(payload), 200);
        }),
      );
      return service.reverseName(lat: 46.5197, lon: 6.6323);
    }

    test('builds name from suburb and city', () async {
      expect(
        await reverseWith({
          'suburb': 'Sous-Gare',
          'locality': 'Other',
          'city': 'Lausanne',
          'country': 'Switzerland',
        }),
        'Sous-Gare, Lausanne',
      );
    });

    test('falls back through locality, city, island, region, country', () async {
      expect(await reverseWith({'city': 'Lyon'}), 'Lyon');
      expect(
        await reverseWith({'county': 'Metro', 'district': 'Dist'}),
        'Metro',
      );
      expect(await reverseWith({'country': 'France'}), 'France');
      expect(await reverseWith({'suburb': 'Centre', 'city': 'Centre'}), 'Centre');
      expect(await reverseWith({}), isNull);
    });

    test('returns null when request fails', () async {
      final service = GeocodingService.withClient(
        MockClient((req) async => http.Response('', 500)),
      );
      expect(await service.reverseName(lat: 1, lon: 2), isNull);
    });
  });
}
