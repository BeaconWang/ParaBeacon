import 'dart:math' as math;

import 'flight_derived_stats.dart';

/// Route families that XContest-style scoring treats differently.
///
/// The free (open) 3-turnpoint route is the baseline and scores one point per
/// kilometre; closed circuits earn a bonus multiplier because they are harder
/// to fly. These multipliers mirror the XContest rule set the flight details
/// page advertises.
enum XcRouteType { threeTurnpoint, flatTriangle, faiTriangle }

/// One scored route candidate.
///
/// [distanceM] is the *scored* distance (the triangle perimeter minus its
/// closing gap), [multiplier] is the bonus that route type earns. A route whose
/// shape fails its rule set keeps the baseline multiplier of 1.0 — it is still
/// reported, but it can no longer beat a longer free route on bonus alone.
class XcRouteScore {
  const XcRouteScore({
    required this.type,
    required this.distanceM,
    required this.multiplier,
    required this.bonusMultiplier,
  });

  final XcRouteType type;
  final double distanceM;
  final double multiplier;

  /// The multiplier this route would earn if it satisfied every rule.
  final double bonusMultiplier;

  double get distanceKm => distanceM / 1000.0;

  /// XC points for this route: kilometres flown times the multiplier.
  double get points => distanceKm * multiplier;

  /// Whether the route earns less than its full bonus (shape/gap failed).
  bool get isDegraded => bonusMultiplier > multiplier;
}

/// Geometry of a triangle candidate, shared by the scored route and the badges
/// the details page shows next to it.
class XcTriangleGeometry {
  const XcTriangleGeometry({
    required this.legsM,
    required this.scoredM,
    required this.closingM,
  });

  /// Side lengths around the triangle, in meters.
  final List<double> legsM;

  /// Scored distance (perimeter minus [closingM]), in meters.
  final double scoredM;

  /// Distance between the circuit's entry and exit points, in meters.
  final double closingM;

  double get perimeterM => legsM.fold(0.0, (sum, leg) => sum + leg);

  /// Each leg's share of the perimeter, in 0..1 order around the triangle.
  List<double> get legRatios {
    final perimeter = perimeterM;
    if (perimeter <= 0) return const <double>[];
    return [for (final leg in legsM) leg / perimeter];
  }

  /// Shortest leg as a share of the perimeter (the FAI 28% shape rule).
  double get minLegRatio =>
      legRatios.isEmpty ? 0.0 : legRatios.reduce(math.min);

  /// Closing gap as a share of the scored distance (the 20% closing rule).
  double get closingRatio => scoredM <= 0 ? 0.0 : closingM / scoredM;

  bool get meetsFaiShape => minLegRatio >= XcScoring.faiMinLegRatio;

  bool get closesWithinRule => closingRatio <= XcScoring.maxClosingRatio;
}

/// Result of comparing every route candidate for one flight.
class XcScoreSummary {
  const XcScoreSummary({required this.candidates, required this.best});

  /// Every route that produced a distance, best-first is *not* guaranteed.
  final List<XcRouteScore> candidates;

  /// The candidate worth the most points.
  final XcRouteScore best;

  XcRouteScore? scoreFor(XcRouteType type) {
    for (final candidate in candidates) {
      if (candidate.type == type) return candidate;
    }
    return null;
  }
}

/// Scoring rules and the route-selection used by the flight details page.
abstract final class XcScoring {
  /// Free 3-turnpoint (open) route: no bonus.
  static const double freeMultiplier = 1.0;

  /// Closed flat triangle bonus.
  static const double flatTriangleMultiplier = 1.2;

  /// Closed FAI triangle bonus.
  static const double faiTriangleMultiplier = 1.4;

  /// FAI triangles need every leg to be at least 28% of the perimeter.
  static const double faiMinLegRatio = 0.28;

  /// A circuit may only be scored as a triangle when its closing gap stays
  /// within 20% of the scored distance.
  static const double maxClosingRatio = 0.20;

  /// Geometry of the best flat triangle, or null when none was found.
  static XcTriangleGeometry? flatTriangleGeometry(FlightDerivedStats stats) {
    if (stats.flatTriangleM <= 0 || stats.flatTriangleLegsM.isEmpty) {
      return null;
    }
    return XcTriangleGeometry(
      legsM: stats.flatTriangleLegsM,
      scoredM: stats.flatTriangleM,
      closingM: stats.flatClosingM,
    );
  }

  /// Geometry of the best FAI triangle, or null when none was found.
  static XcTriangleGeometry? faiTriangleGeometry(FlightDerivedStats stats) {
    if (stats.faiTriangleM <= 0 || stats.faiTriangleLegsM.isEmpty) return null;
    return XcTriangleGeometry(
      legsM: stats.faiTriangleLegsM,
      scoredM: stats.faiTriangleM,
      closingM: stats.faiClosingM,
    );
  }

  /// Compares the free 3-turnpoint route, the flat triangle and the FAI
  /// triangle and returns the best-scoring one, or null when the flight is too
  /// short for any XC route.
  static XcScoreSummary? evaluate(FlightDerivedStats stats) {
    final candidates = <XcRouteScore>[];
    if (stats.threeTurnpointM > 0) {
      candidates.add(
        XcRouteScore(
          type: XcRouteType.threeTurnpoint,
          distanceM: stats.threeTurnpointM,
          multiplier: freeMultiplier,
          bonusMultiplier: freeMultiplier,
        ),
      );
    }

    final flat = flatTriangleGeometry(stats);
    if (flat != null) {
      final bonus = flat.closesWithinRule
          ? flatTriangleMultiplier
          : freeMultiplier;
      candidates.add(
        XcRouteScore(
          type: XcRouteType.flatTriangle,
          distanceM: stats.flatTriangleM,
          multiplier: bonus,
          bonusMultiplier: flatTriangleMultiplier,
        ),
      );
    }

    final fai = faiTriangleGeometry(stats);
    // An FAI triangle is only a scoring candidate when it actually satisfies
    // the FAI shape and closing rules; otherwise it is just a closed circuit
    // that the flat-triangle candidate already covers.
    if (fai != null && fai.meetsFaiShape && fai.closesWithinRule) {
      candidates.add(
        XcRouteScore(
          type: XcRouteType.faiTriangle,
          distanceM: stats.faiTriangleM,
          multiplier: faiTriangleMultiplier,
          bonusMultiplier: faiTriangleMultiplier,
        ),
      );
    }

    if (candidates.isEmpty) return null;
    var best = candidates.first;
    for (final candidate in candidates.skip(1)) {
      if (candidate.points > best.points) {
        best = candidate;
      } else if (candidate.points == best.points &&
          candidate.multiplier > best.multiplier) {
        best = candidate;
      }
    }
    return XcScoreSummary(candidates: candidates, best: best);
  }
}
