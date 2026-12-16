import 'dart:convert';

import 'package:http/http.dart' as http;

import 'user_agent_settings.dart';
import 'weather_service.dart' show WeatherException, WeatherError;

/// Place-name search and reverse geocoding against Windy's location servers
/// (`node.windy.com`), matching the reference app's `search.js` (`/search/v4.1`)
/// and reverse geocoder (`/reverse/v3`) usage.
///
/// Security / privacy notes:
///  * The ONLY host ever contacted is the compile-time constant
///    `node.windy.com` over HTTPS. User input is passed as an encoded URL
///    path segment / query parameter, never as a host or header.
class GeocodingService {
  GeocodingService._() : _client = UserAgentHttpClient();

  /// Test seam allowing an injected HTTP client.
  GeocodingService.withClient(http.Client client) : _client = client;

  static final GeocodingService instance = GeocodingService._();

  /// The ONLY host this service will ever contact.
  static const String _host = 'node.windy.com';

  /// Reference `size: 13` search request parameter.
  static const int _searchSize = 13;

  /// Max accepted length of a user query.
  static const int _maxQueryLength = 80;

  final http.Client _client;

  /// Resolves [rawQuery] into candidate places using Windy's search server:
  /// `GET /search/v4.1/{lat}/{lon}/{query}?lang=..&size=13`.
  ///
  /// [lat]/[lon] are the reference location used for result ranking. Returns
  /// an empty list when nothing matches. Throws [WeatherException] on
  /// network/transport failure — an empty result set is NOT an error.
  Future<List<GeocodedPlace>> search(
    String rawQuery, {
    String language = 'en',
    double lat = 0,
    double lon = 0,
  }) async {
    final q = _sanitize(rawQuery);
    if (q.isEmpty) return const [];
    // Reference `Ot`: `let n = e.replace(/\//g, ' ')`.
    final normalizedQuery = q.replaceAll('/', ' ');
    final lang = _normalizedLanguage(language);
    final uri = Uri.https(
      _host,
      '/search/v4.1/${_coord(lat)}/${_coord(lon)}/$normalizedQuery',
      {'lang': lang, 'size': '$_searchSize'},
    );
    assert(uri.host == _host);

    final http.Response resp;
    try {
      resp = await _client
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 12));
    } catch (_) {
      throw const WeatherException(WeatherError.network);
    }
    if (resp.statusCode != 200) {
      throw const WeatherException(WeatherError.network);
    }

    try {
      final decoded = jsonDecode(resp.body);
      if (decoded is! Map) {
        throw const WeatherException(WeatherError.badResponse);
      }
      final data = decoded['data'];
      if (data is! List) {
        throw const WeatherException(WeatherError.badResponse);
      }
      final places = <GeocodedPlace>[];
      for (final raw in data) {
        final place = GeocodedPlace.tryParseWindy(raw);
        if (place != null) places.add(place);
      }
      return places;
    } on WeatherException {
      rethrow;
    } catch (_) {
      throw const WeatherException(WeatherError.badResponse);
    }
  }

  /// Reverse-geocodes coordinates into a short place name using Windy's
  /// reverse server: `GET /reverse/v3/{lat}/{lon}/10?lang=..`.
  ///
  /// Returns null when the lookup fails or yields no name (best-effort
  /// nicety, never a hard error path).
  Future<String?> reverseName({
    required double lat,
    required double lon,
    String language = 'en',
  }) async {
    final lang = _normalizedLanguage(language);
    final uri = Uri.https(
      _host,
      '/reverse/v3/${_coord(lat)}/${_coord(lon)}/10',
      {'lang': lang},
    );
    assert(uri.host == _host);
    try {
      final resp = await _client
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode != 200) return null;
      final decoded = jsonDecode(resp.body);
      if (decoded is! Map) return null;
      return _reverseNameFromWindy(decoded.cast<String, dynamic>());
    } catch (_) {
      return null;
    }
  }

  /// Reference reverse name resolution (`sp` in the core bundle):
  /// `county || district || state || ''` as region, then
  /// `suburb || locality` combined with the city/name fallbacks.
  static String? _reverseNameFromWindy(Map<String, dynamic> m) {
    String s(String key) => m[key]?.toString().trim() ?? '';
    final locality = s('locality');
    final suburb = s('suburb');
    final city = s('city');
    final county = s('county');
    final district = s('district');
    final state = s('state');
    final country = s('country');
    final island = s('island');
    final region = _firstNonEmpty([county, district, state]);
    final h = _firstNonEmpty([suburb, locality]);
    String name;
    if (h.isNotEmpty && city.isNotEmpty && h != city) {
      name = '$h, $city';
    } else if (h.isNotEmpty) {
      name = h;
    } else if (suburb.isNotEmpty) {
      name = suburb;
    } else if (city.isNotEmpty) {
      name = city;
    } else if (island.isNotEmpty) {
      name = island;
    } else if (region.isNotEmpty) {
      name = region;
    } else if (state.isNotEmpty && country.isNotEmpty) {
      name = '$state, $country';
    } else {
      name = country;
    }
    return name.trim().isEmpty ? null : name.trim();
  }

  static String _firstNonEmpty(Iterable<String> values) {
    for (final v in values) {
      if (v.isNotEmpty) return v;
    }
    return '';
  }

  /// Coordinate formatting matching the reference `normalizeLatLon` (3
  /// decimals).
  static String _coord(double value) {
    if (!value.isFinite) return '0.000';
    return value.toStringAsFixed(3);
  }

  /// Windy's search/reverse endpoints expect one of the supported language
  /// codes; fall back to `en` for unsupported values.
  static String _normalizedLanguage(String language) {
    const supported = {
      'en', 'zh-TW', 'zh', 'ja', 'fr', 'ko', 'it', 'ru', 'nl', 'cs', 'tr',
      'pl', 'sv', 'fi', 'ro', 'el', 'hu', 'hr', 'ca', 'da', 'ar', 'fa', 'hi',
      'ta', 'sk', 'uk', 'bg', 'he', 'is', 'lt', 'et', 'vi', 'sl', 'sr', 'id',
      'th', 'sq', 'pt', 'nb', 'es', 'de', 'bn',
    };
    if (supported.contains(language)) return language;
    if (language.startsWith('zh')) return 'zh';
    final lower = language.toLowerCase();
    for (final code in supported) {
      if (code.toLowerCase() == lower) return code;
    }
    return 'en';
  }

  /// Trims, strips control characters and caps the query length. Rejects
  /// (returns empty for) queries that are empty after cleanup.
  static String _sanitize(String rawQuery) {
    final buffer = StringBuffer();
    for (final code in rawQuery.runes) {
      // Drop control characters (incl. C0/C1); keep everything printable —
      // any Unicode script is valid input for the Windy search server.
      if (code >= 0x20 && code != 0x7f && !(code >= 0x80 && code < 0xa0)) {
        buffer.writeCharCode(code);
      }
    }
    final cleaned = buffer.toString().trim();
    if (cleaned.length > _maxQueryLength) {
      return cleaned.substring(0, _maxQueryLength);
    }
    return cleaned;
  }
}

/// One geocoding candidate.
class GeocodedPlace {
  final String name; // short label (city / village / place)
  final String displayName; // full "parts, region, country" label
  final double lat;
  final double lon;

  const GeocodedPlace({
    required this.name,
    required this.displayName,
    required this.lat,
    required this.lon,
  });

  /// Parses one Nominatim jsonv2 feature; null when the entry is unusable
  /// (missing/invalid coordinates or no name at all).
  static GeocodedPlace? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final m = raw.cast<String, dynamic>();
    final lat = double.tryParse('${m['lat']}');
    final lon = double.tryParse('${m['lon']}');
    if (lat == null || lon == null) return null;
    if (lat < -90 || lat > 90 || lon < -180 || lon > 180) return null;
    final displayName = '${m['display_name']}'.trim();
    if (displayName.isEmpty) return null;
    // `name` (jsonv2) is the bare place name; fall back to the first
    // comma-separated part of the display name.
    final rawName = m['name'];
    var name = rawName == null ? '' : '$rawName'.trim();
    if (name.isEmpty) {
      name = displayName.split(',').first.trim();
    }
    if (name.isEmpty) return null;
    return GeocodedPlace(
      name: name,
      displayName: displayName,
      lat: lat,
      lon: lon,
    );
  }

  /// Parses one Windy `/search/v4.1` result entry following the reference
  /// `Dt` mapping: `title` is the name and the subtext is built from
  /// `region`/`country`/`cc` with the reference's fallbacks.
  static GeocodedPlace? tryParseWindy(Object? raw) {
    if (raw is! Map) return null;
    final m = raw.cast<String, dynamic>();
    final lat = double.tryParse('${m['lat']}');
    final lon = double.tryParse('${m['lon']}');
    if (lat == null || lon == null || lat.isNaN || lon.isNaN) return null;
    if (lat < -90 || lat > 90 || lon < -180 || lon > 180) return null;
    final title = m['title']?.toString().trim() ?? '';
    if (title.isEmpty) return null;

    final regionRaw = m['region']?.toString().trim() ?? '';
    final region = regionRaw == title ? '' : regionRaw;
    final country = m['country']?.toString().trim() ?? '';
    final cc = m['cc']?.toString().trim() ?? '';
    String displayName;
    if (region.isNotEmpty && country.isNotEmpty) {
      displayName = '$region, $country';
    } else if (region.isNotEmpty || country.isNotEmpty) {
      displayName = country.isNotEmpty ? country : region;
    } else if (cc.isNotEmpty) {
      displayName = '';
    } else {
      displayName = '${lat.toStringAsFixed(2)}, ${lon.toStringAsFixed(2)}';
    }
    return GeocodedPlace(
      name: title,
      displayName: displayName,
      lat: lat,
      lon: lon,
    );
  }
}
