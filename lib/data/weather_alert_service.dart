import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'chat_notification_service.dart';
import 'weather_service.dart';
import 'weather_service_manager.dart';
import 'weather_units.dart';

/// Per-spot rule describing a "flyable window".
@immutable
class WeatherAlertRule {
  const WeatherAlertRule({
    required this.name,
    required this.lat,
    required this.lon,
    this.enabled = true,
    this.maxWindKmh = 24,
    this.maxGustKmh = 34,
    this.maxPrecipProb = 35,
    this.minCape = 0,
  });

  final String name;
  final double lat;
  final double lon;
  final bool enabled;

  /// Limits in canonical metric units (thresholds are compared against a
  /// metric forecast regardless of the user's display units).
  final double maxWindKmh;
  final double maxGustKmh;
  final double maxPrecipProb;
  final double minCape;

  String get key => spotKey(lat, lon);

  static String spotKey(double lat, double lon) =>
      '${lat.toStringAsFixed(4)},${lon.toStringAsFixed(4)}';

  WeatherAlertRule copyWith({
    String? name,
    bool? enabled,
    double? maxWindKmh,
    double? maxGustKmh,
    double? maxPrecipProb,
    double? minCape,
  }) => WeatherAlertRule(
    name: name ?? this.name,
    lat: lat,
    lon: lon,
    enabled: enabled ?? this.enabled,
    maxWindKmh: maxWindKmh ?? this.maxWindKmh,
    maxGustKmh: maxGustKmh ?? this.maxGustKmh,
    maxPrecipProb: maxPrecipProb ?? this.maxPrecipProb,
    minCape: minCape ?? this.minCape,
  );

  Map<String, Object?> toJson() => {
    'name': name,
    'lat': lat,
    'lon': lon,
    'enabled': enabled,
    'maxWindKmh': maxWindKmh,
    'maxGustKmh': maxGustKmh,
    'maxPrecipProb': maxPrecipProb,
    'minCape': minCape,
  };

  static WeatherAlertRule? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final name = raw['name'];
    final lat = raw['lat'];
    final lon = raw['lon'];
    if (name is! String || lat is! num || lon is! num) return null;
    double read(String key, double fallback) {
      final v = raw[key];
      return v is num && v.isFinite ? v.toDouble() : fallback;
    }

    return WeatherAlertRule(
      name: name,
      lat: lat.toDouble(),
      lon: lon.toDouble(),
      enabled: raw['enabled'] != false,
      maxWindKmh: read('maxWindKmh', 24),
      maxGustKmh: read('maxGustKmh', 34),
      maxPrecipProb: read('maxPrecipProb', 35),
      minCape: read('minCape', 0),
    );
  }
}

/// Persists per-spot weather alert rules in SharedPreferences.
class WeatherAlertStore extends ChangeNotifier {
  WeatherAlertStore._();
  static final WeatherAlertStore instance = WeatherAlertStore._();

  static const String _key = 'pb.weather.alerts';

  final Map<String, WeatherAlertRule> _rules = {};
  bool _loaded = false;

  bool get isLoaded => _loaded;
  List<WeatherAlertRule> get rules => List.unmodifiable(_rules.values);

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final sp = await SharedPreferences.getInstance();
      final raw = sp.getString(_key);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      for (final entry in decoded) {
        final rule = WeatherAlertRule.tryParse(entry);
        if (rule != null) _rules[rule.key] = rule;
      }
      if (_rules.isNotEmpty) notifyListeners();
    } catch (_) {}
  }

  WeatherAlertRule? ruleFor(double lat, double lon) =>
      _rules[WeatherAlertRule.spotKey(lat, lon)];

  Future<void> setRule(WeatherAlertRule rule) async {
    _rules[rule.key] = rule;
    notifyListeners();
    await _persist();
  }

  Future<void> removeRule(double lat, double lon) async {
    if (_rules.remove(WeatherAlertRule.spotKey(lat, lon)) == null) return;
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(
        _key,
        jsonEncode(_rules.values.map((r) => r.toJson()).toList()),
      );
    } catch (_) {}
  }
}

/// Evaluates saved-spot rules against fresh forecasts and notifies once per
/// day when a daylight flyable window matches. Runs while the app process is
/// alive (foreground or backgrounded with the isolate still running).
class WeatherAlertService {
  WeatherAlertService._();
  static final WeatherAlertService instance = WeatherAlertService._();

  static const Duration _interval = Duration(minutes: 20);
  static const String _lastNotifiedPrefix = 'pb.weather.alerts.notified.';

  Timer? _timer;
  bool _checking = false;
  bool _started = false;

  Future<void> start() async {
    if (_started) return;
    _started = true;
    await WeatherAlertStore.instance.load();
    _timer ??= Timer.periodic(_interval, (_) => checkNow());
    Timer(const Duration(seconds: 8), checkNow);
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _started = false;
  }

  /// Checks all enabled rules once. Returns the number of notifications sent.
  Future<int> checkNow() async {
    if (_checking) return 0;
    _checking = true;
    var sent = 0;
    try {
      await WeatherAlertStore.instance.load();
      final sp = await SharedPreferences.getInstance();
      for (final rule in WeatherAlertStore.instance.rules) {
        if (!rule.enabled) continue;
        try {
          final data = await WeatherServiceManager.instance.fetch(
            lat: rule.lat,
            lon: rule.lon,
            units: WeatherUnits.metric,
            forecastDays: 3,
          );
          final slot = matchingHour(rule, data);
          if (slot == null) continue;
          final today = _dayKey(DateTime.now());
          final prefKey = '$_lastNotifiedPrefix${rule.key}';
          if (sp.getString(prefKey) == today) continue;
          final text = formatAlertBody(slot);
          final ok = await ChatNotificationService.instance.showWeatherAlert(
            spotKey: rule.key,
            title: 'Flyable window: ${rule.name}',
            body: text,
          );
          if (ok) {
            await sp.setString(prefKey, today);
            sent++;
          }
        } catch (_) {
          // Ignore one spot's failure; try the others next round.
        }
      }
    } finally {
      _checking = false;
    }
    return sent;
  }

  /// First daylight forecast hour in the next 48 h matching [rule].
  static WeatherHour? matchingHour(WeatherAlertRule rule, WeatherData data) {
    final current =
        data.currentTime ??
        (data.hourly.isNotEmpty ? data.hourly.first.time : null);
    if (current == null) return null;
    final limit = current.add(const Duration(hours: 48));
    for (final h in data.hourly) {
      if (h.time.isBefore(current) || h.time.isAfter(limit)) continue;
      if (h.isDay == false) continue;
      if (h.windSpeed >= rule.maxWindKmh) continue;
      if (h.windGusts >= rule.maxGustKmh) continue;
      if (h.precipProbability > rule.maxPrecipProb) continue;
      if ((h.cape ?? 0) < rule.minCape) continue;
      return h;
    }
    return null;
  }

  static String formatAlertBody(WeatherHour h) {
    final t =
        '${h.time.hour.toString().padLeft(2, '0')}:'
        '${h.time.minute.toString().padLeft(2, '0')}';
    final cape = h.cape == null ? '' : ', CAPE ${h.cape!.round()}';
    return '$t wind ${h.windSpeed.round()} km/h, '
        'gust ${h.windGusts.round()}, rain ${h.precipProbability.round()}%$cape';
  }

  static String _dayKey(DateTime t) =>
      '${t.year}-${t.month.toString().padLeft(2, '0')}-'
      '${t.day.toString().padLeft(2, '0')}';
}
