import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' show CircleLayer, CircleMarker;
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:parabeacon/controls/map_control.dart';
import 'package:parabeacon/data/flight_data.dart';
import 'package:parabeacon/data/flight_data_provider.dart';
import 'package:parabeacon/data/flight_data_transformer.dart';
import 'package:parabeacon/data/flight_recorder.dart';
import 'package:parabeacon/data/flight_state.dart';
import 'package:parabeacon/data/raw_flight_data_source.dart';
import 'package:parabeacon/data/vario_color_settings.dart';
import 'package:parabeacon/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Publishes synthetic flight snapshots to the recorder.
class _FakeFlightDataView extends ChangeNotifier implements FlightDataView {
  FlightData _data = FlightData.empty;

  @override
  FlightData get data => _data;

  void publish(FlightData data) {
    _data = data;
    notifyListeners();
  }
}

const double _finishedLat = 46.5002;
const double _growingLat = 46.5004;

/// Grow-in window used by the map under test. Generous compared with the
/// one-second sample spacing so a loaded machine cannot age the middle bubble
/// before the scenario is set up.
const double _growSeconds = 4;

/// Short grow-in window for the frame-by-frame test: every bubble leaves the
/// window one sample period after it was recorded, so a handful of seconds
/// covers several handovers.
const double _shortGrowSeconds = 1.2;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'a fully grown bubble hands over to the trail on the same frame',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final recorder = FlightRecorder.instance;
      final flightState = FlightState.instance;
      final fake = _FakeFlightDataView();
      addTearDown(() {
        if (flightState.isFlying) flightState.stop();
        recorder.clearTracks();
      });

      recorder.clearTracks();
      if (flightState.isFlying) flightState.stop();
      flightState.setAutoDetect(false);
      recorder.bind(fake);
      flightState.start();

      // One sample recorded a second ago: still inside its grow window, so the
      // trail excludes it and only the live overlay draws it.
      _publish(
        fake,
        DateTime.now().toUtc().subtract(const Duration(seconds: 1)),
        _finishedLat,
      );

      await tester.pumpWidget(_app());
      await tester.pump();
      expect(
        _hasBubbleAt(_circles(tester, 'map-track-bubbles'), _finishedLat),
        isFalse,
      );
      expect(
        _hasBubbleAt(
          _circles(tester, 'map-track-growing-bubbles'),
          _finishedLat,
        ),
        isTrue,
      );

      // A second sample a second later starts the grow timer; both bubbles are
      // now animated by the overlay.
      _publish(fake, DateTime.now().toUtc(), _growingLat);
      await tester.pump();
      expect(
        _hasBubbleAt(
          _circles(tester, 'map-track-growing-bubbles'),
          _finishedLat,
        ),
        isTrue,
      );

      // Let the first bubble reach its final size while the newest one is
      // still expanding, then fire the grow timer's next frame.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 3000)),
      );
      await tester.pump(const Duration(milliseconds: 40));

      // The finished bubble must move into the cached trail in the same frame
      // the overlay drops it, otherwise it flickers out of existence.
      expect(
        _hasBubbleAt(_circles(tester, 'map-track-bubbles'), _finishedLat),
        isTrue,
      );
      expect(
        _hasBubbleAt(
          _circles(tester, 'map-track-growing-bubbles'),
          _finishedLat,
        ),
        isFalse,
      );

      // Unmount the map so its grow timer is cancelled before the test ends.
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('no frame ever drops an already visible bubble', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final recorder = FlightRecorder.instance;
    final flightState = FlightState.instance;
    final fake = _FakeFlightDataView();
    addTearDown(() {
      if (flightState.isFlying) flightState.stop();
      recorder.clearTracks();
    });

    recorder.clearTracks();
    if (flightState.isFlying) flightState.stop();
    flightState.setAutoDetect(false);
    recorder.bind(fake);
    flightState.start();

    await tester.pumpWidget(_app(growSeconds: _shortGrowSeconds));
    await tester.pump();

    final clock = Stopwatch()..start();
    final published = <double>[];
    final appeared = <double>{};
    // Published off the same clock the recorder gates its 1 s interval on, with
    // a margin, so no sample is silently dropped as "too soon".
    var lastPublish = DateTime.now().subtract(const Duration(seconds: 2));
    var latitude = _finishedLat;

    while (clock.elapsedMilliseconds < 5600) {
      final now = DateTime.now();
      if (now.difference(lastPublish) >= const Duration(milliseconds: 1100)) {
        _publish(fake, now.toUtc(), latitude);
        published.add(latitude);
        latitude += 0.0002;
        lastPublish = now;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));

      final trail = _circles(tester, 'map-track-bubbles');
      final overlay = _circles(tester, 'map-track-growing-bubbles');
      for (final lat in published) {
        final inEither = _hasBubbleAt(trail, lat) || _hasBubbleAt(overlay, lat);
        if (inEither) {
          appeared.add(lat);
        } else if (appeared.contains(lat)) {
          fail(
            'bubble at $lat vanished at ${clock.elapsedMilliseconds} ms: it is '
            'in neither the trail nor the grow overlay',
          );
        }
      }
    }

    // Every published bubble did become visible: the check above is only
    // meaningful for bubbles that made it into the layers at least once.
    expect(appeared, hasLength(published.length));

    // Once the samples stop for longer than the grow window, the overlay hands
    // everything over and the trail keeps the whole bubble path.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 1600)),
    );
    await tester.pump(const Duration(milliseconds: 40));
    final trail = _circles(tester, 'map-track-bubbles');
    for (final lat in published) {
      expect(_hasBubbleAt(trail, lat), isTrue, reason: 'bubble at $lat');
    }
    expect(_circles(tester, 'map-track-growing-bubbles'), isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('an unrelated rebuild keeps a just-aged bubble on screen', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final recorder = FlightRecorder.instance;
    final flightState = FlightState.instance;
    final fake = _FakeFlightDataView();
    addTearDown(() {
      if (flightState.isFlying) flightState.stop();
      recorder.clearTracks();
    });

    // The trail's cache key wraps every five seconds, and a refresh there would
    // fold the bubble back in and hide what this test is about. Start within
    // the first half of a bucket so the whole scenario stays inside it.
    final msIntoBucket = DateTime.now().millisecondsSinceEpoch % 5000;
    if (msIntoBucket > 2500) {
      await tester.runAsync(
        () => Future<void>.delayed(Duration(milliseconds: 5100 - msIntoBucket)),
      );
    }

    recorder.clearTracks();
    if (flightState.isFlying) flightState.stop();
    flightState.setAutoDetect(false);
    recorder.bind(fake);
    flightState.start();

    const growSeconds = 1.5;
    _publish(fake, DateTime.now().toUtc(), _finishedLat);

    await tester.pumpWidget(_app(growSeconds: growSeconds));
    await tester.pump();
    expect(
      _hasBubbleAt(_circles(tester, 'map-track-bubbles'), _finishedLat),
      isFalse,
    );
    expect(
      _hasBubbleAt(_circles(tester, 'map-track-growing-bubbles'), _finishedLat),
      isTrue,
    );

    // Let the grow window close without pumping the grow timer: on a real
    // device the next frame can be built by any other notifier, and the bubble
    // must still be somewhere.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 1800)),
    );
    await VarioColorSettings.instance.setColor(0, 0xFF123456);
    await tester.pump();

    // The trail cache was not refreshed (that is what makes this a regression
    // test), so the bubble has to still come from the grow overlay.
    expect(
      _hasBubbleAt(_circles(tester, 'map-track-bubbles'), _finishedLat),
      isFalse,
    );
    expect(
      _hasBubbleAt(_circles(tester, 'map-track-growing-bubbles'), _finishedLat),
      isTrue,
    );

    await VarioColorSettings.instance.setColor(
      0,
      VarioColorSettings.defaultColors[0],
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

void _publish(_FakeFlightDataView view, DateTime time, double latitude) {
  view.publish(
    FlightData(
      timestamp: time,
      gpsTimestamp: time,
      hasFix: true,
      latitude: latitude,
      longitude: 6.6,
      altitude: 1200 + (latitude - _finishedLat) * 1e6,
      groundSpeed: 25,
      verticalSpeed: 2.5,
    ),
  );
}

Widget _app({double growSeconds = _growSeconds}) {
  final source = BluetoothSensorFlightDataSource();
  final transformer = FlightDataTransformer(rawSource: source);
  addTearDown(() {
    transformer.dispose();
    source.dispose();
  });
  source.ingestGpsSnapshot(
    latitude: 46.5,
    longitude: 6.6,
    heading: 0,
    groundSpeedKmh: 0,
  );
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: FlightDataProvider(
        transformer: transformer,
        child: MapControl(
          initialCenter: LatLng(46.5, 6.6),
          initialZoom: 14,
          follow: false,
          tileSource: 'none',
          showTrack: true,
          thermalBubbles: true,
          bubbleGrowSeconds: growSeconds,
          thermalZoom: false,
          thermalDetect: false,
          showAirspace: false,
          showWind: false,
          showNorth: false,
          showScale: false,
          showLegend: false,
          showZoomLevel: false,
          showAttribution: false,
          showStatus: false,
          showOtherPilots: false,
          showTask: false,
          showTakeoffPoint: false,
          showDefaultLandingPoint: false,
          showNearestLandingPoint: false,
        ),
      ),
    ),
  );
}

List<CircleMarker> _circles(WidgetTester tester, String key) {
  return tester.widget<CircleLayer>(find.byKey(ValueKey<String>(key))).circles;
}

bool _hasBubbleAt(List<CircleMarker> circles, double latitude) {
  return circles.any(
    (circle) => (circle.point.latitude - latitude).abs() < 1e-6,
  );
}
