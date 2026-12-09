import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/data/airspace_alert/airspace_alert_engine.dart';
import 'package:parabeacon/data/airspace_alert/airspace_alert_geometry.dart';
import 'package:parabeacon/data/airspace_alert/airspace_alert_suppression.dart';
import 'package:parabeacon/data/airspace_alert/airspace_alert_zone.dart';

// Pure-Dart tests for the airspace proximity / intrusion state machine.
//
// Every case is expressed in metres relative to a 2 km × 2 km square CTR (or a
// 1 km circle) centred on (46.0000, 7.0000), so the expectations read like the
// pilot's mental model: "800 m from the boundary, closing at 100 km/h" rather
// than raw degrees.

const double _centreLat = 46.0;
const double _centreLon = 7.0;
const double _metresPerDegLat = 111320.0;

/// Ground-truth local frame used to place the aircraft.
double _metresPerDegLon() =>
    _metresPerDegLat * math.cos(_centreLat * math.pi / 180.0);

const AirspaceAlertEngine _engine = AirspaceAlertEngine();

/// A square volume whose boundary is [halfSideM] from the centre.
AirspaceZone _squareZone({
  double halfSideM = 1000,
  double? floorM = 0,
  double? ceilingM = 1200,
  AirspaceSchedule? schedule,
  String id = 'zone-square',
  bool active = true,
}) {
  final dLat = halfSideM / _metresPerDegLat;
  final dLon = halfSideM / _metresPerDegLon();
  return AirspaceZone(
    id: id,
    name: 'Test CTR',
    category: AirspaceZoneCategory.ctr,
    shape: AirspaceZoneShape.polygon,
    source: AirspaceZoneSource.library,
    polygon: [
      [_centreLat - dLat, _centreLon - dLon],
      [_centreLat - dLat, _centreLon + dLon],
      [_centreLat + dLat, _centreLon + dLon],
      [_centreLat + dLat, _centreLon - dLon],
    ],
    floorM: floorM,
    ceilingM: ceilingM,
    schedule: schedule,
    active: active,
  );
}

/// A circular volume of radius [radiusM] centred on the reference point.
AirspaceZone _circleZone({
  double radiusM = 1000,
  double? floorM = 0,
  double? ceilingM = 1200,
  String id = 'zone-circle',
}) {
  return AirspaceZone(
    id: id,
    name: 'Test Glider Sector',
    category: AirspaceZoneCategory.gliding,
    shape: AirspaceZoneShape.circle,
    source: AirspaceZoneSource.library,
    centerLat: _centreLat,
    centerLon: _centreLon,
    radiusM: radiusM,
    floorM: floorM,
    ceilingM: ceilingM,
  );
}

/// Telemetry sample [latOffsetM] north of the reference point.
AirspaceAlertInput _input({
  double latOffsetM = 0,
  double altitudeMslM = 500,
  double groundSpeedKmh = 0,
  double trackDeg = 0,
  double verticalSpeedMps = 0,
  bool hasFix = true,
  bool hasTrack = true,
  double? gpsAccuracyM,
  DateTime? at,
}) {
  return AirspaceAlertInput(
    latitude: _centreLat + latOffsetM / _metresPerDegLat,
    longitude: _centreLon,
    altitudeMslM: altitudeMslM,
    groundSpeedKmh: groundSpeedKmh,
    trackDeg: trackDeg,
    verticalSpeedMps: verticalSpeedMps,
    hasFix: hasFix,
    hasTrack: hasTrack,
    gpsAccuracyM: gpsAccuracyM,
    timestamp: at ?? DateTime(2026, 6, 1, 12),
  );
}

void main() {
  group('geometry', () {
    test('point-in-ring and boundary distance agree', () {
      final plane = LocalPlane(originLat: _centreLat, originLon: _centreLon);
      final ring = <List<double>>[
        [_centreLat - 0.01, _centreLon - 0.01],
        [_centreLat - 0.01, _centreLon + 0.01],
        [_centreLat + 0.01, _centreLon + 0.01],
        [_centreLat + 0.01, _centreLon - 0.01],
      ];
      expect(pointInRing(plane, _centreLat, _centreLon, ring), isTrue);
      expect(
        horizontalDistanceToRing(plane, _centreLat, _centreLon, ring),
        0,
      );

      final outsideLat = _centreLat - 0.02;
      expect(pointInRing(plane, outsideLat, _centreLon, ring), isFalse);
      // 0.01° south of the south edge.
      expect(
        horizontalDistanceToRing(plane, outsideLat, _centreLon, ring),
        closeTo(0.01 * _metresPerDegLat, 1),
      );
    });

    test('ray entry finds the boundary ahead and misses when flying away', () {
      final plane = LocalPlane(originLat: _centreLat - 0.02, originLon: _centreLon);
      final ring = <List<double>>[
        [_centreLat - 0.01, _centreLon - 0.01],
        [_centreLat - 0.01, _centreLon + 0.01],
        [_centreLat + 0.01, _centreLon + 0.01],
        [_centreLat + 0.01, _centreLon - 0.01],
      ];
      final northbound = rayRingEntryDistance(
        plane,
        _centreLat - 0.02,
        _centreLon,
        0,
        ring,
      );
      expect(northbound, isNotNull);
      expect(northbound!, closeTo(0.01 * _metresPerDegLat, 2));

      final southbound = rayRingEntryDistance(
        plane,
        _centreLat - 0.02,
        _centreLon,
        180,
        ring,
      );
      expect(southbound, isNull);
    });

    test('circle entry distance is null when the track misses the circle', () {
      final plane = LocalPlane(originLat: _centreLat, originLon: _centreLon);
      final hit = rayCircleEntryDistance(
        plane,
        _centreLat - 0.02,
        _centreLon,
        0,
        centerLat: _centreLat,
        centerLon: _centreLon,
        radiusM: 1000,
      );
      expect(hit, isNotNull);
      expect(hit!, closeTo(0.02 * _metresPerDegLat - 1000, 2));

      final miss = rayCircleEntryDistance(
        plane,
        _centreLat - 0.02,
        _centreLon,
        90,
        centerLat: _centreLat,
        centerLon: _centreLon,
        radiusM: 1000,
      );
      expect(miss, isNull);
    });
  });

  group('tier selection', () {
    test('clear when the aircraft is far outside the proximity threshold', () {
      final state = _engine.evaluate(
        input: _input(latOffsetM: -5000),
        zones: [_squareZone()],
        settings: const AirspaceAlertSettings(farProximityM: 1500),
      );

      expect(state.tier, AirspaceAlertTier.clear);
      expect(state.zone, isNull);
      expect(state.blockReason, AirspaceAlertBlockReason.none);
    });

    test('far proximity reports horizontal and vertical distance', () {
      // 1000 m half-side + 1200 m outside = 1200 m to the boundary.
      final state = _engine.evaluate(
        input: _input(latOffsetM: -2200, altitudeMslM: 900),
        zones: [_squareZone()],
        settings: const AirspaceAlertSettings(farProximityM: 1500),
      );

      expect(state.tier, AirspaceAlertTier.approaching);
      expect(state.zone?.name, 'Test CTR');
      expect(state.horizontalM, closeTo(1200, 5));
      expect(state.verticalRelation, AirspaceVerticalRelation.within);
      expect(state.verticalM, 0);
      expect(state.secondsToEntry, isNull, reason: 'no ground speed to project');
    });

    test('~30 s ETA escalates to imminent when tracking the boundary', () {
      // 800 m to the boundary at 100 km/h ≈ 27.8 m/s → 28.8 s.
      final state = _engine.evaluate(
        input: _input(latOffsetM: -1800, groundSpeedKmh: 100, trackDeg: 0),
        zones: [_squareZone()],
        settings: const AirspaceAlertSettings(imminentSeconds: 30),
      );

      expect(state.tier, AirspaceAlertTier.imminent);
      expect(state.secondsToEntry, isNotNull);
      expect(state.secondsToEntry!, closeTo(28.8, 1.0));
      expect(state.entryDistanceM, closeTo(800, 5));
    });

    test('the same distance stays approaching when flying away', () {
      final state = _engine.evaluate(
        input: _input(latOffsetM: -1800, groundSpeedKmh: 100, trackDeg: 180),
        zones: [_squareZone()],
        settings: const AirspaceAlertSettings(imminentSeconds: 30),
      );

      expect(state.tier, AirspaceAlertTier.approaching);
      expect(state.secondsToEntry, isNull);
    });

    test('near-zero ground speed never projects an entry', () {
      final state = _engine.evaluate(
        input: _input(latOffsetM: -1500, groundSpeedKmh: 2, trackDeg: 0),
        zones: [_squareZone()],
        settings: const AirspaceAlertSettings(minimumSpeedForEtaKmh: 5),
      );

      expect(state.tier, AirspaceAlertTier.approaching);
      expect(state.secondsToEntry, isNull);
    });

    test('inside horizontally and vertically is the red intrusion tier', () {
      final state = _engine.evaluate(
        input: _input(altitudeMslM: 500),
        zones: [_squareZone()],
        settings: const AirspaceAlertSettings(),
      );

      expect(state.tier, AirspaceAlertTier.inside);
      expect(state.isIntrusion, isTrue);
      expect(state.horizontalM, 0);
      expect(state.verticalM, 0);
      expect(state.verticalRelation, AirspaceVerticalRelation.within);
      expect(state.signedVerticalM, 0);
    });

    test('overhead but far above the ceiling stays silent', () {
      final state = _engine.evaluate(
        input: _input(altitudeMslM: 2000),
        zones: [_squareZone(ceilingM: 1200)],
        settings: const AirspaceAlertSettings(verticalBandM: 300),
      );

      expect(state.tier, AirspaceAlertTier.clear);
      expect(state.zone, isNull);
    });

    test('just above the ceiling is approaching, and descending escalates', () {
      final zone = _squareZone(ceilingM: 1200);
      const settings = AirspaceAlertSettings(verticalBandM: 300);

      final levelling = _engine.evaluate(
        input: _input(altitudeMslM: 1400),
        zones: [zone],
        settings: settings,
      );
      expect(levelling.tier, AirspaceAlertTier.approaching);
      expect(levelling.isAboveCeiling, isTrue);
      expect(levelling.verticalM, closeTo(200, 0.5));
      expect(levelling.signedVerticalM, closeTo(200, 0.5));

      // 200 m of clearance at 8 m/s sink → 25 s → imminent.
      final descending = _engine.evaluate(
        input: _input(altitudeMslM: 1400, verticalSpeedMps: -8),
        zones: [zone],
        settings: settings,
      );
      expect(descending.tier, AirspaceAlertTier.imminent);
      expect(descending.secondsToEntry!, closeTo(25, 0.5));
    });

    test('below the floor is reported as a negative signed clearance', () {
      final state = _engine.evaluate(
        input: _input(altitudeMslM: 900),
        zones: [_squareZone(floorM: 1000, ceilingM: 2000)],
        settings: const AirspaceAlertSettings(verticalBandM: 300),
      );

      expect(state.tier, AirspaceAlertTier.approaching);
      expect(state.verticalRelation, AirspaceVerticalRelation.belowFloor);
      expect(state.signedVerticalM, closeTo(-100, 0.5));
    });

    test('UNL ceiling and SFC floor count as inside at any altitude', () {
      final state = _engine.evaluate(
        input: _input(altitudeMslM: 5200),
        zones: [_squareZone(floorM: null, ceilingM: null)],
        settings: const AirspaceAlertSettings(),
      );

      expect(state.tier, AirspaceAlertTier.inside);
    });

    test('circular volumes use the radial distance to the boundary', () {
      final state = _engine.evaluate(
        input: _input(latOffsetM: -1400),
        zones: [_circleZone(radiusM: 1000)],
        settings: const AirspaceAlertSettings(farProximityM: 1500),
      );

      expect(state.tier, AirspaceAlertTier.approaching);
      expect(state.horizontalM, closeTo(400, 5));
    });

    test('time-windowed volumes are ignored outside their schedule', () {
      final zone = _squareZone(
        schedule: const AirspaceSchedule(startMinute: 8 * 60, endMinute: 17 * 60),
      );

      final outsideWindow = _engine.evaluate(
        input: _input(at: DateTime(2026, 6, 1, 20, 30)),
        zones: [zone],
        settings: const AirspaceAlertSettings(),
      );
      expect(outsideWindow.tier, AirspaceAlertTier.clear);

      final insideWindow = _engine.evaluate(
        input: _input(at: DateTime(2026, 6, 1, 12, 0)),
        zones: [zone],
        settings: const AirspaceAlertSettings(),
      );
      expect(insideWindow.tier, AirspaceAlertTier.inside);
    });

    test('"hide above" filters out volumes whose floor is too high', () {
      final state = _engine.evaluate(
        input: _input(altitudeMslM: 1200),
        zones: [_squareZone(floorM: 3000, ceilingM: 5000)],
        settings: const AirspaceAlertSettings(hideZonesAboveMslM: 2000),
      );

      expect(state.tier, AirspaceAlertTier.clear);
    });
  });

  group('data quality', () {
    test('lost GPS clears the alert and reports why', () {
      final state = _engine.evaluate(
        input: _input(hasFix: false),
        zones: [_squareZone()],
        settings: const AirspaceAlertSettings(),
      );

      expect(state.tier, AirspaceAlertTier.clear);
      expect(state.blockReason, AirspaceAlertBlockReason.noFix);
    });

    test('poor horizontal accuracy suppresses the alert', () {
      final state = _engine.evaluate(
        input: _input(gpsAccuracyM: 350),
        zones: [_squareZone()],
        settings: const AirspaceAlertSettings(maxGpsAccuracyM: 100),
      );

      expect(state.tier, AirspaceAlertTier.clear);
      expect(state.blockReason, AirspaceAlertBlockReason.poorAccuracy);
    });

    test('disabled feature reports the disabled reason', () {
      final state = _engine.evaluate(
        input: _input(),
        zones: [_squareZone()],
        settings: const AirspaceAlertSettings(enabled: false),
      );

      expect(state.tier, AirspaceAlertTier.clear);
      expect(state.blockReason, AirspaceAlertBlockReason.disabled);
    });

    test('no loaded airspace reports the noAirspace reason', () {
      final state = _engine.evaluate(
        input: _input(),
        zones: const [],
        settings: const AirspaceAlertSettings(),
      );

      expect(state.tier, AirspaceAlertTier.clear);
      expect(state.blockReason, AirspaceAlertBlockReason.noAirspace);
    });

    test('the active altitude reference is exposed in the state', () {
      final state = _engine.evaluate(
        input: AirspaceAlertInput(
          latitude: _centreLat,
          longitude: _centreLon,
          altitudeMslM: 500,
          altitudeSource: AirspaceAltitudeSource.barometric,
          altitudeLabel: 'baro',
          timestamp: DateTime(2026, 6, 1, 12),
        ),
        zones: [_squareZone()],
        settings: const AirspaceAlertSettings(
          altitudeSource: AirspaceAltitudeSource.barometric,
        ),
      );

      expect(state.altitude.source, AirspaceAltitudeSource.barometric);
      expect(state.altitude.label, 'baro');
      expect(state.altitude.altitudeMslM, 500);
    });
  });

  group('priority', () {
    test('the closest volume wins between two identical tiers', () {
      // Both are approaching; the 1 km square's boundary is 600 m away and the
      // 600 m square's boundary is 1000 m away.
      final near = _squareZone(id: 'near', halfSideM: 1000);
      final wider = _squareZone(id: 'wider', halfSideM: 600);

      final state = _engine.evaluate(
        input: _input(latOffsetM: -1600),
        zones: [wider, near],
        settings: const AirspaceAlertSettings(farProximityM: 5000),
      );

      expect(state.tier, AirspaceAlertTier.approaching);
      expect(state.zone?.id, 'near');
      expect(state.horizontalM, closeTo(600, 5));
    });

    test('intrusion outranks a nearer approaching volume', () {
      // The aircraft sits inside `inside`, while `outside` is only 200 m away.
      final inside = AirspaceZone(
        id: 'inside',
        name: 'Active CTR',
        category: AirspaceZoneCategory.restricted,
        shape: AirspaceZoneShape.polygon,
        source: AirspaceZoneSource.library,
        polygon: [
          [_centreLat - 0.02, _centreLon - 0.02],
          [_centreLat - 0.02, _centreLon + 0.02],
          [_centreLat + 0.02, _centreLon + 0.02],
          [_centreLat + 0.02, _centreLon - 0.02],
        ],
        floorM: 0,
        ceilingM: 2000,
      );
      final outside = AirspaceZone(
        id: 'outside',
        name: 'Neighbour CTR',
        category: AirspaceZoneCategory.ctr,
        shape: AirspaceZoneShape.polygon,
        source: AirspaceZoneSource.library,
        polygon: [
          [_centreLat + 0.02, _centreLon - 0.005],
          [_centreLat + 0.02, _centreLon + 0.005],
          [_centreLat + 0.04, _centreLon + 0.005],
          [_centreLat + 0.04, _centreLon - 0.005],
        ],
        floorM: 0,
        ceilingM: 2000,
      );

      final state = _engine.evaluate(
        input: _input(altitudeMslM: 800),
        zones: [outside, inside],
        settings: const AirspaceAlertSettings(farProximityM: 5000),
      );

      expect(state.tier, AirspaceAlertTier.inside);
      expect(state.zone?.id, 'inside');
    });

    test('a silenced volume does not occlude the next one', () {
      final silenced = _squareZone(id: 'silenced', halfSideM: 1000);
      final fallback = _squareZone(id: 'fallback', halfSideM: 600);
      final now = DateTime(2026, 6, 1, 12);

      final state = _engine.evaluate(
        input: _input(latOffsetM: -1600, at: now),
        zones: [silenced, fallback],
        settings: const AirspaceAlertSettings(farProximityM: 5000),
        suppression: AirspaceAlertSuppression.none.snooze(
          'silenced',
          now,
          duration: const Duration(minutes: 15),
        ),
      );

      expect(state.zone?.id, 'fallback');
      expect(state.suppressedCount, 1);
    });
  });
}
