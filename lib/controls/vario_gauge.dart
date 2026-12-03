import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'vario_spectrum_gauges.dart' show varioSpectrumStateColor;

/// Vertical speed as the reference avionics half-dial.
///
/// The instrument reproduces the `AVIONICS PRO · ±7 M/S` card: a D-shaped
/// housing docked to the right with its chord on the right edge, a segmented
/// rainbow LED arc that fills from the left-hand zero, a bladed needle with a
/// tip bead, a dashed 10 s average bug, remembered peak-climb / max-sink marks,
/// and the live readout bar above the dial. The ruler is unlabelled - the
/// current reading lives in the readout bar - so the dial is cropped to its
/// housing and hugs the right edge of the control.
class VarioGauge extends StatefulWidget {
  const VarioGauge({
    super.key,
    required this.verticalSpeed,
    required this.label,
    this.hasData = true,
    this.size = 96,
  });

  /// Top (or bottom) of the scale in m/s; the half-circle covers ±[maxScale].
  static const double maxScale = 7.0;

  /// Vertical speed in m/s; clamped to the scale for the pointer.
  final double verticalSpeed;

  /// Short caption printed in the readout bar (e.g. "VARIO").
  final String label;

  /// When false (e.g. inside a data gap) the pointer rests at zero and the
  /// number is replaced by a dash.
  final bool hasData;

  /// Width of the instrument in logical pixels.
  final double size;

  @override
  State<VarioGauge> createState() => _VarioGaugeState();
}

class _VarioGaugeState extends State<VarioGauge> {
  /// Smoothed 10 s average shown by the dashed bug.
  double _average = 0.0;

  /// Remembered extremes since the gauge was mounted.
  double _maxClimb = 0.0;
  double _maxSink = 0.0;

  double get _value {
    final raw = widget.verticalSpeed;
    if (!raw.isFinite) return 0.0;
    return raw.clamp(-VarioGauge.maxScale, VarioGauge.maxScale);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final value = widget.hasData ? _value : 0.0;

    _average = _average * 0.82 + value * 0.18;
    if (value > _maxClimb) _maxClimb = value;
    if (value < _maxSink) _maxSink = value;

    final color = varioSpectrumStateColor(value);
    final scale = widget.size / 340;

    return SizedBox(
      width: widget.size,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHud(context, color, isDark, scale, value),
          SizedBox(height: 8 * scale),
          AspectRatio(
            aspectRatio:
                _SemiVarioPainter._viewWidth / _SemiVarioPainter._viewHeight,
            child: CustomPaint(
              painter: _SemiVarioPainter(
                value: value,
                average: _average,
                maxClimb: _maxClimb,
                maxSink: _maxSink,
                isDark: isDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHud(
    BuildContext context,
    Color color,
    bool isDark,
    double scale,
    double value,
  ) {
    final readout = widget.hasData
        ? '${value > 0.05 ? '+' : ''}${_format(value)}'
        : '—';
    final average = _format(_average);
    final arrow = !widget.hasData || value.abs() < 0.05
        ? '▶'
        : (value > 0 ? (value > 3.5 ? '▲▲' : '▲') : (value < -3.5 ? '▼▼' : '▼'));
    const slate = Color(0xFF94A3B8);

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14 * scale, vertical: 8 * scale),
      decoration: BoxDecoration(
        color: isDark
            ? Theme.of(context).colorScheme.surfaceContainerHighest
            : Colors.white.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(16 * scale),
        border: Border.all(
          color: value.abs() < 0.05
              ? (isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0))
              : color.withValues(alpha: 0.4),
          width: scale,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      width: 8 * scale,
                      height: 8 * scale,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    SizedBox(width: 6 * scale),
                    Flexible(
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.clip,
                        style: TextStyle(
                          fontSize: 14 * scale,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.4 * scale,
                          color: color,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 2 * scale),
                Text(
                  'AVG 10s: ${_average > 0.05 ? '+' : ''}$average m/s',
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  style: TextStyle(
                    fontSize: 11 * scale,
                    fontWeight: FontWeight.w700,
                    color: slate,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 6 * scale),
          Text(
            arrow,
            style: TextStyle(
              fontSize: 18 * scale,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          SizedBox(width: 3 * scale),
          Text(
            readout,
            style: TextStyle(
              fontSize: 30 * scale,
              fontWeight: FontWeight.w800,
              height: 1,
              letterSpacing: -0.6 * scale,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          SizedBox(width: 4 * scale),
          Text(
            'm/s',
            style: TextStyle(
              fontSize: 12 * scale,
              fontWeight: FontWeight.w700,
              color: color.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }

  static String _format(double value) =>
      (value.abs() < 0.05 ? 0.0 : value).toStringAsFixed(1);
}

class _SemiVarioPainter extends CustomPainter {
  _SemiVarioPainter({
    required this.value,
    required this.average,
    required this.maxClimb,
    required this.maxSink,
    required this.isDark,
  });

  final double value;
  final double average;
  final double maxClimb;
  final double maxSink;
  final bool isDark;

  /// Visible ink box of the dial, in reference-card coordinates. The ruler
  /// numbers are gone, so the view is cropped to the housing itself.
  static const double _viewLeft = 96;
  static const double _viewTop = 20;
  static const double _viewWidth = 162;
  static const double _viewHeight = 276;

  static const double _cx = 234;
  static const double _cy = 158;
  static const double _radius = 111;
  static const double _max = 7;

  static const Offset _center = Offset(_cx, _cy);
  static const double _rad = math.pi / 180;

  static const Color _ink = Color(0xFF0F172A);
  static const Color _amber = Color(0xFFF59E0B);
  static const Color _red = Color(0xFFEF4444);
  static const Color _violet = Color(0xFF8B5CF6);
  static const Color _slateRing = Color(0xFF94A3B8);
  static const Color _hubBody = Color(0xFF1E293B);
  static const Color _bezelDark = Color(0xFF334155);
  static const Color _edgeLight = Color(0xFFCBD5E1);

  /// Full-scale rainbow ramp, bottom (−7) to top (+7).
  static const List<Color> _rainbow = [
    Color(0xFFC026D3),
    Color(0xFF3B82F6),
    Color(0xFF06B6D4),
    Color(0xFF10B981),
    Color(0xFF84CC16),
    Color(0xFFF59E0B),
    Color(0xFFEF4444),
  ];
  static const List<double> _rainbowStops = [
    0,
    0.16,
    0.36,
    0.5,
    0.68,
    0.84,
    1,
  ];

  /// Bounding box of the full 270°−180° track, used to anchor the ramp.
  static final Rect _trackBounds = Rect.fromLTRB(
    _cx - _radius,
    _cy - _radius,
    _cx,
    _cy + _radius,
  );

  static double _degFor(double reading) => 180 + (reading / _max) * 90;

  Offset _polar(double radius, double degrees) {
    final rad = degrees * _rad;
    return Offset(_cx + radius * math.cos(rad), _cy + radius * math.sin(rad));
  }

  /// The D-shaped body: a left-bulging half circle closed on the right.
  Path _dShape(double radius, double flatX, {double? roundCorner}) {
    final rect = Rect.fromCircle(center: _center, radius: radius);
    final path = Path()..arcTo(rect, -90 * _rad, -180 * _rad, true);
    final bottom = _cy + radius;
    final top = _cy - radius;
    if (roundCorner == null) {
      path
        ..lineTo(flatX, bottom)
        ..lineTo(flatX, top)
        ..close();
      return path;
    }
    path
      ..lineTo(flatX - roundCorner, bottom)
      ..quadraticBezierTo(flatX, bottom, flatX, bottom - roundCorner)
      ..lineTo(flatX, top + roundCorner)
      ..quadraticBezierTo(flatX, top, flatX - roundCorner, top)
      ..close();
    return path;
  }

  /// LED raster: the arc is cut into 28 cells, matching the reference mask.
  Path _segmentedArc(double startDeg, double sweepDeg) {
    const cells = 28;
    const gap = 0.9;
    final cell = 180 / cells;
    final path = Path();
    final steps = (sweepDeg.abs() / cell).ceil();
    final direction = sweepDeg.isNegative ? -1.0 : 1.0;
    for (var i = 0; i < steps; i++) {
      final start = startDeg + direction * (i * cell + gap / 2);
      final sweep = math.min(cell - gap, sweepDeg.abs() - i * cell);
      if (sweep <= 0) break;
      path.addArc(
        Rect.fromCircle(center: _center, radius: _radius),
        start * _rad,
        direction * sweep * _rad,
      );
    }
    return path;
  }

  Shader _rainbowShader({double opacity = 1}) => LinearGradient(
    begin: Alignment.bottomCenter,
    end: Alignment.topCenter,
    colors: [for (final color in _rainbow) color.withValues(alpha: opacity)],
    stops: _rainbowStops,
  ).createShader(_trackBounds);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / _viewWidth, size.height / _viewHeight);
    if (scale <= 0) return;

    canvas.save();
    canvas.translate(
      (size.width - _viewWidth * scale) / 2,
      (size.height - _viewHeight * scale) / 2,
    );
    canvas.scale(scale);
    canvas.translate(-_viewLeft, -_viewTop);

    _paintHousing(canvas);
    _paintFace(canvas);
    _paintGuideRings(canvas);
    _paintTrack(canvas);
    _paintProgress(canvas);
    _paintTicks(canvas);
    _paintPeakMarkers(canvas);
    _paintAverageBug(canvas);
    _paintChord(canvas);
    _paintNeedle(canvas);
    _paintHub(canvas);
    _paintGlass(canvas);

    canvas.restore();
  }

  void _paintHousing(Canvas canvas) {
    final bezel = _dShape(138, 258, roundCorner: 10);
    canvas.save();
    canvas.translate(0, 6);
    canvas.drawPath(
      bezel,
      Paint()
        ..color = _ink.withValues(alpha: 0.12)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.restore();

    final paint = Paint();
    if (isDark) {
      paint.color = _bezelDark;
    } else {
      paint.shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF8FAFC), Color(0xFFCBD5E1), Color(0xFF94A3B8)],
        stops: [0, 0.5, 1],
      ).createShader(bezel.getBounds());
    }
    canvas.drawPath(bezel, paint);

    // Two hex-socket screws on the flat right edge.
    final screw = Paint()..color = const Color(0xFF64748B);
    final slot = Paint()
      ..color = const Color(0xFFF8FAFC)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    for (final y in const [31.0, 285.0]) {
      canvas.drawCircle(Offset(246, y), 4, screw);
      canvas.drawLine(
        Offset(244, y == 31 ? 29 : 287),
        Offset(248, y == 31 ? 33 : 283),
        slot,
      );
    }
  }

  void _paintFace(Canvas canvas) {
    final face = _dShape(127, 240);
    final paint = Paint();
    if (isDark) {
      paint.shader = const RadialGradient(
        center: Alignment(0.7, 0),
        radius: 0.88,
        colors: [Color(0xFF1E293B), Color(0xFF16233A), Color(0xFF0F172A)],
        stops: [0, 0.65, 1],
      ).createShader(face.getBounds());
    } else {
      paint.shader = const RadialGradient(
        center: Alignment(0.7, 0),
        radius: 0.88,
        colors: [Color(0xFFFFFFFF), Color(0xFFF8FAFC), Color(0xFFE2E8F0)],
        stops: [0, 0.65, 1],
      ).createShader(face.getBounds());
    }
    canvas.drawPath(face, paint);
    canvas.drawPath(
      face,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = isDark ? _bezelDark : _edgeLight,
    );
  }

  void _paintGuideRings(Canvas canvas) {
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = isDark
          ? const Color(0xFF475569).withValues(alpha: 0.55)
          : _slateRing.withValues(alpha: 0.45);
    final inner = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = isDark
          ? const Color(0xFF475569).withValues(alpha: 0.45)
          : _slateRing.withValues(alpha: 0.35);
    _paintDottedRing(canvas, 84, 2.5, 3.5, ring);
    _paintDottedRing(canvas, 52, 2, 3, inner);
  }

  void _paintDottedRing(
    Canvas canvas,
    double radius,
    double dash,
    double gap,
    Paint paint,
  ) {
    final circumference = math.pi * radius;
    final count = (circumference / (dash + gap)).floor();
    final step = math.pi / count;
    final dashRad = dash / radius;
    for (var i = 0; i < count; i++) {
      final start = math.pi / 2 + i * step;
      canvas.drawArc(
        Rect.fromCircle(center: _center, radius: radius),
        start,
        dashRad,
        false,
        paint,
      );
    }
  }

  void _paintTrack(Canvas canvas) {
    canvas.drawPath(
      _segmentedArc(90, 180),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 13
        ..shader = _rainbowShader(opacity: 0.24),
    );
  }

  void _paintProgress(Canvas canvas) {
    if (value.abs() < 0.05) return;

    final path = _segmentedArc(180, _degFor(value) - 180);
    final shader = _rainbowShader();

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 13
        ..shader = shader
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 13
        ..shader = shader,
    );
  }

  void _paintTicks(Canvas canvas) {
    for (var step = -14; step <= 14; step++) {
      final reading = step * 0.5;
      final degrees = _degFor(reading);
      final isMajor = step % 2 == 0;
      final isZero = step == 0;
      final color = varioSpectrumStateColor(reading);
      final inner = isZero ? 87.0 : (isMajor ? 93.0 : 98.0);

      canvas.drawLine(
        _polar(inner, degrees),
        _polar(103, degrees),
        Paint()
          ..color = color.withValues(alpha: isMajor ? 0.95 : 0.6)
          ..strokeWidth = isZero ? 3.2 : (isMajor ? 2.2 : 1.2)
          ..strokeCap = StrokeCap.round,
      );

    }
  }

  void _paintPeakMarkers(Canvas canvas) {
    _paintPeakMarker(canvas, maxClimb, _red);
    _paintPeakMarker(canvas, maxSink, _violet);
  }

  void _paintPeakMarker(Canvas canvas, double reading, Color color) {
    canvas.save();
    canvas.translate(_cx, _cy);
    canvas.rotate((reading / _max) * 90 * _rad);
    final marker = Path()
      ..addPolygon(const [
        Offset(-121, 0),
        Offset(-130, -4.5),
        Offset(-130, 4.5),
      ], true);
    canvas.drawPath(marker, Paint()..color = color.withValues(alpha: 0.85));
    canvas.restore();
  }

  void _paintAverageBug(Canvas canvas) {
    canvas.save();
    canvas.translate(_cx, _cy);
    canvas.rotate((average / _max) * 90 * _rad);
    final paint = Paint()
      ..color = _amber.withValues(alpha: 0.85)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    _drawDashedLine(canvas, const Offset(-102, 0), Offset.zero, paint);
    canvas.drawPath(
      Path()
        ..addPolygon(const [
          Offset(-112, 0),
          Offset(-106, -4),
          Offset(-100, 0),
          Offset(-106, 4),
        ], true),
      Paint()..color = _amber.withValues(alpha: 0.85),
    );
    canvas.restore();
  }

  void _drawDashedLine(Canvas canvas, Offset from, Offset to, Paint paint) {
    const dash = 4.0;
    const gap = 3.0;
    final total = (to - from).distance;
    final direction = (to - from) / total;
    var travelled = 0.0;
    while (travelled < total) {
      final end = math.min(travelled + dash, total);
      canvas.drawLine(
        from + direction * travelled,
        from + direction * end,
        paint,
      );
      travelled = end + gap;
    }
  }

  void _paintChord(Canvas canvas) {
    canvas.drawLine(
      const Offset(_cx, 31),
      const Offset(_cx, 285),
      Paint()
        ..color = isDark ? const Color(0xFF475569) : _slateRing
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
  }

  void _paintNeedle(Canvas canvas) {
    final color = varioSpectrumStateColor(value);
    final angle = (value / _max) * 90 * _rad;

    canvas.save();
    canvas.translate(0, 3);
    canvas.translate(_cx, _cy);
    canvas.rotate(angle);
    final shadow = Paint()
      ..color = _ink.withValues(alpha: 0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    canvas.drawPath(_blade(), shadow);
    canvas.restore();

    canvas.save();
    canvas.translate(_cx, _cy);
    canvas.rotate(angle);
    canvas.drawPath(_blade(), Paint()..color = color);
    canvas.drawLine(
      const Offset(-4, 0),
      const Offset(-111, 0),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.92)
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(const Offset(-111, 0), 4.2, Paint()..color = color);
    canvas.drawCircle(
      const Offset(-111, 0),
      4.2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white,
    );
    canvas.restore();
  }

  /// Blade resting on the 0 m/s reference, pointing left along the dial's
  /// chord; positive readings rotate it clockwise towards the top.
  Path _blade() => Path()
    ..addPolygon(const [
      Offset(0, -5),
      Offset(-115, -1),
      Offset(-115, 1),
      Offset(0, 5),
    ], true);

  void _paintHub(Canvas canvas) {
    final color = varioSpectrumStateColor(value);

    canvas.save();
    canvas.translate(0, 3);
    canvas.drawCircle(
      _center,
      14,
      Paint()
        ..color = _ink.withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.restore();

    canvas.drawCircle(_center, 14, Paint()..color = _hubBody);
    canvas.drawCircle(
      _center,
      14,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = _slateRing,
    );
    canvas.drawCircle(_center, 6.5, Paint()..color = color);
    canvas.drawCircle(
      _center,
      6.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white,
    );
  }

  void _paintGlass(Canvas canvas) {
    final face = _dShape(127, 240);
    canvas.drawPath(
      face,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment(1, 0.7),
          colors: [
            Color(0x99FFFFFF),
            Color(0x14FFFFFF),
            Color(0x00FFFFFF),
            Color(0x0F38BDF8),
          ],
          stops: [0, 0.4, 0.41, 1],
        ).createShader(face.getBounds()),
    );
  }

  @override
  bool shouldRepaint(covariant _SemiVarioPainter old) =>
      old.value != value ||
      old.average != average ||
      old.maxClimb != maxClimb ||
      old.maxSink != maxSink ||
      old.isDark != isDark;
}
