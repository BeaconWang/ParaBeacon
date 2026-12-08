import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../airspace_editor_store.dart';
import '../airspace_index.dart' as geo;
import '../airspace_store.dart';

/// Category of an airspace volume, normalised across every source the app can
/// load (the OpenAir file, the pilot's editor library, and SeeYou `.cub`).
///
/// The [code] mirrors the OpenAir `AC` token so it can be shown verbatim in the
/// alert banner/details without a per-language lookup, and so an airspace keeps
/// its identity when round-tripped through the text format.
enum AirspaceZoneCategory {
  prohibited('P'),
  restricted('R'),
  danger('D'),
  gunnery('Q'),
  ctr('CTR'),
  tma('TMA'),
  gliding('G'),
  other('');

  const AirspaceZoneCategory(this.code);

  /// OpenAir class token.
  final String code;

  /// Whether entering this volume is normally a legal/regulatory problem.
  bool get isHostile =>
      this == AirspaceZoneCategory.prohibited ||
      this == AirspaceZoneCategory.restricted ||
      this == AirspaceZoneCategory.gunnery;

  /// Whether the volume is normally a *periodically* active one (firing
  /// ranges, parachute drops, glider sectors), which the map paints in yellow
  /// unless an alert is active.
  bool get isPeriodic => this == AirspaceZoneCategory.danger ||
      this == AirspaceZoneCategory.gunnery ||
      this == AirspaceZoneCategory.gliding;

  /// Higher is more urgent. Used only to break ties between volumes that are
  /// equally close, so a restricted area outranks a gliding sector.
  int get priority => switch (this) {
    AirspaceZoneCategory.prohibited => 8,
    AirspaceZoneCategory.restricted => 7,
    AirspaceZoneCategory.gunnery => 6,
    AirspaceZoneCategory.danger => 5,
    AirspaceZoneCategory.ctr => 4,
    AirspaceZoneCategory.tma => 3,
    AirspaceZoneCategory.gliding => 2,
    AirspaceZoneCategory.other => 1,
  };

  static AirspaceZoneCategory fromEditorClass(AirspaceClass value) =>
      switch (value) {
        AirspaceClass.prohibited => AirspaceZoneCategory.prohibited,
        AirspaceClass.restricted => AirspaceZoneCategory.restricted,
        AirspaceClass.danger => AirspaceZoneCategory.danger,
        AirspaceClass.gunnery => AirspaceZoneCategory.gunnery,
        AirspaceClass.ctr => AirspaceZoneCategory.ctr,
        AirspaceClass.tma => AirspaceZoneCategory.tma,
        AirspaceClass.gliding => AirspaceZoneCategory.gliding,
      };
}

/// Horizontal geometry of a zone.
enum AirspaceZoneShape { polygon, circle }

/// Where a zone came from, so the alert can be restored/identified after a
/// reload and so the UI can deep-link back into the editor when possible.
enum AirspaceZoneSource { openAir, library }

/// A recurring daily activation window (SeeYou `.cub` `ACTIVE`/`HOURS`, OpenAir
/// `AA`/`AH` extensions).
///
/// Times are minutes after local midnight and the window may wrap past
/// midnight (`start > end`). A zone with no schedule is always active.
@immutable
class AirspaceSchedule {
  const AirspaceSchedule({
    required this.startMinute,
    required this.endMinute,
    this.weekdayMask = 0x7F,
  });

  /// Minutes after local midnight the volume becomes active.
  final int startMinute;

  /// Minutes after local midnight the volume becomes inactive.
  final int endMinute;

  /// Bit 0 = Monday … bit 6 = Sunday. `0x7F` means every day.
  final int weekdayMask;

  bool get wrapsMidnight => startMinute > endMinute;

  bool get isDaily => weekdayMask == 0x7F;

  /// Whether [now] (interpreted in local time) falls inside the window.
  bool isActiveAt(DateTime now) {
    final local = now.toLocal();
    final minute = local.hour * 60 + local.minute;
    final dayBit = 1 << (local.weekday - 1);
    if (wrapsMidnight) {
      // The evening part belongs to today, the morning part to yesterday's
      // activation, which is why both day bits are considered.
      if (minute >= startMinute) {
        return (weekdayMask & dayBit) != 0;
      }
      final yesterdayBit = 1 << ((local.weekday - 2 + 7) % 7);
      return minute < endMinute && (weekdayMask & yesterdayBit) != 0;
    }
    return minute >= startMinute &&
        minute < endMinute &&
        (weekdayMask & dayBit) != 0;
  }

  /// `08:00–17:30`, used in the details sheet.
  String get label {
    String format(int minuteOfDay) {
      final h = (minuteOfDay ~/ 60) % 24;
      final m = minuteOfDay % 60;
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
    }

    return '${format(startMinute)}–${format(endMinute)}';
  }

  Map<String, Object?> toJson() => {
    'start': startMinute,
    'end': endMinute,
    'days': weekdayMask,
  };

  static AirspaceSchedule? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final start = raw['start'];
    final end = raw['end'];
    final days = raw['days'];
    if (start is! num || end is! num) return null;
    final startMinute = start.toInt();
    final endMinute = end.toInt();
    if (startMinute < 0 || startMinute > 1439) return null;
    if (endMinute < 0 || endMinute > 1439) return null;
    final mask = days is num ? days.toInt() & 0x7F : 0x7F;
    return AirspaceSchedule(
      startMinute: startMinute,
      endMinute: endMinute,
      weekdayMask: mask == 0 ? 0x7F : mask,
    );
  }
}

/// An airspace volume as consumed by the alert engine.
///
/// This is a normalised projection of the app's two airspace models
/// ([Airspace] from the OpenAir file and [AirspaceEntry] from the editor
/// library) so the engine never has to know which store a volume came from.
/// Altitudes are metres MSL; `null` floor means surface, `null` ceiling means
/// unlimited (`UNL`).
@immutable
class AirspaceZone {
  AirspaceZone({
    required this.id,
    required this.name,
    required this.category,
    required this.shape,
    required this.source,
    List<List<double>> polygon = const [],
    this.centerLat,
    this.centerLon,
    this.radiusM,
    this.floorM,
    this.ceilingM,
    this.active = true,
    this.note = '',
    this.frequency = '',
    this.schedule,
  }) : polygon = List<List<double>>.unmodifiable(polygon),
       bounds = _boundsFor(
         polygon: polygon,
         centerLat: centerLat,
         centerLon: centerLon,
         radiusM: radiusM,
       );

  /// Stable identifier used by snooze/dismiss bookkeeping.
  final String id;
  final String name;
  final AirspaceZoneCategory category;
  final AirspaceZoneShape shape;
  final AirspaceZoneSource source;

  /// Ring vertices as `[lat, lon]`; empty for circles.
  final List<List<double>> polygon;

  /// Circle centre and radius; null/0 for polygons.
  final double? centerLat;
  final double? centerLon;
  final double? radiusM;

  /// Lower/upper band limit in metres MSL; `null` = surface / unlimited.
  final double? floorM;
  final double? ceilingM;

  /// Whether the pilot enabled the volume (library entries can be disabled).
  final bool active;

  final String note;
  final String frequency;
  final AirspaceSchedule? schedule;

  /// Precomputed `(minLat, maxLat, minLon, maxLon)`.
  final (double, double, double, double) bounds;

  double get minLat => bounds.$1;
  double get maxLat => bounds.$2;
  double get minLon => bounds.$3;
  double get maxLon => bounds.$4;

  bool get isCircle => shape == AirspaceZoneShape.circle;

  /// True when the ceiling is `UNL`.
  bool get hasUnlimitedCeiling => ceilingM == null;

  /// True when the floor is surface/ground.
  bool get isSurfaceFloor => floorM == null;

  /// Whether the volume is usable at [now]: enabled and inside its schedule.
  bool isActiveAt(DateTime now) =>
      active && (schedule?.isActiveAt(now) ?? true);

  /// Cheap lower-bound distance (metres) to this volume's bounding box; 0 when
  /// the position is inside the box. Same ranking metric the map uses.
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

  /// Whether [altMslM] falls inside the vertical band.
  bool containsAltitude(double altMslM) {
    if (floorM != null && altMslM < floorM!) return false;
    if (ceilingM != null && altMslM > ceilingM!) return false;
    return true;
  }

  /// Vertical relation of [altMslM] to the band.
  AirspaceVerticalRelation verticalRelation(double altMslM) {
    if (floorM != null && altMslM < floorM!) {
      return AirspaceVerticalRelation.belowFloor;
    }
    if (ceilingM != null && altMslM > ceilingM!) {
      return AirspaceVerticalRelation.aboveCeiling;
    }
    return AirspaceVerticalRelation.within;
  }

  /// Vertical clearance in metres to the nearest band edge; 0 when within.
  double verticalClearanceM(double altMslM) {
    if (floorM != null && altMslM < floorM!) return floorM! - altMslM;
    if (ceilingM != null && altMslM > ceilingM!) return altMslM - ceilingM!;
    return 0;
  }

  static (double, double, double, double) _boundsFor({
    required List<List<double>> polygon,
    required double? centerLat,
    required double? centerLon,
    required double? radiusM,
  }) {
    if (centerLat != null && centerLon != null && (radiusM ?? 0) > 0) {
      final latSpan = radiusM! / geo.kMetersPerDegLat;
      final metresPerLon = geo.metersPerDegLon(centerLat).abs();
      final lonSpan = radiusM / (metresPerLon < 1 ? 1 : metresPerLon);
      return (
        centerLat - latSpan,
        centerLat + latSpan,
        centerLon - lonSpan,
        centerLon + lonSpan,
      );
    }
    var minLat = double.infinity;
    var maxLat = double.negativeInfinity;
    var minLon = double.infinity;
    var maxLon = double.negativeInfinity;
    for (final point in polygon) {
      if (point.length < 2) continue;
      final lat = point[0];
      final lon = point[1];
      if (lat < minLat) minLat = lat;
      if (lat > maxLat) maxLat = lat;
      if (lon < minLon) minLon = lon;
      if (lon > maxLon) maxLon = lon;
    }
    if (minLat > maxLat) return (0, 0, 0, 0);
    return (minLat, maxLat, minLon, maxLon);
  }

  /// Projects an OpenAir volume onto the alert model.
  ///
  /// `Airspace` does not retain its `AC` token, only a severity, so the
  /// category is derived conservatively: the boldest classes become
  /// [AirspaceZoneCategory.restricted] (red) rather than being downgraded.
  factory AirspaceZone.fromAirspace(Airspace airspace, {int? index}) {
    final category = switch (airspace.severity) {
      AirspaceSeverity.high => AirspaceZoneCategory.restricted,
      AirspaceSeverity.medium => AirspaceZoneCategory.ctr,
      AirspaceSeverity.low => AirspaceZoneCategory.other,
    };
    return AirspaceZone(
      id: openAirZoneId(airspace, index: index),
      name: airspace.name,
      category: category,
      shape: AirspaceZoneShape.polygon,
      source: AirspaceZoneSource.openAir,
      polygon: airspace.polygon,
      floorM: airspace.floorM,
      ceilingM: airspace.ceilingM,
    );
  }

  /// Projects an editor-library volume onto the alert model.
  factory AirspaceZone.fromEntry(AirspaceEntry entry) {
    return AirspaceZone(
      id: libraryZoneId(entry.id),
      name: entry.name,
      category: AirspaceZoneCategory.fromEditorClass(entry.airspaceClass),
      shape: entry.isCircle
          ? AirspaceZoneShape.circle
          : AirspaceZoneShape.polygon,
      source: AirspaceZoneSource.library,
      polygon: entry.isCircle
          ? const []
          : [for (final point in entry.points) [point.latitude, point.longitude]],
      centerLat: entry.center?.latitude,
      centerLon: entry.center?.longitude,
      radiusM: entry.isCircle ? entry.radiusKm * 1000 : null,
      floorM: entry.floorRef.hasValue ? entry.floorM : null,
      ceilingM: entry.ceilingRef == AirspaceAltitudeRef.unlimited
          ? null
          : entry.ceilingM,
      active: entry.active,
      note: entry.note,
      frequency: entry.frequency,
    );
  }

  /// Stable id for an OpenAir volume. `Airspace` has no id of its own, so the
  /// name plus the rounded bounding box is used: it survives a reload of the
  /// same file and still distinguishes two same-named sectors.
  static String openAirZoneId(Airspace airspace, {int? index}) {
    final lat = airspace.minLat.toStringAsFixed(4);
    final lon = airspace.minLon.toStringAsFixed(4);
    return 'openair:${airspace.name}|$lat|$lon${index == null ? '' : '|$index'}';
  }

  /// Stable id for a library volume.
  static String libraryZoneId(String entryId) => 'library:$entryId';

  @override
  String toString() =>
      'AirspaceZone($id, ${category.code}, floor=$floorM, ceiling=$ceilingM)';
}

/// Where the aircraft sits relative to an airspace vertical band.
enum AirspaceVerticalRelation {
  /// Inside the band.
  within,

  /// Below the floor.
  belowFloor,

  /// Above the ceiling.
  aboveCeiling,
}

/// Formats a band limit for display; `null` means surface/unlimited.
String formatBandLimitM(double? metres, {required bool feet, String? unit}) {
  if (metres == null) return '';
  if (feet) {
    final value = (metres * 3.280839895).round();
    return '$value ${unit ?? 'ft'}';
  }
  return '${(metres).round()} ${unit ?? 'm'}';
}

/// Smallest angle between two bearings in degrees (0..180).
double bearingDifferenceDegrees(double a, double b) {
  final difference = (a - b).abs() % 360.0;
  return difference > 180 ? 360 - difference : difference;
}

/// Compass bearing from one position to another, in degrees.
double bearingDegrees(
  double fromLat,
  double fromLon,
  double toLat,
  double toLon,
) {
  double radians(double degrees) => degrees * math.pi / 180.0;
  final dLon = radians(toLon - fromLon);
  final y = math.sin(dLon) * math.cos(radians(toLat));
  final x =
      math.cos(radians(fromLat)) * math.sin(radians(toLat)) -
      math.sin(radians(fromLat)) *
          math.cos(radians(toLat)) *
          math.cos(dLon);
  return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
}
