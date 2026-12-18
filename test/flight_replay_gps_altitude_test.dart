import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:parabeacon/controls/altitude_wheel.dart';
import 'package:parabeacon/controls/flight_replay_sheet.dart';
import 'package:parabeacon/controls/track_3d_painter.dart';
import 'package:parabeacon/controls/track_3d_sheet.dart';
import 'package:parabeacon/data/flight_data.dart';
import 'package:parabeacon/data/flight_details_settings.dart';
import 'package:parabeacon/data/flight_recorder.dart';
import 'package:parabeacon/data/track_3d_settings.dart';
import 'package:parabeacon/l10n/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({'pb.track3d.mapSource': 'none'});
    await Track3DSettings.instance.load();
    await Track3DSettings.instance.setMapSourceId('none');
    await FlightDetailsSettings.instance.load();
  });

  setUp(() async {
    await FlightDetailsSettings.instance.setForceGpsAltitude(false);
  });

  tearDown(() async {
    await FlightDetailsSettings.instance.setForceGpsAltitude(false);
  });

  test('altitudeFor switches between the recorded and the GPS altitude', () {
    const both = FlightData(altitude: 500, baroAltitude: 480, gpsAltitude: 920);
    expect(both.altitudeFor(useGpsAltitude: false), 500);
    expect(both.altitudeFor(useGpsAltitude: true), 920);

    // Samples without a 3D fix keep the pressure altitude, then the recorded
    // one, so a barometer-only flight is unaffected by the switch.
    const baroOnly = FlightData(altitude: 500, baroAltitude: 480);
    expect(baroOnly.altitudeFor(useGpsAltitude: true), 480);
    const legacy = FlightData(altitude: 500);
    expect(legacy.altitudeFor(useGpsAltitude: true), 500);
  });

  test('the 3D geometry lifts the track by the selected altitude source', () {
    final samples = _climbingThenSinkingSamples();
    final recorded = _Track3DProbe(samples);
    final gps = _Track3DProbe(samples, useGpsAltitude: true);

    // The barometer climbs while the GPS fix sinks, so the last sample sits
    // above the first on one source and below it on the other.
    expect(recorded.dy(4), lessThan(recorded.dy(0)));
    expect(gps.dy(4), greaterThan(gps.dy(0)));
  });

  testWidgets('replay keeps the recorded altitude by default', (tester) async {
    _useScreen(tester, const Size(420, 900));
    await _open(tester, replay: true);

    expect(_replayAltitude(tester), 500);
    expect(_painter(tester).geometryCache.useGpsAltitude, isFalse);
    expect(_painterFlag(tester, '_AltitudeProfilePainter'), isFalse);
    expect(_painterFlag(tester, '_AltitudeCursorPainter'), isFalse);
  });

  testWidgets('replay reads the GPS altitude when the flight details ask', (
    tester,
  ) async {
    _useScreen(tester, const Size(420, 900));
    await FlightDetailsSettings.instance.setForceGpsAltitude(true);
    await _open(tester, replay: true);

    expect(_replayAltitude(tester), 900);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('replay-basic-data-altitude')),
        matching: find.text('900 m'),
      ),
      findsOneWidget,
    );
    // The embedded 3D pane and the altitude profile follow the same source.
    expect(_painter(tester).geometryCache.useGpsAltitude, isTrue);
    expect(_painterFlag(tester, '_AltitudeProfilePainter'), isTrue);
    expect(_painterFlag(tester, '_AltitudeCursorPainter'), isTrue);

    // So does the trim timeline profile.
    await tester.tap(find.byIcon(Icons.content_cut));
    await tester.pump();
    expect(_painterFlag(tester, '_ReplayTrimTimelinePainter'), isTrue);
  });

  testWidgets('the standalone 3D replay reads the GPS altitude too', (
    tester,
  ) async {
    _useScreen(tester, const Size(420, 900));
    await FlightDetailsSettings.instance.setForceGpsAltitude(true);
    await _open(tester, replay: false);

    expect(find.text('900 m'), findsOneWidget);
    expect(_painter(tester).geometryCache.useGpsAltitude, isTrue);
  });
}

/// Reads the projected screen offset of a sample from a geometry cache.
class _Track3DProbe {
  _Track3DProbe(List<FlightSample> samples, {bool useGpsAltitude = false})
    : _cache = Track3DGeometryCache(samples, useGpsAltitude: useGpsAltitude);

  final Track3DGeometryCache _cache;

  double dy(int index) {
    final offset = _cache.offsetFromCenter(
      yaw: 0,
      pitch: 0.6,
      zScale: 2,
      zoom: 1,
      panOffset: Offset.zero,
      size: const Size(400, 300),
      index: index,
    );
    expect(offset, isNotNull);
    return offset!.dy;
  }
}

/// Five samples stacked at the same position: the barometer climbs 40 m per
/// sample while the GPS fix sinks 40 m.
List<FlightSample> _climbingThenSinkingSamples() {
  final start = DateTime.utc(2026, 10, 1, 9);
  return [
    for (var i = 0; i < 5; i++)
      FlightSample(
        time: start.add(Duration(seconds: i)),
        data: FlightData(
          altitude: 500 + i * 40,
          baroAltitude: 500 + i * 40,
          gpsAltitude: 900 - i * 40,
          latitude: 46.5,
          longitude: 6.6,
          hasFix: true,
        ),
      ),
  ];
}

double _replayAltitude(WidgetTester tester) => tester
    .widget<AltitudeWheel>(
      find.byKey(const ValueKey<String>('replay-basic-data-altitude')),
    )
    .altitude;

/// Reads the (private) painter's source flag from the widget tree.
bool _painterFlag(WidgetTester tester, String runtimeTypeName) {
  final painters = tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((paint) => paint.painter)
      .whereType<CustomPainter>()
      .where((painter) => painter.runtimeType.toString() == runtimeTypeName)
      .toList();
  expect(painters, isNotEmpty, reason: 'no $runtimeTypeName in the tree');
  return painters.every(
    (painter) => (painter as dynamic).useGpsAltitude as bool,
  );
}

void _useScreen(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<void> _open(WidgetTester tester, {required bool replay}) async {
  await tester.pumpWidget(_testApp(_track(), replay: replay));
  await tester.tap(find.text(replay ? 'Open replay' : 'Open 3D'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Track3DPainter _painter(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<Track3DPainter>()
    .single;

Widget _testApp(FlightTrack track, {required bool replay}) {
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => replay
                ? showFlightReplaySheet(context, track)
                : showTrack3DSheet(context, track),
            child: Text(replay ? 'Open replay' : 'Open 3D'),
          ),
        ),
      ),
    ),
  );
}

FlightTrack _track() {
  final start = DateTime.utc(2026, 10, 1, 9);
  final track = FlightTrack(startTime: start)
    ..endTime = start.add(const Duration(seconds: 6));
  for (var i = 0; i < 6; i++) {
    track.add(
      FlightSample(
        time: start.add(Duration(seconds: i)),
        data: FlightData(
          altitude: 500 + i * 10,
          baroAltitude: 500 + i * 10,
          gpsAltitude: 900 + i * 20,
          groundSpeed: 36,
          verticalSpeed: -1.0,
          latitude: 46.5 + i * 0.001,
          longitude: 6.6 + i * 0.001,
          hasFix: true,
        ),
      ),
    );
  }
  return track;
}
