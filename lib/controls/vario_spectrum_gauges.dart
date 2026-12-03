import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Full-scale reading of both instruments, in m/s.
const double _maxVario = 4.0;

/// Smallest reading that is still considered a real climb/sink; anything
/// closer to zero is shown as level flight.
const double _zeroBand = 0.05;

// ── Shared palette ──────────────────────────────────────────────────────────

const Color _green = Color(0xFF10B981);
const Color _cyan = Color(0xFF06B6D4);
const Color _sky = Color(0xFF0EA5E9);
const Color _blue = Color(0xFF3B82F6);
const Color _purple = Color(0xFF9333EA);
const Color _violet = Color(0xFF8B5CF6);
const Color _lime = Color(0xFF84CC16);
const Color _amber = Color(0xFFF59E0B);
const Color _orange = Color(0xFFF97316);
const Color _red = Color(0xFFEF4444);
const Color _yellow = Color(0xFFEAB308);
const Color _indigo = Color(0xFF6366F1);

const Color _rose = Color(0xFFE11D48);
const Color _pink = Color(0xFFEC4899);
const Color _violetDeep = Color(0xFF7C3AED);
const Color _fuchsia = Color(0xFFC026D3);

const Color _labelSlate = Color(0xFF64748B);
const Color _ink = Color(0xFF0F172A);
const Color _inkOnDark = Color(0xFFF8FAFC);
const Color _bezelLight = Color(0xFFCBD5E1);
const Color _bezelDark = Color(0xFF334155);
const Color _capLight = Color(0xFFE2E8F0);
const Color _capDark = Color(0xFF1E293B);

/// Status colour of a reading: neutral green around the zero point, warm tones
/// for lift (green → amber → red → rose → magenta) and cool tones for sink
/// (cyan → blue → violet → royal violet → fuchsia), matching the reference
/// instrument ladder over its full ±7 m/s range.
Color varioSpectrumStateColor(double value) {
  if (value.abs() < _zeroBand) return _green;
  if (value > 0) {
    if (value < 1.5) return _green;
    if (value < 2.8) return _amber;
    if (value < 4.5) return _red;
    if (value < 6.0) return _rose;
    return _pink;
  }
  final sink = value.abs();
  if (sink < 1.5) return _cyan;
  if (sink < 2.8) return _blue;
  if (sink < 4.5) return _violet;
  if (sink < 6.0) return _violetDeep;
  return _fuchsia;
}

/// The reading rounded for display, with a signed zero collapsed to `0.0`.
String _formatVario(double value) =>
    (value.abs() < _zeroBand ? 0.0 : value).toStringAsFixed(1);

TextPainter _text(
  String text,
  TextStyle style, {
  TextAlign align = TextAlign.left,
  double letterSpacing = 0,
}) {
  return TextPainter(
    text: TextSpan(
      text: text,
      style: style.copyWith(letterSpacing: letterSpacing),
    ),
    textAlign: align,
    textDirection: TextDirection.ltr,
  )..layout();
}

/// Horizontal squeeze needed to keep [painter] inside [maxWidth] (1.0 when the
/// text already fits). The reference UI relies on a condensed sans face; this
/// keeps long readings inside their window with any font.
double _fitScale(TextPainter painter, double? maxWidth) =>
    maxWidth != null && maxWidth > 0 && painter.width > maxWidth
    ? maxWidth / painter.width
    : 1.0;

/// Paints [painter] horizontally centred on [x] with its alphabetic baseline at
/// [baselineY], matching how the reference SVG positions text.
void _paintOnBaseline(
  Canvas canvas,
  TextPainter painter,
  double x,
  double baselineY, {
  double? maxWidth,
}) {
  final baseline = painter.computeDistanceToActualBaseline(
    TextBaseline.alphabetic,
  );
  final scale = _fitScale(painter, maxWidth);
  canvas.save();
  canvas.translate(x, baselineY);
  canvas.scale(scale, 1.0);
  painter.paint(canvas, Offset(-painter.width / 2, -baseline));
  canvas.restore();
}

/// Paints [painter] vertically centred on [centerY]; when [rightAligned] the
/// right edge sits on [x], otherwise the text is centred on it.
void _paintMiddle(
  Canvas canvas,
  TextPainter painter,
  double x,
  double centerY, {
  bool rightAligned = false,
  double? maxWidth,
}) {
  final scale = _fitScale(painter, maxWidth);
  canvas.save();
  canvas.translate(x, centerY);
  canvas.scale(scale, 1.0);
  painter.paint(
    canvas,
    Offset(
      rightAligned ? -painter.width : -painter.width / 2,
      -painter.height / 2,
    ),
  );
  canvas.restore();
}

Path _arcPath(Rect rect, double startDeg, double sweepDeg) {
  return Path()
    ..addArc(rect, startDeg * math.pi / 180.0, sweepDeg * math.pi / 180.0);
}

/// Dashes a circular arc, mirroring the SVG `stroke-dasharray="3 3"` guide.
void _paintDashedArc(
  Canvas canvas,
  Rect rect,
  double startDeg,
  double sweepDeg,
  Paint paint,
) {
  final radius = rect.width / 2;
  if (radius <= 0) return;
  // 3 units of dash and 3 units of gap, converted from arc length to degrees.
  final dashDeg = (3.0 / radius) * 180.0 / math.pi;
  final periodDeg = dashDeg * 2;
  var travelled = 0.0;
  while (travelled < sweepDeg) {
    final sweep = math.min(dashDeg, sweepDeg - travelled);
    canvas.drawArc(
      rect,
      (startDeg + travelled) * math.pi / 180.0,
      sweep * math.pi / 180.0,
      false,
      paint,
    );
    travelled += periodDeg;
  }
}

// ── Arc "average vario" gauge ───────────────────────────────────────────────

/// Aviation-style circular average-vario instrument.
///
/// A coloured 308° ring (opening at 3 o'clock) runs from -4 m/s at the lower
/// right, through the 0 m/s mark at 9 o'clock, to +4 m/s at the upper right. A
/// long needle sweeps the ring, the travelled part is drawn with a climb or
/// sink gradient, and the reading sits in the centre window under the `AVG`
/// caption.
class VarioArcGauge extends StatelessWidget {
  const VarioArcGauge({
    super.key,
    required this.verticalSpeed,
    this.size = 280,
  });

  /// Average vertical speed in m/s, clamped to the ±4 m/s scale.
  final double verticalSpeed;

  /// Edge length of the square instrument in logical pixels.
  final double size;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final value = verticalSpeed.isFinite
        ? verticalSpeed.clamp(-_maxVario, _maxVario)
        : 0.0;
    return Semantics(
      label: 'AVG ${_formatVario(value)} m/s',
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _VarioArcPainter(value: value, brightness: brightness),
        ),
      ),
    );
  }
}

class _VarioArcPainter extends CustomPainter {
  _VarioArcPainter({required this.value, required this.brightness});

  final double value;
  final Brightness brightness;

  static const double _cx = 140;
  static const double _cy = 140;
  static const double _radius = 98;

  /// Gap in the ring, centred on 3 o'clock.
  static const double _gapDeg = 52;
  static const double _arcTotalDeg = 360 - _gapDeg;
  static const double _startDeg = _gapDeg / 2;
  static const double _zeroDeg = 180;
  static const double _halfSpanDeg = _arcTotalDeg / 2;

  static const Offset _center = Offset(_cx, _cy);

  bool get _isDark => brightness == Brightness.dark;

  double get _needleDeg => _zeroDeg + (value / _maxVario) * _halfSpanDeg;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 280.0;
    canvas.save();
    canvas.scale(scale);

    _paintHousing(canvas);
    _paintRing(canvas);
    _paintTicks(canvas);
    _paintProgress(canvas);
    _paintLimitTicks(canvas);
    _paintNeedle(canvas);
    _paintCenterCap(canvas);
    _paintGlass(canvas);

    canvas.restore();
  }

  void _paintHousing(Canvas canvas) {
    final bezelRect = Rect.fromCircle(center: _center, radius: 132);

    // Soft drop shadow under the housing.
    canvas.drawCircle(
      _center + const Offset(0, 6),
      132,
      Paint()
        ..color = Colors.black.withValues(alpha: _isDark ? 0.35 : 0.12)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );

    if (_isDark) {
      canvas.drawCircle(_center, 132, Paint()..color = _bezelDark);
    } else {
      canvas.drawCircle(
        _center,
        132,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF8FAFC), _bezelLight, Color(0xFF94A3B8)],
            stops: [0.0, 0.5, 1.0],
          ).createShader(bezelRect),
      );
    }

    // Face.
    final faceRect = Rect.fromCircle(center: _center, radius: 121);
    final facePaint = Paint();
    if (_isDark) {
      facePaint.color = _ink;
    } else {
      facePaint.shader = const LinearGradient(
        begin: Alignment.bottomRight,
        end: Alignment.topLeft,
        colors: [Color(0xFFFFFFFF), Color(0xFFF1F5F9), _capLight],
        stops: [0.0, 0.55, 1.0],
      ).createShader(faceRect);
    }
    canvas.drawCircle(_center, 121, facePaint);
    canvas.drawCircle(
      _center,
      121,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = _isDark ? _bezelDark : _bezelLight,
    );

    // Four bezel screws.
    final screwPaint = Paint()..color = _labelSlate.withValues(alpha: 0.55);
    final slotPaint = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..strokeWidth = 1.2;
    for (final (cx, cy, dx) in const [
      (38.0, 38.0, 2.5),
      (242.0, 38.0, -2.5),
      (38.0, 242.0, -2.5),
      (242.0, 242.0, 2.5),
    ]) {
      final c = Offset(cx, cy);
      canvas.drawCircle(c, 4.5, screwPaint);
      canvas.drawLine(c + Offset(-dx, -dx), c + Offset(dx, dx), slotPaint);
    }
  }

  void _paintRing(Canvas canvas) {
    final trackRect = Rect.fromCircle(center: _center, radius: _radius);
    final outlineRect = Rect.fromCircle(center: _center, radius: _radius + 11);

    _paintDashedArc(
      canvas,
      outlineRect,
      _startDeg,
      _arcTotalDeg,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF94A3B8).withValues(alpha: 0.5),
    );

    // Full rainbow base track.
    canvas.drawArc(
      trackRect,
      _startDeg * math.pi / 180.0,
      _arcTotalDeg * math.pi / 180.0,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11
        ..strokeCap = StrokeCap.round
        ..shader = const LinearGradient(
          begin: Alignment(-0.7, 0.8),
          end: Alignment(0.7, -0.8),
          colors: [
            Color(0x599333EA),
            Color(0x593B82F6),
            Color(0x5906B6D4),
            Color(0x6610B981),
            Color(0x6184CC16),
            Color(0x66F59E0B),
            Color(0x6BEF4444),
          ],
          stops: [0.0, 0.22, 0.42, 0.5, 0.68, 0.84, 1.0],
        ).createShader(trackRect),
    );
  }

  void _paintTicks(Canvas canvas) {
    for (var step = -8; step <= 8; step++) {
      final reading = step * 0.5;
      final deg = _zeroDeg + (reading / _maxVario) * _halfSpanDeg;
      final rad = deg * math.pi / 180.0;
      final direction = Offset(math.cos(rad), math.sin(rad));
      final isMajor = step % 2 == 0;
      final color = varioSpectrumStateColor(reading);

      canvas.drawLine(
        _center + direction * (_radius - (isMajor ? 12 : 9)),
        _center + direction * (_radius - 5),
        Paint()
          ..color = color.withValues(alpha: isMajor ? 0.9 : 0.65)
          ..strokeWidth = isMajor ? 2.2 : 1.3
          ..strokeCap = StrokeCap.round,
      );

      if (step % 4 == 0) {
        final label = _text(
          reading > 0 ? '+${reading.truncate()}' : '${reading.truncate()}',
          TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: color),
        );
        final at = _center + direction * (_radius - 23);
        _paintMiddle(canvas, label, at.dx, at.dy, maxWidth: 26);
        label.dispose();
      }
    }
  }

  void _paintProgress(Canvas canvas) {
    if (value.abs() < _zeroBand) return;
    final trackRect = Rect.fromCircle(center: _center, radius: _radius);
    final sweep = (value / _maxVario) * _halfSpanDeg;
    final path = _arcPath(trackRect, _zeroDeg, sweep);
    final shader =
        (value > 0
                ? const LinearGradient(
                    begin: Alignment(0, 0.6),
                    end: Alignment(0.8, -0.8),
                    colors: [_green, _lime, _amber, _red],
                    stops: [0.0, 0.35, 0.68, 1.0],
                  )
                : const LinearGradient(
                    begin: Alignment(0, -0.6),
                    end: Alignment(0.8, 0.8),
                    colors: [_cyan, _sky, _blue, _purple],
                    stops: [0.0, 0.35, 0.7, 1.0],
                  ))
            .createShader(trackRect);

    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.round
      ..shader = shader
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawPath(path, glow);

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11
        ..strokeCap = StrokeCap.round
        ..shader = shader,
    );
  }

  void _paintLimitTicks(Canvas canvas) {
    final color = varioSpectrumStateColor(value);

    canvas.drawLine(
      const Offset(140, 30),
      const Offset(140, 45),
      Paint()
        ..color = _amber
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      const Offset(140, 235),
      const Offset(140, 250),
      Paint()
        ..color = _blue
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      const Offset(28, 140),
      const Offset(46, 140),
      Paint()
        ..color = color
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round,
    );
  }

  void _paintNeedle(Canvas canvas) {
    final color = varioSpectrumStateColor(value);
    final angle = _needleDeg * math.pi / 180.0;

    Path blade() => Path()
      ..moveTo(140, 134.5)
      ..lineTo(236, 139.2)
      ..lineTo(236, 140.8)
      ..lineTo(140, 145.5)
      ..close();

    Path tail() => Path()
      ..moveTo(140, 136)
      ..lineTo(116, 138)
      ..lineTo(116, 142)
      ..lineTo(140, 144)
      ..close();

    void rotate(Canvas c) {
      c.translate(_cx, _cy);
      c.rotate(angle);
      c.translate(-_cx, -_cy);
    }

    // Needle drop shadow.
    canvas.save();
    rotate(canvas);
    canvas.translate(0, 3);
    final shadowPaint = Paint()
      ..color = _ink.withValues(alpha: 0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    canvas.drawPath(blade(), shadowPaint);
    canvas.drawPath(tail(), shadowPaint);
    canvas.restore();

    canvas.save();
    rotate(canvas);

    // Counterweight tail.
    canvas.drawPath(tail(), Paint()..color = const Color(0xFF475569));

    // Blade, white core ridge and the tip bead on the track.
    canvas.drawPath(blade(), Paint()..color = color);
    canvas.drawLine(
      const Offset(145, 140),
      const Offset(232, 140),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(const Offset(236, 140), 4.5, Paint()..color = color);
    canvas.drawCircle(
      const Offset(236, 140),
      4.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = Colors.white,
    );

    canvas.restore();
  }

  void _paintCenterCap(Canvas canvas) {
    final color = varioSpectrumStateColor(value);

    canvas.drawCircle(
      _center + const Offset(0, 4),
      56,
      Paint()
        ..color = _ink.withValues(alpha: 0.12)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawCircle(
      _center,
      56,
      Paint()..color = _isDark ? _capDark : Colors.white,
    );
    canvas.drawCircle(
      _center,
      56,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = _isDark ? _bezelDark : _capLight,
    );
    canvas.drawCircle(
      _center,
      51,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = color.withValues(alpha: 0.45),
    );

    final avg = _text(
      'AVG',
      const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w800,
        color: _labelSlate,
      ),
      letterSpacing: 2,
    );
    _paintOnBaseline(canvas, avg, _cx, 107, maxWidth: 80);
    avg.dispose();

    final reading = _text(
      _formatVario(value),
      TextStyle(
        fontSize: 42,
        fontWeight: FontWeight.w800,
        color: value.abs() < _zeroBand ? (_isDark ? _inkOnDark : _ink) : color,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    _paintOnBaseline(canvas, reading, _cx, 153, maxWidth: 92);
    reading.dispose();

    final unit = _text(
      'm/s',
      const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: _labelSlate,
      ),
    );
    _paintOnBaseline(canvas, unit, _cx, 179, maxWidth: 60);
    unit.dispose();
  }

  void _paintGlass(Canvas canvas) {
    canvas.drawCircle(
      _center,
      121,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment(-0.7, -1.0),
          end: Alignment(0.7, 1.0),
          colors: [
            Color(0x8CFFFFFF),
            Color(0x14FFFFFF),
            Color(0x00FFFFFF),
            Color(0x0D38BDF8),
          ],
          stops: [0.0, 0.42, 0.43, 1.0],
        ).createShader(Rect.fromCircle(center: _center, radius: 121)),
    );
  }

  @override
  bool shouldRepaint(covariant _VarioArcPainter old) =>
      old.value != value || old.brightness != brightness;
}

// ── Linear vario scale ──────────────────────────────────────────────────────

/// Straight barometric vario: a colour-spectrum scale on the right, a digital
/// window on the left, and a caliper-style cursor that slides along the axis.
class VarioLinearGauge extends StatelessWidget {
  const VarioLinearGauge({
    super.key,
    required this.verticalSpeed,
    this.width = 320,
  });

  /// Average vertical speed in m/s, clamped to the ±4 m/s scale.
  final double verticalSpeed;

  /// Width of the instrument in logical pixels; the height follows the
  /// reference 320 x 340 aspect ratio.
  final double width;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final value = verticalSpeed.isFinite
        ? verticalSpeed.clamp(-_maxVario, _maxVario)
        : 0.0;
    return Semantics(
      label: 'VARIO ${_formatVario(value)} m/s',
      child: SizedBox(
        width: width,
        height: width * 340 / 320,
        child: CustomPaint(
          painter: _VarioLinearPainter(value: value, brightness: brightness),
        ),
      ),
    );
  }
}

class _VarioLinearPainter extends CustomPainter {
  _VarioLinearPainter({required this.value, required this.brightness});

  final double value;
  final Brightness brightness;

  static const double _axisX = 210;
  static const double _topY = 24;
  static const double _bottomY = 316;
  static const double _midY = (_topY + _bottomY) / 2;
  static const double _halfHeight = (_bottomY - _topY) / 2;

  bool get _isDark => brightness == Brightness.dark;

  double _yFor(double reading) => _midY - (reading / _maxVario) * _halfHeight;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 320.0;
    canvas.save();
    canvas.scale(scale);

    final color = varioSpectrumStateColor(value);
    final isZero = value.abs() < _zeroBand;

    _paintWell(canvas);
    _paintReadout(canvas, color, isZero);
    _paintAxis(canvas);
    _paintTicks(canvas);
    _paintCursor(canvas, color);

    canvas.restore();
  }

  void _paintWell(Canvas canvas) {
    final wellRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(194, 12, 74, 316),
      const Radius.circular(18),
    );
    canvas.drawRRect(
      wellRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            _red.withValues(alpha: 0.14),
            _amber.withValues(alpha: 0.10),
            _green.withValues(alpha: 0.12),
            _blue.withValues(alpha: 0.10),
            _purple.withValues(alpha: 0.14),
          ],
          stops: const [0.0, 0.25, 0.5, 0.75, 1.0],
        ).createShader(const Rect.fromLTWH(194, 12, 74, 316)),
    );
    canvas.drawRRect(
      wellRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = _isDark ? _bezelDark : _bezelLight,
    );
  }

  void _paintReadout(Canvas canvas, Color color, bool isZero) {
    // The window rides along with the caliper so its centre line always points
    // at the reading; it stops short of the scale ends to stay on the canvas.
    final centerY = _yFor(value).clamp(56.0, 284.0);
    final box = RRect.fromRectAndRadius(
      Rect.fromLTWH(18, centerY - 44, 126, 88),
      const Radius.circular(20),
    );

    canvas.drawRRect(
      box.shift(const Offset(0, 4)),
      Paint()
        ..color = _ink.withValues(alpha: 0.12)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawRRect(box, Paint()..color = _isDark ? _ink : Colors.white);
    canvas.drawRRect(
      box,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = isZero ? (_isDark ? _bezelDark : _bezelLight) : color,
    );

    // Status LED strip above the digits.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(56, centerY - 36, 50, 4),
        const Radius.circular(2),
      ),
      Paint()..color = color,
    );

    final reading = _text(
      _formatVario(value),
      TextStyle(
        fontSize: 44,
        fontWeight: FontWeight.w800,
        color: isZero ? (_isDark ? _inkOnDark : _ink) : color,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    _paintMiddle(
      canvas,
      reading,
      128,
      centerY + 2,
      rightAligned: true,
      maxWidth: 104,
    );
    reading.dispose();

    final unit = _text(
      'm/s',
      const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: _labelSlate,
      ),
    );
    _paintMiddle(
      canvas,
      unit,
      128,
      centerY + 32,
      rightAligned: true,
      maxWidth: 104,
    );
    unit.dispose();
  }

  void _paintAxis(Canvas canvas) {
    final axisRect = const Rect.fromLTWH(210, 24, 8, 292);
    final path = Path()
      ..moveTo(218, 24)
      ..lineTo(210, 24)
      ..lineTo(210, 316)
      ..lineTo(218, 316);

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            _red,
            _orange,
            _yellow,
            _green,
            _cyan,
            _blue,
            _indigo,
            _purple,
          ],
          stops: [0.0, 0.18, 0.35, 0.48, 0.52, 0.7, 0.88, 1.0],
        ).createShader(axisRect),
    );
  }

  void _paintTicks(Canvas canvas) {
    for (var step = 8; step >= -8; step--) {
      final reading = step * 0.5;
      final y = _yFor(reading);
      final isMajor = step % 2 == 0;
      final color = varioSpectrumStateColor(reading);

      canvas.drawLine(
        Offset(_axisX, y),
        Offset(_axisX + (isMajor ? 12 : 7), y),
        Paint()
          ..color = color
          ..strokeWidth = isMajor ? 2.6 : 1.6
          ..strokeCap = StrokeCap.round,
      );

      if (isMajor && step != 0) {
        final label = _text(
          '${reading.truncate()}',
          TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: color),
        );
        _paintMiddle(
          canvas,
          label,
          _axisX + 18 + label.width / 2,
          y,
          maxWidth: 40,
        );
        label.dispose();
      }
    }
  }

  void _paintCursor(Canvas canvas, Color color) {
    final y = _yFor(value);

    canvas.drawLine(
      Offset(150, y),
      Offset(_axisX, y),
      Paint()
        ..color = color.withValues(alpha: 0.32)
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round,
    );
    // Soft glow under the line.
    canvas.drawLine(
      Offset(150, y),
      Offset(_axisX, y),
      Paint()
        ..color = color
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.5),
    );
    canvas.drawLine(
      Offset(150, y),
      Offset(_axisX, y),
      Paint()
        ..color = color
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );

    // Arrow head pointing at the digital window.
    final arrow = Path()
      ..moveTo(146, y)
      ..lineTo(156, y - 5.5)
      ..lineTo(156, y + 5.5)
      ..close();
    canvas.drawPath(arrow, Paint()..color = color);

    canvas.drawCircle(Offset(_axisX, y), 6.5, Paint()..color = color);
    canvas.drawCircle(
      Offset(_axisX, y),
      6.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant _VarioLinearPainter old) =>
      old.value != value || old.brightness != brightness;
}
