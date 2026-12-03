import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Ground speed as the reference car-style speedometer.
///
/// The dial reproduces the `GS · KM/H` card: a brushed bezel around a recessed
/// face, a 270° track opening at the bottom, a multi-colour progress arc, a tick
/// every [maxSpeedKmh] / 50 with a label every five ticks, a bottom LCD window
/// reading `GS · <unit>`, and a bladed needle on a mechanical hub.
class SpeedGauge extends StatelessWidget {
  const SpeedGauge({
    super.key,
    required this.groundSpeed,
    this.hasData = true,
    this.size = 96,
    this.maxSpeedKmh = 100,
    this.unit = 'km/h',
  });

  /// Ground speed in km/h.
  final double groundSpeed;

  /// When false (e.g. inside a data gap) the needle rests at zero and the
  /// number is replaced by a dash.
  final bool hasData;

  final double size;

  /// Top of the scale; free-flight speeds sit comfortably under 100 km/h.
  final double maxSpeedKmh;

  /// Unit printed on the LCD caption line.
  final String unit;

  @override
  Widget build(BuildContext context) {
    final value = groundSpeed.isFinite ? groundSpeed : 0.0;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _SpeedPainter(
          speed: hasData ? value : 0,
          hasData: hasData,
          maxSpeed: maxSpeedKmh > 0 ? maxSpeedKmh : 100,
          unit: unit,
          isDark: Theme.of(context).brightness == Brightness.dark,
        ),
      ),
    );
  }
}

class _SpeedPainter extends CustomPainter {
  _SpeedPainter({
    required this.speed,
    required this.hasData,
    required this.maxSpeed,
    required this.unit,
    required this.isDark,
  });

  final double speed;
  final bool hasData;
  final double maxSpeed;
  final String unit;
  final bool isDark;

  /// Reference card coordinate space (280 x 280, centre at 140/140).
  static const double _design = 280;
  static const double _cx = 140;
  static const double _cy = 140;
  static const double _radius = 98;
  static const double _startDeg = 135;
  static const double _spanDeg = 270;
  static const int _tickCount = 50;

  static const Color _cyan = Color(0xFF06B6D4);
  static const Color _green = Color(0xFF10B981);
  static const Color _amber = Color(0xFFF59E0B);
  static const Color _red = Color(0xFFEF4444);
  static const Color _ink = Color(0xFF0F172A);
  static const Color _inkOnDark = Color(0xFFF8FAFC);
  static const Color _hubBody = Color(0xFF1E293B);
  static const Color _hubRing = Color(0xFF94A3B8);
  static const Color _labelSlate = Color(0xFF64748B);
  static const Color _bezelStrokDark = Color(0xFF334155);
  static const Color _faceLightEdge = Color(0xFFCBD5E1);

  static const Offset _center = Offset(_cx, _cy);

  /// Zone colour of a reading: cyan / green / amber / red.
  static Color stateColor(double kmh) {
    if (kmh < 25) return _cyan;
    if (kmh < 55) return _green;
    if (kmh < 80) return _amber;
    return _red;
  }

  double get _clampedSpeed => speed.clamp(0.0, maxSpeed);

  /// The reference rounds the reading before moving the needle.
  double get _displaySpeed => _clampedSpeed.roundToDouble();

  double get _needleAngle => _startDeg + (_displaySpeed / maxSpeed) * _spanDeg;

  Offset _polar(double radius, double degrees) {
    final rad = degrees * math.pi / 180;
    return Offset(_cx + radius * math.cos(rad), _cy + radius * math.sin(rad));
  }

  Path _arc(double startDeg, double sweepDeg) => Path()
    ..addArc(
      Rect.fromCircle(center: _center, radius: _radius),
      startDeg * math.pi / 180,
      sweepDeg * math.pi / 180,
    );

  /// Bounding box of the full 270° arc, used to anchor the spectrum gradient to
  /// the dial instead of to the growing progress path.
  static final Rect _arcBounds = Rect.fromLTRB(
    _cx - _radius,
    _cy - _radius,
    _cx + _radius,
    _cy + _radius * math.sin(_startDeg * math.pi / 180),
  );

  static const Alignment _spectrumBegin = Alignment(-0.7, 0.7);
  static const Alignment _spectrumEnd = Alignment(0.7, 0.7);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width, size.height) / _design;
    if (scale <= 0) return;

    canvas.save();
    canvas.translate(
      (size.width - _design * scale) / 2,
      (size.height - _design * scale) / 2,
    );
    canvas.scale(scale);

    _paintBezel(canvas);
    _paintFace(canvas);
    _paintTrack(canvas);
    _paintProgressArc(canvas);
    _paintTicks(canvas);
    _paintReadout(canvas);
    _paintNeedle(canvas);
    _paintHub(canvas);
    _paintGlass(canvas);

    canvas.restore();
  }

  void _paintBezel(Canvas canvas) {
    canvas.drawCircle(
      _center.translate(0, 6),
      132,
      Paint()
        ..color = _ink.withValues(alpha: 0.12)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    final paint = Paint();
    if (isDark) {
      paint.color = _bezelStrokDark;
    } else {
      paint.shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF8FAFC), Color(0xFFCBD5E1), Color(0xFF94A3B8)],
        stops: [0, 0.5, 1],
      ).createShader(Rect.fromCircle(center: _center, radius: 132));
    }
    canvas.drawCircle(_center, 132, paint);
  }

  void _paintFace(Canvas canvas) {
    final face = Rect.fromCircle(center: _center, radius: 121);
    final paint = Paint();
    if (isDark) {
      paint.color = _ink;
    } else {
      paint.shader = const LinearGradient(
        begin: Alignment.bottomRight,
        end: Alignment.topLeft,
        colors: [Color(0xFFFFFFFF), Color(0xFFF1F5F9), Color(0xFFE2E8F0)],
        stops: [0, 0.55, 1],
      ).createShader(face);
    }
    canvas.drawCircle(_center, 121, paint);
    canvas.drawCircle(
      _center,
      121,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = isDark ? _bezelStrokDark : _faceLightEdge,
    );
  }

  Shader _spectrumShader(List<Color> colors, List<double> stops) =>
      LinearGradient(
        begin: _spectrumBegin,
        end: _spectrumEnd,
        colors: colors,
        stops: stops,
      ).createShader(_arcBounds);

  void _paintTrack(Canvas canvas) {
    canvas.drawPath(
      _arc(_startDeg, _spanDeg),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.round
        ..shader = _spectrumShader(
          [
            _cyan.withValues(alpha: 0.22),
            _green.withValues(alpha: 0.22),
            _amber.withValues(alpha: 0.24),
            _red.withValues(alpha: 0.28),
          ],
          const [0, 0.32, 0.68, 1],
        ),
    );
  }

  void _paintProgressArc(Canvas canvas) {
    if (_clampedSpeed <= 0) return;

    final sweep = _needleAngle - _startDeg;
    final path = _arc(_startDeg, sweep);
    final shader = _spectrumShader(
      const [_cyan, _green, _amber, _red],
      const [0, 0.32, 0.68, 1],
    );

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.round
        ..shader = shader
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.round
        ..shader = shader,
    );
  }

  void _paintTicks(Canvas canvas) {
    for (var i = 0; i <= _tickCount; i++) {
      final reading = maxSpeed * i / _tickCount;
      final degrees = _startDeg + (i / _tickCount) * _spanDeg;
      final color = stateColor(reading);
      final isMajor = i % 5 == 0;
      final inner = isMajor ? 82.0 : 89.0;

      canvas.drawLine(
        _polar(inner, degrees),
        _polar(93, degrees),
        Paint()
          ..color = color.withValues(alpha: isMajor ? 0.95 : 0.6)
          ..strokeWidth = isMajor ? 2.5 : 1.2
          ..strokeCap = StrokeCap.round,
      );

      if (!isMajor) continue;

      final label = _text(
        reading.round().toString(),
        TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      );
      final point = _polar(70, degrees);
      _paintMiddle(canvas, label, point.dx, point.dy);
      label.dispose();
    }
  }

  void _paintReadout(Canvas canvas) {
    final color = stateColor(_displaySpeed);
    final box = RRect.fromRectAndRadius(
      const Rect.fromLTWH(86, 196, 108, 48),
      const Radius.circular(12),
    );

    canvas.drawRRect(
      box.shift(const Offset(0, 6)),
      Paint()
        ..color = _ink.withValues(alpha: 0.12)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawRRect(box, Paint()..color = isDark ? _hubBody : Colors.white);
    canvas.drawRRect(
      box,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = color,
    );

    final reading = _text(
      hasData ? _clampedSpeed.round().toString() : '—',
      TextStyle(
        fontSize: 25,
        fontWeight: FontWeight.w800,
        color: isDark ? _inkOnDark : _ink,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    _paintMiddle(canvas, reading, 140, 217);
    reading.dispose();

    final caption = _text(
      'GS · $unit',
      const TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w700,
        letterSpacing: 1,
        color: _labelSlate,
      ),
    );
    _paintMiddle(canvas, caption, 140, 235);
    caption.dispose();
  }

  void _paintNeedle(Canvas canvas) {
    final angle = _needleAngle * math.pi / 180;
    final color = stateColor(_displaySpeed);

    final tail = Path()
      ..addPolygon(const [
        Offset(0, -5.5),
        Offset(-28, -2.5),
        Offset(-28, 2.5),
        Offset(0, 5.5),
      ], true);
    final blade = Path()
      ..addPolygon(const [
        Offset(0, -6.5),
        Offset(94, -1),
        Offset(94, 1),
        Offset(0, 6.5),
      ], true);

    // The reference drop shadow falls straight down, so it is offset before the
    // rotation is applied.
    canvas.save();
    canvas.translate(0, 3);
    canvas.translate(_cx, _cy);
    canvas.rotate(angle);
    final shadow = Paint()
      ..color = _ink.withValues(alpha: 0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    canvas.drawPath(tail, shadow);
    canvas.drawPath(blade, shadow);
    canvas.restore();

    canvas.save();
    canvas.translate(_cx, _cy);
    canvas.rotate(angle);
    canvas.drawPath(tail, Paint()..color = const Color(0xFF334155));
    canvas.drawPath(blade, Paint()..color = color);
    canvas.drawLine(
      const Offset(2, 0),
      const Offset(90, 0),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.9)
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  void _paintHub(Canvas canvas) {
    final color = stateColor(_displaySpeed);

    canvas.drawCircle(
      _center.translate(0, 3),
      18,
      Paint()
        ..color = _ink.withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawCircle(_center, 18, Paint()..color = _hubBody);
    canvas.drawCircle(
      _center,
      18,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = _hubRing,
    );
    canvas.drawCircle(_center, 8, Paint()..color = color);
    canvas.drawCircle(
      _center,
      8,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = Colors.white,
    );
  }

  void _paintGlass(Canvas canvas) {
    canvas.drawCircle(
      _center,
      121,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment(-0.7, -1),
          end: Alignment(0.7, 1),
          colors: [
            Color(0x8CFFFFFF),
            Color(0x14FFFFFF),
            Color(0x00FFFFFF),
            Color(0x0D38BDF8),
          ],
          stops: [0, 0.42, 0.43, 1],
        ).createShader(Rect.fromCircle(center: _center, radius: 121)),
    );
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

  @override
  bool shouldRepaint(covariant _SpeedPainter old) =>
      old.speed != speed ||
      old.hasData != hasData ||
      old.maxSpeed != maxSpeed ||
      old.unit != unit ||
      old.isDark != isDark;
}
