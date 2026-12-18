import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'user_agent_settings.dart';
import 'weather_providers.dart' show WeatherModel;
import 'weather_service.dart';

/// Selectable weather layers painted over the weather-screen map backdrop.
enum WeatherOverlayLayer {
  none('None'),
  wind('Wind'),
  gust('Gusts'),
  precipitation('Precipitation'),
  clouds('Clouds'),
  cape('CAPE');

  const WeatherOverlayLayer(this.label);
  final String label;

  String get unit => switch (this) {
    WeatherOverlayLayer.wind || WeatherOverlayLayer.gust => 'km/h',
    WeatherOverlayLayer.precipitation => 'mm/h',
    WeatherOverlayLayer.clouds => '%',
    WeatherOverlayLayer.cape => 'J/kg',
    WeatherOverlayLayer.none => '',
  };
}

/// One regular lat/lon grid of sampled values for a weather layer.
class WeatherOverlayGrid {
  const WeatherOverlayGrid({
    required this.layer,
    required this.rows,
    required this.cols,
    required this.south,
    required this.north,
    required this.west,
    required this.east,
    required this.values,
    required this.validTime,
    this.directions,
  });

  final WeatherOverlayLayer layer;
  final int rows;
  final int cols;
  final double south;
  final double north;
  final double west;
  final double east;

  /// Row-major values (`iy * cols + ix`); null where the model has no data.
  final List<double?> values;

  /// Wind-from direction in degrees (only for wind/gust layers).
  final List<double?>? directions;

  final DateTime validTime;

  double? valueAt(int ix, int iy) {
    if (ix < 0 || iy < 0 || ix >= cols || iy >= rows) return null;
    final i = iy * cols + ix;
    return i < values.length ? values[i] : null;
  }

  double? directionAt(int ix, int iy) {
    final list = directions;
    if (list == null) return null;
    if (ix < 0 || iy < 0 || ix >= cols || iy >= rows) return null;
    final i = iy * cols + ix;
    return i < list.length ? list[i] : null;
  }
}

/// Fetches a small Open-Meteo grid around a point for one forecast hour.
///
/// The weather sheet paints the result over the decorative map backdrop; it
/// is intentionally coarse (5×5 points in one multi-location request) so it
/// stays cheap and works for every location without extra tile providers.
class WeatherOverlayService {
  WeatherOverlayService({
    http.Client? client,
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? UserAgentHttpClient();

  static final WeatherOverlayService instance = WeatherOverlayService();

  static const String _host = 'api.open-meteo.com';
  static const int _gridSize = 5;

  final http.Client _client;
  final Duration timeout;

  final Map<String, WeatherOverlayGrid> _cache = {};

  static const String _hourlyParams =
      'wind_speed_10m,wind_direction_10m,wind_gusts_10m,'
      'precipitation,cloud_cover,cape';

  Future<WeatherOverlayGrid> fetchGrid({
    required double lat,
    required double lon,
    required DateTime localTime,
    required int utcOffsetSeconds,
    required WeatherOverlayLayer layer,
    WeatherModel model = WeatherModel.bestMatch,
  }) async {
    final utc = localTime.subtract(Duration(seconds: utcOffsetSeconds));
    final utcHour = DateTime.utc(utc.year, utc.month, utc.day, utc.hour);
    final cacheKey =
        '${lat.toStringAsFixed(3)},${lon.toStringAsFixed(3)},'
        '${utcHour.toIso8601String()},${layer.name},${model.apiValue}';
    final cached = _cache[cacheKey];
    if (cached != null) return cached;

    final latSpan = 0.7;
    final cosLat = math.cos(lat.abs().clamp(0.0, 80.0) * math.pi / 180);
    final lonSpan = (latSpan / (cosLat > 0.2 ? cosLat : 0.2)).clamp(0.0, 10.0);
    final south = (lat - latSpan / 2).clamp(-85.0, 85.0);
    final north = (lat + latSpan / 2).clamp(-85.0, 85.0);
    final west = lon - lonSpan / 2;
    final east = lon + lonSpan / 2;

    final lats = <double>[];
    final lons = <double>[];
    for (var iy = 0; iy < _gridSize; iy++) {
      final la = south + (north - south) * iy / (_gridSize - 1);
      for (var ix = 0; ix < _gridSize; ix++) {
        final lo = west + (east - west) * ix / (_gridSize - 1);
        lats.add(la);
        lons.add(lo);
      }
    }

    final date =
        '${utcHour.year.toString().padLeft(4, '0')}-'
        '${utcHour.month.toString().padLeft(2, '0')}-'
        '${utcHour.day.toString().padLeft(2, '0')}';
    final uri = Uri.https(_host, '/v1/forecast', {
      'latitude': lats.map((v) => v.toStringAsFixed(3)).join(','),
      'longitude': lons.map((v) => v.toStringAsFixed(3)).join(','),
      'hourly': _hourlyParams,
      'start_date': date,
      'end_date': date,
      'timezone': 'UTC',
      if (model != WeatherModel.bestMatch) 'models': model.apiValue,
    });

    final resp = await _client.get(uri).timeout(timeout);
    if (resp.statusCode != 200) {
      throw Exception('overlay HTTP ${resp.statusCode}');
    }
    final decoded = jsonDecode(resp.body);
    final list = decoded is List ? decoded : [decoded];
    final values = <double?>[];
    final directions = <double?>[];
    final targetPrefix =
        '${utcHour.year.toString().padLeft(4, '0')}-'
        '${utcHour.month.toString().padLeft(2, '0')}-'
        '${utcHour.day.toString().padLeft(2, '0')}T'
        '${utcHour.hour.toString().padLeft(2, '0')}:';

    for (var i = 0; i < lats.length; i++) {
      final item = i < list.length && list[i] is Map
          ? (list[i] as Map).cast<String, dynamic>()
          : const <String, dynamic>{};
      final hourly = WxParse.mapOf(item, 'hourly');
      final times = WxParse.listOf(hourly, 'time');
      var idx = -1;
      for (var t = 0; t < times.length; t++) {
        final s = '${times[t]}';
        if (s.startsWith(targetPrefix)) {
          idx = t;
          break;
        }
      }
      double? read(String key) {
        if (idx < 0) return null;
        final col = hourly[key];
        if (col is! List || idx >= col.length) return null;
        final v = col[idx];
        return v is num ? v.toDouble() : null;
      }

      values.add(switch (layer) {
        WeatherOverlayLayer.wind => read('wind_speed_10m'),
        WeatherOverlayLayer.gust => read('wind_gusts_10m'),
        WeatherOverlayLayer.precipitation => read('precipitation'),
        WeatherOverlayLayer.clouds => read('cloud_cover'),
        WeatherOverlayLayer.cape => read('cape'),
        WeatherOverlayLayer.none => null,
      });
      directions.add(
        layer == WeatherOverlayLayer.wind || layer == WeatherOverlayLayer.gust
            ? read('wind_direction_10m')
            : null,
      );
    }

    final grid = WeatherOverlayGrid(
      layer: layer,
      rows: _gridSize,
      cols: _gridSize,
      south: south,
      north: north,
      west: west,
      east: east,
      values: values,
      directions: directions,
      validTime: utcHour,
    );
    if (_cache.length > 24) _cache.clear();
    _cache[cacheKey] = grid;
    return grid;
  }
}

/// Colour ramp used by the map overlay painter and the legend chip.
Color weatherOverlayColor(WeatherOverlayLayer layer, double value) {
  switch (layer) {
    case WeatherOverlayLayer.none:
      return Colors.transparent;
    case WeatherOverlayLayer.wind:
      if (value < 5) return const Color(0x0034D399);
      if (value < 12) return const Color(0x8034D399);
      if (value < 20) return const Color(0x998FD8FF);
      if (value < 30) return const Color(0xAAFFD54F);
      if (value < 42) return const Color(0xBBFF9800);
      return const Color(0xCCEF5350);
    case WeatherOverlayLayer.gust:
      if (value < 10) return const Color(0x0034D399);
      if (value < 20) return const Color(0x808FD8FF);
      if (value < 30) return const Color(0xAAFFD54F);
      if (value < 45) return const Color(0xBBFF9800);
      return const Color(0xCCD32F2F);
    case WeatherOverlayLayer.precipitation:
      if (value <= 0.05) return Colors.transparent;
      if (value < 0.5) return const Color(0x668FD8FF);
      if (value < 2) return const Color(0xAA4FC3F7);
      if (value < 5) return const Color(0xBB3949AB);
      return const Color(0xCC7B1FA2);
    case WeatherOverlayLayer.clouds:
      if (value <= 5) return Colors.transparent;
      final a = (value / 100 * 0.55 * 255).round().clamp(0, 255);
      return Color.fromARGB(a, 235, 240, 250);
    case WeatherOverlayLayer.cape:
      if (value < 50) return const Color(0x00FFC107);
      if (value < 300) return const Color(0x88FFC107);
      if (value < 800) return const Color(0xAAFF9800);
      if (value < 1500) return const Color(0xBBEF5350);
      return const Color(0xCCAD1457);
  }
}
