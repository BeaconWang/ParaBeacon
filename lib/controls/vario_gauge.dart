import 'package:flutter/material.dart';

import 'gauge_dial.dart';

/// Vario scale: sink → cool, lift → warm. Mirrors the ramp used to colour the
/// replay track and matches the 7-level vario colours.
const List<GaugeBand> _varioBands = [
  GaugeBand(from: -5.0, to: -3.0, color: Color(0xFFFF3B30)),
  GaugeBand(from: -3.0, to: -1.5, color: Color(0xFF3B82F6)),
  GaugeBand(from: -1.5, to: -0.3, color: Color(0xFF6AB7FF)),
  GaugeBand(from: -0.3, to: 0.3, color: Color(0xFFBAC9CC)),
  GaugeBand(from: 0.3, to: 1.5, color: Color(0xFFD4FF6A)),
  GaugeBand(from: 1.5, to: 3.0, color: Color(0xFF72FF70)),
  GaugeBand(from: 3.0, to: 5.0, color: Color(0xFF13FF43)),
];

/// Vertical speed as a speedometer-style dial: a 270° scale coloured like the
/// vario ramp, tick marks every 1 m/s and a needle that swings with the
/// current climb/sink rate.
class VarioGauge extends StatelessWidget {
  const VarioGauge({
    super.key,
    required this.verticalSpeed,
    required this.label,
    this.hasData = true,
    this.size = 96,
  });

  /// Vertical speed in m/s; clamped to the dial range for the needle.
  final double verticalSpeed;

  /// Short caption printed above the dial (e.g. "VARIO").
  final String label;

  /// When false (e.g. inside a data gap) the needle rests at zero and the
  /// number is replaced by a dash.
  final bool hasData;

  final double size;

  @override
  Widget build(BuildContext context) {
    final value = verticalSpeed.isFinite ? verticalSpeed : 0.0;
    final readout = hasData
        ? '${value >= 0 ? '+' : ''}${value.toStringAsFixed(1)}'
        : '—';
    return GaugeDial(
      value: hasData ? value : 0.0,
      min: -5,
      max: 5,
      caption: label,
      readout: readout,
      unit: 'm/s',
      bands: _varioBands,
      tickStep: 1,
      majorTickStep: 5,
      size: size,
    );
  }
}
