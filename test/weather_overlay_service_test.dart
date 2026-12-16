import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:parabeacon/data/weather_overlay_service.dart';
import 'package:parabeacon/data/weather_providers.dart' show WeatherModel;

String _body({
  required String time,
  double wind = 20,
  double gust = 30,
  double precip = 0.4,
  double clouds = 60,
  double cape = 300,
}) {
  final points = List.generate(25, (i) {
    return {
      'hourly': {
        'time': [time],
        'wind_speed_10m': [wind],
        'wind_direction_10m': [180.0],
        'wind_gusts_10m': [gust],
        'precipitation': [precip],
        'cloud_cover': [clouds],
        'cape': [cape],
      },
    };
  });
  return jsonEncode(points);
}

void main() {
  test('fetches a 5x5 grid at the selected local hour in UTC', () async {
    final requests = <Uri>[];
    final client = MockClient((request) async {
      requests.add(request.url);
      return http.Response(_body(time: '2026-09-14T09:00'), 200);
    });
    final service = WeatherOverlayService(client: client);

    final grid = await service.fetchGrid(
      lat: 46.0,
      lon: 7.0,
      localTime: DateTime(2026, 9, 14, 11, 30),
      utcOffsetSeconds: 7200,
      layer: WeatherOverlayLayer.wind,
    );

    expect(grid.layer, WeatherOverlayLayer.wind);
    expect(grid.rows, 5);
    expect(grid.cols, 5);
    expect(grid.values, everyElement(20.0));
    expect(grid.directions, everyElement(180.0));
    expect(grid.south, closeTo(45.65, 0.0001));
    expect(grid.north, closeTo(46.35, 0.0001));
    expect(grid.west, closeTo(7.0, 1.0));
    expect(grid.east, greaterThan(grid.west));
    expect(grid.validTime, DateTime.utc(2026, 9, 14, 9));
    expect(grid.valueAt(0, 0), 20);
    expect(grid.valueAt(-1, 0), isNull);
    expect(grid.valueAt(5, 0), isNull);
    expect(grid.directionAt(4, 4), 180);

    final uri = requests.single;
    expect(uri.host, 'api.open-meteo.com');
    expect(uri.path, '/v1/forecast');
    expect(uri.queryParameters['latitude']!.split(','), hasLength(25));
    expect(uri.queryParameters['longitude']!.split(','), hasLength(25));
    expect(uri.queryParameters['start_date'], '2026-09-14');
    expect(uri.queryParameters['end_date'], '2026-09-14');
    expect(uri.queryParameters['timezone'], 'UTC');
    expect(uri.queryParameters['models'], isNull);
    final hourly = uri.queryParameters['hourly']!;
    for (final param in [
      'wind_speed_10m',
      'wind_direction_10m',
      'wind_gusts_10m',
      'precipitation',
      'cloud_cover',
      'cape',
    ]) {
      expect(hourly.split(','), contains(param));
    }
  });

  test('caches per layer/hour and applies the chosen model', () async {
    final requests = <Uri>[];
    final client = MockClient((request) async {
      requests.add(request.url);
      final layer = request.url.queryParameters['hourly']!;
      if (layer.contains('cape')) {
        return http.Response(_body(time: '2026-09-14T09:00', cape: 900), 200);
      }
      return http.Response(_body(time: '2026-09-14T09:00'), 200);
    });
    final service = WeatherOverlayService(client: client);

    Future<WeatherOverlayGrid> fetch(WeatherOverlayLayer layer) =>
        service.fetchGrid(
          lat: 46.0,
          lon: 7.0,
          localTime: DateTime(2026, 9, 14, 11),
          utcOffsetSeconds: 7200,
          layer: layer,
          model: WeatherModel.gfsSeamless,
        );

    await fetch(WeatherOverlayLayer.wind);
    await fetch(WeatherOverlayLayer.wind);
    expect(requests, hasLength(1));
    expect(requests.single.queryParameters['models'], 'gfs_seamless');

    final cape = await fetch(WeatherOverlayLayer.cape);
    expect(requests, hasLength(2));
    expect(cape.values.first, 900);
    expect(cape.directions!.first, isNull);
  });

  test('rejects non-200 responses', () async {
    final service = WeatherOverlayService(
      client: MockClient((_) async => http.Response('error', 500)),
    );
    await expectLater(
      service.fetchGrid(
        lat: 46,
        lon: 7,
        localTime: DateTime(2026, 9, 14, 11),
        utcOffsetSeconds: 0,
        layer: WeatherOverlayLayer.clouds,
      ),
      throwsA(isA<Exception>()),
    );
  });
}
