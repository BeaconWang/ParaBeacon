import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Instrument palette: a blue glass ball with an amber pointer, so the
/// instrument stands out against the map instead of following the theme.
const Color _ballBase = Color(0xFF0E3550);
const Color _ballHighlight = Color(0xFF3C7EA0);
const Color _pointerColor = Color(0xFFFFC107);
const Color _accentText = Color(0xFFB26500);

/// Altitude as a rolling ball: a sphere with a scale printed on it that rolls
/// up as the aircraft climbs, and a fixed pointer in the middle marking the
/// altitude under it.
///
/// The ball turns like a drum: every [_stepMeters] of altitude is [_stepAngle]
/// of rotation, so the printed numbers slide past the pointer and foreshorten
/// towards the edges of the sphere.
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

  /// Short caption printed above the instrument (e.g. "ALT").
  final String label;

  /// When false (e.g. inside a data gap) the ball stops rolling and the value
  /// is replaced by a dash.
  final bool hasData;

  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surface = theme.colorScheme.surface.withAlpha(232);
    final value = hasData && altitude.isFinite ? altitude : 0.0;
    final readout = hasData ? '${altitude.round()} m' : '—';

    return Semantics(
      label: '$label ${hasData ? altitude.round() : '—'} m',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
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
                    fontSize: (size * 0.1).clamp(9.0, 12.0),
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: _accentText,
                  ),
                ),
              ),
              SizedBox(width: size * 0.045),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  readout,
                  maxLines: 1,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontSize: size * 0.165,
                    fontWeight: FontWeight.w800,
                    color: _accentText,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          SizedBox(
            width: size,
            height: size,
            child: CustomPaint(
              painter: _AltitudeBallPainter(
                altitude: value,
                hasData: hasData,
                faceColor: surface,
                outlineColor: theme.colorScheme.outlineVariant.withAlpha(160),
                ballColor: _ballBase,
                ballHighlight: _ballHighlight,
                digitColor: Colors.white,
                indexColor: Colors.white.withAlpha(205),
                currentColor: _pointerColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AltitudeBallPainter extends CustomPainter {
  const _AltitudeBallPainter({
    required this.altitude,
    required this.hasData,
    required this.faceColor,
    required this.outlineColor,
    required this.ballColor,
    required this.ballHighlight,
    required this.digitColor,
    required this.indexColor,
    required this.currentColor,
  });

  final double altitude;
  final bool hasData;
  final Color faceColor;
  final Color outlineColor;
  final Color ballColor;
  final Color ballHighlight;
  final Color digitColor;
  final Color indexColor;
  final Color currentColor;

  /// Metres of altitude per number printed on the ball.
  static const double _stepMeters = 10;

  /// Rotation of the ball per printed step.
  static const double _stepAngle = 0.52;

  /// Half the visible arc of the front hemisphere, in radians.
  static const double _visibleArc = 1.35;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final ballRadius = radius * 0.72;
    final ballRect = Rect.fromCircle(center: center, radius: ballRadius);

    // Dial face.
    canvas.drawCircle(center, radius - 0.5, Paint()..color = faceColor);
    canvas.drawCircle(
      center,
      radius - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = outlineColor,
    );

    // The ball itself: a shaded sphere so it reads as a rolling drum.
    canvas.drawCircle(
      center,
      ballRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [ballHighlight, ballColor],
          center: const Alignment(-0.35, -0.45),
          radius: 1.0,
        ).createShader(ballRect),
    );
    canvas.drawCircle(
      center,
      ballRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = outlineColor,
    );

    // Scale printed on the ball. Values below the current altitude roll
    // downwards, higher values sit above the pointer.
    final fontSize = size.shortestSide * 0.15;
    final firstIndex =
        (altitude / _stepMeters).floor() -
        (_visibleArc / _stepAngle).ceil() -
        1;
    final lastIndex =
        (altitude / _stepMeters).floor() +
        (_visibleArc / _stepAngle).ceil() +
        1;
    for (var index = firstIndex; hasData && index <= lastIndex; index++) {
      final value = index * _stepMeters;
      final theta = (altitude - value) / _stepMeters * _stepAngle;
      if (theta.abs() >= _visibleArc) continue;
      final cos = math.cos(theta);
      if (cos <= 0.06) continue;
      final y = center.dy + math.sin(theta) * ballRadius * 0.94;
      final isCurrent =
          (altitude - value).abs() <= _stepMeters / 2 &&
          theta.abs() < _stepAngle / 2;
      _paintNumber(
        canvas,
        '${value.toInt()}',
        Offset(center.dx, y),
        cos,
        isCurrent
            ? currentColor
            : digitColor.withAlpha((70 + 185 * cos).round().clamp(0, 255)),
        fontSize,
        bold: isCurrent,
      );
    }

    // Fixed pointer in the middle marking the altitude under it.
    final indexY = center.dy;
    final outer = ballRadius * 0.08;
    final innerGap = ballRadius * 0.58;
    final linePaint = Paint()
      ..color = indexColor
      ..strokeWidth = math.max(1.4, radius * 0.03)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(center.dx - ballRadius + outer, indexY),
      Offset(center.dx - innerGap, indexY),
      linePaint,
    );
    canvas.drawLine(
      Offset(center.dx + ballRadius - outer, indexY),
      Offset(center.dx + innerGap, indexY),
      linePaint,
    );

    // Arrow heads pointing at the number under the pointer.
    final head = radius * 0.075;
    final headPaint = Paint()..color = indexColor;
    canvas.drawPath(
      Path()
        ..moveTo(center.dx - innerGap + head, indexY)
        ..lineTo(center.dx - innerGap, indexY - head * 0.62)
        ..lineTo(center.dx - innerGap, indexY + head * 0.62)
        ..close(),
      headPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(center.dx + innerGap - head, indexY)
        ..lineTo(center.dx + innerGap, indexY - head * 0.62)
        ..lineTo(center.dx + innerGap, indexY + head * 0.62)
        ..close(),
      headPaint,
    );
  }

  /// Draws a number on the ball, squashed horizontally as it wraps away from
  /// the front of the sphere.
  void _paintNumber(
    Canvas canvas,
    String text,
    Offset position,
    double foreshortening,
    Color color,
    double fontSize, {
    required bool bold,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          height: 1,
          color: color,
          fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas.save();
    canvas.translate(position.dx, position.dy);
    canvas.scale(foreshortening.clamp(0.2, 1.0), 1.0);
    painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AltitudeBallPainter old) {
    return old.altitude != altitude ||
        old.hasData != hasData ||
        old.faceColor != faceColor ||
        old.outlineColor != outlineColor ||
        old.ballColor != ballColor ||
        old.ballHighlight != ballHighlight ||
        old.digitColor != digitColor ||
        old.indexColor != indexColor;
  }
}
