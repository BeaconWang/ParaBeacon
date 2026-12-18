import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart'
    show CircleLayer, CircleMarker, Polyline, PolylineLayer;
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

/// Mirror of `_MapControlState._maxTrackPoints` / `_maxTrackBubbles`: the
/// render budgets the map promises to stay inside on any flight length.
const int _pathBudget = 1200;
const int _bubbleBudget = 800;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a 3 h flight keeps its thermal round and its tail exact', (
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
    recorder.clearTracks();
    if (flightState.isFlying) flightState.stop();
    flightState.setAutoDetect(false);
    recorder.bind(fake);
    flightState.start();

    // 3 h 15 min at 1 Hz, in 10-minute cycles: 5 min of circling then 5 min of
    // gliding. The recording ends inside a thermal, so the newest 5 minutes are
    // a real circling track (radius ~60 m, one turn every ~42 s).
    const total = 11700;
    const tail = 300;
    final base = DateTime.now().toUtc().subtract(const Duration(minutes: 200));
    var lat = 30.5;
    var lon = 103.5;
    var alt = 500.0;
    final tailPositions = <LatLng>[];
    for (var i = 0; i < total; i++) {
      final time = base.add(Duration(seconds: i));
      final phase = i % 600;
      double vario;
      if (phase < 300) {
        final angle = phase * 0.15;
        lat += math.cos(angle) * 0.00008;
        lon += math.sin(angle) * 0.00008;
        vario = 2.5;
        alt += 2.0;
      } else {
        lat += 0.00006;
        lon += 0.00002;
        vario = -1.2;
        alt -= 1.0;
      }
      if (i >= total - tail) tailPositions.add(LatLng(lat, lon));
      fake.publish(
        FlightData(
          timestamp: time,
          gpsTimestamp: time,
          hasFix: true,
          latitude: lat,
          longitude: lon,
          altitude: alt,
          groundSpeed: 32,
          verticalSpeed: vario,
        ),
      );
    }
    expect(recorder.currentTrack!.samples, hasLength(total));

    await tester.pumpWidget(_app());
    await tester.pump();

    final vertices = _uniquePathPoints(tester);
    final bubblePoints = _uniqueBubblePoints(tester);

    // The render budgets still hold. A vertex appears twice (casing + line) and
    // bubbles twice (rim + disc), hence the de-duplication.
    expect(vertices.length, lessThanOrEqualTo(_pathBudget));
    expect(bubblePoints.length, lessThanOrEqualTo(_bubbleBudget));

    // The thermal being worked right now is drawn at sample resolution: one
    // path vertex and one bubble per second, not one every nine seconds.
    final box = _boundsOf(tailPositions);
    final tailVertices = vertices.where(box.contains).length;
    final tailBubbles = bubblePoints.where(box.contains).length;
    expect(
      tailVertices,
      greaterThanOrEqualTo(250),
      reason: 'the newest 5 minutes must not be decimated',
    );
    expect(
      tailBubbles,
      greaterThanOrEqualTo(250),
      reason: 'the newest 5 minutes must not be decimated',
    );

    // A circling track stays a circle: no segment of the tail jumps far from
    // its neighbour. An index stride used to leave ~30 vertices per 300 s of
    // tail and turn the circle into 2-3 chords.
    var longest = 0.0;
    for (final polyline in _polylines(tester)) {
      for (var i = 1; i < polyline.points.length; i++) {
        final from = polyline.points[i - 1];
        final to = polyline.points[i];
        if (!box.contains(from) || !box.contains(to)) continue;
        longest = math.max(longest, Distance().as(LengthUnit.Meter, from, to));
      }
    }
    expect(longest, lessThan(40.0));

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a lost fix breaks the line instead of jumping to 0,0', (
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
    recorder.clearTracks();
    if (flightState.isFlying) flightState.stop();
    flightState.setAutoDetect(false);
    recorder.bind(fake);
    flightState.start();

    final base = DateTime.now().toUtc().subtract(const Duration(minutes: 5));
    var lat = 30.5;
    // 60 valid fixes, 5 samples without a fix (position defaults to 0, 0, as it
    // does when a recording is started before the first fix), 60 more valid.
    for (var i = 0; i < 125; i++) {
      final time = base.add(Duration(seconds: i));
      final lost = i >= 60 && i < 65;
      if (!lost) lat += 0.00006;
      fake.publish(
        FlightData(
          timestamp: time,
          gpsTimestamp: time,
          hasFix: !lost,
          latitude: lost ? 0.0 : lat,
          longitude: lost ? 0.0 : 103.5,
          altitude: 500 + i.toDouble(),
          groundSpeed: 30,
          verticalSpeed: 1.0,
        ),
      );
    }

    await tester.pumpWidget(_app());
    await tester.pump();

    final vertices = _uniquePathPoints(tester);
    expect(vertices, isNotEmpty);
    expect(
      vertices.where((p) => p.latitude.abs() < 1 && p.longitude.abs() < 1),
      isEmpty,
      reason: 'samples without a fix must not be drawn',
    );

    // Two strokes, each with a casing and a coloured line: the path is broken
    // at the dropout instead of bridging it.
    final polylines = _polylines(tester);
    expect(polylines.length, greaterThanOrEqualTo(4));
    for (final polyline in polylines) {
      expect(polyline.points.length, greaterThanOrEqualTo(2));
    }

    // Bubbles skip the same samples, so the two layers agree.
    expect(_uniqueBubblePoints(tester).length, greaterThanOrEqualTo(100));

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

/// A rectangle around the last thermal, with a small margin so a vertex that
/// sits exactly on the edge still counts.
class _Bounds {
  _Bounds({
    required this.minLat,
    required this.maxLat,
    required this.minLon,
    required this.maxLon,
  });

  final double minLat;
  final double maxLat;
  final double minLon;
  final double maxLon;

  bool contains(LatLng point) =>
      point.latitude >= minLat &&
      point.latitude <= maxLat &&
      point.longitude >= minLon &&
      point.longitude <= maxLon;
}

_Bounds _boundsOf(List<LatLng> points) {
  const margin = 0.0005;
  var minLat = double.infinity;
  var maxLat = double.negativeInfinity;
  var minLon = double.infinity;
  var maxLon = double.negativeInfinity;
  for (final point in points) {
    minLat = math.min(minLat, point.latitude);
    maxLat = math.max(maxLat, point.latitude);
    minLon = math.min(minLon, point.longitude);
    maxLon = math.max(maxLon, point.longitude);
  }
  return _Bounds(
    minLat: minLat - margin,
    maxLat: maxLat + margin,
    minLon: minLon - margin,
    maxLon: maxLon + margin,
  );
}

List<Polyline> _polylines(WidgetTester tester) => tester
    .widget<PolylineLayer>(find.byKey(const ValueKey('map-track-polylines')))
    .polylines;

/// Distinct path positions. Every vertex is drawn twice (casing + coloured
/// line), and adjacent runs share their joint.
List<LatLng> _uniquePathPoints(WidgetTester tester) {
  final seen = <String>{};
  final points = <LatLng>[];
  for (final polyline in _polylines(tester)) {
    for (final point in polyline.points) {
      if (seen.add(_keyOf(point))) points.add(point);
    }
  }
  return points;
}

List<CircleMarker> _bubbles(WidgetTester tester) => tester
    .widget<CircleLayer>(find.byKey(const ValueKey('map-track-bubbles')))
    .circles;

/// Distinct bubble positions: every bubble is a rim plus a coloured disc.
List<LatLng> _uniqueBubblePoints(WidgetTester tester) {
  final seen = <String>{};
  final points = <LatLng>[];
  for (final circle in _bubbles(tester)) {
    if (seen.add(_keyOf(circle.point))) points.add(circle.point);
  }
  return points;
}

String _keyOf(LatLng point) =>
    '${point.latitude.toStringAsFixed(6)},'
    '${point.longitude.toStringAsFixed(6)}';

Widget _app() {
  final source = BluetoothSensorFlightDataSource();
  final transformer = FlightDataTransformer(rawSource: source);
  addTearDown(() {
    transformer.dispose();
    source.dispose();
  });
  source.ingestGpsSnapshot(
    latitude: 30.5,
    longitude: 103.5,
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
          initialCenter: const LatLng(30.5, 103.5),
          initialZoom: 14,
          follow: false,
          tileSource: 'none',
          showTrack: true,
          thermalBubbles: true,
          bubbleGrowSeconds: 2,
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
