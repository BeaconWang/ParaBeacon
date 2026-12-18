import 'package:flutter/material.dart';
import '../data/unit_settings.dart';
import '../data/display_settings.dart';
import 'climb_avg_control.dart';
import 'control_catalog.dart';
import 'takeoff_waypoint_control.dart';
import 'landing_waypoint_control.dart';
import '../l10n/app_localizations.dart';
import 'placed_control.dart';
import 'control_settings.dart';
import 'data_value_control.dart';
import 'compass_wind_control.dart';
import 'competition_task_control.dart';
import 'task_optimal_nav_control.dart';
import 'status_line_control.dart';
import 'data_monitor_control.dart';
import 'debug_sensor_control.dart';
import 'flight_button_control.dart';
import 'gauge_controls.dart';
import 'map_control.dart';
import 'vario_control.dart';
import 'vertical_graph_control.dart';
import 'thermal_gain_widget.dart';
import 'thermal_assist.dart';
import 'decimal_places.dart';

class _ScaledTextScaler extends TextScaler {
  final TextScaler base;
  final double factor;

  const _ScaledTextScaler({required this.base, required this.factor});

  @override
  double scale(double fontSize) => base.scale(fontSize) * factor;

  @override
  double get textScaleFactor => scale(14) / 14;

  @override
  bool operator ==(Object other) =>
      other is _ScaledTextScaler &&
      other.base == base &&
      other.factor == factor;

  @override
  int get hashCode => Object.hash(base, factor);
}

/// Visual representation of a [PlacedControl] on the dashboard.
///
/// In edit mode it renders as a selectable/movable card (the edit-mode
/// overlays — delete button, resize handle — are added by the host at the
/// dashboard level so their hit area can extend beyond the control bounds).
/// In view mode it renders as a plain control face.
///
/// [isControlled] marks a widget that the user has long-pressed to unlock in
/// view mode: it is currently allowed to receive its own pointer events
/// (map pan/zoom, buttons, etc.). Every other widget is locked / static.
class ControlWidget extends StatelessWidget {
  final PlacedControl control;
  final bool isEditMode;
  final bool isSelected;
  final bool isControlled;
  final VoidCallback? onTap;

  /// Stable key for the inner Map control, supplied by the dashboard host so
  /// the map's State (zoom/pan) survives select/deselect reparenting. Only
  /// used by the `map` control type.
  final Key? mapKey;

  const ControlWidget({
    super.key,
    required this.control,
    required this.isEditMode,
    required this.isSelected,
    this.isControlled = false,
    this.onTap,
    this.mapKey,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        UnitSettings.instance,
        DisplaySettings.instance,
      ]),
      builder: (context, _) {
        final textScaler = MediaQuery.textScalerOf(context);
        final effectiveTextScaler = DisplaySettings.instance.largerFontEnabled
            ? _ScaledTextScaler(base: textScaler, factor: 1.2)
            : textScaler;
        return MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: effectiveTextScaler),
          child: UnitDisplayScope(
            customUnit: control.setting('displayUnit') is String
                ? control.setting('displayUnit') as String
                : null,
            child: DecimalPlacesScope(
              settings: Map<String, dynamic>.from(control.settings),
              controlTypeId: control.type.id,
              defaultPrecisionEnabled:
                  DisplaySettings.instance.defaultPrecisionEnabled,
              child: _buildBody(context),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context) {
    final theme = Theme.of(context);
    final showBorder = control.boolSetting('showBorder', fallback: true);

    // User-picked border color, stored as ARGB int; 0 == "automatic" (fall
    // back to the theme outline the app has always used). Light themes need a
    // stronger outline than dark ones for the widget edges to read clearly
    // against a light background, so pick the alpha per brightness.
    final customBorderArgb = control.intSetting('borderColor', fallback: 0);
    final isLight = theme.brightness == Brightness.light;
    final autoBorderAlpha = isEditMode ? 160 : (isLight ? 130 : 60);
    final autoBorderColor = theme.colorScheme.outlineVariant.withAlpha(
      autoBorderAlpha,
    );
    final baseBorderColor = customBorderArgb == 0
        ? autoBorderColor
        : Color(customBorderArgb);

    // Selection highlight always wins over the user's color so it stays
    // obvious which control is being edited. The "controlled" highlight
    // (long-pressed to unlock in view mode) uses the same primary tint so
    // the user can immediately see which widget is currently interactive.
    final highlight = isSelected || isControlled;
    final borderColor = highlight ? theme.colorScheme.primary : baseBorderColor;

    // Keep a subtle border while editing (for hit feedback) even if the user
    // disabled it, but hide it in view mode when requested.
    final effectiveBorderColor = (showBorder || isEditMode || highlight)
        ? borderColor
        : Colors.transparent;

    // User-picked width, clamped to a safe range. Highlight state bumps it
    // slightly so it's visible regardless of the base width.
    final userWidth = control
        .doubleSetting('borderWidth', fallback: 1.0)
        .clamp(0.5, 6.0);
    final effectiveBorderWidth = highlight
        ? (userWidth + 1.0)
        : userWidth.toDouble();

    // User-picked outer corner radius. The face-level clip radius shrinks
    // with it (min 0) so nested content like the map/vario preview keeps
    // sitting just inside the border like before.
    final outerRadiusValue = control
        .doubleSetting('borderRadius', fallback: 8.0)
        .clamp(0.0, 64.0);
    final outerRadius = BorderRadius.circular(outerRadiusValue.toDouble());
    final innerRadius = BorderRadius.circular(
      (outerRadiusValue - 4).clamp(0.0, 64.0).toDouble(),
    );

    // User-picked background opacity (stored as percent 0..100). In edit
    // mode we floor the effective alpha so a nearly-transparent widget can
    // still be picked up, moved, and deleted; the user's real value is used
    // verbatim in view mode.
    final userOpacity =
        (control.doubleSetting('backgroundOpacity', fallback: 92.0) / 100.0)
            .clamp(0.0, 1.0);
    const editModeMinOpacity = 0.35;
    final effectiveOpacity = isEditMode
        ? userOpacity.clamp(editModeMinOpacity, 1.0)
        : userOpacity;
    // User-picked background color, stored as ARGB int; 0 == "automatic"
    // (fall back to the theme surface the app has always used). We strip
    // the alpha channel from the user's swatch and let `backgroundOpacity`
    // drive transparency uniformly, so both settings stay meaningful and
    // don't fight each other.
    final customBgArgb = control.intSetting('backgroundColor', fallback: 0);
    final baseBgColor = customBgArgb == 0
        ? theme.colorScheme.surface
        : Color(customBgArgb);
    final surfaceColor = baseBgColor.withAlpha(
      (effectiveOpacity * 255).round().clamp(0, 255),
    );

    // User-picked whole-control opacity (percent 0..100). This fades the
    // entire control (background + border + face contents) together via a
    // single Opacity layer. The delete button stays outside this wrapper so
    // a user who fully hid a widget can still recover it in edit mode.
    //
    // Data controls fade their readout with `textOpacity` and their surface
    // with `backgroundOpacity` instead, so the whole-control slider is gone
    // from their settings; values left in layouts saved before that change are
    // ignored rather than silently dimming the control.
    final userControlOpacity = control.type.kind == ControlKind.data
        ? 1.0
        : (control.doubleSetting('controlOpacity', fallback: 100.0) / 100.0)
              .clamp(0.0, 1.0);
    final effectiveControlOpacity = isEditMode
        ? userControlOpacity.clamp(editModeMinOpacity, 1.0)
        : userControlOpacity;

    // Text (face) opacity, adjustable separately from the background: the
    // readout inside the padding is faded on its own while the surface behind
    // it keeps whatever `backgroundOpacity` asks for. Edit mode floors it like
    // the other opacity settings so a faded-out readout can still be selected.
    final userTextOpacity =
        (control.doubleSetting('textOpacity', fallback: 100.0) / 100.0).clamp(
          0.0,
          1.0,
        );
    final effectiveTextOpacity = isEditMode
        ? userTextOpacity.clamp(editModeMinOpacity, 1.0)
        : userTextOpacity;

    // User-picked text color, stored as ARGB int; 0 == "automatic" (fall
    // back to the theme's on-surface color). We route this through a nested
    // Theme override so every data control that reads
    // `theme.colorScheme.onSurface` / `onSurfaceVariant` picks it up
    // automatically without needing a per-widget parameter. Semantic colors
    // (climb green, sink red) live in the widgets themselves and stay
    // untouched so state coloring keeps its meaning.
    final customTextArgb = control.intSetting('textColor', fallback: 0);
    final faceThemeData = customTextArgb == 0
        ? theme
        : _applyTextColor(theme, Color(customTextArgb));

    return Material(
      color: Colors.transparent,
      child: Opacity(
        opacity: effectiveControlOpacity.toDouble(),
        child: Material(
          color: surfaceColor,
          borderRadius: outerRadius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: outerRadius,
                border: Border.all(
                  color: effectiveBorderColor,
                  width: effectiveBorderWidth,
                ),
              ),
              child: Padding(
                padding: EdgeInsets.all(
                  DisplaySettings.instance.largerFontEnabled ? 3 : 6,
                ),
                child: Theme(
                  data: faceThemeData,
                  child: Builder(
                    builder: (context) => Opacity(
                      opacity: effectiveTextOpacity.toDouble(),
                      child: _buildFace(context, faceThemeData, innerRadius),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Builds the actual control face. Specific control types get a custom
  /// renderer; everything else falls back to a generic icon + label face.
  Widget _buildFace(
    BuildContext context,
    ThemeData theme,
    BorderRadius innerRadius,
  ) {
    final showTitle = control.boolSetting('showTitle', fallback: true);
    switch (control.type.id) {
      case 'vertical_graph':
        return ClipRRect(
          borderRadius: innerRadius,
          child: VerticalGraphControl(
            intervalSeconds: control.doubleSetting('interval', fallback: 60.0),
            verticalStep: control.doubleSetting('verticalStep', fallback: 10.0),
            dotSize: control.doubleSetting('dotSize', fallback: 2.6),
            showVerticalAcceleration: control.boolSetting(
              'showVerticalAcceleration',
              fallback: true,
            ),
            verticalAccelerationFillOpacity: control.doubleSetting(
              'verticalAccelerationFillOpacity',
              fallback: 30.0,
            ),
          ),
        );
      case 'vario':
        return ClipRRect(
          borderRadius: innerRadius,
          child: VarioControl(
            maxScale: control.doubleSetting('maxScale', fallback: 7.0),
            liquidGlass: control.boolSetting('liquidGlass', fallback: false),
            showReadout: control.boolSetting('showReadout', fallback: true),
            showScale: control.boolSetting('showVarioScale', fallback: true),
          ),
        );
      case 'vertical_speed':
        return VerticalSpeedControl(showTitle: showTitle);
      case 'ground_speed_gauge':
        return const GroundSpeedGaugeControl();
      case 'vertical_speed_gauge':
        return const VerticalSpeedGaugeControl();
      case 'altitude_gauge':
        return const AltitudeGaugeControl();
      case 'vario_arc_gauge':
        return const VarioArcGaugeControl();
      case 'vario_linear_gauge':
        return const VarioLinearGaugeControl();
      case 'location':
        final fmt = control.setting('format');
        return LocationControl(
          showTitle: showTitle,
          format: fmt == 'dms' ? LocationFormat.dms : LocationFormat.decimal,
        );
      case 'gps_altitude':
        return GpsAltitudeControl(showTitle: showTitle);
      case 'baro_altitude':
        return BaroAltitudeControl(showTitle: showTitle);
      case 'altitude_above_takeoff':
        return AltitudeAboveTakeoffControl(showTitle: showTitle);
      case 'altitude':
        final src = control.setting('source');
        AltitudeSource source;
        switch (src) {
          case 'gps':
            source = AltitudeSource.gps;
            break;
          case 'baro':
            source = AltitudeSource.baro;
            break;
          case 'auto':
          default:
            source = AltitudeSource.auto;
        }
        return AltitudeControl(
          showTitle: showTitle,
          source: source,
          showSourceIcon: control.boolSetting('showSourceIcon', fallback: true),
        );
      case 'max_altitude':
        return MaxAltitudeControl(showTitle: showTitle);
      case 'thermal_gain':
        return ThermalGainWidget(showTitle: showTitle);
      case 'ground_speed':
        return GroundSpeedControl(showTitle: showTitle);
      case 'glide_ratio':
        return GlideRatioControl(
          showTitle: showTitle,
          avgSeconds:
              int.tryParse(control.setting('glideAvg')?.toString() ?? '') ?? 8,
          showLeadingOne: control.boolSetting(
            'glideLeadingOne',
            fallback: false,
          ),
          showVarioInLift: control.boolSetting(
            'glideShowVario',
            fallback: false,
          ),
        );
      case 'heading':
        return HeadingControl(
          showTitle: showTitle,
          cardinal: control.setting('format') == 'cardinal',
        );
      case 'gps_accuracy':
        return GpsAccuracyControl(showTitle: showTitle);
      case 'wind_speed':
        return WindSpeedControl(showTitle: showTitle);
      case 'wind_direction':
        return WindDirectionControl(
          showTitle: showTitle,
          cardinal: control.setting('format') == 'cardinal',
        );
      case 'pressure':
        return PressureControl(showTitle: showTitle);
      case 'temperature':
        return TemperatureControl(showTitle: showTitle);
      case 'clock':
        return ClockControl(
          showTitle: showTitle,
          showSeconds: control.boolSetting('showSeconds', fallback: false),
          use24Hour: control.setting('timeFormat') != '12h',
        );
      case 'flight_time':
        return FlightTimeControl(showTitle: showTitle);
      case 'air_time':
        return AirTimeControl(showTitle: showTitle);
      case 'distance_to_takeoff':
        return DistanceToTakeoffControl(showTitle: showTitle);
      case 'sunrise':
        return SunTimeControl(
          event: SunEvent.sunrise,
          showTitle: showTitle,
          use24Hour: control.setting('timeFormat') != '12h',
        );
      case 'sunset':
        return SunTimeControl(
          event: SunEvent.sunset,
          showTitle: showTitle,
          use24Hour: control.setting('timeFormat') != '12h',
        );
      case 'sensor_battery':
        return SensorBatteryControl(showTitle: showTitle);
      case 'heart_rate':
        return HeartRateControl(showTitle: showTitle);
      case 'phone_battery':
        return PhoneBatteryControl(showTitle: showTitle);
      case 'climb_avg':
        return const ClimbAvgControl();
      case 'takeoff_waypoint':
        return const TakeoffWaypointControl();
      case 'default_landing_waypoint':
        return LandingWaypointControl(
          reference: LandingReference.defaultPoint,
          showDistance: control.boolSetting('showDistance', fallback: true),
          showBearing: control.boolSetting('showBearingDir', fallback: true),
          showBearingString: control.setting('format') != 'none',
          showElevation: control.boolSetting('showElevation', fallback: true),
          showGlide: control.boolSetting('showGlide', fallback: true),
          showEta: control.boolSetting('showEta', fallback: true),
          cardinal: control.setting('format') == 'cardinal',
          relative: control.setting('bearingReference') == 'relative',
          arrowColor: Color(
            control.intSetting('directionArrowColor', fallback: 0xFFF44336),
          ),
        );
      case 'nearest_landing_waypoint':
        return LandingWaypointControl(
          reference: LandingReference.nearest,
          showDistance: control.boolSetting('showDistance', fallback: true),
          showBearing: control.boolSetting('showBearingDir', fallback: true),
          showBearingString: control.setting('format') != 'none',
          showElevation: control.boolSetting('showElevation', fallback: true),
          showGlide: control.boolSetting('showGlide', fallback: true),
          showEta: control.boolSetting('showEta', fallback: true),
          cardinal: control.setting('format') == 'cardinal',
          relative: control.setting('bearingReference') == 'relative',
          arrowColor: Color(
            control.intSetting('directionArrowColor', fallback: 0xFF9C27B0),
          ),
        );
      case 'debug_sensor':
        return const DebugSensorControl();
      case 'data_monitor':
        return const DataMonitorControl();
      case 'flight_button':
        return FlightButtonControl(
          showAutoDetect: control.boolSetting('showAutoDetect', fallback: true),
          showFlightTime: control.boolSetting(
            'showFlightTime',
            fallback: false,
          ),
          showRecordingStats: control.boolSetting(
            'showRecordingStats',
            fallback: false,
          ),
        );
      case 'status_line':
        return StatusLineControl(
          showGps: control.boolSetting('showGps', fallback: true),
          showBluetooth: control.boolSetting('showBluetooth', fallback: true),
          showSensorBattery: control.boolSetting(
            'showSensorBattery',
            fallback: true,
          ),
          showDeviceBattery: control.boolSetting(
            'showDeviceBattery',
            fallback: true,
          ),
          showFlightTimer: control.boolSetting(
            'showFlightTimer',
            fallback: true,
          ),
          showClock: control.boolSetting('showClock', fallback: true),
          gpsDetailed: control.boolSetting('gpsDetailed', fallback: false),
          use24Hour: control.setting('timeFormat') != '12h',
        );
      case 'compass_wind':
        return ClipRRect(
          borderRadius: innerRadius,
          child: const CompassWindControl(),
        );
      case 'competition_task':
        return CompetitionTaskControl(
          relative: control.setting('bearingReference') == 'relative',
          arrowColor: Color(
            control.intSetting('directionArrowColor', fallback: 0xFF1E88E5),
          ),
        );
      case 'task_optimal_nav':
        return TaskOptimalNavControl(
          relative: control.setting('bearingReference') == 'relative',
          arrowColor: Color(
            control.intSetting('directionArrowColor', fallback: 0xFFFFC400),
          ),
        );
      case 'map':
        final source = control.setting('tileSource');
        final rot = control.setting('rotation');
        final windAlg = control.setting('windAlgorithm');
        Color mapColor(String key, int fallback) {
          final value = control.intSetting(key, fallback: fallback);
          return Color(value == 0 ? fallback : value);
        }

        final legacyLandingPointsVisible = control.boolSetting(
          'showLandingPoints',
          fallback: true,
        );

        // The assistant is two independent toggles. Layouts saved before the
        // split only carry the old tri-state mode (or the even older on/off
        // flag); map those onto the toggles until they are rewritten.
        final legacyMode = control.setting('thermalAssist');
        final legacyEnabled = legacyMode is String
            ? legacyMode != 'off'
            : control.boolSetting('showThermal', fallback: true);
        final hasThermalToggles =
            control.settings.containsKey('thermalZoom') ||
            control.settings.containsKey('thermalBubbles');
        final thermalZoom = hasThermalToggles
            ? control.boolSetting('thermalZoom', fallback: true)
            : legacyEnabled;
        final thermalBubbles = hasThermalToggles
            ? control.boolSetting('thermalBubbles', fallback: true)
            : (legacyMode is String ? legacyMode == 'bubbles' : legacyEnabled);

        return ClipRRect(
          borderRadius: innerRadius,
          child: MapControl(
            key: mapKey,
            // The map is "active" (shows its operation buttons and receives
            // gestures) when it's the selected widget in edit mode or the
            // long-press-unlocked widget in view mode.
            active: isSelected || isControlled,
            follow: control.boolSetting('follow', fallback: true),
            tileSource: source is String ? source : defaultMapTileSourceId(),
            trackUp: rot == 'track',
            showNorth: control.boolSetting('showNorth', fallback: false),
            showOtherPilots: control.boolSetting(
              'showPublicPilots',
              fallback: true,
            ),
            showOfflinePilots: control.boolSetting(
              'showOfflinePilots',
              fallback: false,
            ),
            showPilotName: control.boolSetting('showPilotName', fallback: true),
            showPilotAltitude: control.boolSetting(
              'showPilotAltitude',
              fallback: true,
            ),
            showPilotSpeed: control.boolSetting(
              'showPilotSpeed',
              fallback: true,
            ),
            pilotTrailOpacity:
                control.doubleSetting('pilotTrailOpacity', fallback: 50.0) /
                100.0,
            pilotArrowCoef:
                control.doubleSetting('pilotArrowCoef', fallback: 100.0) /
                100.0,
            lineThickness: control.doubleSetting(
              'lineThickness',
              fallback: 1.0,
            ),
            tracklogMinutes: control.doubleSetting(
              'tracklogMinutes',
              fallback: 0.0,
            ),
            latestThermals: control
                .doubleSetting('latestThermals', fallback: 8.0)
                .round(),
            windAlgorithm: windAlg is String ? windAlg : 'classic',
            thermalActionSound: control.boolSetting(
              'thermalActionSound',
              fallback: false,
            ),
            bubbleGrowSeconds: control
                .doubleSetting(
                  'bubbleGrowSeconds',
                  fallback: kDefaultBubbleGrowSeconds,
                )
                .clamp(0.0, kMaxBubbleGrowSeconds),
            showWind: control.boolSetting('showWind', fallback: true),
            showSun: control.boolSetting('showSun', fallback: false),
            showBearing: control.boolSetting('showBearing', fallback: false),
            showTask: control.boolSetting('showTask', fallback: true),
            filterByCurrentTask: control.boolSetting(
              'filterOtherPilotsByTask',
              fallback: false,
            ),
            showTakeoffLine: control.boolSetting(
              'showTakeoffLine',
              fallback: false,
            ),
            showTakeoffPoint: control.boolSetting(
              'showTakeoffPoint',
              fallback: true,
            ),
            showDefaultLandingPoint: control.boolSetting(
              'showDefaultLandingPoint',
              fallback: legacyLandingPointsVisible,
            ),
            showNearestLandingPoint: control.boolSetting(
              'showNearestLandingPoint',
              fallback: legacyLandingPointsVisible,
            ),
            showDefaultLandingLine: control.boolSetting(
              'showDefaultLandingLine',
              fallback: false,
            ),
            showNearestLandingLine: control.boolSetting(
              'showNearestLandingLine',
              fallback: false,
            ),
            takeoffPointColor: mapColor('takeoffPointColor', 0xFF43A047),
            defaultLandingPointColor: mapColor(
              'defaultLandingPointColor',
              0xFFF44336,
            ),
            nearestLandingPointColor: mapColor(
              'nearestLandingPointColor',
              0xFF9C27B0,
            ),
            takeoffLineColor: mapColor('takeoffLineColor', 0xFF43A047),
            defaultLandingLineColor: mapColor(
              'defaultLandingLineColor',
              0xFFF44336,
            ),
            nearestLandingLineColor: mapColor(
              'nearestLandingLineColor',
              0xFF9C27B0,
            ),
            showScale: control.boolSetting('showScale', fallback: true),
            showTrack: control.boolSetting('showTrack', fallback: true),
            thermalZoom: thermalZoom,
            thermalBubbles: thermalBubbles,
            thermalDetect: control.boolSetting('thermalDetect', fallback: true),
            showAirspace: control.boolSetting('showAirspace', fallback: true),
            airspaceCount: control
                .doubleSetting('airspaceCount', fallback: 20.0)
                .round(),
            showLegend: control.boolSetting('showLegend', fallback: false),
            showZoomLevel: control.boolSetting('showZoomLevel', fallback: true),
            showAttribution: control.boolSetting(
              'showAttribution',
              fallback: true,
            ),
            showStatus: control.boolSetting('showStatus', fallback: true),
          ),
        );
      default:
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(control.type.icon, size: 22, color: theme.colorScheme.primary),
            if (showTitle) ...[
              const SizedBox(height: 4),
              Flexible(
                child: Text(
                  control.type.labelOf(AppLocalizations.of(context)),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall,
                ),
              ),
            ],
          ],
        );
    }
  }

  /// Returns a copy of [base] whose color scheme uses [textColor] as the
  /// on-surface color, with a slightly-muted variant for secondary labels.
  ///
  /// The Material color scheme also carries `onSurface` as its default text
  /// style color, so we simultaneously rebuild `textTheme` / `primaryTextTheme`
  /// with `apply(bodyColor:, displayColor:)` — otherwise `Text` widgets that
  /// rely on the theme's default text style would keep the old tint.
  ThemeData _applyTextColor(ThemeData base, Color textColor) {
    // Muted variant for secondary labels (title, unit). Blend towards the
    // background so both fully-white and fully-black user picks stay legible.
    final muted = Color.alphaBlend(
      textColor.withAlpha(0xB3),
      Colors.transparent,
    );
    final scheme = base.colorScheme.copyWith(
      onSurface: textColor,
      onSurfaceVariant: muted,
    );
    return base.copyWith(
      colorScheme: scheme,
      textTheme: base.textTheme.apply(
        bodyColor: textColor,
        displayColor: textColor,
      ),
      primaryTextTheme: base.primaryTextTheme.apply(
        bodyColor: textColor,
        displayColor: textColor,
      ),
      iconTheme: base.iconTheme.copyWith(color: textColor),
    );
  }
}
