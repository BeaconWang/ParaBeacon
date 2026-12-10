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

Widget _app() {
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
        child: const MapControl(
          initialCenter: LatLng(46.5, 6.6),
          initialZoom: 14,
          follow: false,
          tileSource: 'none',
          showTrack: true,
          thermalBubbles: true,
          bubbleGrowSeconds: _growSeconds,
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
