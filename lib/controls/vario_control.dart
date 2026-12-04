import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/flight_data_provider.dart';
import 'decimal_places.dart';
import 'vario_spectrum_gauges.dart' show varioSpectrumStateColor;

export '../data/vario_color_palette.dart' show varioColorFor;

/// XCTrack-style vario bar: a segmented light column that grows up for lift and
/// down for sink from a golden zero baseline, over a five-level scale.
///
/// The instrument reproduces the reference `VARIO BAR` card: recessed housing,
/// striped light column, per-level scale annotations, a green zero marker with
/// side triangles, a peak-hold float, and a reading badge that slides along the
/// column. The optional glass mode keeps the same layout with a translucent
/// bottle housing and a bright sheen. Both the sliding badge ([showReadout])
/// and the y-axis annotations ([showScale]) can be switched off.
class VarioControl extends StatefulWidget {
  /// Optional override for the vertical speed in m/s. When null the value is
  /// read from the shared flight-data source.
  final double? verticalSpeed;

  /// Absolute scale limit in m/s for the column extent.
  final double maxScale;

  /// Whether to render the gauge as a glass vessel with a liquid surface.
  final bool liquidGlass;

  /// Whether the sliding reading badge is drawn next to the column.
  final bool showReadout;

  /// Whether the y-axis annotations (tick lines and ±labels) are drawn.
  final bool showScale;

  const VarioControl({
    super.key,
    this.verticalSpeed,
    this.maxScale = 7.0,
    this.liquidGlass = false,
    this.showReadout = true,
    this.showScale = true,
  });

  @override
  State<VarioControl> createState() => _VarioControlState();
}

class _VarioControlState extends State<VarioControl> {
  /// Largest reading seen since this gauge was mounted, used by the peak float.
  double _peak = 0.0;

  @override
  Widget build(BuildContext context) {
    final value =
        widget.verticalSpeed ?? FlightDataProvider.of(context).verticalSpeed;
    if (value.isFinite && value.abs() > _peak.abs()) {
      _peak = value;
    }
    final precision = DecimalPlacesScope.rangeOf(context, 'valueDecimals');

    Widget painterFor(double reading) => CustomPaint(
      painter: _VarioBarPainter(
        value: reading,
        maxScale: widget.maxScale,
        liquidGlass: widget.liquidGlass,
        showReadout: widget.showReadout,
        showScale: widget.showScale,
        peak: _peak,
        precision: precision,
        theme: Theme.of(context),
      ),
      child: const SizedBox.expand(),
    );

    if (!widget.liquidGlass) return painterFor(value);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: value, end: value),
      duration: const Duration(milliseconds: 480),
      curve: Curves.easeOutCubic,
      builder: (context, animatedValue, child) => painterFor(animatedValue),
      child: const SizedBox.expand(),
    );
  }
}

class _VarioBarPainter extends CustomPainter {
  final double value;
  final double maxScale;
  final bool liquidGlass;
  final bool showReadout;
  final bool showScale;
  final double peak;
  final DecimalPlaceRange? precision;
  final ThemeData theme;

  _VarioBarPainter({
    required this.value,
    required this.maxScale,
    required this.liquidGlass,
    required this.showReadout,
    required this.showScale,
    required this.peak,
    required this.precision,
    required this.theme,
  });

  /// Reference card coordinate space. The *ink box* of the card - from the
  /// left-hand `±` labels to the right-hand reading badge - is mapped onto the
  /// whole control area, so the instrument always fills its tile.
  static const double _inkLeft = 40;
  static const double _inkRight = 236;
  static const double _inkTop = 14;
  static const double _inkBottom = 326;

  /// Breathing room around the ink box, so the housing and badge strokes never
  /// sit on - or get clipped by - the edge of the control.
  static const double _gutter = 8;

  /// Ink box when the annotations are switched off: the zero marker triangles
  /// become the outermost elements, so the column grows into the freed width.
  static const double _inkLeftNoScale = 62;
  static const double _inkRightNoReadout = 158;

  static const double _midY = 170; // Zero baseline.
  static const double _halfHeight = 146; // ±max scale extent (y 24 … 316).
  static const double _barLeft = 78;
  static const double _barRight = 142;
  static const double _segmentPitch = 7.3;
  static const double _segmentOn = 5.6;

  static const Color _climb1 = Color(0xFF10B981);
  static const Color _climb2 = Color(0xFF84CC16);
  static const Color _climb3 = Color(0xFFEAB308);
  static const Color _climb4 = Color(0xFFF59E0B);
  static const Color _climb5 = Color(0xFFEF4444);
  static const Color _climb6 = Color(0xFFEC4899);
  static const Color _sink1 = Color(0xFF06B6D4);
  static const Color _sink2 = Color(0xFF0EA5E9);
  static const Color _sink3 = Color(0xFF3B82F6);
  static const Color _sink4 = Color(0xFF6366F1);
  static const Color _sink5 = Color(0xFF8B5CF6);
  static const Color _sink6 = Color(0xFFC026D3);

  static const Color _green = Color(0xFF10B981);
  static const Color _labelSlate = Color(0xFF64748B);
  static const Color _ink = Color(0xFF0F172A);
  static const Color _inkOnDark = Color(0xFFF8FAFC);
  static const Color _bezelLight = Color(0xFFCBD5E1);
  static const Color _bezelDark = Color(0xFF334155);
  static const Color _capLight = Color(0xFFE2E8F0);
  static const Color _capDark = Color(0xFF1E293B);

  /// Horizontal ink extent of the instruments that are currently drawn,
  /// including the outer gutter.
  double get _contentLeft =>
      (showScale ? _inkLeft : _inkLeftNoScale) - _gutter;

  double get _contentRight =>
      (showReadout ? _inkRight : _inkRightNoReadout) + _gutter;

  double get _contentTop => _inkTop - _gutter;

  double get _contentBottom => _inkBottom + _gutter;

  /// Per-axis stretch applied to the reference layout.
  double _sx = 1;
  double _sy = 1;

  /// Uniform reference for stroke widths, corner radii and glyph sizes, so the
  /// stretched layout keeps crisp, undistorted pens and type.
  double _pen = 1;

  bool get _isDark => theme.brightness == Brightness.dark;

  double get _scale => maxScale > 0 && maxScale.isFinite ? maxScale : 1.0;

  double _x(double designX) => (designX - _contentLeft) * _sx;

  double _y(double designY) => (designY - _contentTop) * _sy;

  double _px(double designLength) => designLength * _pen;

  Rect _rect(double l, double t, double w, double h) =>
      Rect.fromLTWH(_x(l), _y(t), w * _sx, h * _sy);

  double _yFor(double reading) => _y(_designYFor(reading));

  /// Reading position in reference-card units.
  double _designYFor(double reading) =>
      _midY - (reading / _scale) * _halfHeight;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    _sx = size.width / (_contentRight - _contentLeft);
    _sy = size.height / (_contentBottom - _contentTop);
    _pen = math.min(_sx, _sy);

    final clamped = value.isFinite ? value.clamp(-_scale, _scale) : 0.0;

    if (liquidGlass) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = theme.colorScheme.surface.withAlpha(20),
      );
    }

    _paintHousing(canvas);
    _paintWell(canvas);
    _paintColumn(canvas, clamped);
    _paintPeakFloat(canvas);
    if (showScale) _paintScale(canvas);
    _paintZeroMarker(canvas);
    if (showReadout) _paintBadge(canvas, clamped);
    if (liquidGlass) _paintReflection(canvas);
  }

  void _paintHousing(Canvas canvas) {
    final housing = RRect.fromRectAndRadius(
      _rect(68, 14, 84, 312),
      Radius.circular(_px(16)),
    );
    canvas.drawRRect(
      housing,
      Paint()
        ..color = liquidGlass
            ? Colors.white.withValues(alpha: _isDark ? 0.07 : 0.16)
            : (_isDark ? _ink : const Color(0xFFF1F5F9)),
    );
    canvas.drawRRect(
      housing,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _px(liquidGlass ? 3 : 2)
        ..color = liquidGlass
            ? Colors.white.withValues(alpha: 0.59)
            : (_isDark ? _bezelDark : _bezelLight),
    );
  }

  void _paintWell(Canvas canvas) {
    final well = RRect.fromRectAndRadius(
      _rect(76, 22, 68, 296),
      Radius.circular(_px(10)),
    );
    canvas.drawRRect(
      well,
      Paint()
        ..color = liquidGlass
            ? theme.colorScheme.surface.withAlpha(_isDark ? 70 : 90)
            : (_isDark ? _capDark : _capLight),
    );
  }

  void _paintColumn(Canvas canvas, double clamped) {
    canvas.save();
    canvas.clipPath(_segmentPath());

    // Inactive striped track.
    canvas.drawRect(
      _rect(_barLeft, 24, _barRight - _barLeft, 292),
      Paint()..color = const Color(0xFF94A3B8).withValues(alpha: 0.22),
    );

    if (clamped.abs() >= 0.05) {
      final valueY = _yFor(clamped);
      final zeroY = _y(_midY);
      final bar = clamped > 0
          ? Rect.fromLTRB(_x(_barLeft), valueY, _x(_barRight), zeroY)
          : Rect.fromLTRB(_x(_barLeft), zeroY, _x(_barRight), valueY);
      final shader = _barGradient(clamped > 0, bar);

      canvas.drawRect(
        bar,
        Paint()
          ..shader = shader
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, _px(3)),
      );
      canvas.drawRect(bar, Paint()..shader = shader);
    }

    canvas.restore();
  }

  Path _segmentPath() {
    final path = Path();
    for (var y = 24.0; y < 316; y += _segmentPitch) {
      final height = math.min(_segmentOn, 316 - y);
      path.addRect(_rect(_barLeft, y, _barRight - _barLeft, height));
    }
    return path;
  }

  Shader _barGradient(bool climb, Rect bar) => LinearGradient(
    begin: climb ? Alignment.bottomCenter : Alignment.topCenter,
    end: climb ? Alignment.topCenter : Alignment.bottomCenter,
    colors: climb
        ? const [_climb1, _climb2, _climb3, _climb4, _climb5, _climb6]
        : const [_sink1, _sink2, _sink3, _sink4, _sink5, _sink6],
    stops: climb
        ? const [0.0, 0.22, 0.45, 0.68, 0.86, 1.0]
        : const [0.0, 0.24, 0.5, 0.72, 0.88, 1.0],
  ).createShader(bar);

  void _paintPeakFloat(Canvas canvas) {
    final peakClamped = peak.isFinite ? peak.clamp(-_scale, _scale) : 0.0;
    final y = _yFor(peakClamped);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(_x(76), y - 2 * _sy, 68 * _sx, 4 * _sy),
        Radius.circular(_px(2)),
      ),
      Paint()..color = varioSpectrumStateColor(peakClamped),
    );
  }

  void _paintScale(Canvas canvas) {
    final top = _scale.ceil();
    for (var step = top; step >= -top; step--) {
      final reading = step.toDouble();
      final y = _yFor(reading);
      final color = varioSpectrumStateColor(reading);

      if (step != 0) {
        final isMajor = step % 2 == 0 || step.abs() == top;
        canvas.drawLine(
          Offset(_x(76), y),
          Offset(_x(144), y),
          Paint()
            ..color = Colors.white.withValues(alpha: isMajor ? 0.75 : 0.4)
            ..strokeWidth = _px(isMajor ? 1.5 : 0.9),
        );
      }

      final label = _text(
        step > 0 ? '+$step' : '$step',
        TextStyle(
          fontSize: _px(step == 0 ? 12.5 : 10.5),
          fontWeight: FontWeight.w800,
          color: color,
        ),
      );
      _paintRightMiddle(canvas, label, _x(56), y);
      label.dispose();
    }
  }

  void _paintZeroMarker(Canvas canvas) {
    canvas.drawLine(
      Offset(_x(64), _y(_midY)),
      Offset(_x(156), _y(_midY)),
      Paint()
        ..color = _isDark ? _inkOnDark : _ink
        ..strokeWidth = _px(2.5)
        ..strokeCap = StrokeCap.round,
    );

    final triangle = Paint()..color = _green;
    canvas.drawPath(
      Path()
        ..moveTo(_x(62), _y(_midY))
        ..lineTo(_x(69), _y(_midY - 4.5))
        ..lineTo(_x(69), _y(_midY + 4.5))
        ..close(),
      triangle,
    );
    canvas.drawPath(
      Path()
        ..moveTo(_x(158), _y(_midY))
        ..lineTo(_x(151), _y(_midY - 4.5))
        ..lineTo(_x(151), _y(_midY + 4.5))
        ..close(),
      triangle,
    );
  }

  void _paintBadge(Canvas canvas, double clamped) {
    final badgeY = (_designYFor(clamped) - 24).clamp(24.0, 268.0);
    final color = varioSpectrumStateColor(clamped);
    final box = RRect.fromRectAndRadius(
      _rect(168, badgeY, 68, 48),
      Radius.circular(_px(12)),
    );

    canvas.drawRRect(
      box.shift(Offset(0, _px(4))),
      Paint()
        ..color = _ink.withValues(alpha: 0.12)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, _px(6)),
    );
    canvas.drawRRect(
      box,
      Paint()..color = _isDark ? _ink : Colors.white,
    );
    canvas.drawRRect(
      box,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _px(2)
        ..color = color,
    );

    final reading = _text(
      '${clamped > 0.05 ? '+' : ''}'
      '${formatDecimalValue(clamped, autoDecimals: 1, range: precision)}',
      TextStyle(
        fontSize: _px(22),
        fontWeight: FontWeight.w800,
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    _paintMiddle(canvas, reading, _x(202), _y(badgeY + 21));
    reading.dispose();

    final unit = _text(
      'm/s',
      TextStyle(
        fontSize: _px(9.5),
        fontWeight: FontWeight.w700,
        color: _labelSlate,
      ),
    );
    _paintMiddle(canvas, unit, _x(202), _y(badgeY + 38));
    unit.dispose();
  }

  /// Glass sheen down the bottle, clipped to the housing.
  void _paintReflection(Canvas canvas) {
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(
        _rect(68, 14, 84, 312),
        Radius.circular(_px(16)),
      ),
    );
    canvas.drawLine(
      Offset(_x(87), _y(20)),
      Offset(_x(87), _y(320)),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.35)
        ..strokeWidth = _px(5)
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  TextPainter _text(String text, TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout();

  void _paintMiddle(Canvas canvas, TextPainter painter, double cx, double cy) {
    canvas.save();
    canvas.translate(cx - painter.width / 2, cy - painter.height / 2);
    painter.paint(canvas, Offset.zero);
    canvas.restore();
  }

  void _paintRightMiddle(
    Canvas canvas,
    TextPainter painter,
    double right,
    double cy,
  ) {
    canvas.save();
    canvas.translate(right - painter.width, cy - painter.height / 2);
    painter.paint(canvas, Offset.zero);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _VarioBarPainter old) =>
      old.value != value ||
      old.maxScale != maxScale ||
      old.liquidGlass != liquidGlass ||
      old.showReadout != showReadout ||
      old.showScale != showScale ||
      old.peak != peak ||
      old.precision?.min != precision?.min ||
      old.precision?.max != precision?.max ||
      old.theme != theme;
}
