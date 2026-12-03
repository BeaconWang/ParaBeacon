import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/data/flight_data.dart';
import 'package:parabeacon/data/flight_recorder.dart';
import 'package:parabeacon/data/flight_share_card_service.dart';
import 'package:parabeacon/data/share_card_settings.dart';
import 'package:parabeacon/l10n/app_localizations.dart';
import 'package:parabeacon/theme/app_themes.dart';

FlightTrack _track() {
  final start = DateTime(2026, 11, 15, 14, 27, 47);
  final track = FlightTrack(startTime: start)
    ..takeoffSite = '尖峰山'
    ..pilotName = 'Beacon'
    ..aircraftFaiClass = '3'
    ..aircraftManufacturer = 'BGD'
    ..aircraftModel = 'Base 2'
    ..aircraftTrimSpeedKmh = 38.0
    ..aircraftGoalGlideRatio = 10.0;
  for (var i = 0; i < 180; i++) {
    final t = i / 179;
    final angle = t * math.pi * 6;
    final radius = 0.004 + t * 0.003;
    track.add(
      FlightSample(
        time: start.add(Duration(seconds: i * 16)),
        data: FlightData(
          latitude: 23.5196 + math.sin(angle) * radius,
          longitude: 114.2603 + math.cos(angle) * radius,
          altitude: 420 + 90 * math.sin(t * math.pi * 3),
          pressure: 1013 - t * 12,
          windSpeed: 10.2,
          gpsAccuracy: 2.2,
          hasFix: true,
        ),
      ),
    );
  }
  track.endTime = track.samples.last.time;
  return track;
}

void main() {
  testWidgets('renders a portrait poster in both layouts', (tester) async {
    await tester.runAsync(() async {
      // Keep the tiles out of the test so no network is involved.
      await ShareCardSettings.instance.setMapSourceId('none');
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      final scheme = themeDataFor(AppThemeId.lightSand).colorScheme;

      for (final compact in [true, false]) {
        await ShareCardSettings.instance.setCompactLayout(compact);
        final bytes = await FlightShareCardService.instance.renderPng(
          _track(),
          l10n,
          colorScheme: scheme,
        );

        expect(bytes.length, greaterThan(10000));
        expect(
          bytes.take(8).toList(),
          [137, 80, 78, 71, 13, 10, 26, 10],
          reason: 'expected a PNG signature',
        );

        final codec = await ui.instantiateImageCodec(
          Uint8List.fromList(bytes),
        );
        final frame = await codec.getNextFrame();
        expect(frame.image.width, 1080);
        expect(frame.image.height, greaterThanOrEqualTo(1920));
        frame.image.dispose();
        codec.dispose();
      }
    });
  });
}
