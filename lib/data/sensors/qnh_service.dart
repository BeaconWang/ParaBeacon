import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../altitude/isa_altitude.dart';
import 'metar_qnh_parser.dart';
import 'qnh_report.dart';

/// Online QNH lookup, ported from XCTrack Pro's `info.g` QNH fetcher.
///
/// ## Upstream contract (reverse engineered from XCTrack 2.x)
///
/// ```
/// GET https://airspace.xcontest.org/weather/{ptype}/{lat}/{lon}
/// ```
/// * `ptype` — `qnh_metar` (nearest reporting METAR station) or `qnh_place`
///   (QNH interpolated for the nearest place). XCTrack picks this from the
///   `Sensors.QnhNetworkSourceType` preference (`METEO` → `qnh_place`,
///   `METAR` → `qnh_metar`).
/// * No query string, no authentication, no API key — the position is encoded
///   entirely in the path.
/// * Response is Gson-decoded into `WeatherStationReport`:
///   ```json
///   {"lat":46.0,"lon":7.0,"pressure":1028.1,
///    "name":"METAR LSGS 300320Z AUTO VRB01KT 9999 SCT065 OVC085 03/00 Q1028",
///    "timestamp":"2026-11-30T03:49:03Z"}
///   ```
///   `pressure` is the QNH already reduced to sea level, in hPa; `name` carries
///   the raw observation (so the `Q####` group can be re-parsed locally);
///   `timestamp` is an ISO-8601 instant.
///
/// This class reproduces that lookup with two deliberate hardening tweaks:
/// it validates the returned pressure against the plausible QNH range instead
/// of trusting it blindly, and it falls back to the other `ptype` when the
/// first one has no data for the position.
class QnhService {
  QnhService({
    http.Client? client,
    this.baseUrl = defaultBaseUrl,
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client();

  /// XCTrack's weather/QNH host. Fixed at compile time — never derived from
  /// user input — so this call cannot be steered at an internal endpoint.
  static const String defaultBaseUrl = 'https://airspace.xcontest.org';

  static const Map<String, String> _headers = {
    'Accept': 'application/json',
    'User-Agent': 'ParaBeacon (Flutter; QNH auto-calibration)',
  };

  final http.Client _client;
  final String baseUrl;
  final Duration timeout;

  /// Fetches the nearest QNH for [latitude]/[longitude].
  ///
  /// Tries [preferred] first and falls back to the other lookup kind, exactly
  /// like a pilot would prefer a real METAR station but accept a regional
  /// analysis if there is none nearby.
  ///
  /// Throws [QnhFetchException] with a [QnhFailure] describing what went
  /// wrong. Never returns an implausible pressure.
  Future<QnhReport> fetchNearest({
    required double latitude,
    required double longitude,
    QnhSource preferred = QnhSource.metar,
  }) async {
    if (!latitude.isFinite || !longitude.isFinite) {
      throw const QnhFetchException(QnhFailure.noFix, 'invalid coordinates');
    }

    final candidates = <QnhSource>[
      preferred,
      if (preferred != QnhSource.place) QnhSource.place else QnhSource.metar,
    ];

    var failure = QnhFailure.network;
    for (final source in candidates) {
      try {
        final report = await _fetchOne(source, latitude, longitude);
        if (report != null) return report;
        failure = QnhFailure.noStation;
      } on QnhFetchException catch (error) {
        failure = error.failure;
        // A malformed payload from the preferred source must not stop us from
        // trying the alternative one, but a network error means both will fail.
        if (error.failure == QnhFailure.network && source != candidates.last) {
          continue;
        }
      }
    }
    throw QnhFetchException(failure);
  }

  /// One `ptype` lookup. Returns `null` when the service has no data for the
  /// position (so the caller can try the other lookup kind).
  Future<QnhReport?> _fetchOne(
    QnhSource source,
    double latitude,
    double longitude,
  ) async {
    final uri = Uri.parse(
      '$baseUrl/weather/${source.pathSegment}/'
      '${latitude.toStringAsFixed(4)}/${longitude.toStringAsFixed(4)}',
    );

    final http.Response response;
    try {
      response = await _client.get(uri, headers: _headers).timeout(timeout);
    } on TimeoutException {
      throw const QnhFetchException(QnhFailure.network, 'timeout');
    } catch (error) {
      throw QnhFetchException(QnhFailure.network, error.toString());
    }

    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw QnhFetchException(
        QnhFailure.badResponse,
        'HTTP ${response.statusCode}',
      );
    }

    return parseResponse(
      response.body,
      source: source,
      latitude: latitude,
      longitude: longitude,
    );
  }

  /// Decodes one `WeatherStationReport` JSON payload.
  ///
  /// Returns `null` when the payload carries no usable pressure (so the caller
  /// can fall back), and throws [QnhFetchException] when it is malformed or
  /// out of range.
  static QnhReport? parseResponse(
    String body, {
    required QnhSource source,
    double? latitude,
    double? longitude,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      throw const QnhFetchException(QnhFailure.badResponse, 'invalid JSON');
    }
    if (decoded is! Map) {
      throw const QnhFetchException(QnhFailure.badResponse, 'not an object');
    }

    final name = decoded['name']?.toString().trim() ?? '';
    final stationCode = MetarQnhParser.parseStationCode(name);

    var qnhHpa =
        _asDouble(decoded['pressure']) ?? MetarQnhParser.parseQnhHpa(name);
    if (qnhHpa == null) return null;
    if (!IsaAltitude.isPlausibleQnh(qnhHpa)) {
      throw QnhFetchException(
        QnhFailure.badResponse,
        'implausible QNH $qnhHpa hPa',
      );
    }

    return QnhReport(
      qnhHpa: qnhHpa,
      station: name,
      stationCode: stationCode,
      source: source,
      observedAt: _asInstant(decoded['timestamp']),
      latitude: _asDouble(decoded['lat']) ?? latitude,
      longitude: _asDouble(decoded['lon']) ?? longitude,
      rawMetar: stationCode == null ? null : name,
    );
  }

  static double? _asDouble(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim());
    return null;
  }

  static DateTime? _asInstant(Object? value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString())?.toLocal();
  }

  /// Releases the underlying HTTP client (the app-wide instance never does).
  void close() => _client.close();
}
