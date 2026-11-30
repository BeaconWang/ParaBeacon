import 'package:flutter/foundation.dart';

/// Which network lookup produced a [QnhReport].
///
/// Mirrors XCTrack's `Sensors.QnhNetworkSourceType` list (`info.c`):
/// * [metar] — `qnh_metar`: the QNH reported by the nearest METAR station.
/// * [place] — `qnh_place`: the QNH interpolated for the nearest place when no
///   reporting station is close enough.
enum QnhSource {
  metar('qnh_metar'),
  place('qnh_place');

  const QnhSource(this.pathSegment);

  /// Path segment used by the upstream weather API (`/weather/{ptype}/…`).
  final String pathSegment;

  static QnhSource fromName(String? name) {
    for (final value in QnhSource.values) {
      if (value.name == name) return value;
    }
    return QnhSource.metar;
  }
}

/// A successfully retrieved QNH observation.
@immutable
class QnhReport {
  const QnhReport({
    required this.qnhHpa,
    required this.station,
    required this.source,
    this.stationCode,
    this.observedAt,
    this.latitude,
    this.longitude,
    this.rawMetar,
  });

  /// Sea-level reference pressure in hPa — the value an altimeter is set to.
  final double qnhHpa;

  /// Human-readable station identifier. Usually the raw observation string
  /// (e.g. `METAR LSGS 300320Z … Q1028`) as returned by the service, or the
  /// place name for [QnhSource.place].
  final String station;

  /// ICAO code extracted from [station] when one could be parsed.
  final String? stationCode;

  /// Which lookup produced this report.
  final QnhSource source;

  /// Time the observation was issued (as reported by the station).
  final DateTime? observedAt;

  /// Coordinates the report applies to, when echoed back by the service.
  final double? latitude;
  final double? longitude;

  /// The raw METAR text the QNH was parsed from, when available.
  final String? rawMetar;

  /// Short label used in the UI: the ICAO code when known, otherwise the
  /// station string.
  String get shortStation {
    final code = stationCode;
    if (code != null && code.isNotEmpty) return code;
    return station.isEmpty ? '—' : station;
  }

  QnhReport copyWith({double? qnhHpa, DateTime? observedAt}) => QnhReport(
    qnhHpa: qnhHpa ?? this.qnhHpa,
    station: station,
    source: source,
    stationCode: stationCode,
    observedAt: observedAt ?? this.observedAt,
    latitude: latitude,
    longitude: longitude,
    rawMetar: rawMetar,
  );
}

/// Why an online QNH lookup failed. Drives the message shown in the UI; the
/// active QNH is never touched when a lookup fails.
enum QnhFailure {
  /// No position available (no GPS fix / permission denied).
  noFix,

  /// The request could not reach the service (offline, DNS, TLS, timeout).
  network,

  /// The service answered, but with an error status or an unusable payload.
  badResponse,

  /// The service answered but had no station for this position.
  noStation,
}

/// Thrown by [QnhService.fetchNearest] so callers can distinguish failure
/// modes without string matching.
class QnhFetchException implements Exception {
  const QnhFetchException(this.failure, [this.detail]);

  final QnhFailure failure;
  final String? detail;

  @override
  String toString() =>
      'QnhFetchException(${failure.name}${detail == null ? '' : ': $detail'})';
}
