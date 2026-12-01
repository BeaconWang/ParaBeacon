import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:parabeacon/controls/altitude_wheel.dart';
import 'package:parabeacon/controls/flight_replay_sheet.dart';
import 'package:parabeacon/controls/speed_gauge.dart';
import 'package:parabeacon/controls/track_3d_painter.dart';
import 'package:parabeacon/data/flight_data.dart';
import 'package:parabeacon/data/flight_recorder.dart';
import 'package:parabeacon/data/track_3d_settings.dart';
import 'package:parabeacon/l10n/app_localizations.dart';

const _toggleKey = ValueKey<String>('replay-dual-view-toggle');
const _basicDataToggleKey = ValueKey<String>('replay-basic-data-toggle');
const _pane3dKey = ValueKey<String>('replay-3d-pane');
const _telemetryKey = ValueKey<String>('replay-telemetry-panel');
const _pane2dKey = ValueKey<String>('replay-2d-pane');
const _pitchKey = ValueKey<String>('replay3d-pitch-slider');
const _zoomKey = ValueKey<String>('replay3d-zoom-slider');
const _spinKey = ValueKey<String>('replay3d-spin-slider');
const _padKey = ValueKey<String>('replay3d-pan-pad');
const _hudKey = ValueKey<String>('replay3d-camera-hud');

final Finder _painterFinder = find.byWidgetPredicate(
  (widget) => widget is CustomPaint && widget.painter is Track3DPainter,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'pb.track3d.mapSource': 'none'});
    await Track3DSettings.instance.load();
    await Track3DSettings.instance.setMapSourceId('none');
  });

  testWidgets('dual view is on by default and stacks 3D above the map', (
    tester,
  ) async {
    _useScreen(tester, const Size(420, 900));
    await _openReplay(tester);

    // The replay opens in dual view.
    expect(find.byKey(_pane3dKey), findsOneWidget);

    final scene = tester.getRect(find.byKey(_pane3dKey));
    final map = tester.getRect(find.byKey(_pane2dKey));

    // 3D on top, 2D underneath, each taking half of the split area.
    expect(scene.bottom, lessThanOrEqualTo(map.top + 1));
    expect((scene.height - map.height).abs(), lessThan(2));

    // The 3D camera controls are kept in the embedded 3D view and stay
    // interactive there.
    expect(find.byKey(_pitchKey), findsOneWidget);
    expect(find.byKey(_zoomKey), findsOneWidget);
    expect(find.byKey(_spinKey), findsOneWidget);
    expect(find.byKey(_padKey), findsOneWidget);
    final yawBefore = _painter(tester).yaw;
    await tester.drag(find.byKey(_spinKey), const Offset(40, 0));
    await tester.pump();
    expect(_painter(tester).yaw, greaterThan(yawBefore));

    // Toggling off returns to the plain 2D map replay.
    await tester.tap(find.byKey(_toggleKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(_pane3dKey), findsNothing);
    expect(find.byKey(_pane2dKey), findsOneWidget);
  });

  testWidgets('dual view splits left/right when landscape', (tester) async {
    _useScreen(tester, const Size(900, 420));
    await _openReplay(tester);

    final scene = tester.getRect(find.byKey(_pane3dKey));
    final map = tester.getRect(find.byKey(_pane2dKey));

    // 3D on the left, 2D on the right, each taking half of the split area.
    expect(scene.right, lessThanOrEqualTo(map.left + 1));
    expect((scene.width - map.width).abs(), lessThan(2));
  });

  testWidgets('3D camera controls hide after three idle seconds', (
    tester,
  ) async {
    _useScreen(tester, const Size(420, 900));
    await _openReplay(tester);

    // Half-transparent while active, like the standalone 3D replay.
    expect(_hudOpacity(tester), 0.5);

    // Three idle seconds fade the controls out.
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 300));
    expect(_hudOpacity(tester), 0.0);

    // Touching the 3D view brings them straight back.
    await tester.tapAt(tester.getCenter(find.byKey(_pane3dKey)));
    await tester.pump();
    expect(_hudOpacity(tester), 0.5);
    await tester.pump(const Duration(milliseconds: 300));
    expect(_hudOpacity(tester), 0.5);
  });

  testWidgets('basic flight data is on by default with four corner readouts', (
    tester,
  ) async {
    _useScreen(tester, const Size(420, 900));
    await _openReplay(tester);

    final speed = tester.getRect(_badge('speed'));
    final glide = tester.getRect(_badge('glide'));
    final altitude = tester.getRect(_badge('altitude'));
    final vario = tester.getRect(_badge('vario'));

    // Ground speed and vertical speed are speedometer dials, altitude is an
    // altimeter wheel and glide ratio stays a text badge.
    expect(
      find.descendant(of: _badge('speed'), matching: find.text('36')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _badge('speed'), matching: find.text('km/h')),
      findsOneWidget,
    );
    expect(tester.widget<SpeedGauge>(_badge('speed')).groundSpeed, 36);
    expect(find.text('10.0'), findsOneWidget);
    expect(tester.widget<AltitudeWheel>(_badge('altitude')).altitude, 500);
    expect(
      find.descendant(of: _badge('altitude'), matching: find.text('500 m')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _badge('vario'), matching: find.text('-1.0')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _badge('vario'), matching: find.text('m/s')),
      findsOneWidget,
    );
    expect(speed.left, lessThan(glide.left));
    expect(altitude.left, lessThan(vario.left));
    expect((speed.top - glide.top).abs(), lessThan(2));
    expect((altitude.bottom - vario.bottom).abs(), lessThan(2));
    expect(altitude.top, greaterThan(speed.bottom));

    // Toggling off hides the readouts again.
    await tester.tap(find.byKey(_basicDataToggleKey));
    await tester.pump();
    expect(_badge('speed'), findsNothing);
  });

  testWidgets('the data monitor floats over both panes', (tester) async {
    _useScreen(tester, const Size(420, 900));
    await _openReplay(tester);

    expect(find.byKey(_telemetryKey), findsNothing);
    await tester.tap(
      find.widgetWithIcon(IconButton, Icons.monitor_heart_outlined),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // It is not clipped to the map pane: it opens over the 3D half.
    final mapTop = tester.getRect(find.byKey(_pane2dKey)).top;
    final initialTop = tester.getRect(find.byKey(_telemetryKey)).top;
    expect(initialTop, lessThan(mapTop));

    // Dragging down moves it across the replay area...
    await tester.dragFrom(
      tester.getTopLeft(find.byKey(_telemetryKey)) + const Offset(30, 18),
      const Offset(0, 260),
    );
    await tester.pump();
    expect(
      tester.getRect(find.byKey(_telemetryKey)).top,
      greaterThan(initialTop),
    );

    // ...and dragging back up returns it over the 3D half, clamped to the
    // top of the replay area.
    await tester.dragFrom(
      tester.getTopLeft(find.byKey(_telemetryKey)) + const Offset(30, 18),
      const Offset(0, -600),
    );
    await tester.pump();
    final panel = tester.getRect(find.byKey(_telemetryKey));
    expect(panel.top, lessThanOrEqualTo(initialTop + 1));
    expect(panel.top, greaterThanOrEqualTo(0));
  });

  testWidgets('both views follow the same playback cursor', (tester) async {
    _useScreen(tester, const Size(420, 900));
    await _openReplay(tester);

    final markerBefore = _markerPoint(tester);
    expect(_painter(tester).cursorIndex, 0);

    await tester.tap(find.widgetWithIcon(IconButton, Icons.play_arrow));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    // The 3D projection and the 2D marker both follow the shared cursor.
    expect(_painter(tester).cursorIndex, greaterThan(0));
    expect(_markerPoint(tester), isNot(markerBefore));
  });
}

void _useScreen(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<void> _openReplay(WidgetTester tester) async {
  await tester.pumpWidget(_testApp(_track()));
  await tester.tap(find.text('Open replay'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Finder _badge(String id) =>
    find.byKey(ValueKey<String>('replay-basic-data-$id'));

double _hudOpacity(WidgetTester tester) =>
    tester.widget<AnimatedOpacity>(find.byKey(_hudKey)).opacity;

Track3DPainter _painter(WidgetTester tester) =>
    tester.widget<CustomPaint>(_painterFinder).painter! as Track3DPainter;

LatLng _markerPoint(WidgetTester tester) =>
    tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers.single.point;

Widget _testApp(FlightTrack track) {
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => showFlightReplaySheet(context, track),
            child: const Text('Open replay'),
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
          gpsAltitude: 500 + i * 10,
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
