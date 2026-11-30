import '../altitude/isa_altitude.dart';

/// Parses the altimeter setting (QNH) out of a raw METAR / SPECI report.
///
/// The network QNH service used by ParaBeacon normally returns the pressure
/// already reduced to sea level, but it also returns the raw observation that
/// value came from (e.g. `METAR LSGS 300320Z … Q1028`). Parsing that text
/// keeps the app working when the service omits the numeric field, and gives
/// the UI the reporting station for free.
///
/// Recognised groups:
/// * `Q####` — QNH in whole hPa (the modern ICAO form, e.g. `Q1013`).
/// * `QNH####` — the Australia/NZ variant of the same group (`QNH1013`).
/// * `A####` — altimeter setting in inches of mercury (`A2992` → 1013.2 hPa).
///
/// Pure Dart, no I/O, so it is directly unit tested.
abstract final class MetarQnhParser {
  /// `Q1013`, and the `QNH1013` variant used by some Oceanian stations.
  static final RegExp _qnhGroup = RegExp(r'^(?:QNH|Q)(\d{4})$');

  /// `A2992` — inches of mercury, hundredths.
  static final RegExp _inchesGroup = RegExp(r'^A(\d{4})$');

  /// ICAO station identifier: four upper-case alphanumerics.
  static final RegExp _stationGroup = RegExp(r'^[A-Z][A-Z0-9]{3}$');

  /// Inches of mercury → hPa.
  static const double _inhgToHpa = 33.8638866667;

  /// Extracts the QNH in hPa from [metar], or `null` when the report carries
  /// no usable altimeter setting (e.g. `Q////`) or the value is implausible.
  static double? parseQnhHpa(String? metar) {
    if (metar == null) return null;
    final tokens = metar.toUpperCase().split(RegExp(r'\s+'));

    // Prefer the metric group; fall back to the inches-of-mercury one.
    for (final token in tokens) {
      final match = _qnhGroup.firstMatch(token);
      if (match == null) continue;
      final value = int.tryParse(match.group(1)!);
      if (value == null) return null;
      final hpa = value.toDouble();
      return IsaAltitude.isPlausibleQnh(hpa) ? hpa : null;
    }

    for (final token in tokens) {
      final match = _inchesGroup.firstMatch(token);
      if (match == null) continue;
      final hundredths = int.tryParse(match.group(1)!);
      if (hundredths == null) return null;
      final hpa = hundredths / 100.0 * _inhgToHpa;
      return IsaAltitude.isPlausibleQnh(hpa) ? hpa : null;
    }

    return null;
  }

  /// Extracts the reporting station's ICAO code (e.g. `LSGS`) from [metar].
  ///
  /// Skips the optional `METAR` / `SPECI` prefix and the `COR`/`AUTO` flags,
  /// and only accepts a four-character identifier so a bare timestamp or a
  /// wind group is never mistaken for a station.
  static String? parseStationCode(String? metar) {
    if (metar == null) return null;
    final tokens = metar.toUpperCase().split(RegExp(r'\s+'));
    for (final token in tokens) {
      if (token.isEmpty) continue;
      if (token == 'METAR' ||
          token == 'SPECI' ||
          token == 'COR' ||
          token == 'AUTO') {
        continue;
      }
      // The identifier is the first real token; stop at the first token that
      // looks like a timestamp so we never scan into the body of the report.
      if (RegExp(r'^\d{6}Z$').hasMatch(token)) return null;
      if (_stationGroup.hasMatch(token)) return token;
      return null;
    }
    return null;
  }
}
