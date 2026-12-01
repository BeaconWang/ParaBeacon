import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Altitude as an aircraft-style altimeter: a round face with a 360° tick
/// ring, a long hundreds hand, a short thousands hand and a rolling digit drum
/// showing the altitude in metres.
///
/// The last drum digit scrolls between whole metres, so the instrument keeps
/// moving smoothly while the replay cursor advances.
class AltitudeWheel extends StatelessWidget {
  const AltitudeWheel({
    super.key,
    required this.altitude,
    required this.label,
    this.hasData = true,
    this.size = 96,
  });

  /// Altitude in metres.
  final double altitude;

  /// Short caption printed above the dial (e.g. "ALT").
  final String label;

  /// When false (e.g. inside a data gap) the hands rest at zero and the drum
  /// shows a dash.
  final bool hasData;

  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surface = theme.colorScheme.surface.withAlpha(232);
    final value = hasData && altitude.isFinite ? altitude : 0.0;
    return Semantics(
      label: '$label ${hasData ? altitude.round() : '—'} m',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              label,
              maxLines: 1,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 8,
                letterSpacing: 0.6,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 2),
          SizedBox(
            width: size,
            height: size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _AltimeterFacePainter(
                      value: value,
                      surfaceColor: surface,
                      outlineColor: theme.colorScheme.outlineVariant.withAlpha(
                        160,
                      ),
                      tickColor: theme.colorScheme.onSurface.withAlpha(150),
                      handColor: theme.colorScheme.onSurface,
                      hundredsColor: theme.colorScheme.primary,
                    ),
                  ),
                ),
                // Digital drum, sitting just below the hands' hub so it stays
                // clear of the tick ring.
                Align(
                  alignment: const Alignment(0, 0.26),
                  child: _AltitudeDrum(
                    value: value,
                    hasData: hasData,
                    size: size,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The rolling digit window shared with the altimeter face.
class _AltitudeDrum extends StatelessWidget {
  const _AltitudeDrum({
    required this.value,
    required this.hasData,
    required this.size,
  });

  final double value;
  final bool hasData;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final digitHeight = size * 0.2;
    final digitWidth = size * 0.105;
    final digitStyle = TextStyle(
      fontSize: size * 0.15,
      height: 1,
      fontWeight: FontWeight.w700,
      color: theme.colorScheme.onInverseSurface,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    Widget drumCell(String text) => SizedBox(
      width: digitWidth,
      height: digitHeight,
      child: Center(child: Text(text, style: digitStyle)),
    );

    Widget rollingCell(int current, double fraction) => SizedBox(
      width: digitWidth,
      height: digitHeight,
      child: ClipRect(
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: -fraction.clamp(0.0, 0.999) * digitHeight,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: digitHeight,
                    child: Center(child: Text('$current', style: digitStyle)),
                  ),
                  SizedBox(
                    height: digitHeight,
                    child: Center(
                      child: Text('${(current + 1) % 10}', style: digitStyle),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    final whole = hasData ? value.floor() : 0;
    final fraction = hasData ? (value - whole).clamp(0.0, 0.999) : 0.0;
    final digits = whole.toString().split('');
    final lastDigit = int.tryParse(digits.last);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: size * 0.045,
        vertical: size * 0.012,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.inverseSurface.withAlpha(242),
        borderRadius: BorderRadius.circular(size * 0.05),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (!hasData || lastDigit == null)
            drumCell('—')
          else ...[
            for (final digit in digits.sublist(0, digits.length - 1))
              drumCell(digit),
            rollingCell(lastDigit, fraction),
          ],
          SizedBox(width: size * 0.028),
          Text(
            'm',
            style: TextStyle(
              fontSize: size * 0.095,
              height: 1,
              color: theme.colorScheme.onInverseSurface.withAlpha(210),
            ),
          ),
        ],
      ),
    );
  }
}

class _AltimeterFacePainter extends CustomPainter {
  const _AltimeterFacePainter({
    required this.value,
    required this.surfaceColor,
    required this.outlineColor,
    required this.tickColor,
    required this.handColor,
    required this.hundredsColor,
  });

  final double value;
  final Color surfaceColor;
  final Color outlineColor;
  final Color tickColor;
  final Color handColor;
  final Color hundredsColor;

  /// Angle for [v] on a scale where one full turn covers [period] metres,
  /// starting at 12 o'clock and running clockwise.
  static double _angleFor(double v, double period) =>
      -math.pi / 2 + (v % period) / period * 2 * math.pi;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;

    canvas.drawCircle(center, radius - 0.5, Paint()..color = surfaceColor);
    canvas.drawCircle(
      center,
      radius - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = outlineColor,
    );

    // 360° tick ring: 60 ticks, one major every 6.
    for (var i = 0; i < 60; i++) {
      final angle = -math.pi / 2 + i * 2 * math.pi / 60;
      final direction = Offset(math.cos(angle), math.sin(angle));
      final isMajor = i % 6 == 0;
      final outer = radius * 0.9;
      final inner = outer - (isMajor ? radius * 0.12 : radius * 0.06);
      canvas.drawLine(
        center + direction * inner,
        center + direction * outer,
        Paint()
          ..color = tickColor
          ..strokeWidth = isMajor ? 1.6 : 1,
      );
    }

    // Thousands hand (short) under the hundreds hand (long).
    void hand(double angle, double length, double width, Color color) {
      final direction = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center,
        center + direction * length,
        Paint()
          ..color = color
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round,
      );
    }

    hand(
      _angleFor(value, 10000),
      radius * 0.5,
      math.max(3.0, radius * 0.07),
      handColor,
    );
    hand(
      _angleFor(value, 1000),
      radius * 0.72,
      math.max(1.4, radius * 0.03),
      hundredsColor,
    );
    canvas.drawCircle(
      center,
      math.max(2.5, radius * 0.06),
      Paint()..color = handColor,
    );
  }

  @override
  bool shouldRepaint(covariant _AltimeterFacePainter old) {
    return old.value != value ||
        old.surfaceColor != surfaceColor ||
        old.outlineColor != outlineColor ||
        old.tickColor != tickColor ||
        old.handColor != handColor ||
        old.hundredsColor != hundredsColor;
  }
}
