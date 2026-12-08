import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'airspace_index.dart' as geo;

/// Severity tiers used to prioritise which airspaces are drawn and how boldly.
enum AirspaceSeverity {
  /// Class A/B/C/D/Prohibited/Restricted/Danger — always relevant.
  high,

  /// Class E/TMZ/RMZ and similar — moderate.
  medium,

  /// Class G / info / gliding sectors — low.
  low,
}

/// An immutable airspace volume: a horizontal polygon plus a vertical band.
///
/// Altitudes are stored in meters MSL. `null` floor/ceiling means
/// "ground"/"unlimited" respectively.
///
/// Each airspace also carries a precomputed horizontal bounding box
/// (`minLat`/`maxLat`/`minLon`/`maxLon`) derived from its polygon — XCTrack
/// keeps the same SW/NE corner box per airspace. The box lets the Map control
/// cheaply measure each airspace's **size** ([widthM]/[heightM]/[diagonalM])
/// and compute a fast representative distance for the "nearest N" selection
/// without walking every polygon edge.
@immutable
class Airspace {
  /// Builds an airspace and derives its bounding box from [polygon].
  factory Airspace({
    required String name,
    required List<List<double>> polygon,
    required AirspaceSeverity severity,
    double? floorM,
    double? ceilingM,
  }) {
    var minLat = double.infinity;
    var maxLat = double.negativeInfinity;
    var minLon = double.infinity;
    var maxLon = double.negativeInfinity;
    for (final pt in polygon) {
      if (pt.length < 2) continue;
      final lat = pt[0];
      final lon = pt[1];
      if (lat < minLat) minLat = lat;
      if (lat > maxLat) maxLat = lat;
      if (lon < minLon) minLon = lon;
      if (lon > maxLon) maxLon = lon;
    }
    // Degenerate (no usable points): collapse the box to the origin so the
    // size/distance helpers stay finite rather than propagating infinities.
    if (minLat > maxLat) {
      minLat = maxLat = minLon = maxLon = 0;
    }
    return Airspace._(
      name: name,
      polygon: polygon,
      severity: severity,
      floorM: floorM,
      ceilingM: ceilingM,
      minLat: minLat,
      maxLat: maxLat,
      minLon: minLon,
      maxLon: maxLon,
    );
  }

  const Airspace._({
    required this.name,
    required this.polygon,
    required this.severity,
    required this.minLat,
    required this.maxLat,
    required this.minLon,
    required this.maxLon,
    this.floorM,
    this.ceilingM,
  });

  final String name;

  /// Boundary points as `[lat, lon]` pairs (WGS-84), at least 3 for a polygon.
  final List<List<double>> polygon;

  final AirspaceSeverity severity;

  /// Lower / upper altitude bounds in meters MSL (null = ground / unlimited).
  final double? floorM;
  final double? ceilingM;

  /// Horizontal bounding box corners (WGS-84), derived from [polygon].
  final double minLat;
  final double maxLat;
  final double minLon;
  final double maxLon;

  double get centerLat => (minLat + maxLat) / 2;
  double get centerLon => (minLon + maxLon) / 2;

  /// East-west extent of the bounding box in meters at its own latitude.
  double get widthM =>
      (maxLon - minLon) * 111320.0 * math.cos(centerLat * math.pi / 180.0);

  /// North-south extent of the bounding box in meters.
  double get heightM => (maxLat - minLat) * 111320.0;

  /// Diagonal size of the bounding box in meters — a single scalar describing
  /// how large the airspace is on the map.
  double get diagonalM => math.sqrt(widthM * widthM + heightM * heightM);

  /// Cheap lower-bound distance (meters) from a position to this airspace's
  /// bounding box; 0 when the position is inside the box.
  ///
  /// Used to rank volumes without walking their polygons, so selecting the
  /// "nearest N" of a multi-thousand-volume dataset stays cheap.
  double boundingBoxDistanceM(double lat, double lon, {double? mPerDegLon}) =>
      geo.boundingBoxDistanceM(
        lat,
        lon,
        minLat: minLat,
        maxLat: maxLat,
        minLon: minLon,
        maxLon: maxLon,
        mPerDegLon: mPerDegLon,
      );

  /// Whether [altMslM] falls inside this airspace's vertical band.
  bool containsAltitude(double altMslM) {
    if (floorM != null && altMslM < floorM!) return false;
    if (ceilingM != null && altMslM > ceilingM!) return false;
    return true;
  }
}

/// The proximity of the aircraft to a single [airspace] at the current fix.
@immutable
class AirspaceProximity {
  const AirspaceProximity({
    required this.airspace,
    required this.horizontalM,
    required this.verticalM,
    required this.inside,
  });

  final Airspace airspace;

  /// Horizontal distance to the polygon boundary (0 when inside), meters.
  final double horizontalM;

  /// Vertical distance to the nearest band edge (0 when within band), meters.
  final double verticalM;

  /// True when the aircraft is inside the polygon *and* within the band.
  final bool inside;
}

/// Loads and holds airspace volumes for the Map control (singleton).
///
/// Data-driven and empty-safe: the current project ships no bundled airspace,
/// so by default the store is empty and the Map control's airspace layer simply
/// renders nothing. Pilots can drop an OpenAir file at
/// `<app-documents>/airspace/airspace.txt` (or call [loadOpenAirString]) to
/// populate it. A minimal OpenAir subset (`AC`/`AN`/`AL`/`AH`/`DP`) is parsed.
///
/// The store also computes [proximityStream]: on each [updatePosition] it
/// derives per-airspace horizontal/vertical distance so the Map control can
/// colour boundaries (inside = red, near = orange, far = grey).
///
/// ## Scaling to national datasets
///
/// A full OpenAir dataset holds thousands of volumes, so nothing here walks
/// every polygon on every frame/sample:
///
/// * a uniform lat/lon grid ([geo.BoundingBoxGrid]) keeps the exact
///   vertex-by-vertex distance to the *local* neighbourhood only — everything
///   else is ranked by a cheap bounding-box distance;
/// * [nearest] is memoised per requested count until the position or the
///   dataset changes;
/// * [proximityStream] only carries volumes near the aircraft, which is all the
///   map can draw anyway.
class AirspaceStore extends ChangeNotifier {
  AirspaceStore._();
  static final AirspaceStore instance = AirspaceStore._();

  /// Bucket size of the spatial index (0.25° ≈ 28 km).
  static const double _cellDeg = 0.25;

  /// Exact-distance candidates to aim for, so sparse areas still get real
  /// polygon distances around the aircraft. Matches the map's maximum draw
  /// count (60) with slack, so every volume it plots has a proximity colour.
  static const int _minCandidates = 64;

  /// Maximum bucket radius to expand to while collecting candidates
  /// (8 cells ≈ 2° ≈ 220 km).
  static const int _maxQueryRadius = 8;

  /// Hard ceiling on vertex-by-vertex distance computations per fix, so even a
  /// dataset with hundreds of volumes packed into one bucket stays cheap.
  static const int _maxExactCandidates = 256;

  final List<Airspace> _all = [];
  UnmodifiableListView<Airspace>? _allView;

  /// Every loaded volume, as a live read-only view. A defensive copy per call
  /// would be far too expensive to build on every map frame.
  List<Airspace> get all => _allView ??= UnmodifiableListView<Airspace>(_all);

  bool get isEmpty => _all.isEmpty;

  /// Bumped whenever the dataset is replaced.
  int get revision => _revision;
  int _revision = 0;

  /// Bumped on every accepted position change. Monotonic, so the map can use
  /// it in a cheap repaint signature.
  int get positionToken => _positionToken;
  int _positionToken = 0;

  /// Spatial index over the volumes' bounding boxes.
  final geo.BoundingBoxGrid _grid = geo.BoundingBoxGrid(cellDeg: _cellDeg);

  /// Per-volume ranking metric, in metres: the exact polygon distance for the
  /// volumes listed in [_nearIndices], the bounding-box lower bound otherwise.
  /// Mixing the two is safe — an exact distance is never larger than its box
  /// bound, and the nearest volumes are the ones that get the exact value.
  List<double> _metric = const [];

  /// Indices with an exact distance, closest first.
  final List<int> _nearIndices = [];

  /// Memoised [nearest] results, keyed by the requested count.
  final Map<int, List<Airspace>> _nearestCache = {};

  /// Returns up to [maxCount] airspaces nearest to the last known position,
  /// sorted by closeness (penetrating / closest first).
  ///
  /// This is the selection the Map control draws: rather than an arbitrary
  /// slice of the file, it plots the *nearest N* airspaces so the ones the
  /// pilot is actually approaching are always visible even when the dataset
  /// holds thousands of volumes.
  ///
  /// The result is cached until the position or the dataset changes, so the
  /// map can ask for it on every rebuild without paying for a sort each time.
  List<Airspace> nearest(int maxCount) {
    if (maxCount <= 0 || _all.isEmpty) return const [];
    final count = math.min(maxCount, _all.length);
    if (_metric.length != _all.length) {
      // No position known yet: keep load order so the layer is never silently
      // empty.
      return List<Airspace>.unmodifiable(_all.take(count));
    }
    final cached = _nearestCache[count];
    if (cached != null) return cached;
    final order = geo.selectNearestIndices(
      length: _all.length,
      count: count,
      metric: (index) => _metric[index],
    );
    final result = List<Airspace>.unmodifiable([
      for (final index in order) _all[index],
    ]);
    _nearestCache[count] = result;
    return result;
  }

  final StreamController<List<AirspaceProximity>> _proximity =
      StreamController<List<AirspaceProximity>>.broadcast();
  Stream<List<AirspaceProximity>> get proximityStream => _proximity.stream;

  List<AirspaceProximity> _lastProximity = const [];
  List<AirspaceProximity> get lastProximity => _lastProximity;

  double? _lastPositionLat;
  double? _lastPositionLon;

  bool _loaded = false;

  /// Loads airspace from `<app-documents>/airspace/airspace.txt` if present.
  /// Idempotent and best-effort — a missing file just leaves the store empty.
  Future<void> warmup() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final docs = await getApplicationDocumentsDirectory();
      final f = File(p.join(docs.path, 'airspace', 'airspace.txt'));
      if (await f.exists()) {
        loadOpenAirString(await f.readAsString());
      }
    } catch (_) {
      // Ignore: keep the store empty.
    }
  }

  /// Replaces the current airspaces with the ones parsed from an OpenAir
  /// [content] string. Notifies listeners on success.
  void loadOpenAirString(String content) {
    final parsed = _parseOpenAir(content);
    _all
      ..clear()
      ..addAll(parsed);
    _revision++;
    _resetPositionState();
    _grid.build(_all.length, (index) {
      final a = _all[index];
      return (a.minLat, a.maxLat, a.minLon, a.maxLon);
    });
    notifyListeners();
  }

  /// Drops everything derived from the previous fix (distances, ranking).
  void _resetPositionState() {
    _lastPositionLat = null;
    _lastPositionLon = null;
    _metric = const [];
    _nearIndices.clear();
    _nearestCache.clear();
  }

  /// Recomputes proximity around ([lat], [lon]) at altitude [altMslM] and emits
  /// it.
  ///
  /// Only volumes in the aircraft's neighbourhood are walked vertex-by-vertex;
  /// the rest of the dataset is ranked by its bounding box. That keeps the cost
  /// of a position sample proportional to the *local* traffic, not to the size
  /// of the OpenAir file.
  void updatePosition(double lat, double lon, double altMslM) {
    if (_all.isEmpty) {
      if (_lastProximity.isNotEmpty) {
        _lastProximity = const [];
        _proximity.add(_lastProximity);
      }
      _resetPositionState();
      return;
    }

    if (_lastPositionLat != lat ||
        _lastPositionLon != lon ||
        _metric.length != _all.length) {
      _lastPositionLat = lat;
      _lastPositionLon = lon;
      _recomputeDistances(lat, lon);
      _positionToken++;
      _nearestCache.clear();
    }

    final out = <AirspaceProximity>[];
    for (final index in _nearIndices) {
      final a = _all[index];
      final horiz = _metric[index];
      final insideHoriz = horiz <= 0;
      final withinBand = a.containsAltitude(altMslM);
      double vert;
      if (withinBand) {
        vert = 0;
      } else if (a.floorM != null && altMslM < a.floorM!) {
        vert = a.floorM! - altMslM;
      } else if (a.ceilingM != null && altMslM > a.ceilingM!) {
        vert = altMslM - a.ceilingM!;
      } else {
        vert = 0;
      }
      out.add(
        AirspaceProximity(
          airspace: a,
          horizontalM: insideHoriz ? 0 : horiz,
          verticalM: vert,
          inside: insideHoriz && withinBand,
        ),
      );
    }

    var unchanged = out.length == _lastProximity.length;
    for (var i = 0; unchanged && i < out.length; i++) {
      final next = out[i];
      final previous = _lastProximity[i];
      unchanged =
          identical(next.airspace, previous.airspace) &&
          next.horizontalM == previous.horizontalM &&
          next.verticalM == previous.verticalM &&
          next.inside == previous.inside;
    }
    if (unchanged) return;
    _lastProximity = out;
    _proximity.add(out);
  }

  /// Rebuilds [_metric] for a new fix: a cheap bounding-box distance for every
  /// volume plus the exact polygon distance for the local neighbourhood.
  void _recomputeDistances(double lat, double lon) {
    final count = _all.length;
    final metric = List<double>.filled(count, double.infinity);
    final lonScale = geo.metersPerDegLon(lat);
    for (var i = 0; i < count; i++) {
      metric[i] = _all[i].boundingBoxDistanceM(lat, lon, mPerDegLon: lonScale);
    }

    // Grow the search footprint until enough volumes are around us — a sparse
    // dataset needs a wider net, a dense one is satisfied by the first ring.
    var radius = 1;
    List<int> candidates;
    while (true) {
      candidates = _grid.query(lat, lon, radius);
      if (candidates.length >= _minCandidates ||
          candidates.length >= count ||
          radius >= _maxQueryRadius) {
        break;
      }
      radius *= 2;
    }

    // Dense airspace (a big CTR cluster) can put far more volumes than we need
    // in one footprint; walking the closest ones keeps the cost bounded.
    var exact = candidates;
    if (exact.length > _maxExactCandidates) {
      exact = List<int>.of(candidates)
        ..sort((a, b) => metric[a].compareTo(metric[b]));
      exact = exact.sublist(0, _maxExactCandidates);
    }

    _nearIndices.clear();
    for (final index in exact) {
      final polygon = _all[index].polygon;
      if (polygon.length < 3) continue;
      metric[index] = _distanceToPolygonM(lat, lon, polygon);
      _nearIndices.add(index);
    }
    _nearIndices.sort((a, b) => metric[a].compareTo(metric[b]));
    _metric = metric;
  }

  @override
  void dispose() {
    _proximity.close();
    super.dispose();
  }

  // ── OpenAir parsing (minimal subset) ──────────────────────────────────────
  //
  // Supported records: AC (class), AN (name), AL (floor), AH (ceiling),
  // DP (polygon point "lat lon" in DD:MM:SS N/E). Arc/circle records (V/DC/DB)
  // are ignored — such airspaces simply come out as their listed DP points.
  static List<Airspace> _parseOpenAir(String content) {
    final out = <Airspace>[];
    String? name;
    String klass = '';
    double? floor;
    double? ceil;
    var poly = <List<double>>[];

    void flush() {
      if (poly.length >= 3) {
        out.add(
          Airspace(
            name: name ?? klass,
            polygon: poly,
            severity: _severityForClass(klass),
            floorM: floor,
            ceilingM: ceil,
          ),
        );
      }
      name = null;
      klass = '';
      floor = null;
      ceil = null;
      poly = <List<double>>[];
    }

    for (final rawLine in content.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('*') || line.startsWith('#')) {
        continue;
      }
      final sp = line.indexOf(' ');
      final tag = sp < 0 ? line : line.substring(0, sp);
      final rest = sp < 0 ? '' : line.substring(sp + 1).trim();
      switch (tag.toUpperCase()) {
        case 'AC':
          // A new AC starts a new airspace block.
          if (poly.isNotEmpty || name != null) flush();
          klass = rest;
          break;
        case 'AN':
          name = rest;
          break;
        case 'AL':
          floor = _parseAltitudeM(rest);
          break;
        case 'AH':
          ceil = _parseAltitudeM(rest);
          break;
        case 'DP':
          final pt = _parseCoord(rest);
          if (pt != null) poly.add(pt);
          break;
        default:
          break; // V / DC / DB / DA / SP / SB ... ignored
      }
    }
    flush();
    return out;
  }

  static AirspaceSeverity _severityForClass(String klass) {
    final k = klass.toUpperCase();
    if (k.startsWith('A') ||
        k.startsWith('B') ||
        k.startsWith('C') ||
        k.startsWith('D') ||
        k.contains('P') || // Prohibited
        k.contains('R') || // Restricted
        k.contains('Q') || // Danger
        k.contains('CTR')) {
      return AirspaceSeverity.high;
    }
    if (k.startsWith('E') || k.contains('TMZ') || k.contains('RMZ')) {
      return AirspaceSeverity.medium;
    }
    return AirspaceSeverity.low;
  }

  /// Compiled once: a national dataset has ~10^5 `DP` lines, so building a
  /// RegExp per line would dominate the load time.
  static final RegExp _flightLevelPattern = RegExp(r'FL\s*(\d+)');
  static final RegExp _numberPattern = RegExp(r'(\d+(?:\.\d+)?)');
  static final RegExp _coordinatePattern = RegExp(
    r'([\d:.]+)\s*([NS])\s+([\d:.]+)\s*([EW])',
    caseSensitive: false,
  );

  /// Parses an OpenAir altitude token, e.g. `2500 MSL`, `FL65`, `1000 AGL`,
  /// `GND`, `UNL`/`UNLIM`. AGL is treated as MSL here (no DEM in this project).
  static double? _parseAltitudeM(String s) {
    final u = s.toUpperCase().trim();
    if (u.isEmpty || u == 'GND' || u == 'SFC' || u == '0') return null;
    if (u.startsWith('UNL')) return null;
    final fl = _flightLevelPattern.firstMatch(u);
    if (fl != null) {
      final hundredsFt = int.parse(fl.group(1)!) * 100;
      return hundredsFt * 0.3048;
    }
    final num = _numberPattern.firstMatch(u);
    if (num == null) return null;
    final v = double.parse(num.group(1)!);
    // Bare numbers in OpenAir are feet unless "M" is present.
    if (u.contains('M') && !u.contains('MSL') && !u.contains('AMSL')) {
      return v; // explicit meters
    }
    return v * 0.3048; // feet -> meters
  }

  /// Parses `DD:MM:SS N DDD:MM:SS E` (or decimal) → `[lat, lon]`.
  static List<double>? _parseCoord(String s) {
    final m = _coordinatePattern.firstMatch(s);
    if (m == null) return null;
    final lat = _dms(m.group(1)!) * (m.group(2)!.toUpperCase() == 'S' ? -1 : 1);
    final lon = _dms(m.group(3)!) * (m.group(4)!.toUpperCase() == 'W' ? -1 : 1);
    return [lat, lon];
  }

  static double _dms(String token) {
    final parts = token.split(':');
    if (parts.length == 1) return double.tryParse(parts[0]) ?? 0;
    final d = double.tryParse(parts[0]) ?? 0;
    final min = parts.length > 1 ? (double.tryParse(parts[1]) ?? 0) : 0;
    final sec = parts.length > 2 ? (double.tryParse(parts[2]) ?? 0) : 0;
    return d + min / 60.0 + sec / 3600.0;
  }

  // ── Geometry helpers ──────────────────────────────────────────────────────

  /// Signed-ish distance to a polygon: <= 0 when inside, else meters to the
  /// nearest edge. Uses an equirectangular local projection (fine for the
  /// small distances relevant to airspace proximity).
  static double _distanceToPolygonM(
    double lat,
    double lon,
    List<List<double>> poly,
  ) {
    if (_pointInPolygon(lat, lon, poly)) return 0;
    var best = double.infinity;
    const mPerDegLat = 111320.0;
    final mPerDegLon = 111320.0 * math.cos(lat * math.pi / 180.0);
    double px = lon * mPerDegLon;
    double py = lat * mPerDegLat;
    for (int i = 0; i < poly.length; i++) {
      final a = poly[i];
      final b = poly[(i + 1) % poly.length];
      final ax = a[1] * mPerDegLon, ay = a[0] * mPerDegLat;
      final bx = b[1] * mPerDegLon, by = b[0] * mPerDegLat;
      final d = _segDist(px, py, ax, ay, bx, by);
      if (d < best) best = d;
    }
    return best;
  }

  static bool _pointInPolygon(double lat, double lon, List<List<double>> poly) {
    var inside = false;
    for (int i = 0, j = poly.length - 1; i < poly.length; j = i++) {
      final yi = poly[i][0], xi = poly[i][1];
      final yj = poly[j][0], xj = poly[j][1];
      final intersect =
          ((yi > lat) != (yj > lat)) &&
          (lon < (xj - xi) * (lat - yi) / ((yj - yi) + 1e-12) + xi);
      if (intersect) inside = !inside;
    }
    return inside;
  }

  static double _segDist(
    double px,
    double py,
    double ax,
    double ay,
    double bx,
    double by,
  ) {
    final dx = bx - ax, dy = by - ay;
    final len2 = dx * dx + dy * dy;
    double t = len2 == 0 ? 0 : ((px - ax) * dx + (py - ay) * dy) / len2;
    t = t.clamp(0.0, 1.0);
    final cx = ax + t * dx, cy = ay + t * dy;
    return math.sqrt((px - cx) * (px - cx) + (py - cy) * (py - cy));
  }
}
