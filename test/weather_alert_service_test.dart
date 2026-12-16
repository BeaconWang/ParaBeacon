import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/data/weather_alert_service.dart';
import 'package:parabeacon/data/weather_service.dart';

WeatherHour _hour(
  DateTime time, {
  double wind = 15,
  double gust = 20,
  double precip = 10,
  double cape = 100,
  bool isDay = true,
}) => WeatherHour(
  time: time,
  temperature: 20,
  precipProbability: precip,
  precipitation: 0,
  windSpeed: wind,
  windDirection: 180,
  windGusts: gust,
  kind: WeatherKind.clear,
  cape: cape,
  isDay: isDay,
);

WeatherData _data(DateTime currentTime, List<WeatherHour> hourly) =>
    WeatherData(
      current: const WeatherCurrent(
        temperature: 20,
        apparentTemperature: 20,
        humidity: 50,
        precipitation: 0,
        cloudCover: 10,
        pressure: 1013,
        windSpeed: 15,
        windDirection: 180,
        windGusts: 20,
        isDay: true,
        kind: WeatherKind.clear,
      ),
      hourly: hourly,
      daily: const [],
      currentTime: currentTime,
    );

void main() {
  const rule = WeatherAlertRule(name: 'Test ridge', lat: 46.0, lon: 7.0);

  test('matches the first daylight hour inside every limit', () {
    final start = DateTime(2026, 9, 14, 10);
    final data = _data(start, [
      _hour(start, isDay: false),
      _hour(start.add(const Duration(hours: 1)), wind: 30),
      _hour(start.add(const Duration(hours: 2)), gust: 40),
      _hour(start.add(const Duration(hours: 3)), precip: 50),
      _hour(start.add(const Duration(hours: 4)), cape: 10),
      _hour(start.add(const Duration(hours: 5)), cape: 300),
      _hour(start.add(const Duration(hours: 49))),
    ]);

    final slot = WeatherAlertService.matchingHour(
      rule.copyWith(minCape: 200),
      data,
    );
    expect(slot, isNotNull);
    expect(slot!.time, start.add(const Duration(hours: 5)));
  });

  test('ignores hours outside the 48-hour window and past hours', () {
    final start = DateTime(2026, 9, 14, 10);
    final data = _data(start, [
      _hour(start.subtract(const Duration(hours: 1))),
      _hour(start.add(const Duration(hours: 50))),
    ]);
    expect(WeatherAlertService.matchingHour(rule, data), isNull);
  });

  test('returns null when the rule is disabled-by-threshold or empty', () {
    final start = DateTime(2026, 9, 14, 10);
    final windy = _data(start, [_hour(start, wind: 26)]);
    expect(WeatherAlertService.matchingHour(rule, windy), isNull);
    expect(
      WeatherAlertService.matchingHour(rule, _data(start, const [])),
      isNull,
    );
  });

  test('formats the alert body with the matching hour values', () {
    final body = WeatherAlertService.formatAlertBody(
      _hour(
        DateTime(2026, 9, 14, 15, 30),
        wind: 18.4,
        gust: 25.6,
        precip: 20.2,
        cape: 450,
      ),
    );
    expect(body, contains('15:30'));
    expect(body, contains('wind 18 km/h'));
    expect(body, contains('gust 26'));
    expect(body, contains('rain 20%'));
    expect(body, contains('CAPE 450'));
  });

  test('rule JSON round-trips and disables old defaults safely', () {
    final copy = rule.copyWith(
      name: 'Renamed',
      enabled: false,
      maxWindKmh: 30,
      maxGustKmh: 45,
      maxPrecipProb: 20,
      minCape: 500,
    );
    final parsed = WeatherAlertRule.tryParse(copy.toJson())!;
    expect(parsed.name, 'Renamed');
    expect(parsed.enabled, isFalse);
    expect(parsed.maxWindKmh, 30);
    expect(parsed.maxGustKmh, 45);
    expect(parsed.maxPrecipProb, 20);
    expect(parsed.minCape, 500);
    expect(parsed.key, rule.key);
    expect(WeatherAlertRule.spotKey(46.0, 7.0), '46.0000,7.0000');
    expect(WeatherAlertRule.tryParse({'name': 'x'}), isNull);
    expect(WeatherAlertRule.tryParse('nope'), isNull);
  });
}
