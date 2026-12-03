import 'package:flutter/material.dart';

import '../data/flight_data_provider.dart';
import '../l10n/app_localizations.dart';
import 'altitude_wheel.dart';
import 'speed_gauge.dart';
import 'vario_gauge.dart';
import 'vario_spectrum_gauges.dart';

/// Lays a flight instrument out inside a dashboard tile.
///
/// The instruments print a caption/readout row next to their dial, so their
/// natural aspect ratio is wider and taller than the dial alone. Building at a
/// fixed reference size and letting [FittedBox] scale the result keeps the
/// instrument centred and free of overflow at any tile size.
class _GaugeTile extends StatelessWidget {
  const _GaugeTile({
    required this.builder,
    this.referenceSize = 96,
    this.alignment = Alignment.center,
  });

  final Widget Function(double size) builder;

  /// Instrument size the face is laid out at before scaling to the tile.
  final double referenceSize;

  /// Where the scaled instrument sits inside the tile.
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.contain,
      alignment: alignment,
      child: builder(referenceSize),
    );
  }
}

/// Ground speed as a car-style speedometer, reading the live flight data.
///
/// The dial is a 0-100 km/h scale split into colour-coded speed zones; the
/// needle, the caption and the digital readout take the colour of the zone the
/// current speed falls in. Without a GPS fix the needle rests at zero and the
/// readout shows a dash.
class GroundSpeedGaugeControl extends StatelessWidget {
  const GroundSpeedGaugeControl({super.key});

  @override
  Widget build(BuildContext context) {
    final data = FlightDataProvider.of(context);
    return _GaugeTile(
      builder: (size) => SpeedGauge(
        // FlightData reports ground speed in km/h, the dial's native unit.
        groundSpeed: data.groundSpeed,
        hasData: data.hasFix,
        size: size,
      ),
    );
  }
}

/// Vertical speed as a half-circle pointer dial, reading the live flight data.
///
/// The scale runs from +7 m/s at the top through zero on the left to -7 m/s at
/// the bottom, with a coloured band per vario step and the reading printed on
/// the right edge.
class VerticalSpeedGaugeControl extends StatelessWidget {
  const VerticalSpeedGaugeControl({super.key});

  @override
  Widget build(BuildContext context) {
    final data = FlightDataProvider.of(context);
    final l10n = AppLocalizations.of(context);
    return _GaugeTile(
      // The half dial is drawn with its flat edge on the right, so it is docked
      // to the right of the tile and leaves the freed width on the left.
      alignment: Alignment.centerRight,
      builder: (size) => VarioGauge(
        verticalSpeed: data.verticalSpeed,
        label: l10n.replay3dStatVario,
        size: size,
      ),
    );
  }
}

/// Altitude as a rolling ball altimeter, reading the live flight data.
///
/// A 10 m scale is printed across the sphere; the ball rolls as the aircraft
/// climbs or sinks and the number under the fixed amber pointer is highlighted,
/// with the exact altitude printed beside the caption.
class AltitudeGaugeControl extends StatelessWidget {
  const AltitudeGaugeControl({super.key});

  @override
  Widget build(BuildContext context) {
    final data = FlightDataProvider.of(context);
    final l10n = AppLocalizations.of(context);
    return _GaugeTile(
      builder: (size) => AltitudeWheel(
        altitude: data.altitude,
        label: l10n.replay3dStatAlt,
        hasData: data.hasFix || data.baroAltitude != null,
        size: size,
      ),
    );
  }
}

/// Average vertical speed as an aviation-style round gauge, reading the live
/// flight data.
///
/// A rainbow scale ring runs from -4 m/s to +4 m/s around a metal bezel; a
/// long needle sweeps it, the travelled arc is painted with a climb or sink
/// gradient, and the reading sits in the central window under an `AVG` caption.
class VarioArcGaugeControl extends StatelessWidget {
  const VarioArcGaugeControl({super.key});

  @override
  Widget build(BuildContext context) {
    final data = FlightDataProvider.of(context);
    return _GaugeTile(
      referenceSize: 280,
      builder: (size) =>
          VarioArcGauge(verticalSpeed: data.verticalSpeed, size: size),
    );
  }
}

/// Vertical speed as a straight spectrum scale, reading the live flight data.
///
/// The scale runs top (+4 m/s) to bottom (-4 m/s) with a colour-spectrum axis,
/// a caliper-style cursor and a digital window that mirrors the reading.
class VarioLinearGaugeControl extends StatelessWidget {
  const VarioLinearGaugeControl({super.key});

  @override
  Widget build(BuildContext context) {
    final data = FlightDataProvider.of(context);
    return _GaugeTile(
      referenceSize: 320,
      builder: (size) =>
          VarioLinearGauge(verticalSpeed: data.verticalSpeed, width: size),
    );
  }
}
