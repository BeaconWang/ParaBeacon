/// Pure-Dart International Standard Atmosphere (ISA) barometric altimetry.
///
/// Single source of truth for the pressure → altitude (and inverse) maths used
/// by the altimeter, the QNH auto-calibration service and the flight recorder,
/// so a QNH coming from the network, from the manual entry, or from a
/// "calibrate to a known altitude" action all produce identical altitudes.
///
/// The forward model is the standard ICAO/ISA reduction used by altimeters:
///
///   h = 44330 * (1 - (P / QNH)^0.190295)
///
/// where `P` is the static (station) pressure and `QNH` the sea-level
/// reference pressure, both in hPa. No Flutter dependency, so it can be unit
/// tested in plain Dart.
library;

import 'dart:math' as math;

/// Stateless ISA helpers.
abstract final class IsaAltitude {
  /// Lapse-rate exponent `(R * L) / g` expressed for the troposphere.
  ///
  /// 0.190295 is the value used by the app (and by aviation altimeters); the
  /// reference-implementation in XCTrack uses 0.190263 (the exact inverse of
  /// 5.2558797). The difference is < 0.05 m at any flight altitude.
  static const double lapseExponent = 0.190295;

  /// ISA mean sea-level pressure in hPa.
  static const double standardSeaLevelHpa = 1013.25;

  /// Lowest / highest plausible QNH (hPa) — the span of recorded surface
  /// pressures on Earth, used to reject bogus network or user input.
  static const double minPlausibleQnhHpa = 870.0;
  static const double maxPlausibleQnhHpa = 1085.0;

  /// Lowest / highest plausible *station* pressure (hPa).
  static const double minPlausiblePressureHpa = 300.0;
  static const double maxPlausiblePressureHpa = 1100.0;

  /// Barometric altitude (metres AMSL) of [pressureHpa] under [qnhHpa].
  ///
  /// Returns `null` when either input is non-finite, non-positive or when the
  /// result would not be a finite number, so callers never have to guard the
  /// arithmetic themselves.
  static double? altitudeMeters({
    required double pressureHpa,
    required double qnhHpa,
  }) {
    if (!pressureHpa.isFinite || !qnhHpa.isFinite) return null;
    if (pressureHpa <= 0 || qnhHpa <= 0) return null;

    final ratio = pressureHpa / qnhHpa;
    final altitude =
        44330.0 * (1.0 - math.pow(ratio, lapseExponent).toDouble());
    return altitude.isFinite ? altitude : null;
  }

  /// Inverse of [altitudeMeters]: the QNH (hPa) that makes [pressureHpa] read
  /// as [altitudeMeters].
  ///
  /// Returns `null` for invalid input or when the requested altitude is at or
  /// above the top of the modelled troposphere.
  static double? qnhHpaFor({
    required double pressureHpa,
    required double altitudeMeters,
  }) {
    if (!pressureHpa.isFinite || !altitudeMeters.isFinite) return null;
    if (pressureHpa <= 0) return null;

    final ratio = 1.0 - altitudeMeters / 44330.0;
    if (ratio <= 0) return null;

    final qnh = pressureHpa / math.pow(ratio, 1.0 / lapseExponent).toDouble();
    return qnh.isFinite ? qnh : null;
  }

  /// Forward ISA reduction solved for the station pressure: the pressure (hPa)
  /// that reads as [altitudeMeters] on an altimeter set to [qnhHpa].
  ///
  /// Exact inverse of [qnhHpaFor]. Needed when a sensor only reports an
  /// altitude and no pressure sample, so a QNH can still be applied to it.
  static double? pressureHpaFor({
    required double altitudeMeters,
    required double qnhHpa,
  }) {
    if (!altitudeMeters.isFinite || !qnhHpa.isFinite || qnhHpa <= 0) {
      return null;
    }

    final ratio = 1.0 - altitudeMeters / 44330.0;
    if (ratio <= 0) return null;

    final pressure = qnhHpa * math.pow(ratio, 1.0 / lapseExponent).toDouble();
    return pressure.isFinite && pressure > 0 ? pressure : null;
  }

  /// Whether [hpa] is a QNH value an altimeter can actually be set to.
  static bool isPlausibleQnh(double hpa) =>
      hpa.isFinite && hpa >= minPlausibleQnhHpa && hpa <= maxPlausibleQnhHpa;

  /// Whether [hpa] is a plausible *static* pressure reading.
  static bool isPlausiblePressure(double hpa) =>
      hpa.isFinite &&
      hpa >= minPlausiblePressureHpa &&
      hpa <= maxPlausiblePressureHpa;
}
