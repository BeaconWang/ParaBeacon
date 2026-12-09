import 'dart:math' as math;

// Pure geometric primitives for the Airspace Proximity & Intrusion Alert
// pipeline.
//
// Everything here is deliberately free of Flutter (and of the airspace stores)
// so the whole horizontal/vertical reasoning can be unit-tested with plain
// `dart test`-style expectations. Distances are metres on a local
// equirectangular plane anchored at the aircraft's position, which is accurate
// to well under a metre at the distances that matter for airspace warnings
// (a few kilometres), and keeps the arithmetic branchy-free enough to run on
// every telemetry sample.
//
// A ring is a `List<List<double>>` of `[lat, lon]` pairs, implicitly closed
// (the last vertex connects back to the first), matching
// `AirspaceStore`/`AirspaceEditorStore`.

/// Metres per degree of latitude on the spherical earth approximation used by
/// the rest of the airspace code (`airspace_index.dart`).
const double kMetresPerDegreeLatitude = 111320.0;

/// Tolerance used for degenerate segments and parallel rays.
const double _epsilon = 1e-9;

/// A local east/north metre frame anchored at one WGS-84 position.
///
/// `x` grows east, `y` grows north, both in metres. Longitude scaling uses the
/// anchor latitude, which is the standard small-area approximation already used
/// by the airspace stores.
class LocalPlane {
  LocalPlane({required this.originLat, required this.originLon})
    : metresPerDegreeLongitude =
          kMetresPerDegreeLatitude * math.cos(originLat * math.pi / 180.0);

  final double originLat;
  final double originLon;

  /// Metres per degree of longitude at [originLat].
  final double metresPerDegreeLongitude;

  double xOf(double longitude) =>
      (longitude - originLon) * metresPerDegreeLongitude;

  double yOf(double latitude) => (latitude - originLat) * kMetresPerDegreeLatitude;

  /// Inverse projection of a local `x` offset to a longitude.
  double longitudeOf(double x) => originLon + x / metresPerDegreeLongitude;

  /// Inverse projection of a local `y` offset to a latitude.
  double latitudeOf(double y) => originLat + y / kMetresPerDegreeLatitude;
}

/// 2D cross product of `(ax, ay)` and `(bx, by)`.
double _cross(
  double ax,
  double ay,
  double bx,
  double by,
) => ax * by - ay * bx;

/// Whether ([lat], [lon]) lies inside [ring] (even-odd ray casting).
///
/// Returns false for a ring with fewer than three vertices.
bool pointInRing(
  LocalPlane plane,
  double lat,
  double lon,
  List<List<double>> ring,
) {
  if (ring.length < 3) return false;
  final px = plane.xOf(lon);
  final py = plane.yOf(lat);
  var inside = false;
  for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
    final yi = plane.yOf(ring[i][0]);
    final xi = plane.xOf(ring[i][1]);
    final yj = plane.yOf(ring[j][0]);
    final xj = plane.xOf(ring[j][1]);
    if ((yi > py) != (yj > py) &&
        px < (xj - xi) * (py - yi) / ((yj - yi) + _epsilon) + xi) {
      inside = !inside;
    }
  }
  return inside;
}

/// Distance from (`px`, `py`) to the segment (`ax`, `ay`)–(`bx`, `by`).
double distanceToSegment(
  double px,
  double py,
  double ax,
  double ay,
  double bx,
  double by,
) {
  final dx = bx - ax;
  final dy = by - ay;
  final lengthSquared = dx * dx + dy * dy;
  var t = lengthSquared <= _epsilon
      ? 0.0
      : ((px - ax) * dx + (py - ay) * dy) / lengthSquared;
  t = t.clamp(0.0, 1.0);
  final cx = ax + t * dx;
  final cy = ay + t * dy;
  return math.sqrt((px - cx) * (px - cx) + (py - cy) * (py - cy));
}

/// Distance in metres to the nearest edge of [ring], or 0 when inside.
///
/// The distance is always non-negative: "inside" is reported separately by the
/// caller because an airspace boundary has no meaningful signed distance for
/// the alert pipeline (being 20 m inside is an intrusion, not "−20 m").
double horizontalDistanceToRing(
  LocalPlane plane,
  double lat,
  double lon,
  List<List<double>> ring,
) {
  if (ring.length < 3) return double.infinity;
  if (pointInRing(plane, lat, lon, ring)) return 0;
  final px = plane.xOf(lon);
  final py = plane.yOf(lat);
  var best = double.infinity;
  for (var i = 0; i < ring.length; i++) {
    final a = ring[i];
    final b = ring[(i + 1) % ring.length];
    final d = distanceToSegment(
      px,
      py,
      plane.xOf(a[1]),
      plane.yOf(a[0]),
      plane.xOf(b[1]),
      plane.yOf(b[0]),
    );
    if (d < best) best = d;
  }
  return best;
}

/// Distance in metres to a circle boundary, or 0 when inside the circle.
double horizontalDistanceToCircle(
  LocalPlane plane,
  double lat,
  double lon, {
  required double centerLat,
  required double centerLon,
  required double radiusM,
}) {
  final dx = plane.xOf(lon) - plane.xOf(centerLon);
  final dy = plane.yOf(lat) - plane.yOf(centerLat);
  final centreDistance = math.sqrt(dx * dx + dy * dy);
  final gap = centreDistance - radiusM;
  return gap <= 0 ? 0 : gap;
}

/// Whether ([lat], [lon]) is inside the circle.
bool pointInCircle(
  LocalPlane plane,
  double lat,
  double lon, {
  required double centerLat,
  required double centerLon,
  required double radiusM,
}) => horizontalDistanceToCircle(
      plane,
      lat,
      lon,
      centerLat: centerLat,
      centerLon: centerLon,
      radiusM: radiusM,
    ) ==
    0;

/// Distance along a ray from ([lat], [lon]) on [trackDegrees] to the first
/// intersection with [ring], or null when the track never reaches it.
///
/// Returns 0 when the position is already inside the ring, which lets callers
/// treat "already penetrating" and "about to penetrate" uniformly.
double? rayRingEntryDistance(
  LocalPlane plane,
  double lat,
  double lon,
  double trackDegrees,
  List<List<double>> ring,
) {
  if (ring.length < 3) return null;
  if (pointInRing(plane, lat, lon, ring)) return 0;

  final px = plane.xOf(lon);
  final py = plane.yOf(lat);
  final radians = trackDegrees * math.pi / 180.0;
  final ux = math.sin(radians);
  final uy = math.cos(radians);

  var best = double.infinity;
  for (var i = 0; i < ring.length; i++) {
    final a = ring[i];
    final b = ring[(i + 1) % ring.length];
    final ax = plane.xOf(a[1]);
    final ay = plane.yOf(a[0]);
    final bx = plane.xOf(b[1]);
    final by = plane.yOf(b[0]);

    final vx = bx - ax;
    final vy = by - ay;
    final det = _cross(ux, uy, vx, vy);
    if (det.abs() < _epsilon) continue; // parallel

    final wx = ax - px;
    final wy = ay - py;
    final t = _cross(wx, wy, vx, vy) / det;
    final s = _cross(wx, wy, ux, uy) / det;
    if (t <= 0 || s < 0 || s > 1) continue;
    // Crossing a vertex from the inside counts as a hit even with the
    // tolerance above; keep the closest one.
    if (t < best) best = t;
  }
  return best.isFinite ? best : null;
}

/// Distance along a ray from ([lat], [lon]) on [trackDegrees] to the first
/// intersection with the circle boundary, or null when the track misses it.
double? rayCircleEntryDistance(
  LocalPlane plane,
  double lat,
  double lon,
  double trackDegrees, {
  required double centerLat,
  required double centerLon,
  required double radiusM,
}) {
  if (radiusM <= 0) return null;
  final dx = plane.xOf(centerLon) - plane.xOf(lon);
  final dy = plane.yOf(centerLat) - plane.yOf(lat);
  final distanceSquared = dx * dx + dy * dy;
  if (distanceSquared <= radiusM * radiusM) return 0;

  final radians = trackDegrees * math.pi / 180.0;
  final ux = math.sin(radians);
  final uy = math.cos(radians);

  // (p + t·u) relative to the centre has length² == r².
  final projection = dx * ux + dy * uy;
  final discriminant =
      projection * projection - (distanceSquared - radiusM * radiusM);
  if (discriminant < 0) return null;
  final root = math.sqrt(discriminant);
  final near = projection - root;
  final far = projection + root;
  if (near > 0) return near;
  if (far > 0) return far; // aircraft is inside: the exit is ahead
  return null;
}

/// Shortest distance between two WGS-84 points in metres (haversine).
///
/// Used only for debouncing telemetry, so the flat-earth helpers above are
/// enough everywhere the alert geometry is involved.
double greatCircleMetres(
  double lat1,
  double lon1,
  double lat2,
  double lon2,
) {
  const earthRadius = 6371000.0;
  double radians(double degrees) => degrees * math.pi / 180.0;
  final dLat = radians(lat2 - lat1);
  final dLon = radians(lon2 - lon1);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(radians(lat1)) *
          math.cos(radians(lat2)) *
          math.sin(dLon / 2) *
          math.sin(dLon / 2);
  return 2 * earthRadius * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

/// Wraps an angle in degrees to `[-180, 180)`.
double normalizeSignedDegrees(double degrees) {
  var value = degrees % 360.0;
  if (value >= 180.0) value -= 360.0;
  if (value < -180.0) value += 360.0;
  return value;
}
