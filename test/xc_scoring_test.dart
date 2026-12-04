import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/data/flight_derived_stats.dart';
import 'package:parabeacon/data/xc_scoring.dart';

FlightDerivedStats statsWith({
  double straightDistanceM = 1760,
  double trackDistanceM = 69260,
  double threeTurnpointM = 5700,
  List<double> threeTurnpointLegsM = const [1140, 1340, 1460, 1760],
  double faiTriangleM = 2980,
  List<double> faiTriangleLegsM = const [1060, 1050, 1600],
  double faiClosingM = 728,
  double flatTriangleM = 3360,
  List<double> flatTriangleLegsM = const [1490, 844, 1760],
  double flatClosingM = 728,
}) {
  return FlightDerivedStats(
    straightDistanceM: straightDistanceM,
    trackDistanceM: trackDistanceM,
    maxDistanceFromStartM: 1280,
    avgGroundSpeedKph: 31.7,
    avgCruiseSpeedKph: 30.8,
    maxSpeedKph: 50.3,
    avgClimbMs: 0.6,
    avgSinkMs: -0.7,
    avgGlideRatio: 12.9,
    trackEfficiency: straightDistanceM / trackDistanceM,
    thermalCount: 606,
    altitudeGainedM: 1962,
    altitudeLostM: 2272,
    climbTime: const Duration(minutes: 32, seconds: 25),
    sinkTime: const Duration(minutes: 38, seconds: 3),
    glideTime: const Duration(hours: 1, seconds: 31),
    movingTime: const Duration(hours: 2, minutes: 11, seconds: 1),
    faiTriangleM: faiTriangleM,
    faiTriangleLegsM: faiTriangleLegsM,
    faiClosingM: faiClosingM,
    flatTriangleM: flatTriangleM,
    flatTriangleLegsM: flatTriangleLegsM,
    flatClosingM: flatClosingM,
    threeTurnpointM: threeTurnpointM,
    threeTurnpointLegsM: threeTurnpointLegsM,
  );
}

void main() {
  group('XcScoring.evaluate', () {
    test('picks the highest-scoring route when triangles are penalised', () {
      final summary = XcScoring.evaluate(statsWith())!;

      expect(summary.candidates, hasLength(2));
      expect(summary.best.type, XcRouteType.threeTurnpoint);
      // 5.70 km at the baseline 1.0 multiplier.
      expect(summary.best.points, closeTo(5.70, 0.001));

      final flat = summary.scoreFor(XcRouteType.flatTriangle)!;
      // 728 m of gap on a 3.36 km circuit is 21.7% -> no closed-triangle bonus.
      expect(flat.isDegraded, isTrue);
      expect(flat.multiplier, XcScoring.freeMultiplier);
      expect(flat.points, closeTo(3.36, 0.001));
    });

    test('awards the flat-triangle bonus when the closing gap is small', () {
      final summary = XcScoring.evaluate(
        statsWith(flatClosingM: 300, flatTriangleM: 4000),
      )!;

      final flat = summary.scoreFor(XcRouteType.flatTriangle)!;
      expect(flat.multiplier, XcScoring.flatTriangleMultiplier);
      expect(flat.points, closeTo(4.8, 0.001));
      expect(summary.best.type, XcRouteType.threeTurnpoint);
    });

    test('adds the FAI candidate only when shape and closing rules pass', () {
      // 1.05 / 3.71 = 28.3% shortest leg, 728 m on 2.98 km = 24.4% gap: fails
      // the closing rule, so it is not offered as an FAI candidate.
      final rejected = XcScoring.evaluate(statsWith())!;
      expect(rejected.scoreFor(XcRouteType.faiTriangle), isNull);

      final accepted = XcScoring.evaluate(
        statsWith(faiClosingM: 200, faiTriangleM: 3600),
      )!;
      final fai = accepted.scoreFor(XcRouteType.faiTriangle)!;
      expect(fai.multiplier, XcScoring.faiTriangleMultiplier);
      expect(fai.points, closeTo(5.04, 0.001));
      // 5.04 pts still trails the 5.70 pts free route.
      expect(accepted.best.type, XcRouteType.threeTurnpoint);
    });

    test('returns null when the flight has no XC route', () {
      final summary = XcScoring.evaluate(
        statsWith(
          threeTurnpointM: 0,
          threeTurnpointLegsM: const [],
          faiTriangleM: 0,
          faiTriangleLegsM: const [],
          flatTriangleM: 0,
          flatTriangleLegsM: const [],
        ),
      );
      expect(summary, isNull);
    });
  });

  group('XcTriangleGeometry', () {
    test('reports leg ratios and the 28% shape rule', () {
      final geometry = XcScoring.faiTriangleGeometry(statsWith())!;
      expect(geometry.perimeterM, closeTo(3710, 0.001));
      expect(geometry.legRatios, hasLength(3));
      expect(geometry.minLegRatio, closeTo(1050 / 3710, 0.0001));
      expect(geometry.meetsFaiShape, isTrue);
      expect(geometry.closingRatio, closeTo(728 / 2980, 0.0001));
      expect(geometry.closesWithinRule, isFalse);
    });

    test('flags a shape whose shortest leg falls below the FAI threshold', () {
      final geometry = XcScoring.faiTriangleGeometry(
        statsWith(faiTriangleLegsM: const [900, 1400, 1700]),
      )!;
      expect(geometry.minLegRatio, closeTo(900 / 4000, 0.0001));
      expect(geometry.meetsFaiShape, isFalse);
    });
  });
}
