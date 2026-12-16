import '../weather_service.dart';
import '../weather_units.dart';
import 'windy_data.dart';

/// Adapter from ParaBeacon's unified [WeatherData] model into Windy's
/// column-oriented forecast structure so the exact Windy table logic
/// (slicing, row rendering, metric conversions, colours) can drive the
/// weather UI.
///
/// The unified model stores values in the *requested* units; Windy's
/// metrics expect canonical SI input (Kelvin, m/s, mm, cm, Pa) and convert
/// them for display, so this adapter converts back to canonical SI first.

double _tempToKelvin(double v, TemperatureUnit from) =>
    from == TemperatureUnit.fahrenheit ? (v + 459.67) * 5 / 9 : v + 273.15;

double _windToMs(double v, WindSpeedUnit from) => switch (from) {
  WindSpeedUnit.kmh => v / 3.6,
  WindSpeedUnit.ms => v,
  WindSpeedUnit.mph => v / 2.236936,
  WindSpeedUnit.kn => v / 1.943844,
};

double _precipToMm(double v, PrecipitationUnit from) =>
    from == PrecipitationUnit.inch ? v / 0.0394 : v;

String _dayKey(DateTime t) =>
    '${t.year.toString().padLeft(4, '0')}-'
    '${t.month.toString().padLeft(2, '0')}-'
    '${t.day.toString().padLeft(2, '0')}';

int _syntheticTs(DateTime localWallClock) => DateTime.utc(
  localWallClock.year,
  localWallClock.month,
  localWallClock.day,
  localWallClock.hour,
  localWallClock.minute,
).millisecondsSinceEpoch;

/// Synthetic epoch-ms timestamp for a location-local wall-clock hour.
int windyHourTs(DateTime localWallClock) => _syntheticTs(localWallClock);

/// Builds a Windy forecast payload from [data] using [units] (the units the
/// data was requested in).
WindyForecastData windyFromWeatherData(WeatherData data, WeatherUnits units) =>
    windyFromWeatherHours(
      data.hourly,
      units,
      currentTime: data.currentTime,
      utcOffsetSeconds: data.utcOffsetSeconds,
    );

/// Builds a Windy forecast payload from [hours] using [units].
WindyForecastData windyFromWeatherHours(
  List<WeatherHour> hours,
  WeatherUnits units, {
  DateTime? currentTime,
  int? utcOffsetSeconds,
}) {
  final hoursList = hours;
  final ts = <dynamic>[];
  final hour = <dynamic>[];
  final day = <dynamic>[];
  final isDay = <dynamic>[];
  final moonPhase = <dynamic>[];
  final icon = <dynamic>[];
  final temp = <dynamic>[];
  final dewPoint = <dynamic>[];
  final mm = <dynamic>[];
  final rain = <dynamic>[];
  final snow = <dynamic>[];
  final snowPrecip = <dynamic>[];
  final convPrecip = <dynamic>[];
  final wind = <dynamic>[];
  final windDir = <dynamic>[];
  final gust = <dynamic>[];
  final pressure = <dynamic>[];
  final rh = <dynamic>[];
  final kindCol = <dynamic>[];
  final visCol = <dynamic>[];
  final cloudCol = <dynamic>[];

  for (final h in hoursList) {
    final dayKey = _dayKey(h.time);
    ts.add(_syntheticTs(h.time));
    hour.add(h.time.hour);
    day.add(dayKey);
    isDay.add(h.isDay == true ? 1 : (h.isDay == false ? 0 : 1));
    moonPhase.add(7);
    icon.add(1);
    temp.add(_tempToKelvin(h.temperature, units.temperature));
    final dewC = h.apparentTemperature;
    dewPoint.add(
      dewC == null
          ? null
          : _tempToKelvin(dewC, units.temperature),
    );
    final totalMm = _precipToMm(h.precipitation, units.precipitation);
    final rainMm = _precipToMm(h.rain ?? h.precipitation, units.precipitation);
    final snowCm = h.snowfall ?? 0;
    mm.add(totalMm);
    rain.add(rainMm);
    snow.add(h.snowfall != null && h.snowfall! > 0 ? 1 : 0);
    snowPrecip.add(snowCm);
    convPrecip.add(0);
    wind.add(_windToMs(h.windSpeed, units.wind));
    windDir.add(h.windDirection);
    gust.add(_windToMs(h.windGusts, units.wind));
    pressure.add(null);
    rh.add(h.relativeHumidity);
    kindCol.add(h.kind.name);
    visCol.add(h.visibility);
    cloudCol.add(h.cloudCover);
  }

  // Summary days derived from the hourly day column.
  final summary = <String, WindySummaryDay>{};
  for (var i = 0; i < hoursList.length; i++) {
    final key = day[i] as String;
    if (!summary.containsKey(key)) {
      final t = hoursList[i].time;
      final dayStart = DateTime(t.year, t.month, t.day);
      summary[key] = WindySummaryDay({
        'timestamp': _syntheticTs(dayStart),
        'date': key,
        'day': t.day,
        'weekday': const [
          'SUN',
          'MON',
          'TUE',
          'WED',
          'THU',
          'FRI',
          'SAT',
        ][t.weekday % 7],
        'tempMin': temp[i],
        'tempMax': temp[i],
        'icon': 1,
        'index': i,
        'segments': 0,
      });
    } else {
      final s = summary[key]!;
      final curMin = (s.raw['tempMin'] as num?) ?? 0;
      final curMax = (s.raw['tempMax'] as num?) ?? 0;
      final v = (temp[i] as num?) ?? 0;
      if (v < curMin) s.raw['tempMin'] = v;
      if (v > curMax) s.raw['tempMax'] = v;
    }
  }
  for (final entry in summary.entries) {
    entry.value.index = day.indexWhere((d) => d == entry.key);
    entry.value.segments = day.where((d) => d == entry.key).length;
  }

  final daysAvail = summary.length;
  final header = WindyHeader(
    daysAvail: daysAvail,
    hasWaves: false,
    raw: {
      'daysAvail': daysAvail,
      'hasWaves': false,
      'model': 'ECMWF-HRES',
    },
  );
  final offsetSeconds = utcOffsetSeconds ?? 0;
  final celestial = WindyCelestial(
    tzOffset: offsetSeconds ~/ 3600,
    tzOffsetMin: (offsetSeconds % 3600) ~/ 60,
    raw: {
      'TZoffset': offsetSeconds ~/ 3600,
      'TZoffsetMin': (offsetSeconds % 3600) ~/ 60,
    },
  );
  return WindyForecastData(
    header: header,
    summary: summary,
    data: {
      'ts': ts,
      'hour': hour,
      'day': day,
      'isDay': isDay,
      'moonPhase': moonPhase,
      'icon': icon,
      'temp': temp,
      'dewPoint': dewPoint,
      'mm': mm,
      'rain': rain,
      'snow': snow,
      'snowPrecip': snowPrecip,
      'convPrecip': convPrecip,
      'wind': wind,
      'windDir': windDir,
      'gust': gust,
      'pressure': pressure,
      'rh': rh,
      'cbase': List<dynamic>.filled(hoursList.length, null),
      '_kind': kindCol,
      '_visibility': visCol,
      '_clouds': cloudCol,
    },
    celestial: celestial,
  );
}

/// Reference-time equivalent ("now") in the adapter's synthetic timeline.
DateTime? windyNowForWeatherData(WeatherData data) =>
    _nowFor(data.currentTime);

DateTime? _nowFor(DateTime? ct) {
  if (ct == null) return null;
  return DateTime.fromMillisecondsSinceEpoch(_syntheticTs(ct), isUtc: true);
}

/// Now in the synthetic timeline for an hours-only adapter call.
DateTime? windyNowForHours(DateTime? currentTime) => _nowFor(currentTime);
