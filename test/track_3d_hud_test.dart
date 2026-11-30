import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:parabeacon/controls/track_3d_sheet.dart';
import 'package:parabeacon/controls/track_3d_painter.dart';
import 'package:parabeacon/data/flight_data.dart';
import 'package:parabeacon/data/flight_recorder.dart';
import 'package:parabeacon/data/track_3d_settings.dart';
import 'package:parabeacon/l10n/app_localizations.dart';

const _hudKey = ValueKey<String>('track3d-camera-hud');
const _pitchKey = ValueKey<String>('track3d-pitch-slider');
const _zoomKey = ValueKey<String>('track3d-zoom-slider');
const _spinKey = ValueKey<String>('track3d-spin-slider');
const _padKey = ValueKey<String>('track3d-pan-pad');
const _followKey = ValueKey<String>('track3d-follow-toggle');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'pb.track3d.mapSource': 'none'});
    await Track3DSettings.instance.load();
    await Track3DSettings.instance.setMapSourceId('none');
  });

  testWidgets('camera controls are half transparent and hide when idle', (
    tester,
  ) async {
    await tester.pumpWidget(_testApp(_track()));
    await tester.tap(find.text('Open 3D'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byKey(_pitchKey), findsOneWidget);
    expect(find.byKey(_zoomKey), findsOneWidget);
    expect(find.byKey(_spinKey), findsOneWidget);
    expect(find.byKey(_padKey), findsOneWidget);
    expect(_hudOpacity(tester), 0.5);

    // Three idle seconds hide the controls.
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 300));
    expect(_hudOpacity(tester), 0.0);

    // Any tap brings them straight back.
    await tester.tapAt(tester.getCenter(find.byKey(_hudKey)));
    await tester.pump();
    expect(_hudOpacity(tester), 0.5);
    await tester.pump(const Duration(milliseconds: 300));
    expect(_hudOpacity(tester), 0.5);
  });

  testWidgets('spin slider drives the scene yaw', (tester) async {
    await tester.pumpWidget(_testApp(_track()));
    await tester.tap(find.text('Open 3D'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final before = tester.widget<Slider>(find.byKey(_spinKey)).value;
    await tester.drag(find.byKey(_spinKey), const Offset(40, 0));
    await tester.pump();
    final after = tester.widget<Slider>(find.byKey(_spinKey)).value;
    expect(after, greaterThan(before));
    expect(after, lessThanOrEqualTo(3.15));
  });

  testWidgets('pan pad translates the scene', (tester) async {
    await tester.pumpWidget(_testApp(_track()));
    await tester.tap(find.text('Open 3D'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final before = _painter(tester).panOffset;
    await _dragPad(tester, const Offset(60, 0));
    expect(_painter(tester).panOffset.dx, greaterThan(before.dx + 1));
    // The pad releases its knob when the drag ends; the scene keeps the pan.
    expect(find.byKey(_padKey), findsOneWidget);
  });

  testWidgets('follow option centres the position and cancels on manual pan', (
    tester,
  ) async {
    await tester.pumpWidget(_testApp(_track()));
    await tester.tap(find.text('Open 3D'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final toggle = find.byKey(_followKey);
    expect(tester.widget<IconButton>(toggle).isSelected, isFalse);
    expect(_painter(tester).panOffset, Offset.zero);

    await tester.tap(toggle);
    await tester.pump();
    expect(tester.widget<IconButton>(toggle).isSelected, isTrue);

    // Seeking away from the track centre re-centres the view.
    final timeline = tester.widget<Slider>(
      find.byKey(const ValueKey<String>('replay-timeline-slider')),
    );
    timeline.onChanged!(timeline.max * 0.9);
    await tester.pump();
    expect(_painter(tester).panOffset.distance, greaterThan(1));

    // Panning by hand clears the option again.
    await _dragPad(tester, const Offset(60, 0));
    expect(tester.widget<IconButton>(toggle).isSelected, isFalse);
  });
}

/// Drags the pan pad in small, pumped steps so the pan recogniser accepts.
Future<void> _dragPad(WidgetTester tester, Offset offset) async {
  final gesture = await tester.startGesture(
    tester.getCenter(find.byKey(_padKey)),
  );
  await tester.pump();
  for (var i = 0; i < 3; i++) {
    await gesture.moveBy(offset / 3);
    await tester.pump();
  }
  await gesture.up();
  await tester.pump();
}

Track3DPainter _painter(WidgetTester tester) {
  return tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((paint) => paint.painter)
      .whereType<Track3DPainter>()
      .single;
}

double _hudOpacity(WidgetTester tester) {
  return tester.widget<AnimatedOpacity>(find.byKey(_hudKey)).opacity;
}

Widget _testApp(FlightTrack track) {
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => showTrack3DSheet(context, track),
            child: const Text('Open 3D'),
          ),
        ),
      ),
    ),
  );
}

FlightTrack _track() {
  final start = DateTime.utc(2026, 10, 1, 9);
  final track = FlightTrack(startTime: start)
    ..endTime = start.add(const Duration(minutes: 1));
  for (var i = 0; i < 5; i++) {
    track.add(
      FlightSample(
        time: start.add(Duration(seconds: i * 15)),
        data: FlightData(
          altitude: 500 + i * 10,
          gpsAltitude: 500 + i * 10,
          latitude: 46.5 + i * 0.001,
          longitude: 6.6 + i * 0.001,
          hasFix: true,
        ),
      ),
    );
  }
  return track;
}
