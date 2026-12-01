import 'package:flutter/material.dart';

import 'gauge_dial.dart';

/// Ground speed as a car-style speedometer: a 270° dial from 0 to
/// [maxSpeedKmh] with a tick every 10 km/h, a needle and a digital readout.
class SpeedGauge extends StatelessWidget {
  const SpeedGauge({
    super.key,
    required this.groundSpeed,
    required this.label,
    this.hasData = true,
    this.size = 96,
    this.maxSpeedKmh = 100,
  });

  /// Ground speed in km/h.
  final double groundSpeed;

  /// Short caption printed above the dial (e.g. "SPD").
  final String label;

  /// When false (e.g. inside a data gap) the needle rests at zero and the
  /// number is replaced by a dash.
  final bool hasData;

  final double size;

  /// Top of the scale; free-flight speeds sit comfortably under 100 km/h.
  final double maxSpeedKmh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final value = groundSpeed.isFinite ? groundSpeed : 0.0;
    return GaugeDial(
      value: hasData ? value : 0.0,
      min: 0,
      max: maxSpeedKmh,
      caption: label,
      readout: hasData ? value.round().toString() : '—',
      unit: 'km/h',
      bandColor: theme.colorScheme.primary,
      tickStep: 10,
      majorTickStep: 20,
      size: size,
    );
  }
}
