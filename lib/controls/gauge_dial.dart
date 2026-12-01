import 'dart:math' as math;

import 'package:flutter/material.dart';

/// One coloured segment of a [GaugeDial] scale band.
class GaugeBand {
  const GaugeBand({required this.from, required this.to, required this.color});

  final double from;
  final double to;
  final Color color;
}

/// A compact speedometer-style dial: a 270° scale starting at the bottom-left
/// and sweeping clockwise, tick marks, a needle and a digital readout sitting
/// in the bottom gap of the scale.
///
/// Used by the replay's ground-speed and vertical-speed instruments; [bands]
/// paint a coloured scale (e.g. the vario ramp) while [bandColor] paints a
/// single-colour band.
class GaugeDial extends StatelessWidget {
  const GaugeDial({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.caption,
    required this.readout,
    required this.unit,
    this.bands = const [],
    this.bandColor,
    this.tickStep = 1,
    this.majorTickStep = 5,
    this.size = 96,
    this.accentColor,
  });

  /// Needle position (clamped into [min]..[max]).
  final double value;
  final double min;
  final double max;

  /// Small caption printed above the dial (e.g. "SPD").
  final String caption;

  /// Text shown inside the dial (already formatted, e.g. "+1.8" or "—").
  final String readout;
  final String unit;

  final List<GaugeBand> bands;
  final Color? bandColor;
  final double tickStep;
  final double majorTickStep;
  final double size;

  /// Tints the caption and the digital readout (e.g. the speed zone colour).
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surface = theme.colorScheme.surface.withAlpha(232);
    return Semantics(
      label: '$caption $readout $unit',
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
              caption,
              maxLines: 1,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: (size * 0.1).clamp(9.0, 12.0),
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: accentColor ?? theme.colorScheme.onSurfaceVariant,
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
                    painter: _GaugeDialPainter(
                      value: value.clamp(min, max),
                      min: min,
                      max: max,
                      bands: bands,
                      bandColor: bandColor ?? theme.colorScheme.primary,
                      tickStep: tickStep,
                      majorTickStep: majorTickStep,
                      surfaceColor: surface,
                      outlineColor: theme.colorScheme.outlineVariant.withAlpha(
                        160,
                      ),
                      tickColor: theme.colorScheme.onSurface.withAlpha(150),
                      needleColor: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
                Align(
                  alignment: const Alignment(0, 0.6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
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
                            color: accentColor,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(width: 2),
                        Text(
                          unit,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: size * 0.1,
                            fontWeight: FontWeight.w600,
                            color:
                                accentColor ??
                                theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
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

class _GaugeDialPainter extends CustomPainter {
  const _GaugeDialPainter({
    required this.value,
    required this.min,
    required this.max,
    required this.bands,
    required this.bandColor,
    required this.tickStep,
    required this.majorTickStep,
    required this.surfaceColor,
    required this.outlineColor,
    required this.tickColor,
    required this.needleColor,
  });

  final double value;
  final double min;
  final double max;
  final List<GaugeBand> bands;
  final Color bandColor;
  final double tickStep;
  final double majorTickStep;
  final Color surfaceColor;
  final Color outlineColor;
  final Color tickColor;
  final Color needleColor;

  /// Bottom-left to bottom-right, sweeping clockwise like a speedometer.
  static const double _startAngle = math.pi * 0.75;
  static const double _sweep = math.pi * 1.5;
  static const double _bandWidth = 7;

  double get _span => (max - min).abs() < 1e-9 ? 1.0 : (max - min);

  double _angleFor(double v) =>
      _startAngle + _sweep * ((v.clamp(min, max) - min) / _span);

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final bandRadius = radius - _bandWidth / 2 - 1;

    // Dial face.
    canvas.drawCircle(center, radius - 0.5, Paint()..color = surfaceColor);
    canvas.drawCircle(
      center,
      radius - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = outlineColor,
    );

    // Scale band: coloured segments when provided, otherwise one flat colour.
    final bandRect = Rect.fromCircle(center: center, radius: bandRadius);
    if (bands.isEmpty) {
      canvas.drawArc(
        bandRect,
        _startAngle,
        _sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _bandWidth
          ..color = bandColor.withAlpha(235),
      );
    } else {
      for (final band in bands) {
        final from = _angleFor(band.from);
        final to = _angleFor(band.to);
        if (to <= from) continue;
        canvas.drawArc(
          bandRect,
          from,
          to - from,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = _bandWidth
            ..color = band.color.withAlpha(235),
        );
      }
    }

    // Tick marks, longer on the major steps.
    final steps = math.max(1, (_span / tickStep).round());
    final majorEvery = math.max(1, (majorTickStep / tickStep).round());
    for (var i = 0; i <= steps; i++) {
      final angle = _angleFor(min + i * tickStep);
      final direction = Offset(math.cos(angle), math.sin(angle));
      final isMajor = i % majorEvery == 0;
      final outer = bandRadius - _bandWidth - 1;
      final inner = outer - (isMajor ? 5 : 2.5);
      canvas.drawLine(
        center + direction * inner,
        center + direction * outer,
        Paint()
          ..color = tickColor
          ..strokeWidth = isMajor ? 1.6 : 1,
      );
    }

    // Needle.
    final angle = _angleFor(value);
    final direction = Offset(math.cos(angle), math.sin(angle));
    final needleLength = bandRadius - _bandWidth - 3;
    canvas.drawLine(
      center - direction * 4,
      center + direction * needleLength,
      Paint()
        ..color = needleColor
        ..strokeWidth = math.max(2.5, radius * 0.06)
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      center,
      math.max(3.0, radius * 0.075),
      Paint()..color = needleColor,
    );
  }

  @override
  bool shouldRepaint(covariant _GaugeDialPainter old) {
    return old.value != value ||
        old.min != min ||
        old.max != max ||
        old.bands != bands ||
        old.bandColor != bandColor ||
        old.tickStep != tickStep ||
        old.majorTickStep != majorTickStep ||
        old.surfaceColor != surfaceColor ||
        old.outlineColor != outlineColor ||
        old.tickColor != tickColor ||
        old.needleColor != needleColor;
  }
}
