import '../data/airspace_alert/airspace_alert_engine.dart';
import '../data/airspace_alert/airspace_alert_zone.dart';
import '../data/unit_settings.dart';
import '../l10n/app_localizations.dart';

/// Presentation helpers shared by the alert banner, the details sheet and the
/// settings sheet.
///
/// Everything reads the app-wide [UnitSettings] so the alert distances and
/// altitudes follow the same unit choice as the dashboard controls.
abstract final class AirspaceAlertFormat {
  /// Horizontal distance, e.g. `1.2 km` / `850 m` (or `mi`/`ft`).
  static String distance(double metres) {
    if (!metres.isFinite) return '—';
    final unit = UnitSettings.instance.resolve(UnitDimension.distance, null);
    if (unit == 'auto') {
      if (metres < 1000) return '${metres.round()} m';
      final kilometres = metres / 1000;
      return kilometres >= 100
          ? '${kilometres.round()} km'
          : '${kilometres.toStringAsFixed(1)} km';
    }
    final converted = UnitValues.convert(metres, UnitDimension.distance, unit);
    final symbol = UnitValues.symbol(UnitDimension.distance, unit);
    final text = converted >= 100
        ? '${converted.round()}'
        : converted.toStringAsFixed(1);
    return '$text $symbol';
  }

  /// Vertical clearance, e.g. `120 m` / `390 ft`.
  static String altitude(double metres) {
    if (!metres.isFinite) return '—';
    final unit = UnitSettings.instance.resolve(UnitDimension.altitude, null);
    final converted = UnitValues.convert(metres, UnitDimension.altitude, unit);
    final symbol = UnitValues.symbol(UnitDimension.altitude, unit);
    return '${converted.round()} $symbol';
  }

  /// Airspace vertical band, e.g. `SFC – 1800 m`.
  static String band(AirspaceZone zone, AppLocalizations l10n) {
    final floor = zone.floorM == null
        ? l10n.airspaceAlertSurfaceFloor
        : altitude(zone.floorM!);
    final ceiling = zone.ceilingM == null
        ? l10n.airspaceAlertUnlimitedCeiling
        : altitude(zone.ceilingM!);
    return l10n.airspaceAlertBandValue(floor, ceiling);
  }

  /// OpenAir class token, or an em dash when the source did not carry one.
  static String classCode(AirspaceZone zone) {
    final code = zone.category.code;
    return code.isEmpty ? '—' : code;
  }

  /// Human-readable altitude reference for the alert state.
  static String altitudeReference(
    AppLocalizations l10n,
    AltitudeResolution altitude,
  ) {
    return switch (altitude.source) {
      AirspaceAltitudeSource.automatic => switch (altitude.label) {
        'baro' => l10n.airspaceAlertRefBarometric,
        'gps' => l10n.airspaceAlertRefGps,
        _ => l10n.airspaceAlertRefMsl,
      },
      AirspaceAltitudeSource.barometric => l10n.airspaceAlertRefBarometric,
      AirspaceAltitudeSource.gps => l10n.airspaceAlertRefGps,
    };
  }

  /// Duration text for the snooze action, e.g. `15 min`.
  static String duration(Duration duration, AppLocalizations l10n) {
    if (duration.inMinutes >= 1) {
      return l10n.airspaceAlertMinutesShort(duration.inMinutes);
    }
    return l10n.airspaceAlertSecondsShort(duration.inSeconds);
  }

  /// Seconds text, e.g. `24 s`.
  static String seconds(double seconds, AppLocalizations l10n) {
    if (!seconds.isFinite) return '—';
    return l10n.airspaceAlertSecondsShort(seconds.round());
  }

  /// Clock time for a snooze deadline, e.g. `14:35`.
  static String clockTime(DateTime time) {
    final local = time.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
