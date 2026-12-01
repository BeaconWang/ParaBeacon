import 'package:flutter/material.dart';

import 'gauge_dial.dart';

/// Ground-speed zones: slow / cruise / fast / very fast / redline. The dial band
/// and the digital readout take the colour of the zone the current speed is in.
const List<(double, double, Color)> _speedZones = [
  (0, 20, Color(0xFF3B82F6)),
  (20, 50, Color(0xFF13C26B)),
  (50, 75, Color(0xFFC7D400)),
  (75, 90, Color(0xFFF59E0B)),
  (90, 100, Color(0xFFFF3B30)),
];

/// Ground speed as a car-style speedometer: a 270° dial from 0 to
/// [maxSpeedKmh] with a tick every 10 km/h, colour-coded speed zones, a needle
/// and a digital readout.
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

  /// Colour of the zone [speed] falls into, darkened so it stays readable as
  /// text on the dial face.
  static Color zoneColor(double speed) {
    var color = _speedZones.last.$3;
    for (final zone in _speedZones) {
      if (speed < zone.$2) {
        color = zone.$3;
        break;
      }
    }
    return Color.lerp(color, Colors.black, 0.28)!;
  }

  @override
  Widget build(BuildContext context) {
    final value = groundSpeed.isFinite ? groundSpeed : 0.0;
    final accent = zoneColor(hasData ? value : 0);
    return GaugeDial(
      value: hasData ? value : 0.0,
      min: 0,
      max: maxSpeedKmh,
      caption: label,
      readout: hasData ? value.round().toString() : '—',
      unit: 'km/h',
      bands: [
        for (final zone in _speedZones)
          GaugeBand(
            from: zone.$1 * maxSpeedKmh / 100,
            to: zone.$2 * maxSpeedKmh / 100,
            color: zone.$3,
          ),
      ],
      accentColor: accent,
      tickStep: 10,
      majorTickStep: 20,
      size: size,
    );
  }
}
