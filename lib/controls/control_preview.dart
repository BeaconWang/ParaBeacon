import 'package:flutter/material.dart';

import 'altitude_wheel.dart';
import 'control_catalog.dart';
import 'speed_gauge.dart';
import 'vario_gauge.dart';
import 'vario_spectrum_gauges.dart';

/// Thumbnail of a control, shown in the "Add control" chooser.
///
/// Every preview is drawn from the current [Theme], so it follows light and
/// dark mode without any hard-coded colours: instruments reuse their real
/// painters (they already react to [ThemeData.brightness]) and the schematic
/// previews are built from `ColorScheme` roles. Previews are laid out at a
/// reference size and scaled to the tile with [FittedBox], and they never take
/// pointer events.
class ControlPreview extends StatelessWidget {
  const ControlPreview({super.key, required this.control});

  final ControlType control;

  /// Design size every preview is laid out at before being scaled to fit.
  static const Size referenceSize = Size(132, 52);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: ColoredBox(
        color: theme.colorScheme.surface,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: IgnorePointer(
            child: FittedBox(
              fit: BoxFit.contain,
              child: SizedBox.fromSize(
                size: referenceSize,
                child: _previewFor(context, control.id),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _previewFor(BuildContext context, String id) {
    switch (id) {
      // ── Instruments: reuse the real painters ──────────────────────────
      case 'ground_speed_gauge':
        return _Instrument(
          child: SpeedGauge(groundSpeed: 46, label: 'SPD', size: 96),
        );
      case 'vertical_speed_gauge':
        return _Instrument(
          child: VarioGauge(verticalSpeed: 2.4, label: 'VARIO', size: 96),
        );
      case 'altitude_gauge':
        return _Instrument(
          child: AltitudeWheel(altitude: 1240, label: 'ALT', size: 96),
        );
      case 'vario_arc_gauge':
        return _Instrument(child: VarioArcGauge(verticalSpeed: 2.4, size: 150));
      case 'vario_linear_gauge':
        return _Instrument(
          child: VarioLinearGauge(verticalSpeed: 2.4, width: 132),
        );
      case 'vario':
        return const _VarioBarPreview();
      case 'vertical_graph':
        return const _VerticalGraphPreview();
      case 'climb_avg':
        return _dataReadout(
          context,
          label: 'CLIMB',
          value: '+1.8',
          unit: 'm/s',
          icon: Icons.trending_up,
          accent: Theme.of(context).colorScheme.primary,
        );

      // ── Map styled widgets ────────────────────────────────────────────
      case 'map':
        return const _MapPreview();
      case 'compass_wind':
        return const _CompassPreview();
      case 'takeoff_waypoint':
        return const _WaypointPreview(
          icon: Icons.home_outlined,
          label: 'TAKEOFF',
        );
      case 'default_landing_waypoint':
        return const _WaypointPreview(
          icon: Icons.where_to_vote_outlined,
          label: 'LANDING',
        );
      case 'nearest_landing_waypoint':
        return const _WaypointPreview(
          icon: Icons.flight_land,
          label: 'NEAREST',
        );
      case 'competition_task':
        return const _TaskPreview(cylinder: true);
      case 'task_optimal_nav':
        return const _TaskPreview(cylinder: false);

      // ── Utility widgets ───────────────────────────────────────────────
      case 'status_line':
        return const _StatusLinePreview();
      case 'flight_button':
        return const _FlightButtonPreview();
      case 'data_monitor':
        return const _RowsPreview(rows: 4);
      case 'debug_sensor':
        return const _DebugSensorPreview();

      // ── Flight readouts ──────────────────────────────────────────────
      default:
        final sample = _sampleFor(id);
        return _dataReadout(
          context,
          label: sample.label,
          value: sample.value,
          unit: sample.unit,
          icon: sample.icon,
          accent: sample.accent,
        );
    }
  }

  /// Plausible reading shown inside a readout preview.
  _Sample _sampleFor(String id) {
    switch (id) {
      case 'altitude':
        return const _Sample('ALT', '1 240', 'm', Icons.terrain);
      case 'gps_altitude':
        return const _Sample('GPS ALT', '1 256', 'm', Icons.gps_fixed);
      case 'baro_altitude':
        return const _Sample('BARO', '1 238', 'm', Icons.height);
      case 'altitude_above_takeoff':
        return const _Sample('AAT', '612', 'm', Icons.flight_takeoff);
      case 'max_altitude':
        return const _Sample('MAX ALT', '2 140', 'm', Icons.landscape);
      case 'thermal_gain':
        return const _Sample('THERMAL', '+520', 'm', Icons.thermostat_auto);
      case 'vertical_speed':
        return _Sample('VARIO', '+2.4', 'm/s', Icons.swap_vert, _green);
      case 'ground_speed':
        return const _Sample('GS', '46', 'km/h', Icons.speed);
      case 'glide_ratio':
        return const _Sample('GLIDE', '9.8', '', Icons.trending_flat);
      case 'heading':
        return const _Sample('HDG', '047', '°', Icons.explore_outlined);
      case 'gps_accuracy':
        return const _Sample('ACCURACY', '3', 'm', Icons.gps_not_fixed);
      case 'location':
        return const _Sample(
          'POSITION',
          '46.52N',
          '007.98E',
          Icons.my_location,
        );
      case 'wind_speed':
        return const _Sample('WIND', '12', 'km/h', Icons.air);
      case 'wind_direction':
        return const _Sample('WIND DIR', '270', '°', Icons.navigation_outlined);
      case 'pressure':
        return const _Sample('QNH', '1013', 'hPa', Icons.compress);
      case 'temperature':
        return const _Sample('TEMP', '18', '°C', Icons.thermostat_outlined);
      case 'clock':
        return const _Sample('CLOCK', '14:32', '', Icons.access_time);
      case 'flight_time':
        return const _Sample('FLIGHT', '1:24', 'h', Icons.timer_outlined);
      case 'air_time':
        return const _Sample('AIR TIME', '2:11', 'h', Icons.flight_outlined);
      case 'distance_to_takeoff':
        return const _Sample('DIST', '3.2', 'km', Icons.straighten);
      case 'sunrise':
        return const _Sample('SUNRISE', '06:12', '', Icons.wb_twilight);
      case 'sunset':
        return const _Sample('SUNSET', '19:48', '', Icons.nights_stay_outlined);
      case 'sensor_battery':
        return const _Sample('SENSOR', '82', '%', Icons.battery_std);
      case 'heart_rate':
        return const _Sample('HEART', '96', 'bpm', Icons.favorite_outline);
      case 'phone_battery':
        return const _Sample('PHONE', '64', '%', Icons.battery_full);
      default:
        return const _Sample('VALUE', '42', '', Icons.data_object);
    }
  }
}

const Color _green = Color(0xFF10B981);

class _Sample {
  const _Sample(this.label, this.value, this.unit, this.icon, [this.accent]);

  final String label;
  final String value;
  final String unit;
  final IconData icon;
  final Color? accent;
}

/// Centres a real instrument and scales it into the preview strip.
class _Instrument extends StatelessWidget {
  const _Instrument({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return FittedBox(fit: BoxFit.contain, child: child);
  }
}

/// Miniature data readout: title on top, value and unit below.
Widget _dataReadout(
  BuildContext context, {
  required String label,
  required String value,
  required String unit,
  required IconData icon,
  Color? accent,
}) {
  final theme = Theme.of(context);
  final colors = theme.colorScheme;
  return Container(
    padding: const EdgeInsets.fromLTRB(7, 5, 7, 6),
    decoration: BoxDecoration(
      color: colors.surface,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.9)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 7,
                  letterSpacing: 0.6,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
            Icon(icon, size: 8, color: colors.primary),
          ],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 17,
                  height: 1.0,
                  fontWeight: FontWeight.w700,
                  color: accent ?? colors.onSurface,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (unit.isNotEmpty) ...[
              const SizedBox(width: 3),
              Text(
                unit,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 7,
                  height: 1.0,
                  fontWeight: FontWeight.w600,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ],
    ),
  );
}

/// Vertical vario bar with its colour ramp and a marker at the reading.
class _VarioBarPreview extends StatelessWidget {
  const _VarioBarPreview();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Row(
      children: [
        const SizedBox(width: 6),
        SizedBox(
          width: 10,
          height: 40,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFFEF4444),
                  Color(0xFFF59E0B),
                  Color(0xFF10B981),
                  Color(0xFF0EA5E9),
                  Color(0xFF3B82F6),
                ],
                stops: [0.0, 0.25, 0.5, 0.72, 1.0],
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        SizedBox(
          width: 8,
          height: 40,
          child: Align(
            alignment: const Alignment(0, -0.2),
            child: Container(height: 2, color: colors.onSurface),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'VARIO',
                style: TextStyle(
                  fontSize: 7,
                  letterSpacing: 0.6,
                  color: colors.onSurfaceVariant,
                ),
              ),
              Text(
                '+2.4 m/s',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: colors.onSurface,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Climb/sink trace behind a faint zero line.
class _VerticalGraphPreview extends StatelessWidget {
  const _VerticalGraphPreview();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CustomPaint(
      painter: _VerticalGraphPainter(colors),
      size: Size.infinite,
    );
  }
}

class _VerticalGraphPainter extends CustomPainter {
  _VerticalGraphPainter(this.colors);

  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    final zeroY = size.height * 0.55;
    canvas.drawLine(
      Offset(0, zeroY),
      Offset(size.width, zeroY),
      Paint()
        ..color = colors.outlineVariant
        ..strokeWidth = 1,
    );

    final path = Path();
    final fill = Path()..moveTo(0, zeroY);
    const values = [0.0, 0.35, -0.25, 0.5, 0.9, 0.4, 1.1, 0.7, 1.3];
    for (var i = 0; i < values.length; i++) {
      final x = size.width * i / (values.length - 1);
      final y = zeroY - values[i] * size.height * 0.3;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      fill.lineTo(x, y);
    }
    fill
      ..lineTo(size.width, zeroY)
      ..close();

    canvas.drawPath(
      fill,
      Paint()..color = colors.primary.withValues(alpha: 0.16),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = colors.primary,
    );
  }

  @override
  bool shouldRepaint(covariant _VerticalGraphPainter old) =>
      old.colors != colors;
}

/// Faint street grid with a flown track and the aircraft marker.
class _MapPreview extends StatelessWidget {
  const _MapPreview();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CustomPaint(painter: _MapPainter(colors), size: Size.infinite);
  }
}

class _MapPainter extends CustomPainter {
  _MapPainter(this.colors);

  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    final road = Paint()
      ..color = colors.outlineVariant.withValues(alpha: 0.7)
      ..strokeWidth = 1;

    canvas.drawLine(
      Offset(0, size.height * 0.34),
      Offset(size.width, size.height * 0.28),
      road,
    );
    canvas.drawLine(
      Offset(size.width * 0.28, 0),
      Offset(size.width * 0.36, size.height),
      road,
    );
    canvas.drawLine(
      Offset(0, size.height * 0.78),
      Offset(size.width, size.height * 0.7),
      road,
    );

    final track = Path()
      ..moveTo(size.width * 0.16, size.height * 0.82)
      ..quadraticBezierTo(
        size.width * 0.34,
        size.height * 0.2,
        size.width * 0.62,
        size.height * 0.42,
      )
      ..quadraticBezierTo(
        size.width * 0.8,
        size.height * 0.58,
        size.width * 0.88,
        size.height * 0.22,
      );
    canvas.drawPath(
      track,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..color = colors.primary,
    );

    // Start dot and current-position marker.
    canvas.drawCircle(
      Offset(size.width * 0.16, size.height * 0.82),
      2.4,
      Paint()..color = colors.primary.withValues(alpha: 0.6),
    );
    final tip = Offset(size.width * 0.88, size.height * 0.22);
    canvas.drawCircle(tip, 4.2, Paint()..color = colors.primary);
    canvas.drawCircle(
      tip,
      4.2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = colors.onPrimary,
    );
  }

  @override
  bool shouldRepaint(covariant _MapPainter old) => old.colors != colors;
}

/// Compass rose with a wind barb.
class _CompassPreview extends StatelessWidget {
  const _CompassPreview();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CustomPaint(painter: _CompassPainter(colors), size: Size.infinite);
  }
}

class _CompassPainter extends CustomPainter {
  _CompassPainter(this.colors);

  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.height * 0.42;
    final center = Offset(size.width * 0.5, size.height * 0.5);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = colors.outlineVariant,
    );

    final tick = Paint()
      ..color = colors.onSurfaceVariant.withValues(alpha: 0.6)
      ..strokeWidth = 1;
    for (var i = 0; i < 12; i++) {
      final angle = i * 30 * (3.1415926535 / 180);
      final outer = center + Offset.fromDirection(angle, radius);
      final inner = center + Offset.fromDirection(angle, radius - 2.4);
      canvas.drawLine(inner, outer, tick);
    }

    // Needle pointing north-east and a wind arrow from the west.
    canvas.drawLine(
      center,
      center + Offset.fromDirection(-1.1, radius * 0.85),
      Paint()
        ..color = colors.primary
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      center,
      center + Offset.fromDirection(1.1, radius * 0.45),
      Paint()
        ..color = colors.error
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(center, 2, Paint()..color = colors.onSurface);

    _paintText(canvas, 'N', Offset(center.dx, center.dy - radius - 6), colors);
    _paintText(
      canvas,
      '12 km/h',
      Offset(size.width * 0.74, size.height * 0.86),
      colors,
      size: 6.5,
    );
  }

  void _paintText(
    Canvas canvas,
    String text,
    Offset center,
    ColorScheme colors, {
    double size = 7,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w600,
          color: colors.onSurfaceVariant,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      Offset(center.dx - painter.width / 2, center.dy - painter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant _CompassPainter old) => old.colors != colors;
}

/// Waypoint marker with the leg leading to it.
class _WaypointPreview extends StatelessWidget {
  const _WaypointPreview({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Icon(icon, size: 14, color: colors.primary),
              const SizedBox(width: 5),
              for (var i = 0; i < 5; i++) ...[
                Container(
                  width: 6,
                  height: 1.4,
                  color: colors.primary.withValues(alpha: 0.55),
                ),
                const SizedBox(width: 2),
              ],
            ],
          ),
        ),
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: colors.primary, width: 1.6),
          ),
          child: Icon(icon, size: 8, color: colors.primary),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 6.5,
            letterSpacing: 0.5,
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// Route between task waypoints, optionally with a start cylinder.
class _TaskPreview extends StatelessWidget {
  const _TaskPreview({required this.cylinder});

  final bool cylinder;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CustomPaint(
      painter: _TaskPainter(colors, cylinder: cylinder),
      size: Size.infinite,
    );
  }
}

class _TaskPainter extends CustomPainter {
  _TaskPainter(this.colors, {required this.cylinder});

  final ColorScheme colors;
  final bool cylinder;

  @override
  void paint(Canvas canvas, Size size) {
    final start = Offset(size.width * 0.12, size.height * 0.72);
    final turn = Offset(size.width * 0.42, size.height * 0.24);
    final goal = Offset(size.width * 0.86, size.height * 0.6);

    if (cylinder) {
      canvas.drawCircle(
        start,
        size.height * 0.22,
        Paint()..color = colors.primary.withValues(alpha: 0.18),
      );
      canvas.drawCircle(
        start,
        size.height * 0.22,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = colors.primary,
      );
    }

    final route = Path()
      ..moveTo(start.dx, start.dy)
      ..lineTo(turn.dx, turn.dy)
      ..lineTo(goal.dx, goal.dy);
    canvas.drawPath(
      route,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..color = colors.primary,
    );

    final marker = Paint()..color = colors.onSurface;
    canvas.drawCircle(turn, 2.2, marker);
    canvas.drawCircle(goal, 3.2, Paint()..color = colors.primary);
    canvas.drawCircle(
      goal,
      3.2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = colors.onPrimary,
    );
  }

  @override
  bool shouldRepaint(covariant _TaskPainter old) =>
      old.colors != colors || old.cylinder != cylinder;
}

/// One-line status bar: icon, readouts and page dots.
class _StatusLinePreview extends StatelessWidget {
  const _StatusLinePreview();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    Widget bar(double width) => Container(
      width: width,
      height: 5,
      decoration: BoxDecoration(
        color: colors.onSurfaceVariant.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(3),
      ),
    );

    return Row(
      children: [
        Icon(Icons.flight, size: 10, color: colors.primary),
        const SizedBox(width: 6),
        bar(22),
        const SizedBox(width: 6),
        bar(14),
        const Spacer(),
        Icon(Icons.battery_full, size: 9, color: colors.onSurfaceVariant),
        const SizedBox(width: 8),
        for (var i = 0; i < 3; i++) ...[
          Container(
            width: 4,
            height: 4,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i == 0 ? colors.primary : colors.outlineVariant,
            ),
          ),
          const SizedBox(width: 2),
        ],
      ],
    );
  }
}

/// Round start/stop flight button.
class _FlightButtonPreview extends StatelessWidget {
  const _FlightButtonPreview();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: Container(
        width: 84,
        height: 30,
        decoration: BoxDecoration(
          color: colors.primary,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.play_arrow, size: 12, color: colors.onPrimary),
            const SizedBox(width: 5),
            Container(
              width: 26,
              height: 4,
              decoration: BoxDecoration(
                color: colors.onPrimary.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rows of label/value pairs, like the data monitor.
class _RowsPreview extends StatelessWidget {
  const _RowsPreview({required this.rows});

  final int rows;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Widget bar(double width, {double alpha = 0.45}) => Container(
      width: width,
      height: 4,
      decoration: BoxDecoration(
        color: colors.onSurfaceVariant.withValues(alpha: alpha),
        borderRadius: BorderRadius.circular(2),
      ),
    );

    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        for (var i = 0; i < rows; i++)
          Row(
            children: [bar(26 - i * 2), const Spacer(), bar(16, alpha: 0.75)],
          ),
      ],
    );
  }
}

/// Bluetooth sensor with a signal bar and a battery hint.
class _DebugSensorPreview extends StatelessWidget {
  const _DebugSensorPreview();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(Icons.bluetooth_searching, size: 14, color: colors.primary),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final width in const [34.0, 24.0, 40.0]) ...[
                Container(
                  width: width,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 3),
                  decoration: BoxDecoration(
                    color: colors.onSurfaceVariant.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
            ],
          ),
        ),
        Icon(Icons.battery_std, size: 11, color: colors.onSurfaceVariant),
      ],
    );
  }
}
