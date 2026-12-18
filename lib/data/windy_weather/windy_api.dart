import 'dart:convert';

import 'package:http/http.dart' as http;

import '../user_agent_settings.dart';
import 'windy_models.dart';

/// Windy forecast API URL helpers and HTTP client — ported from the URL
/// helpers in the reference core bundle (`Bm`, `Vm`, `Um`, `Zm`, `l` in
/// `_shared-cap-utils.js`) and the product minifest logic
/// (`loadMinifest`, `getRefTimeISOFormat`, `getRefTime`).

const String windyServer = 'https://ims.windy.com';
const String windyIconsBase = '/img/icons7';
const int windyMinifestExpirationMs = 600000;

/// Reference `D(e) = parseFloat(e).toFixed(3)`.
String windyFormatCoord(num value) => value.toDouble().toStringAsFixed(3);

/// Reference `rn(qs)`: drops `undefined` values, formats `k=v` without
/// URL-encoding, then sorts the entries alphabetically and joins with `&`.
String windyQueryString(Map<String, Object?> params) {
  final parts = <String>[];
  params.forEach((key, value) {
    if (value == null) return; // undefined in the reference
    parts.add('$key=$value');
  });
  parts.sort();
  return parts.join('&');
}

/// `D(lat)/D(lon)`.
String windyLatLonPath(num lat, num lon) =>
    '${windyFormatCoord(lat)}/${windyFormatCoord(lon)}';

/// Cap-alert severity helpers (`_shared-cap-utils.js`).
const Map<String, String> windyCapSeverityDetailColor = {
  'A': 'rgb(128, 128, 128)',
  'M': 'rgb(199, 199, 9)',
  'S': 'rgb(255, 165, 0)',
  'E': 'rgb(255, 0, 0)',
};
const String windyCapDetailDefaultColor = 'rgb(151, 180, 185)';

String windyCapDetailColor(String severity) =>
    windyCapSeverityDetailColor[severity] ?? windyCapDetailDefaultColor;

/// Reference `getCapAlertsSummary({lat, lon}, source = 'hp')`.
String windyCapAlertsSummaryPath({
  required num lat,
  required num lon,
  String source = 'hp',
  String? lang,
}) {
  final qs = windyQueryString({
    'source': source,
    'lang': lang,
    'maxCount': 6,
  });
  return '/capalerts/${windyFormatCoord(lat)}/${windyFormatCoord(lon)}?$qs';
}

/// Reference detailed cap alerts (`l` in `_shared-cap-utils.js`).
String windyCapAlertsDetailedPath({
  required num lat,
  required num lon,
  String? lang,
}) {
  final latStr = windyFormatCoord(lat);
  final lonStr = windyFormatCoord(lon);
  return '/capalerts/$latStr/$lonStr?detailed=true'
      '${lang != null ? '&lang=$lang' : ''}';
}

/// Reference `loadMinifest` path.
String windyMinifestPath(String modelIdent, {bool premium = false}) {
  final info = windyModelOf(modelIdent);
  return '/metadata/v1.0/${info.resolvedDirectory}/minifest.json'
      '${premium ? '?premium=true' : ''}';
}

/// Thrown by the API client, mirroring the reference `HttpError`.
class WindyHttpException implements Exception {
  const WindyHttpException(this.status, this.message, [this.responseText]);

  final int status;
  final String message;
  final String? responseText;

  bool get isOutOfModelBounds =>
      status == 400 &&
      responseText != null &&
      responseText!.contains('"Out of model bounds"');

  @override
  String toString() => 'WindyHttpException($status, $message)';
}

/// Windy forecast API client with refTime minifest caching.
class WindyApiClient {
  WindyApiClient({
    http.Client? client,
    this.isPremium = false,
    this.baseUrl = windyServer,
  }) : _client = client ?? UserAgentHttpClient();

  final http.Client _client;
  bool isPremium;
  final String baseUrl;

  final Map<String, Map<String, dynamic>> _minifests = {};
  final Map<String, DateTime> _minifestExpiration = {};

  /// Reference `minifestExpirationTime` default (`ht * 10` = 10 minutes).
  Duration minifestTtl = const Duration(milliseconds: windyMinifestExpirationMs);

  /// Reference `loadMinifest()` with the local cache check.
  Future<Map<String, dynamic>> loadMinifest(String modelIdent) async {
    final info = windyModelOf(modelIdent);
    if (!info.hasMinifest) {
      return <String, dynamic>{};
    }
    final cached = _minifests[modelIdent];
    final expiry = _minifestExpiration[modelIdent];
    if (cached != null && expiry != null && DateTime.now().isBefore(expiry)) {
      return cached;
    }
    final path = windyMinifestPath(modelIdent, premium: isPremium);
    final data = await _getJson(path);
    _minifests[modelIdent] = data;
    _minifestExpiration[modelIdent] = DateTime.now().add(minifestTtl);
    return data;
  }

  /// Reference `getRefTimeISOFormat()`.
  Future<String?> refTimeISOFormat(String modelIdent) async {
    final info = windyModelOf(modelIdent);
    if (!info.hasMinifest) return null;
    final minifest = await loadMinifest(modelIdent);
    return minifest['ref']?.toString();
  }

  /// Reference `getRefTime()`: `YYYYMMDDHH`.
  Future<String?> refTime(String modelIdent) async {
    final ref = await refTimeISOFormat(modelIdent);
    if (ref == null) return null;
    return ref.replaceFirstMapped(
      RegExp(r'(\d+)-(\d+)-(\d+)T(\d+):.*'),
      (m) => '${m[1]}${m[2]}${m[3]}${m[4]}',
    );
  }

  Map<String, Object?> _pointParams({
    required String refTime,
    int? step,
    bool interpolate = false,
    Map<String, Object?> extra = const {},
  }) {
    final p = <String, Object?>{...extra};
    p['refTime'] = refTime;
    p['step'] = step;
    p['interpolate'] = interpolate ? 'true' : null;
    // The reference always overwrites any `extended` supplied in `extra`
    // with the premium flag (`extended: Hl() ? 'true' : undefined`).
    p['extended'] = isPremium ? 'true' : null;
    return p;
  }

  /// Reference `Bm(model, {lat, lon, step, interpolate}, extra)`.
  Future<String> pointForecastUrl(
    String model, {
    required num lat,
    required num lon,
    int? step,
    bool interpolate = false,
    Map<String, Object?> extra = const {},
  }) async {
    final ref = await refTimeISOFormat(model);
    final qs = windyQueryString(
      _pointParams(
        refTime: ref ?? '',
        step: step,
        interpolate: interpolate,
        extra: extra,
      )..removeWhere((k, v) => k == 'refTime' && ref == null),
    );
    final kind = model == 'cams' || model == 'camsEu' ? 'airq' : 'point';
    final version = kind == 'airq' ? 'v1.0' : 'v2.9';
    return '/forecast/$kind/$model/$version/'
        '${windyLatLonPath(lat, lon)}?$qs';
  }

  /// Reference `Vm(model, {lat, lon})`.
  Future<String> nowPointForecastUrl(
    String model, {
    required num lat,
    required num lon,
  }) async {
    final ref = await refTimeISOFormat(model);
    return '/forecast/point/now/$model/v1.0/${windyLatLonPath(lat, lon)}'
        '?refTime=${ref ?? ''}';
  }

  /// Reference `Um(model, {lat, lon, step}, extra)`.
  Future<String> meteogramForecastUrl(
    String model, {
    required num lat,
    required num lon,
    int? step,
    Map<String, Object?> extra = const {},
  }) async {
    final ref = await refTimeISOFormat(model);
    final params = <String, Object?>{
      ...extra,
      'refTime': ?ref,
      'step': step,
    };
    return '/forecast/meteogram/$model/v1.2/'
        '${windyLatLonPath(lat, lon)}?${windyQueryString(params)}';
  }

  /// Reference `getPointForecastData` (`Hm`).
  Future<Map<String, dynamic>> getPointForecastData(
    String model, {
    required num lat,
    required num lon,
    int? step,
    bool interpolate = false,
    Map<String, Object?> extra = const {},
  }) async {
    final path = await pointForecastUrl(
      model,
      lat: lat,
      lon: lon,
      step: step,
      interpolate: interpolate,
      extra: extra,
    );
    return _getJson(path);
  }

  /// Reference `getMeteogramForecastData` (`Wm`).
  Future<Map<String, dynamic>> getMeteogramForecastData(
    String model, {
    required num lat,
    required num lon,
    int? step,
    Map<String, Object?> extra = const {},
  }) async {
    final path = await meteogramForecastUrl(
      model,
      lat: lat,
      lon: lon,
      step: step,
      extra: extra,
    );
    return _getJson(path);
  }

  /// Reference `getCapAlertsSummary`.
  Future<List<dynamic>> getCapAlertsSummary({
    required num lat,
    required num lon,
    String source = 'detail',
    String? lang,
  }) async {
    final path = windyCapAlertsSummaryPath(
      lat: lat,
      lon: lon,
      source: source,
      lang: lang,
    );
    final data = await _getJsonOrList(path);
    if (data is List) return data;
    if (data is Map && data['alerts'] is List) {
      return data['alerts'] as List;
    }
    return const [];
  }

  Future<dynamic> _getJsonOrList(String path) async {
    final uri = _resolve(path);
    http.Response resp;
    try {
      resp = await _client.get(uri).timeout(const Duration(seconds: 15));
    } catch (e) {
      throw WindyHttpException(0, e.toString());
    }
    if (resp.statusCode != 200) {
      throw WindyHttpException(
        resp.statusCode,
        'HTTP ${resp.statusCode}',
        resp.body,
      );
    }
    return jsonDecode(resp.body);
  }

  Future<Map<String, dynamic>> _getJson(String path) async {
    final decoded = await _getJsonOrList(path);
    if (decoded is Map<String, dynamic>) return decoded;
    if (decoded is Map) return decoded.cast<String, dynamic>();
    throw WindyHttpException(200, 'Invalid JSON response');
  }

  Uri _resolve(String path) {
    if (path.startsWith('http')) return Uri.parse(path);
    final base = Uri.parse(baseUrl);
    return base.replace(path: path.split('?').first, query: _queryOf(path));
  }

  static String? _queryOf(String path) {
    final i = path.indexOf('?');
    return i < 0 ? null : path.substring(i + 1);
  }
}
