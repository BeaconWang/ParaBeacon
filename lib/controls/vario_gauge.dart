import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Vario scale: sink → cool, lift → warm, matching the replay track colours.
const List<(double, double, Color)> _varioBands = [
  (-7.0, -3.0, Color(0xFFFF3B30)),
  (-3.0, -1.5, Color(0xFF3B82F6)),
  (-1.5, -0.3, Color(0xFF6AB7FF)),
  (-0.3, 0.3, Color(0xFFBAC9CC)),
  (0.3, 1.5, Color(0xFFD4FF6A)),
  (1.5, 3.0, Color(0xFF72FF70)),
  (3.0, 7.0, Color(0xFF13FF43)),
];

/// Colour of [v] on the vario ramp.
Color _varioColor(double v) {
  for (final band in _varioBands) {
    if (v < band.$2) return band.$3;
  }
  return _varioBands.last.$3;
}

/// Vertical speed as a left half-circle dial: a coloured scale along the arc
/// (+7 m/s at the top, 0 on the left, -7 m/s at the bottom), tick marks and a
/// pointer swinging from the centre, with the scale printed down the right
/// edge.
class VarioGauge extends StatelessWidget {
  const VarioGauge({
    super.key,
    required this.verticalSpeed,
    required this.label,
    this.hasData = true,
    this.size = 96,
  });

  /// Top (or bottom) of the scale in m/s; the half-circle covers ±[maxScale].
  static const double maxScale = 7.0;

  /// Signed levels printed along the right edge of the scale.
  static const List<double> tickLevels = [7, 5, 3, 0, -3, -5, -7];

  /// Vertical speed in m/s; clamped to the scale for the pointer.
  final double verticalSpeed;

  /// Short caption printed above the gauge (e.g. "VARIO").
  final String label;

  /// When false (e.g. inside a data gap) the pointer rests at zero and the
  /// number is replaced by a dash.
  final bool hasData;

  /// Height of the half-circle in logical pixels.
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surface = theme.colorScheme.surface.withAlpha(232);
    final value = verticalSpeed.isFinite ? verticalSpeed : 0.0;
    final readout = hasData
        ? '${value >= 0 ? '+' : ''}${value.toStringAsFixed(1)}'
        : '—';
    final radius = size / 2;
    final labelFontSize = (size * 0.115).clamp(8.0, 13.0);
    final labelWidth = size * 0.34;
    final gap = size * 0.045;
    final accent = Color.lerp(
      _varioColor(hasData ? value : 0.0),
      Colors.black,
      0.3,
    )!;
    final labelStyle = theme.textTheme.labelSmall?.copyWith(
      fontSize: labelFontSize,
      height: 1,
      fontWeight: FontWeight.w700,
      color: theme.colorScheme.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return Semantics(
      label: '$label ${hasData ? readout : '—'} m/s',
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
                    color: accent,
                  ),
                ),
              ),
              SizedBox(width: gap),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      readout,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontSize: size * 0.165,
                        fontWeight: FontWeight.w800,
                        color: accent,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 2),
                    Text(
                      'm/s',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: size * 0.1,
                        fontWeight: FontWeight.w600,
                        color: accent,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          SizedBox(
            width: radius + gap + labelWidth,
            height: size,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  top: 0,
                  width: radius,
                  height: size,
                  child: CustomPaint(
                    painter: _VarioHalfDialPainter(
                      value: hasData ? value : 0.0,
                      faceColor: surface,
                      outlineColor: theme.colorScheme.outlineVariant.withAlpha(
                        160,
                      ),
                      tickColor: theme.colorScheme.onSurface.withAlpha(160),
                      needleColor: accent,
                    ),
                  ),
                ),
                for (final level in tickLevels)
                  Positioned(
                    left: radius + gap,
                    top:
                        size / 2 -
                        (level / maxScale) * radius -
                        labelFontSize / 2,
                    width: labelWidth,
                    height: labelFontSize,
                    child: Text(
                      level > 0
                          ? '+${level.toInt()}'
                          : level.toInt().toString(),
                      style: labelStyle,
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

class _VarioHalfDialPainter extends CustomPainter {
  const _VarioHalfDialPainter({
    required this.value,
    required this.faceColor,
    required this.outlineColor,
    required this.tickColor,
    required this.needleColor,
  });

  final double value;
  final Color faceColor;
  final Color outlineColor;
  final Color tickColor;
  final Color needleColor;

  static const double _bandWidth = 5;

  /// +maxScale points up, 0 points left, -maxScale points down.
  static double _angleFor(double v) =>
      math.pi + (v / VarioGauge.maxScale) * (math.pi / 2);

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.height / 2;
    final center = Offset(size.width, size.height / 2);
    final circleRect = Rect.fromCircle(center: center, radius: radius - 1);

    // Left half of the circle: flat edge on the right, arc on the left.
    final shape = Path()
      ..addArc(circleRect, math.pi / 2, math.pi)
      ..close();
    canvas.drawPath(shape, Paint()..color = faceColor);

    // Coloured scale band hugging the arc.
    final bandRadius = radius - _bandWidth - 2;
    final bandRect = Rect.fromCircle(center: center, radius: bandRadius);
    for (final band in _varioBands) {
      // Higher values sit at smaller angles, so the arc starts at the upper
      // bound of the band and sweeps towards the lower one.
      final start = _angleFor(band.$2);
      final sweep = _angleFor(band.$1) - start;
      canvas.drawArc(
        bandRect,
        start,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _bandWidth
          ..color = band.$3.withAlpha(235),
      );
    }

    // Scale: a tick per 1 m/s, longer on the labelled 2 m/s steps.
    final tickInner = bandRadius - _bandWidth / 2 - 1;
    for (var v = -VarioGauge.maxScale; v <= VarioGauge.maxScale; v += 1) {
      final angle = _angleFor(v);
      final direction = Offset(math.cos(angle), math.sin(angle));
      final isMajor = VarioGauge.tickLevels.contains(v);
      final inner = tickInner - (isMajor ? radius * 0.13 : radius * 0.07);
      canvas.drawLine(
        center + direction * inner,
        center + direction * tickInner,
        Paint()
          ..color = tickColor
          ..strokeWidth = isMajor ? 1.5 : 1,
      );
    }

    // Pointer from the centre of the half-circle.
    final angle = _angleFor(
      value.clamp(-VarioGauge.maxScale, VarioGauge.maxScale),
    );
    final direction = Offset(math.cos(angle), math.sin(angle));
    final needleLength = tickInner - radius * 0.03;
    canvas.drawLine(
      center,
      center + direction * needleLength,
      Paint()
        ..color = needleColor
        ..strokeWidth = math.max(2.2, radius * 0.045)
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      center,
      math.max(2.8, radius * 0.06),
      Paint()..color = needleColor,
    );

    canvas.drawPath(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = outlineColor,
    );
  }

  @override
  bool shouldRepaint(covariant _VarioHalfDialPainter old) {
    return old.value != value ||
        old.faceColor != faceColor ||
        old.outlineColor != outlineColor ||
        old.tickColor != tickColor ||
        old.needleColor != needleColor;
  }
}
