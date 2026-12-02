import 'package:flutter/material.dart';

import '../data/flight_data_provider.dart';
import '../l10n/app_localizations.dart';
import 'altitude_wheel.dart';
import 'speed_gauge.dart';
import 'vario_gauge.dart';

/// Lays a replay instrument out inside a dashboard tile.
///
/// The instruments print a caption/readout row next to their dial, so their
/// natural aspect ratio is wider and taller than the dial alone. Building at a
/// fixed reference size and letting [FittedBox] scale the result keeps the
/// instrument centred and free of overflow at any tile size.
class _GaugeTile extends StatelessWidget {
  const _GaugeTile({required this.builder});

  final Widget Function(double size) builder;

  @override
  Widget build(BuildContext context) {
    return FittedBox(fit: BoxFit.contain, child: builder(_referenceSize));
  }
}

/// Dial size the instruments are built at before being scaled to the tile.
const double _referenceSize = 96;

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
    final l10n = AppLocalizations.of(context);
    return _GaugeTile(
      builder: (size) => SpeedGauge(
        // FlightData reports ground speed in km/h, the dial's native unit.
        groundSpeed: data.groundSpeed,
        label: l10n.replay3dStatSpd,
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
