import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/controls/flight_details_page.dart';
import 'package:parabeacon/data/flight_data.dart';
import 'package:parabeacon/data/flight_derived_stats.dart';
import 'package:parabeacon/data/flight_details_settings.dart';
import 'package:parabeacon/data/flight_recorder.dart';
import 'package:parabeacon/data/xcontest_flight_upload_service.dart';
import 'package:parabeacon/l10n/app_localizations.dart';
import 'package:parabeacon/theme/app_themes.dart';
import 'package:shared_preferences/shared_preferences.dart';

FlightTrack _sampleTrack({DateTime? start}) {
  start ??= DateTime(2026, 11, 15, 14, 27);
  final track = FlightTrack(startTime: start)
    ..takeoffSite = '尖峰山'
    ..pilotName = 'Beacon'
    ..aircraftFaiClass = '3'
    ..aircraftManufacturer = 'BGD'
    ..aircraftModel = 'Base 2'
    ..aircraftTrimSpeedKmh = 38.0
    ..aircraftGoalGlideRatio = 10.0;
  for (var i = 0; i < 60; i++) {
    track.add(
      FlightSample(
        time: start.add(Duration(seconds: i * 30)),
        data: FlightData(altitude: 400 + 60 * math.sin(i / 6), hasFix: true),
      ),
    );
  }
  track.endTime = track.samples.last.time;
  return track;
}

FlightDerivedStats _stats() => const FlightDerivedStats(
  straightDistanceM: 1760,
  trackDistanceM: 69260,
  maxDistanceFromStartM: 1280,
  avgGroundSpeedKph: 31.7,
  avgCruiseSpeedKph: 30.8,
  maxSpeedKph: 50.3,
  avgClimbMs: 0.6,
  avgSinkMs: -0.7,
  avgGlideRatio: 12.9,
  trackEfficiency: 0.0254,
  thermalCount: 606,
  altitudeGainedM: 1962,
  altitudeLostM: 2272,
  climbTime: Duration(minutes: 32, seconds: 25),
  sinkTime: Duration(minutes: 38, seconds: 3),
  glideTime: Duration(hours: 1, seconds: 31),
  movingTime: Duration(hours: 2, minutes: 11, seconds: 1),
  faiTriangleM: 2980,
  faiTriangleLegsM: [1060, 1050, 1600],
  faiClosingM: 728,
  flatTriangleM: 3360,
  flatTriangleLegsM: [1490, 844, 1760],
  flatClosingM: 728,
  threeTurnpointM: 5700,
  threeTurnpointLegsM: [1140, 1340, 1460, 1760],
);

Widget _app(
  FlightTrack track,
  FlightDerivedStats stats, {
  ThemeData? theme,
  Future<void> Function()? onUploadToXContest,
  Future<void> Function()? onUploadToParaBeaconServer,
}) => MaterialApp(
  theme: theme,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: FlightDetailsPage(
    track: track,
    statsLoader: (_) async => stats,
    onClose: () {},
    onEditNames: () async {},
    onEditAircraft: () async {},
    onDeleteSamples: () async => false,
    onExportGpx: () async {},
    onExportIgc: () async {},
    onExportPdf: () async {},
    onShareCard: () async {},
    onUploadToXContest: onUploadToXContest,
    onUploadToParaBeaconServer: onUploadToParaBeaconServer,
  ),
);

void main() {
  testWidgets('renders the redesigned route and scoring sections', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(_sampleTrack(), _stats()));
    await tester.pumpAndSettle();

    expect(find.text('Flight details'), findsOneWidget);
    expect(find.text('ROUTE & XC SCORING'), findsOneWidget);
    expect(find.text('XContest Score (Optimal)'), findsOneWidget);
    expect(find.text('Best: 5.70 pts'), findsOneWidget);
    expect(find.text('5.70 pts'), findsOneWidget);
    expect(find.text('Route: 3-Turnpoint Free'), findsOneWidget);
    expect(find.text('5.70 km × 1.0×'), findsOneWidget);
    // Four legs with their share of the route.
    expect(find.textContaining('20.0%'), findsWidgets);
    // Flat triangle closing gap fails the 20% rule.
    expect(find.text('Gap 21.7% > 20%'), findsOneWidget);
    // Both triangles report their closing gap.
    expect(find.text('closing 728 m'), findsNWidgets(2));
    expect(find.text('3% (2.5%)'), findsOneWidget);
  });

  testWidgets('thins the altitude sparkline of a very long track', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final track = _sampleTrack();
    final start = track.startTime;
    for (var i = 60; i < 5000; i++) {
      track.add(
        FlightSample(
          time: start.add(Duration(seconds: i * 30)),
          data: FlightData(altitude: 400 + 60 * math.sin(i / 6), hasFix: true),
        ),
      );
    }
    track.endTime = track.samples.last.time;

    await tester.pumpWidget(_app(track, _stats()));
    await tester.pumpAndSettle();

    final sparkline = tester.widget<CustomPaint>(
      find.byKey(const ValueKey<String>('flight-details-altitude-sparkline')),
    );
    expect((sparkline.painter as dynamic).altitudes, hasLength(400));
  });

  testWidgets('renders altitude, aircraft, performance and export cards', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(_sampleTrack(), _stats()));
    await tester.pumpAndSettle();

    expect(find.text('ALTITUDE'), findsOneWidget);
    expect(find.text('AIRCRAFT'), findsOneWidget);
    expect(find.text('SPEED & GLIDE'), findsOneWidget);
    expect(find.text('CLIMB & ALTITUDE'), findsOneWidget);
    expect(find.text('TIME BREAKDOWN'), findsOneWidget);
    expect(find.text('EXPORT'), findsOneWidget);
    expect(find.text('Beacon'), findsOneWidget);
    expect(find.text('BGD'), findsOneWidget);
    expect(find.text('Base 2'), findsOneWidget);
    expect(find.text('38.0 km/h'), findsOneWidget);
    expect(find.text('🗺 GPX'), findsOneWidget);
    expect(find.text('📄 IGC'), findsOneWidget);
    expect(find.text('📕 PDF'), findsOneWidget);
    expect(find.text('🖼 Share card'), findsOneWidget);
    // No ParaBeacon Server action unless the caller provides one.
    expect(find.text('Upload to ParaBeacon Server'), findsNothing);
  });

  testWidgets('uploads the record to ParaBeacon Server on request', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final track = _sampleTrack();
    var uploads = 0;
    await tester.pumpWidget(
      _app(
        track,
        _stats(),
        onUploadToParaBeaconServer: () async {
          uploads++;
          track.paraBeaconSyncStatus = ParaBeaconFlightSyncStatus.synced;
        },
      ),
    );
    await tester.pumpAndSettle();

    final button = find.text('Upload to ParaBeacon Server');
    expect(button, findsOneWidget);
    expect(find.byIcon(Icons.dns_outlined), findsOneWidget);

    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(uploads, 1);
    expect(find.text('On ParaBeacon Server'), findsOneWidget);
    expect(find.byIcon(Icons.cloud_done_outlined), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('takes its colours from the active theme preset', (tester) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final id in [AppThemeId.lightSand, AppThemeId.darkSlate]) {
      final theme = themeDataFor(id);
      await tester.pumpWidget(_app(_sampleTrack(), _stats(), theme: theme));
      await tester.pumpAndSettle();

      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        theme.colorScheme.surface,
      );
      // Section captions and the best-score pill follow the theme accent.
      expect(
        tester.widget<Text>(find.text('FLIGHT')).style?.color,
        theme.colorScheme.primary,
      );
      expect(
        tester.widget<Text>(find.text('Best: 5.70 pts')).style?.color,
        theme.colorScheme.onPrimary,
      );
    }
  });

  testWidgets('lays out cleanly on a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(_sampleTrack(), _stats()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    for (var i = 0; i < 8; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -320));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('hides route metrics when the sample log is gone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final track = _sampleTrack();
    track.clearSamples();

    await tester.pumpWidget(_app(track, _stats()));
    await tester.pumpAndSettle();

    expect(find.text('ROUTE & XC SCORING'), findsOneWidget);
    expect(find.text('XContest Score (Optimal)'), findsNothing);
    expect(find.text('SPEED & GLIDE'), findsNothing);
    expect(find.text('EXPORT'), findsOneWidget);
  });

  testWidgets('disables the XContest upload for flights older than 14 days', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final track = _sampleTrack(
      start: DateTime.now().subtract(const Duration(days: 15)),
    );
    var uploads = 0;
    await tester.pumpWidget(
      _app(track, _stats(), onUploadToXContest: () async => uploads++),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Flights older than 14 days can no longer be uploaded to XContest.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('☁ Upload to XContest'));
    await tester.pumpAndSettle();
    expect(uploads, 0);
  });

  testWidgets('keeps the XContest upload enabled inside the 14-day window', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final track = _sampleTrack(
      start: DateTime.now().subtract(const Duration(days: 3)),
    );
    var uploads = 0;
    await tester.pumpWidget(
      _app(track, _stats(), onUploadToXContest: () async => uploads++),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Flights older than 14 days can no longer be uploaded to XContest.',
      ),
      findsNothing,
    );
    await tester.tap(find.text('☁ Upload to XContest'));
    await tester.pumpAndSettle();
    expect(uploads, 1);
  });

  testWidgets('animates the XContest upload stage for this record only', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final track = _sampleTrack();
    final progress = XContestFlightUploadService.instance.progress;
    addTearDown(() => progress.value = null);
    progress.value = XContestUploadProgress(
      trackId: track.localId,
      stage: XContestUploadStage.claiming,
    );

    await tester.pumpWidget(_app(track, _stats()));
    await tester.pump();
    await tester.pump();

    expect(find.text('Confirming the claim with XContest…'), findsOneWidget);

    // Another record's upload must not animate this card.
    progress.value = XContestUploadProgress(
      trackId: 'another-track',
      stage: XContestUploadStage.uploading,
    );
    await tester.pump();
    expect(find.text('Confirming the claim with XContest…'), findsNothing);
    expect(find.text('Sending the tracklog…'), findsNothing);
  });

  testWidgets('re-reads the flight from GPS altitude on request', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final settings = FlightDetailsSettings.instance;
    await settings.setForceGpsAltitude(false);
    addTearDown(() => settings.setForceGpsAltitude(false));

    tester.view.physicalSize = const Size(900, 4200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final track = _gpsPressureTrack();
    await tester.pumpWidget(_app(track, _stats()));
    await tester.pumpAndSettle();

    // Pressure altitude (1000 m ± 20) is the default source.
    expect(find.text('1020 m'), findsOneWidget);
    expect(find.text('980 m'), findsOneWidget);
    expect(find.text('1000 m'), findsOneWidget);
    expect(find.text('1520 m'), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey<String>('flight-details-gps-altitude')),
    );
    await tester.pumpAndSettle();

    expect(settings.forceGpsAltitude, isTrue);
    // The same flight read from its GPS fixes (1500 m ± 20).
    expect(find.text('1520 m'), findsOneWidget);
    expect(find.text('1480 m'), findsOneWidget);
    expect(find.text('1500 m'), findsOneWidget);
    expect(find.text('1020 m'), findsNothing);
    expect(find.text('980 m'), findsNothing);

    final sparkline = tester.widget<CustomPaint>(
      find.byKey(const ValueKey<String>('flight-details-altitude-sparkline')),
    );
    final altitudes = (sparkline.painter as dynamic).altitudes as List<double>;
    expect(altitudes.first, closeTo(1500, 0.001));
  });

  testWidgets('opens the next flight on pressure altitude again', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final settings = FlightDetailsSettings.instance;
    await settings.setForceGpsAltitude(true);
    addTearDown(() => settings.setForceGpsAltitude(false));

    tester.view.physicalSize = const Size(900, 4200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(_gpsPressureTrack(), _stats()));
    await tester.pumpAndSettle();

    // A GPS choice made on another flight does not carry over.
    expect(settings.forceGpsAltitude, isFalse);
    expect(find.text('1020 m'), findsOneWidget);
    expect(find.text('980 m'), findsOneWidget);
    expect(find.text('1000 m'), findsOneWidget);
    expect(find.text('1520 m'), findsNothing);
  });

  testWidgets('does not store the GPS altitude choice', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = FlightDetailsSettings.instance;
    await settings.setForceGpsAltitude(false);
    addTearDown(() => settings.setForceGpsAltitude(false));

    tester.view.physicalSize = const Size(900, 4200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(_gpsPressureTrack(), _stats()));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('flight-details-gps-altitude')),
    );
    await tester.pumpAndSettle();

    expect(settings.forceGpsAltitude, isTrue);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('pb.flightDetails.forceGpsAltitude'), isNull);
  });
}

/// Track whose pressure and GPS altitudes both swing 20 m but sit 500 m apart.
FlightTrack _gpsPressureTrack() {
  final start = DateTime(2026, 11, 15, 14, 27);
  final track = FlightTrack(startTime: start)
    ..takeoffSite = '尖峰山'
    ..pilotName = 'Beacon';
  for (var i = 0; i < 60; i++) {
    final lift = 20 * math.sin(i / 6);
    final baro = 1000 + lift;
    track.add(
      FlightSample(
        time: start.add(Duration(seconds: i * 30)),
        data: FlightData(
          altitude: baro,
          baroAltitude: baro,
          gpsAltitude: 1500 + lift,
          hasFix: true,
        ),
      ),
    );
  }
  track.endTime = track.samples.last.time;
  return track;
}
