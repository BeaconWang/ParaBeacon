import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../data/airspace_alert/airspace_alert_engine.dart';
import '../data/airspace_alert/airspace_alert_zone.dart';
import '../data/airspace_editor_store.dart';
import 'airspace_alert_banner.dart' show AirspaceAlertPalette;

/// Rendering helpers that put the pilot's own (editor-created) airspaces on the
/// dashboard Map control, plus the highlight for the airspace that is currently
/// triggering an alert.
///
/// Kept free of the Map control state so the conversion can be unit tested and
/// so the editor canvas and the map share one colour palette.

/// Colour used for each airspace class, shared by the editor canvas and the
/// dashboard map overlay.
Color airspaceClassColor(AirspaceClass airspaceClass) =>
    switch (airspaceClass) {
      AirspaceClass.ctr => const Color(0xFF38BDF8),
      AirspaceClass.tma => const Color(0xFF818CF8),
      AirspaceClass.restricted => const Color(0xFFEF4444),
      AirspaceClass.prohibited => const Color(0xFFF43F5E),
      AirspaceClass.danger => const Color(0xFFF59E0B),
      AirspaceClass.gunnery => const Color(0xFFFB923C),
      AirspaceClass.gliding => const Color(0xFF10B981),
    };

/// Polygon outlines for enabled, polygon-shaped editor entries.
///
/// [shift] converts a WGS-84 position to the tile provider's coordinate system
/// (GCJ-02 for Chinese sources); pass `null` when no conversion is needed.
List<Polygon> buildEditorAirspacePolygons({
  required Iterable<AirspaceEntry> entries,
  LatLng Function(LatLng point)? shift,
  int fillAlpha = 28,
  double borderStrokeWidth = 1.2,
}) {
  final polygons = <Polygon>[];
  for (final entry in entries) {
    if (!entry.active || entry.isCircle || entry.points.length < 3) continue;
    final color = airspaceClassColor(entry.airspaceClass);
    final points = <LatLng>[
      for (final point in entry.points)
        _shifted(LatLng(point.latitude, point.longitude), shift),
    ];
    polygons.add(
      Polygon(
        points: points,
        borderColor: color,
        borderStrokeWidth: borderStrokeWidth,
        color: color.withAlpha(fillAlpha),
      ),
    );
  }
  return polygons;
}

/// Circles for enabled, circular editor entries. Radius is kept in metres so it
/// stays correct regardless of zoom or coordinate shift.
List<CircleMarker> buildEditorAirspaceCircles({
  required Iterable<AirspaceEntry> entries,
  LatLng Function(LatLng point)? shift,
  int fillAlpha = 28,
  double borderStrokeWidth = 1.2,
}) {
  final circles = <CircleMarker>[];
  for (final entry in entries) {
    if (!entry.active || !entry.isCircle) continue;
    final center = entry.center;
    if (center == null || entry.radiusKm <= 0) continue;
    final color = airspaceClassColor(entry.airspaceClass);
    circles.add(
      CircleMarker(
        point: _shifted(LatLng(center.latitude, center.longitude), shift),
        radius: entry.radiusKm * 1000,
        useRadiusInMeter: true,
        color: color.withAlpha(fillAlpha),
        borderColor: color,
        borderStrokeWidth: borderStrokeWidth,
      ),
    );
  }
  return circles;
}

LatLng _shifted(LatLng point, LatLng Function(LatLng point)? shift) =>
    shift == null ? point : shift(point);

// ── Alert highlight ─────────────────────────────────────────────────────────

/// Bold polygons for the volume that currently triggers an airspace alert.
///
/// The highlight is drawn *on top of* the regular airspace layer so the pilot
/// sees which boundary the banner is talking about, even in a dense CTR
/// cluster. Only the triggered volume is highlighted — the rest keep their
/// class palette (blue controlled, red restricted/prohibited, amber/yellow
/// periodic).
List<Polygon> buildAirspaceAlertPolygons({
  required AirspaceZone? zone,
  required AirspaceAlertTier tier,
  LatLng Function(LatLng point)? shift,
  int fillAlpha = 46,
  double borderStrokeWidth = 3,
}) {
  if (zone == null || !tier.isAlert || zone.isCircle) return const [];
  if (zone.polygon.length < 3) return const [];
  final color = AirspaceAlertPalette.mapFill(tier);
  return [
    Polygon(
      points: [
        for (final point in zone.polygon)
          _shifted(LatLng(point[0], point[1]), shift),
      ],
      borderColor: color,
      borderStrokeWidth: borderStrokeWidth,
      color: color.withAlpha(fillAlpha),
    ),
  ];
}

/// Bold circle for a circular volume that currently triggers an alert.
List<CircleMarker> buildAirspaceAlertCircles({
  required AirspaceZone? zone,
  required AirspaceAlertTier tier,
  LatLng Function(LatLng point)? shift,
  int fillAlpha = 46,
  double borderStrokeWidth = 3,
}) {
  if (zone == null || !tier.isAlert || !zone.isCircle) return const [];
  final centre = zone.centerLat;
  final lon = zone.centerLon;
  final radius = zone.radiusM;
  if (centre == null || lon == null || radius == null || radius <= 0) {
    return const [];
  }
  final color = AirspaceAlertPalette.mapFill(tier);
  return [
    CircleMarker(
      point: _shifted(LatLng(centre, lon), shift),
      radius: radius,
      useRadiusInMeter: true,
      color: color.withAlpha(fillAlpha),
      borderColor: color,
      borderStrokeWidth: borderStrokeWidth,
    ),
  ];
}
