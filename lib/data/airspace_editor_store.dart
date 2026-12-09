import 'dart:collection';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'airspace_index.dart' as geo;

/// Airspace category as used by the in-app airspace editor.
///
/// The single-letter [code] values follow the OpenAir `AC` subset the editor
/// imports/exports, so a library entry round-trips through the text format
/// without a separate mapping table.
enum AirspaceClass {
  ctr('CTR'),
  tma('TMA'),
  restricted('R'),
  prohibited('P'),
  danger('D'),
  gunnery('Q'),
  gliding('G');

  const AirspaceClass(this.code);

  final String code;

  /// Resolves an OpenAir class token. Unknown (but plausible) ATS classes fall
  /// back to [restricted] so an import never silently drops a volume.
  static AirspaceClass? fromCode(String raw) {
    final token = raw.trim().toUpperCase();
    if (token.isEmpty) return null;
    for (final value in values) {
      if (value.code == token) return value;
    }
    // OpenAir also uses ICAO classes A–F for controlled airspace.
    if (token.length == 1 && 'ABCDEF'.contains(token)) {
      return AirspaceClass.restricted;
    }
    return null;
  }
}

/// Geometry kind: a closed polygon, or a circle defined by centre + radius.
enum AirspaceShape { polygon, circle }

/// Vertical datum of an altitude band limit.
enum AirspaceAltitudeRef {
  sfc('SFC'),
  gnd('GND'),
  amsl('AMSL'),
  agl('AGL'),
  flightLevel('FL'),
  unlimited('UNLIM');

  const AirspaceAltitudeRef(this.code);

  final String code;

  static AirspaceAltitudeRef? fromCode(String raw) {
    final token = raw.trim().toUpperCase();
    if (token.isEmpty) return null;
    for (final value in values) {
      if (value.code == token) return value;
    }
    return switch (token) {
      'SFC' || 'SURFACE' => AirspaceAltitudeRef.sfc,
      'GND' || 'GROUND' => AirspaceAltitudeRef.gnd,
      'ASL' || 'AMSL' || 'MSL' || 'FT' || 'M' => AirspaceAltitudeRef.amsl,
      'AGL' => AirspaceAltitudeRef.agl,
      'FL' => AirspaceAltitudeRef.flightLevel,
      'UNL' || 'UNLIM' || 'UNLIMITED' => AirspaceAltitudeRef.unlimited,
      _ => null,
    };
  }

  /// Whether the limit is defined by a numeric value.
  bool get hasValue =>
      this != AirspaceAltitudeRef.sfc &&
      this != AirspaceAltitudeRef.gnd &&
      this != AirspaceAltitudeRef.unlimited;
}

/// A WGS-84 coordinate belonging to an edited airspace.
@immutable
class AirspacePoint {
  const AirspacePoint({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;

  bool get isValid =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;

  Map<String, Object?> toJson() => {'lat': latitude, 'lon': longitude};

  static AirspacePoint? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final lat = raw['lat'];
    final lon = raw['lon'];
    if (lat is! num || lon is! num) return null;
    final point = AirspacePoint(
      latitude: lat.toDouble(),
      longitude: lon.toDouble(),
    );
    return point.isValid ? point : null;
  }

  /// Compact `lat, lon` rendering used in labels and debug output.
  String get display =>
      '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';

  @override
  bool operator ==(Object other) =>
      other is AirspacePoint &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);

  @override
  String toString() => 'AirspacePoint($display)';
}

/// One editable airspace: geometry, altitude band and descriptive metadata.
///
/// Instances are immutable; the editor replaces entries through
/// [AirspaceEditorStore] instead of mutating them in place. Altitudes are
/// always stored in metres; [floorRef]/[ceilingRef] only describe the datum
/// shown to the pilot.
@immutable
class AirspaceEntry {
  const AirspaceEntry._({
    required this.id,
    required this.name,
    required this.airspaceClass,
    required this.shape,
    required this.active,
    required this.floorRef,
    required this.floorM,
    required this.ceilingRef,
    required this.ceilingM,
    required this.frequency,
    required this.note,
    required this.points,
    required this.center,
    required this.radiusKm,
    required this.minLat,
    required this.maxLat,
    required this.minLon,
    required this.maxLon,
  });

  static const int maxNameLength = 80;
  static const int maxNoteLength = 160;
  static const int maxFrequencyLength = 24;
  static const int maxVertices = 500;

  final String id;
  final String name;
  final AirspaceClass airspaceClass;
  final AirspaceShape shape;
  final bool active;

  final AirspaceAltitudeRef floorRef;

  /// Lower band limit in metres MSL.
  final double floorM;
  final AirspaceAltitudeRef ceilingRef;

  /// Upper band limit in metres MSL.
  final double ceilingM;

  final String frequency;
  final String note;

  /// Boundary vertices for [AirspaceShape.polygon] (empty for circles).
  final List<AirspacePoint> points;

  /// Centre of a [AirspaceShape.circle] (null for polygons).
  final AirspacePoint? center;

  /// Radius of a [AirspaceShape.circle] in kilometres (0 for polygons).
  final double radiusKm;

  /// Horizontal bounding box (WGS-84), precomputed on creation.
  ///
  /// The library can hold a whole national dataset, so the map ranks and culls
  /// volumes by this box instead of walking every vertex of every entry.
  final double minLat;
  final double maxLat;
  final double minLon;
  final double maxLon;

  bool get isCircle => shape == AirspaceShape.circle;

  /// Cheap lower-bound distance (metres) from a position to this volume's
  /// bounding box; 0 when the position is inside the box.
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

  /// Bounding box of a footprint: polygon vertices, or the circle's extent.
  static (double, double, double, double) _boundsFor({
    required List<AirspacePoint> points,
    required AirspacePoint? center,
    required double radiusKm,
  }) {
    if (center != null && radiusKm > 0) {
      final latSpan = radiusKm * 1000 / geo.kMetersPerDegLat;
      final mPerDegLon = geo.metersPerDegLon(center.latitude).abs();
      final lonSpan = radiusKm * 1000 / (mPerDegLon < 1 ? 1 : mPerDegLon);
      return (
        center.latitude - latSpan,
        center.latitude + latSpan,
        center.longitude - lonSpan,
        center.longitude + lonSpan,
      );
    }
    var bounds = (
      double.infinity,
      double.negativeInfinity,
      double.infinity,
      double.negativeInfinity,
    );
    for (final point in points) {
      bounds = (
        math.min(bounds.$1, point.latitude),
        math.max(bounds.$2, point.latitude),
        math.min(bounds.$3, point.longitude),
        math.max(bounds.$4, point.longitude),
      );
    }
    if (bounds.$1 > bounds.$2) return (0, 0, 0, 0);
    return bounds;
  }

  /// Creates a validated entry, or null when the input is unusable.
  ///
  /// All persisted and imported records pass through here so a malformed
  /// SharedPreferences payload can never reach the UI.
  static AirspaceEntry? create({
    String? id,
    required String name,
    required AirspaceClass airspaceClass,
    required AirspaceShape shape,
    bool active = true,
    AirspaceAltitudeRef floorRef = AirspaceAltitudeRef.sfc,
    double floorM = 0,
    AirspaceAltitudeRef ceilingRef = AirspaceAltitudeRef.amsl,
    double ceilingM = 1500,
    String frequency = '',
    String note = '',
    List<AirspacePoint> points = const [],
    AirspacePoint? center,
    double radiusKm = 4,
  }) {
    final cleanName = _sanitize(name, maxNameLength);
    if (cleanName.isEmpty) return null;

    final safeFloor = _clampAltitude(floorM, 0);
    final safeCeiling = _clampAltitude(ceilingM, 20000);

    List<AirspacePoint> cleanPoints = const [];
    AirspacePoint? cleanCenter;
    var cleanRadius = 0.0;

    if (shape == AirspaceShape.circle) {
      if (center == null || !center.isValid) return null;
      if (!radiusKm.isFinite || radiusKm < 0.1 || radiusKm > 50) return null;
      cleanCenter = center;
      cleanRadius = radiusKm;
    } else {
      if (points.length < 3 || points.length > maxVertices) return null;
      for (final point in points) {
        if (!point.isValid) return null;
      }
      cleanPoints = List<AirspacePoint>.unmodifiable(points);
    }

    final bounds = _boundsFor(
      points: cleanPoints,
      center: cleanCenter,
      radiusKm: cleanRadius,
    );
    return AirspaceEntry._(
      id: id ?? _newId(),
      name: cleanName,
      airspaceClass: airspaceClass,
      shape: shape,
      active: active,
      floorRef: floorRef,
      floorM: safeFloor,
      ceilingRef: ceilingRef,
      ceilingM: safeCeiling,
      frequency: _sanitize(frequency, maxFrequencyLength),
      note: _sanitize(note, maxNoteLength),
      points: cleanPoints,
      center: cleanCenter,
      radiusKm: cleanRadius,
      minLat: bounds.$1,
      maxLat: bounds.$2,
      minLon: bounds.$3,
      maxLon: bounds.$4,
    );
  }

  AirspaceEntry copyWith({
    String? name,
    AirspaceClass? airspaceClass,
    bool? active,
    AirspaceAltitudeRef? floorRef,
    double? floorM,
    AirspaceAltitudeRef? ceilingRef,
    double? ceilingM,
    String? frequency,
    String? note,
    List<AirspacePoint>? points,
    AirspacePoint? center,
    double? radiusKm,
  }) {
    final nextPoints = points == null
        ? this.points
        : List<AirspacePoint>.unmodifiable(points);
    final nextCenter = center ?? this.center;
    final nextRadius = radiusKm == null
        ? this.radiusKm
        : radiusKm.clamp(0.1, 50).toDouble();
    // Metadata edits (toggling active, renaming) keep the geometry, so the
    // cached box is reused instead of re-walking the ring of every volume.
    final bounds = points != null || center != null || radiusKm != null
        ? _boundsFor(
            points: nextPoints,
            center: nextCenter,
            radiusKm: nextRadius,
          )
        : (minLat, maxLat, minLon, maxLon);
    return AirspaceEntry._(
      id: id,
      name: name == null ? this.name : _sanitize(name, maxNameLength),
      airspaceClass: airspaceClass ?? this.airspaceClass,
      shape: shape,
      active: active ?? this.active,
      floorRef: floorRef ?? this.floorRef,
      floorM: floorM == null ? this.floorM : _clampAltitude(floorM, 0),
      ceilingRef: ceilingRef ?? this.ceilingRef,
      ceilingM: ceilingM == null
          ? this.ceilingM
          : _clampAltitude(ceilingM, 20000),
      frequency: frequency == null
          ? this.frequency
          : _sanitize(frequency, maxFrequencyLength),
      note: note == null ? this.note : _sanitize(note, maxNoteLength),
      points: nextPoints,
      center: nextCenter,
      radiusKm: nextRadius,
      minLat: bounds.$1,
      maxLat: bounds.$2,
      minLon: bounds.$3,
      maxLon: bounds.$4,
    );
  }

  /// Horizontal area in square kilometres.
  double get areaKm2 =>
      isCircle ? math.pi * radiusKm * radiusKm : polygonAreaKm2(points);

  /// Boundary length in kilometres.
  double get perimeterKm {
    if (isCircle) return 2 * math.pi * radiusKm;
    final pts = points;
    if (pts.length < 2) return 0;
    var total = 0.0;
    for (var i = 0; i < pts.length; i++) {
      total += _distanceKm(pts[i], pts[(i + 1) % pts.length]);
    }
    return total;
  }

  /// Representative label anchor: polygon centroid or circle centre.
  AirspacePoint? get labelAnchor {
    if (isCircle) return center;
    if (points.isEmpty) return null;
    var lat = 0.0;
    var lon = 0.0;
    for (final point in points) {
      lat += point.latitude;
      lon += point.longitude;
    }
    return AirspacePoint(
      latitude: lat / points.length,
      longitude: lon / points.length,
    );
  }

  /// E.g. `SFC – 1800 m AMSL`, `600 m AMSL – UNLIM`.
  String altitudeBand({required bool feet}) {
    final floor = floorRef.hasValue
        ? _altitudeText(floorM, floorRef, feet)
        : floorRef.code;
    final ceiling = ceilingRef.hasValue
        ? _altitudeText(ceilingM, ceilingRef, feet)
        : ceilingRef.code;
    return '$floor – $ceiling';
  }

  /// Shorter band used on the map canvas, without the datum suffix.
  String altitudeBandCompact({required bool feet}) {
    String value(AirspaceAltitudeRef ref, double meters) {
      if (!ref.hasValue) return ref.code;
      if (ref == AirspaceAltitudeRef.flightLevel) {
        return 'FL${(meters / 30.48 / 100).round()}';
      }
      if (feet) return '${(meters * 3.28084).round()} ft';
      return '${meters.round()} m';
    }

    return '${value(floorRef, floorM)}–${value(ceilingRef, ceilingM)}';
  }

  static String _altitudeText(
    double meters,
    AirspaceAltitudeRef ref,
    bool feet,
  ) {
    if (ref == AirspaceAltitudeRef.flightLevel) {
      return 'FL${(meters / 30.48 / 100).round()}';
    }
    final value = feet
        ? '${(meters * 3.28084).round()} ft'
        : '${meters.round()} m';
    return ref == AirspaceAltitudeRef.amsl || ref == AirspaceAltitudeRef.agl
        ? '$value ${ref.code}'
        : value;
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'class': airspaceClass.code,
    'shape': shape.name,
    'active': active,
    'floorRef': floorRef.code,
    'floorM': floorM,
    'ceilingRef': ceilingRef.code,
    'ceilingM': ceilingM,
    'frequency': frequency,
    'note': note,
    if (isCircle) 'center': center?.toJson(),
    if (isCircle) 'radiusKm': radiusKm,
    if (!isCircle) 'points': [for (final point in points) point.toJson()],
  };

  /// Parses a persisted record, rejecting anything that fails validation.
  static AirspaceEntry? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['name'];
    final classCode = raw['class'];
    final shapeName = raw['shape'];
    final active = raw['active'];
    final floorRef = raw['floorRef'];
    final floorM = raw['floorM'];
    final ceilingRef = raw['ceilingRef'];
    final ceilingM = raw['ceilingM'];
    final frequency = raw['frequency'];
    final note = raw['note'];

    if (id is! String || id.isEmpty || id.length > 100) return null;
    if (name is! String || classCode is! String || shapeName is! String) {
      return null;
    }
    final airspaceClass = AirspaceClass.fromCode(classCode);
    AirspaceShape? shape;
    for (final value in AirspaceShape.values) {
      if (value.name == shapeName) {
        shape = value;
        break;
      }
    }
    if (airspaceClass == null || shape == null) return null;

    final parsedFloorRef = floorRef is String
        ? AirspaceAltitudeRef.fromCode(floorRef)
        : null;
    final parsedCeilingRef = ceilingRef is String
        ? AirspaceAltitudeRef.fromCode(ceilingRef)
        : null;
    if (parsedFloorRef == null || parsedCeilingRef == null) return null;
    if (floorM is! num || ceilingM is! num) return null;

    if (shape == AirspaceShape.circle) {
      final center = AirspacePoint.tryParse(raw['center']);
      final radius = raw['radiusKm'];
      if (center == null || radius is! num) return null;
      final entry = create(
        id: id,
        name: name,
        airspaceClass: airspaceClass,
        shape: shape,
        active: active is bool ? active : true,
        floorRef: parsedFloorRef,
        floorM: floorM.toDouble(),
        ceilingRef: parsedCeilingRef,
        ceilingM: ceilingM.toDouble(),
        frequency: frequency is String ? frequency : '',
        note: note is String ? note : '',
        center: center,
        radiusKm: radius.toDouble(),
      );
      return entry;
    }

    final rawPoints = raw['points'];
    if (rawPoints is! List) return null;
    final points = <AirspacePoint>[];
    for (final item in rawPoints) {
      final point = AirspacePoint.tryParse(item);
      if (point == null) return null;
      points.add(point);
    }
    return create(
      id: id,
      name: name,
      airspaceClass: airspaceClass,
      shape: shape,
      active: active is bool ? active : true,
      floorRef: parsedFloorRef,
      floorM: floorM.toDouble(),
      ceilingRef: parsedCeilingRef,
      ceilingM: ceilingM.toDouble(),
      frequency: frequency is String ? frequency : '',
      note: note is String ? note : '',
      points: points,
    );
  }

  /// Shoelace area of a WGS-84 ring, projected equirectangularly around the
  /// ring's own mean latitude (adequate for the small volumes plotted here).
  static double polygonAreaKm2(List<AirspacePoint> points) {
    if (points.length < 3) return 0;
    var meanLat = 0.0;
    for (final point in points) {
      meanLat += point.latitude;
    }
    meanLat /= points.length;
    final metersPerLonDeg = 111320.0 * math.cos(meanLat * math.pi / 180).abs();
    var sum = 0.0;
    for (var i = 0; i < points.length; i++) {
      final a = points[i];
      final b = points[(i + 1) % points.length];
      final ax = a.longitude * metersPerLonDeg;
      final ay = a.latitude * 111320.0;
      final bx = b.longitude * metersPerLonDeg;
      final by = b.latitude * 111320.0;
      sum += ax * by - bx * ay;
    }
    return (sum.abs() / 2) / 1000000.0;
  }

  static double _distanceKm(AirspacePoint a, AirspacePoint b) {
    const earthRadiusM = 6371008.8;
    final latA = a.latitude * math.pi / 180;
    final latB = b.latitude * math.pi / 180;
    final deltaLat = (b.latitude - a.latitude) * math.pi / 180;
    final deltaLon = (b.longitude - a.longitude) * math.pi / 180;
    final sinLat = math.sin(deltaLat / 2);
    final sinLon = math.sin(deltaLon / 2);
    final h =
        (sinLat * sinLat + math.cos(latA) * math.cos(latB) * sinLon * sinLon)
            .clamp(0.0, 1.0);
    return (earthRadiusM * 2 * math.atan2(math.sqrt(h), math.sqrt(1 - h))) /
        1000.0;
  }

  static double _clampAltitude(double value, double fallback) {
    if (!value.isFinite) return fallback;
    return value.clamp(-1000.0, 100000.0).toDouble();
  }

  static int _nextId = 0;

  static String _newId() =>
      'as-${DateTime.now().microsecondsSinceEpoch}-${_nextId++}';

  static String _sanitize(String raw, int limit) {
    final buffer = StringBuffer();
    for (final code in raw.runes) {
      if (code >= 0x20 && code != 0x7f && !(code >= 0x80 && code < 0xa0)) {
        buffer.writeCharCode(code);
      }
    }
    final clean = buffer.toString().trim();
    return clean.length > limit ? clean.substring(0, limit).trim() : clean;
  }

  @override
  bool operator ==(Object other) =>
      other is AirspaceEntry &&
      other.id == id &&
      other.name == name &&
      other.airspaceClass == airspaceClass &&
      other.shape == shape &&
      other.active == active &&
      other.floorRef == floorRef &&
      other.floorM == floorM &&
      other.ceilingRef == ceilingRef &&
      other.ceilingM == ceilingM &&
      other.frequency == frequency &&
      other.note == note &&
      other.radiusKm == radiusKm &&
      other.center == center &&
      listEquals(other.points, points);

  @override
  int get hashCode => Object.hash(
    id,
    name,
    airspaceClass,
    shape,
    active,
    floorRef,
    floorM,
    ceilingRef,
    ceilingM,
    frequency,
    note,
    radiusKm,
    center,
    Object.hashAll(points),
  );
}

/// Persists the pilot's airspace library (singleton, `SharedPreferences`
/// backed).
///
/// Storage is deliberately local-only: volumes created here are the pilot's
/// own annotations and are never published automatically. The editor exposes
/// OpenAir/GeoJSON export for sharing instead. The library has no entry cap, so
/// a whole national OpenAir dataset can be applied from ParaBeacon Server; how
/// many volumes the map *draws* is a separate, per-map setting.
class AirspaceEditorStore extends ChangeNotifier {
  AirspaceEditorStore._();

  static final AirspaceEditorStore instance = AirspaceEditorStore._();

  static const String _key = 'pb.airspaceEditor.v1';

  final List<AirspaceEntry> _entries = [];
  UnmodifiableListView<AirspaceEntry>? _view;
  bool _loaded = false;
  Future<void>? _loading;

  int _revision = 0;

  /// Bumped on every change so the map can cache what it derived from the
  /// library instead of recomputing it on each rebuild.
  int get revision => _revision;

  int _activeTotal = -1;
  int _activeTotalRevision = -1;

  /// The live read-only library view. A defensive copy per call is too costly
  /// once the library holds a whole national dataset.
  List<AirspaceEntry> get entries =>
      _view ??= UnmodifiableListView<AirspaceEntry>(_entries);

  /// Number of enabled volumes, cached per revision (the map and the dashboard
  /// card both read it on every rebuild).
  int get activeCount {
    if (_activeTotalRevision != _revision || _activeTotal < 0) {
      var total = 0;
      for (final entry in _entries) {
        if (entry.active) total++;
      }
      _activeTotal = total;
      _activeTotalRevision = _revision;
    }
    return _activeTotal;
  }

  bool get isLoaded => _loaded;

  final Map<int, List<AirspaceEntry>> _nearestCache = {};
  int _nearestCacheRevision = -1;
  int _nearestCacheLength = -1;
  double? _nearestCacheLat;
  double? _nearestCacheLon;

  /// Up to [maxCount] enabled volumes closest to ([lat], [lon]).
  ///
  /// Ranking uses the precomputed bounding box, so a library with thousands of
  /// volumes costs one cheap arithmetic pass instead of a full vertex walk.
  /// Results are memoised per count until the library or the position changes.
  List<AirspaceEntry> nearestActive(int maxCount, {double? lat, double? lon}) {
    if (maxCount <= 0 || _entries.isEmpty) return const [];
    if (_nearestCacheRevision != _revision ||
        _nearestCacheLength != _entries.length ||
        _nearestCacheLat != lat ||
        _nearestCacheLon != lon) {
      _nearestCache.clear();
      _nearestCacheRevision = _revision;
      _nearestCacheLength = _entries.length;
      _nearestCacheLat = lat;
      _nearestCacheLon = lon;
    }
    final cached = _nearestCache[maxCount];
    if (cached != null) return cached;

    final hasFix = lat != null && lon != null;
    final lonScale = hasFix ? geo.metersPerDegLon(lat) : null;
    final order = geo.selectNearestIndices(
      length: _entries.length,
      count: maxCount,
      metric: (index) {
        final entry = _entries[index];
        if (!entry.active) return double.nan;
        if (!hasFix) return index.toDouble();
        return entry.boundingBoxDistanceM(lat, lon, mPerDegLon: lonScale);
      },
    );
    final result = List<AirspaceEntry>.unmodifiable([
      for (final index in order) _entries[index],
    ]);
    _nearestCache[maxCount] = result;
    return result;
  }

  /// Marks the library as changed and drops every derived cache.
  void _touch({bool notify = true}) {
    _revision++;
    _nearestCache.clear();
    _nearestCacheRevision = _revision;
    if (notify) notifyListeners();
  }

  AirspaceEntry? entryById(String id) {
    for (final entry in _entries) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  Future<void> load() {
    if (_loaded) return Future<void>.value();
    return _loading ??= _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          final records = decoded['entries'];
          if (records is List) {
            final seen = <String>{};
            for (final record in records) {
              final entry = AirspaceEntry.tryParse(record);
              if (entry == null || !seen.add(entry.id)) continue;
              _entries.add(entry);
            }
          }
        }
      }
      if (_entries.isNotEmpty) _touch();
    } catch (_) {
      _entries.clear();
    } finally {
      _loaded = true;
      _loading = null;
    }
  }

  /// Inserts or replaces [entry].
  Future<void> upsert(AirspaceEntry entry) async {
    await load();
    final index = _entries.indexWhere((saved) => saved.id == entry.id);
    if (index < 0) {
      _entries.insert(0, entry);
    } else {
      _entries[index] = entry;
    }
    _touch();
    await _persist();
  }

  /// Replaces the whole library, keeping only valid, uniquely identified
  /// entries.
  Future<void> replaceAll(List<AirspaceEntry> entries) async {
    await load();
    final seen = <String>{};
    final next = <AirspaceEntry>[];
    for (final entry in entries) {
      if (!seen.add(entry.id)) continue;
      next.add(entry);
    }
    _entries
      ..clear()
      ..addAll(next);
    _touch();
    await _persist();
  }

  Future<void> remove(String id) async {
    await load();
    final index = _entries.indexWhere((entry) => entry.id == id);
    if (index < 0) return;
    _entries.removeAt(index);
    _touch();
    await _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode({
          'entries': [for (final entry in _entries) entry.toJson()],
        }),
      );
    } catch (_) {
      // Keep the in-memory library usable if storage is unavailable.
    }
  }
}
