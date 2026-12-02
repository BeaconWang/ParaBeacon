import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

/// How a control behaves on the dashboard.
///
/// This drives interaction rather than the chooser's grouping (see
/// [ControlGroup]): data readouts are inert in view mode and fade their
/// background/text separately, widget controls can be unlocked and act like
/// cards or instruments.
enum ControlKind { data, widget }

/// Thematic section a control is listed under in the "Add control" chooser.
///
/// Sections are used for browsing only; behaviour comes from [ControlKind],
/// which every group declares through [ControlGroupX.kind].
enum ControlGroup {
  altitude,
  speedAndClimb,
  navigation,
  weather,
  time,
  sensors,
  instruments,
  map,
  tasks,
  tools,
}

extension ControlGroupX on ControlGroup {
  /// Localized section title shown in the chooser.
  String titleOf(AppLocalizations l10n) {
    switch (this) {
      case ControlGroup.altitude:
        return l10n.controlGroupAltitude;
      case ControlGroup.speedAndClimb:
        return l10n.controlGroupSpeedAndClimb;
      case ControlGroup.navigation:
        return l10n.controlGroupNavigation;
      case ControlGroup.weather:
        return l10n.controlGroupWeather;
      case ControlGroup.time:
        return l10n.controlGroupTime;
      case ControlGroup.sensors:
        return l10n.controlGroupSensors;
      case ControlGroup.instruments:
        return l10n.controlGroupInstruments;
      case ControlGroup.map:
        return l10n.controlGroupMap;
      case ControlGroup.tasks:
        return l10n.controlGroupTasks;
      case ControlGroup.tools:
        return l10n.controlGroupTools;
    }
  }

  /// Icon representing the section.
  IconData get icon {
    switch (this) {
      case ControlGroup.altitude:
        return Icons.terrain;
      case ControlGroup.speedAndClimb:
        return Icons.speed;
      case ControlGroup.navigation:
        return Icons.explore_outlined;
      case ControlGroup.weather:
        return Icons.air;
      case ControlGroup.time:
        return Icons.schedule;
      case ControlGroup.sensors:
        return Icons.sensors;
      case ControlGroup.instruments:
        return Icons.donut_large;
      case ControlGroup.map:
        return Icons.map_outlined;
      case ControlGroup.tasks:
        return Icons.flag_outlined;
      case ControlGroup.tools:
        return Icons.build_outlined;
    }
  }

  /// Interaction behaviour shared by every control in this section.
  ControlKind get kind {
    switch (this) {
      case ControlGroup.altitude:
      case ControlGroup.speedAndClimb:
      case ControlGroup.navigation:
      case ControlGroup.weather:
      case ControlGroup.time:
      case ControlGroup.sensors:
        return ControlKind.data;
      case ControlGroup.instruments:
      case ControlGroup.map:
      case ControlGroup.tasks:
      case ControlGroup.tools:
        return ControlKind.widget;
    }
  }
}

/// Definition of an available control type that the user can add to the
/// dashboard from the edit-mode menu.
@immutable
class ControlType {
  /// Stable identifier, used for serialization and instantiation.
  final String id;

  /// Human readable label shown in the chooser.
  final String label;

  /// Icon shown in the chooser and (by default) on the placed control.
  final IconData icon;

  /// Section this control is listed under in the chooser.
  final ControlGroup group;

  /// Default width in grid cells.
  final int defaultCols;

  /// Default height in grid cells.
  final int defaultRows;

  const ControlType({
    required this.id,
    required this.label,
    required this.icon,
    required this.group,
    this.defaultCols = 3,
    this.defaultRows = 2,
  });

  /// Interaction behaviour, derived from the control's [group].
  ControlKind get kind => group.kind;

  /// Localized display label, resolved from the stable [id]. Falls back to the
  /// hardcoded English [label] for any id without a translation.
  String labelOf(AppLocalizations l10n) => controlLabelForId(l10n, id) ?? label;
}

/// Maps a stable control [id] to its localized label. Returns `null` for an
/// unknown id so callers can fall back to the catalog's English [label].
String? controlLabelForId(AppLocalizations l10n, String id) {
  switch (id) {
    case 'altitude':
      return l10n.controlAltitude;
    case 'gps_altitude':
      return l10n.controlGpsAltitude;
    case 'baro_altitude':
      return l10n.controlBaroAltitude;
    case 'altitude_above_takeoff':
      return l10n.controlAltitudeAboveTakeoff;
    case 'max_altitude':
      return l10n.controlMaxAltitude;
    case 'thermal_gain':
      return l10n.controlThermalGain;
    case 'vertical_speed':
      return l10n.controlVerticalSpeed;
    case 'vario_arc_gauge':
      return l10n.controlVarioArcGauge;
    case 'vario_linear_gauge':
      return l10n.controlVarioLinearGauge;
    case 'ground_speed':
      return l10n.controlGroundSpeed;
    case 'glide_ratio':
      return l10n.controlGlide;
    case 'heading':
      return l10n.controlHeading;
    case 'gps_accuracy':
      return l10n.controlGpsAccuracy;
    case 'location':
      return l10n.controlLocation;
    case 'wind_speed':
      return l10n.controlWindSpeed;
    case 'wind_direction':
      return l10n.controlWindDirection;
    case 'pressure':
      return l10n.controlPressure;
    case 'temperature':
      return l10n.controlTemperature;
    case 'clock':
      return l10n.controlClock;
    case 'flight_time':
      return l10n.controlFlightTime;
    case 'air_time':
      return l10n.controlAirTime;
    case 'distance_to_takeoff':
      return l10n.controlDistanceToTakeoff;
    case 'sunrise':
      return l10n.controlSunrise;
    case 'sunset':
      return l10n.controlSunset;
    case 'sensor_battery':
      return l10n.controlSensorBattery;
    case 'heart_rate':
      return l10n.controlHeartRate;
    case 'phone_battery':
      return l10n.controlPhoneBattery;
    case 'climb_avg':
      return l10n.controlClimbAverage;
    case 'vertical_graph':
      return l10n.controlVerticalGraph;
    case 'vario':
      return l10n.controlVario;
    case 'ground_speed_gauge':
      return l10n.controlGroundSpeedGauge;
    case 'vertical_speed_gauge':
      return l10n.controlVerticalSpeedGauge;
    case 'altitude_gauge':
      return l10n.controlAltitudeGauge;
    case 'debug_sensor':
      return l10n.controlDebugSensor;
    case 'data_monitor':
      return l10n.controlDataMonitor;
    case 'map':
      return l10n.controlMap;
    case 'flight_button':
      return l10n.controlFlightButton;
    case 'status_line':
      return l10n.controlStatusLine;
    case 'takeoff_waypoint':
      return l10n.controlTakeoffWaypoint;
    case 'default_landing_waypoint':
      return l10n.controlDefaultLandingWaypoint;
    case 'nearest_landing_waypoint':
      return l10n.controlNearestLandingWaypoint;
    case 'compass_wind':
      return l10n.controlCompassWind;
    case 'competition_task':
      return l10n.controlCompetitionTask;
    case 'task_optimal_nav':
      return l10n.controlTaskOptimalNav;
    default:
      return null;
  }
}

/// A thematic section grouping several [ControlType]s together in the chooser.
@immutable
class ControlDirectory {
  final ControlGroup group;
  final List<ControlType> controls;

  const ControlDirectory({required this.group, required this.controls});

  String titleOf(AppLocalizations l10n) => group.titleOf(l10n);
  IconData get icon => group.icon;

  /// Interaction behaviour shared by this section's controls.
  ControlKind get kind => group.kind;
}

/// The full catalog of controls available to add from the menu.
///
/// Controls are grouped into thematic sections for browsing; the sections
/// themselves follow a stable order (flight data first, then widgets), and the
/// order inside a section is the order the chooser shows.
class ControlCatalog {
  const ControlCatalog._();

  static const List<ControlDirectory> directories = [
    ControlDirectory(
      group: ControlGroup.altitude,
      controls: [
        ControlType(
          id: 'altitude',
          label: 'Altitude',
          icon: Icons.terrain,
          group: ControlGroup.altitude,
        ),
        ControlType(
          id: 'gps_altitude',
          label: 'GPS Altitude',
          icon: Icons.gps_fixed,
          group: ControlGroup.altitude,
        ),
        ControlType(
          id: 'baro_altitude',
          label: 'Baro Altitude',
          icon: Icons.height,
          group: ControlGroup.altitude,
        ),
        ControlType(
          id: 'altitude_above_takeoff',
          label: 'Altitude Above Takeoff',
          icon: Icons.flight_takeoff,
          group: ControlGroup.altitude,
        ),
        ControlType(
          id: 'max_altitude',
          label: 'Max Altitude',
          icon: Icons.landscape,
          group: ControlGroup.altitude,
        ),
        ControlType(
          id: 'thermal_gain',
          label: 'Thermal Gain',
          icon: Icons.thermostat_auto,
          group: ControlGroup.altitude,
        ),
      ],
    ),
    ControlDirectory(
      group: ControlGroup.speedAndClimb,
      controls: [
        ControlType(
          id: 'vertical_speed',
          label: 'Vertical Speed',
          icon: Icons.swap_vert,
          group: ControlGroup.speedAndClimb,
        ),
        ControlType(
          id: 'ground_speed',
          label: 'Ground Speed',
          icon: Icons.speed,
          group: ControlGroup.speedAndClimb,
        ),
        ControlType(
          id: 'glide_ratio',
          label: 'Glide',
          icon: Icons.trending_flat,
          group: ControlGroup.speedAndClimb,
        ),
        ControlType(
          id: 'vario_arc_gauge',
          label: 'Arc Average Vario',
          icon: Icons.donut_large,
          group: ControlGroup.speedAndClimb,
          defaultCols: 7,
          defaultRows: 7,
        ),
        ControlType(
          id: 'vario_linear_gauge',
          label: 'Linear Vario Scale',
          icon: Icons.linear_scale,
          group: ControlGroup.speedAndClimb,
          defaultCols: 6,
          defaultRows: 7,
        ),
      ],
    ),
    ControlDirectory(
      group: ControlGroup.navigation,
      controls: [
        ControlType(
          id: 'heading',
          label: 'Heading',
          icon: Icons.explore_outlined,
          group: ControlGroup.navigation,
        ),
        ControlType(
          id: 'gps_accuracy',
          label: 'GPS Accuracy',
          icon: Icons.gps_not_fixed,
          group: ControlGroup.navigation,
        ),
        ControlType(
          id: 'location',
          label: 'Location',
          icon: Icons.my_location,
          group: ControlGroup.navigation,
        ),
        ControlType(
          id: 'distance_to_takeoff',
          label: 'Distance to Takeoff',
          icon: Icons.straighten,
          group: ControlGroup.navigation,
        ),
      ],
    ),
    ControlDirectory(
      group: ControlGroup.weather,
      controls: [
        ControlType(
          id: 'wind_speed',
          label: 'Wind Speed',
          icon: Icons.air,
          group: ControlGroup.weather,
        ),
        ControlType(
          id: 'wind_direction',
          label: 'Wind Direction',
          icon: Icons.navigation_outlined,
          group: ControlGroup.weather,
        ),
        ControlType(
          id: 'pressure',
          label: 'Pressure',
          icon: Icons.compress,
          group: ControlGroup.weather,
        ),
        ControlType(
          id: 'temperature',
          label: 'Temperature',
          icon: Icons.thermostat_outlined,
          group: ControlGroup.weather,
        ),
        ControlType(
          id: 'sunrise',
          label: 'Sunrise',
          icon: Icons.wb_twilight,
          group: ControlGroup.weather,
        ),
        ControlType(
          id: 'sunset',
          label: 'Sunset',
          icon: Icons.nights_stay_outlined,
          group: ControlGroup.weather,
        ),
      ],
    ),
    ControlDirectory(
      group: ControlGroup.time,
      controls: [
        ControlType(
          id: 'clock',
          label: 'Clock',
          icon: Icons.access_time,
          group: ControlGroup.time,
        ),
        ControlType(
          id: 'flight_time',
          label: 'Flight Time',
          icon: Icons.timer_outlined,
          group: ControlGroup.time,
        ),
        ControlType(
          id: 'air_time',
          label: 'Air Time',
          icon: Icons.flight_outlined,
          group: ControlGroup.time,
        ),
      ],
    ),
    ControlDirectory(
      group: ControlGroup.sensors,
      controls: [
        ControlType(
          id: 'sensor_battery',
          label: 'Sensor Battery',
          icon: Icons.battery_std,
          group: ControlGroup.sensors,
        ),
        ControlType(
          id: 'heart_rate',
          label: 'Heart Rate',
          icon: Icons.favorite_outline,
          group: ControlGroup.sensors,
        ),
        ControlType(
          id: 'phone_battery',
          label: 'Phone Battery',
          icon: Icons.battery_full,
          group: ControlGroup.sensors,
        ),
      ],
    ),
    ControlDirectory(
      group: ControlGroup.instruments,
      controls: [
        ControlType(
          id: 'vario',
          label: 'Vario',
          icon: Icons.swap_vert,
          group: ControlGroup.instruments,
          defaultCols: 2,
          defaultRows: 5,
        ),
        ControlType(
          id: 'climb_avg',
          label: 'Climb Average',
          icon: Icons.trending_up,
          group: ControlGroup.instruments,
          defaultCols: 6,
          defaultRows: 4,
        ),
        ControlType(
          id: 'vertical_graph',
          label: 'Vertical Graph',
          icon: Icons.show_chart,
          group: ControlGroup.instruments,
          defaultCols: 6,
          defaultRows: 5,
        ),
        ControlType(
          id: 'ground_speed_gauge',
          label: 'Ground Speed Gauge',
          icon: Icons.speed,
          group: ControlGroup.instruments,
          defaultCols: 4,
          defaultRows: 4,
        ),
        ControlType(
          id: 'vertical_speed_gauge',
          label: 'Vertical Speed Gauge',
          icon: Icons.swap_vert,
          group: ControlGroup.instruments,
          defaultCols: 4,
          defaultRows: 4,
        ),
        ControlType(
          id: 'altitude_gauge',
          label: 'Altitude Gauge',
          icon: Icons.landscape,
          group: ControlGroup.instruments,
          defaultCols: 4,
          defaultRows: 4,
        ),
      ],
    ),
    ControlDirectory(
      group: ControlGroup.map,
      controls: [
        ControlType(
          id: 'map',
          label: 'Map',
          icon: Icons.map_outlined,
          group: ControlGroup.map,
          defaultCols: 6,
          defaultRows: 6,
        ),
        ControlType(
          id: 'compass_wind',
          label: 'Compass and Wind',
          icon: Icons.explore,
          group: ControlGroup.map,
          defaultCols: 3,
          defaultRows: 3,
        ),
        ControlType(
          id: 'takeoff_waypoint',
          label: 'Takeoff Waypoint',
          icon: Icons.home_outlined,
          group: ControlGroup.map,
          defaultCols: 6,
          defaultRows: 2,
        ),
        ControlType(
          id: 'default_landing_waypoint',
          label: 'Default Landing Point',
          icon: Icons.where_to_vote_outlined,
          group: ControlGroup.map,
          defaultCols: 6,
          defaultRows: 3,
        ),
        ControlType(
          id: 'nearest_landing_waypoint',
          label: 'Nearest Landing Point',
          icon: Icons.flight_land,
          group: ControlGroup.map,
          defaultCols: 6,
          defaultRows: 3,
        ),
      ],
    ),
    ControlDirectory(
      group: ControlGroup.tasks,
      controls: [
        ControlType(
          id: 'competition_task',
          label: 'Competition Task',
          icon: Icons.flag,
          group: ControlGroup.tasks,
          defaultCols: 6,
          defaultRows: 3,
        ),
        ControlType(
          id: 'task_optimal_nav',
          label: 'Task Optimal Route',
          icon: Icons.route,
          group: ControlGroup.tasks,
          defaultCols: 6,
          defaultRows: 3,
        ),
      ],
    ),
    ControlDirectory(
      group: ControlGroup.tools,
      controls: [
        ControlType(
          id: 'status_line',
          label: 'Status Line',
          icon: Icons.horizontal_split,
          group: ControlGroup.tools,
          defaultCols: 6,
          defaultRows: 1,
        ),
        ControlType(
          id: 'flight_button',
          label: 'Flight Button',
          icon: Icons.flight_takeoff,
          group: ControlGroup.tools,
          defaultCols: 2,
          defaultRows: 2,
        ),
        ControlType(
          id: 'data_monitor',
          label: 'Data Monitor',
          icon: Icons.data_object,
          group: ControlGroup.tools,
          defaultCols: 4,
          defaultRows: 6,
        ),
        ControlType(
          id: 'debug_sensor',
          label: 'Debug Sensor',
          icon: Icons.bluetooth_searching,
          group: ControlGroup.tools,
          defaultCols: 4,
          defaultRows: 6,
        ),
      ],
    ),
  ];

  /// Flat lookup of a control type by id.
  static ControlType? byId(String id) {
    for (final directory in directories) {
      for (final control in directory.controls) {
        if (control.id == id) return control;
      }
    }
    return null;
  }
}
