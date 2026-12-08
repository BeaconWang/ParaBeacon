import 'dart:math' as math;

// Geometry helpers shared by the two airspace sources (the OpenAir file and the
// pilot's editor library).
//
// Both sources now routinely hold thousands of volumes, so the map can only
// afford to walk a polygon vertex-by-vertex for the volumes close to the
// aircraft. Everything here is designed to keep per-frame work independent of
// the dataset size: a cheap bounding-box metric for ranking, a bounded
// "nearest N" selection, and a uniform lat/lon grid for spatial lookups.

/// Metres per degree of latitude (spherical approximation, consistent with the
/// polygon distance code in the stores).
const double kMetersPerDegLat = 111320.0;

/// Metres per degree of longitude at [lat].
double metersPerDegLon(double lat) =>
    kMetersPerDegLat * math.cos(lat * math.pi / 180.0);

/// Distance in metres from ([lat], [lon]) to the bounding box
/// `[minLat]..[maxLat]` × `[minLon]..[maxLon]`, or 0 when the point is inside
/// the box.
///
/// This is a *lower bound* on the distance to any polygon inside the box, which
/// makes it a valid ranking metric: a volume whose box is far away can never be
/// closer than a volume whose box contains the aircraft. It costs a handful of
/// arithmetic operations per volume, so it can run over the whole dataset on
/// every position update.
double boundingBoxDistanceM(
  double lat,
  double lon, {
  required double minLat,
  required double maxLat,
  required double minLon,
  required double maxLon,
  double? mPerDegLon,
}) {
  final double dLat;
  if (lat < minLat) {
    dLat = minLat - lat;
  } else if (lat > maxLat) {
    dLat = lat - maxLat;
  } else {
    dLat = 0;
  }
  final double dLon;
  if (lon < minLon) {
    dLon = minLon - lon;
  } else if (lon > maxLon) {
    dLon = lon - maxLon;
  } else {
    dLon = 0;
  }
  if (dLat == 0 && dLon == 0) return 0;
  final lonScale = mPerDegLon ?? metersPerDegLon(lat);
  final dy = dLat * kMetersPerDegLat;
  final dx = dLon * lonScale;
  return math.sqrt(dx * dx + dy * dy);
}

/// Indices of the [count] smallest [metric] values, ascending.
///
/// Implemented as a bounded insertion into a `count`-sized buffer, so it runs
/// in O(n · log k) with no per-item allocation. Called on every position update
/// over the whole dataset, and by the map on each rebuild, so it must stay
/// cheap for n in the thousands.
List<int> selectNearestIndices({
  required int length,
  required int count,
  required double Function(int index) metric,
}) {
  if (length <= 0 || count <= 0) return const [];
  final k = math.min(count, length);
  final bestIndex = List<int>.filled(k, -1);
  final bestMetric = List<double>.filled(k, double.infinity);
  var size = 0;
  for (var i = 0; i < length; i++) {
    final m = metric(i);
    if (m.isNaN) continue;
    // Fast reject: worse than everything currently kept.
    if (size == k && m >= bestMetric[size - 1]) continue;
    // Binary search for the first kept entry strictly worse than `m`.
    var lo = 0;
    var hi = size;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (bestMetric[mid] <= m) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    final last = size < k ? size : k - 1;
    if (lo > last) continue;
    for (var j = last; j > lo; j--) {
      bestMetric[j] = bestMetric[j - 1];
      bestIndex[j] = bestIndex[j - 1];
    }
    bestMetric[lo] = m;
    bestIndex[lo] = i;
    if (size < k) size++;
  }
  return List<int>.generate(size, (i) => bestIndex[i], growable: false);
}

/// A uniform lat/lon bucket grid over a set of bounding boxes.
///
/// Used by [AirspaceStore] so a position update only has to test the polygons
/// in the aircraft's neighbourhood instead of every volume in the file. Boxes
/// spanning more buckets than [maxCellsPerEntry] (very large sectors, or a
/// polygon crossing the antimeridian) are kept in a separate list that is
/// always considered.
class BoundingBoxGrid {
  BoundingBoxGrid({this.cellDeg = 0.25, this.maxCellsPerEntry = 64});

  /// Height/width of one bucket in degrees (0.25° ≈ 28 km).
  final double cellDeg;

  /// Boxes covering more buckets than this are tracked as "oversized".
  final int maxCellsPerEntry;

  final Map<int, List<int>> _cells = {};
  final List<int> _oversized = [];
  List<int> _stamp = const [];
  int _token = 0;
  int _length = 0;

  /// Number of indexed boxes.
  int get length => _length;

  /// Buckets currently referenced (diagnostics/tests).
  int get bucketCount => _cells.length;

  void clear() {
    _cells.clear();
    _oversized.clear();
    _stamp = const [];
    _token = 0;
    _length = 0;
  }

  /// Indexes every box in `[0, [length])`, reading the bounds through
  /// [boundsAt] as `(minLat, maxLat, minLon, maxLon)`.
  void build(
    int length,
    (double, double, double, double) Function(int) boundsAt,
  ) {
    clear();
    _length = length;
    _stamp = List<int>.filled(length, 0);
    for (var i = 0; i < length; i++) {
      final (minLat, maxLat, minLon, maxLon) = boundsAt(i);
      final minLatCell = (minLat / cellDeg).floor();
      final maxLatCell = (maxLat / cellDeg).floor();
      final minLonCell = (minLon / cellDeg).floor();
      final maxLonCell = (maxLon / cellDeg).floor();
      final span =
          (maxLatCell - minLatCell + 1) * (maxLonCell - minLonCell + 1);
      if (span > maxCellsPerEntry) {
        _oversized.add(i);
        continue;
      }
      for (var latCell = minLatCell; latCell <= maxLatCell; latCell++) {
        for (var lonCell = minLonCell; lonCell <= maxLonCell; lonCell++) {
          (_cells[_key(latCell, lonCell)] ??= <int>[]).add(i);
        }
      }
    }
  }

  /// Indices of every box whose bucket lies within [radius] cells of
  /// ([lat], [lon]), plus all oversized boxes.
  ///
  /// The result is unordered and may be smaller or larger than the true
  /// neighbourhood; callers apply their own exact test. Indices are deduplicated
  /// across the query footprint.
  List<int> query(double lat, double lon, int radius) {
    final out = <int>[];
    if (_length == 0) return out;
    if (_stamp.length != _length) _stamp = List<int>.filled(_length, 0);
    _token++;
    final centreLat = (lat / cellDeg).floor();
    final centreLon = (lon / cellDeg).floor();
    for (var dLat = -radius; dLat <= radius; dLat++) {
      for (var dLon = -radius; dLon <= radius; dLon++) {
        final bucket = _cells[_key(centreLat + dLat, centreLon + dLon)];
        if (bucket == null) continue;
        for (final index in bucket) {
          if (_stamp[index] == _token) continue;
          _stamp[index] = _token;
          out.add(index);
        }
      }
    }
    for (final index in _oversized) {
      if (_stamp[index] == _token) continue;
      _stamp[index] = _token;
      out.add(index);
    }
    return out;
  }

  static int _key(int latCell, int lonCell) =>
      (latCell + 512) * 4096 + (lonCell + 1024);
}
