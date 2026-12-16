import 'dart:math' as math;

import '../weather_units.dart';

/// Windy metric (unit conversion) definitions and detail colour gradients —
/// ported from the reference Windy core bundle (`metrics` collection in
/// `mobile.js`, detail palettes in `_shared-additional-colors.js`).

class WindyUnitConv {
  const WindyUnitConv(this.conversion, this.precision, {this.label, this.na});

  final double Function(double) conversion;
  final int precision;
  final String? label;
  final String? na;
}

/// Reference `R`/`Ji` metric class: holds the per-unit conversion table and
/// the currently selected unit, and rounds converted numbers to the unit's
/// configured precision.
class WindyMetric {
  WindyMetric({
    required this.ident,
    required Map<String, WindyUnitConv> conv,
    required String defaultUnit,
    this.separator = '',
  }) : conv = Map.unmodifiable(conv),
       _unit = defaultUnit;

  final String ident;
  final Map<String, WindyUnitConv> conv;
  final String separator;

  String _unit;

  /// Currently selected unit (e.g. `°C`, `km/h`, `mm`).
  String get unit => _unit;

  /// Label shown next to converted values (`conv[metric].label || metric`).
  String get label => conv[_unit]?.label ?? _unit;

  void setUnit(String unit) {
    if (conv.containsKey(unit)) _unit = unit;
  }

  List<String> listMetrics() => conv.keys.toList(growable: false);

  int howManyMetrics() => conv.length;

  /// Reference `convertNumber(e, t, n, r)`:
  /// converts [value] into [unit] (or the selected unit), rounds to
  /// [precisionOverride] (or the unit's precision).
  double convertNumber(double value, {int? precisionOverride, String? unit}) {
    final convDef = conv[unit ?? _unit];
    if (convDef == null) return 0;
    final a = convDef.conversion(value);
    if (a.isNaN || a.isInfinite) return a;
    final p = precisionOverride ?? convDef.precision;
    final o = math.pow(10.0, p).toDouble();
    // JS `Math.round(a * o) / o` (half rounds toward +∞).
    return ((a * o + 0.5).floorToDouble()) / o;
  }

  /// Reference `convertValue(e, t, n, r)`.
  String convertValue(
    double? value, {
    String? unitSuffix,
    String? unitOverride,
  }) {
    if (value == null) return '';
    final a = convertNumber(value, unit: unitOverride);
    final numStr = (a.isFinite && a.abs() >= 1000)
        ? _thousands(a.round())
        : _formatNumber(a);
    final labelText =
        conv[unitOverride ?? _unit]?.label ?? (unitOverride ?? _unit);
    return '$numStr${unitSuffix ?? separator}$labelText';
  }
}

/// JS `Number.prototype.toString()` style formatting for the rounded metric
/// values (integers print without a trailing `.0`).
String _formatNumber(double v) {
  if (v.isNaN) return 'NaN';
  if (v.isInfinite) return v.isNegative ? '-Infinity' : 'Infinity';
  if (v == v.truncateToDouble()) return v.truncate().toString();
  var s = v.toString();
  if (s.contains('e')) {
    s = v.toStringAsFixed(10);
    while (s.endsWith('0')) {
      s = s.substring(0, s.length - 1);
    }
    if (s.endsWith('.')) s = s.substring(0, s.length - 1);
  }
  return s;
}

/// Reference `ki`: thousands separator (commas).
String _thousands(int v) {
  final s = v.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return v < 0 ? '-$buf' : buf.toString();
}

/// All Windy metrics used by the forecast-table rows, configured from
/// ParaBeacon's [WeatherUnits]. Units that the reference fixes to a single
/// display unit (pressure hPa, altitude m, …) keep that unit.
class WindyMetricSet {
  WindyMetricSet._(this.byIdent);

  factory WindyMetricSet.fromUnits(WeatherUnits units) {
    const identity = WindyUnitConv(_id, 0);

    final temp = WindyMetric(
      ident: 'temp',
      defaultUnit: units.temperature == TemperatureUnit.celsius ? '°C' : '°F',
      conv: {
        '°C': const WindyUnitConv(_kelvinToCelsius, 0),
        '°F': const WindyUnitConv(_kelvinToFahrenheit, 0),
      },
    );

    final windUnit = switch (units.wind) {
      WindSpeedUnit.kmh => 'km/h',
      WindSpeedUnit.ms => 'm/s',
      WindSpeedUnit.mph => 'mph',
      WindSpeedUnit.kn => 'kt',
    };
    final wind = WindyMetric(
      ident: 'wind',
      defaultUnit: windUnit,
      conv: {
        'kt': const WindyUnitConv(_msToKt, 0),
        'bft': const WindyUnitConv(_msToBft, 0),
        'm/s': const WindyUnitConv(_id, 0),
        'km/h': const WindyUnitConv(_msToKmh, 0),
        'mph': const WindyUnitConv(_msToMph, 0),
      },
    );

    final precipUnit =
        units.precipitation == PrecipitationUnit.inch ? 'in' : 'mm';
    final rain = WindyMetric(
      ident: 'rain',
      defaultUnit: precipUnit,
      conv: {
        'mm': const WindyUnitConv(_id, 1),
        'in': const WindyUnitConv(_mmToIn, 2),
      },
    );

    // The reference ties the snow unit to the rain unit via cohesion:
    // rain `in` ⇒ snow `in`; rain `mm` ⇒ snow `cm`.
    final snowUnit = precipUnit == 'in' ? 'in' : 'cm';
    final snow = WindyMetric(
      ident: 'snow',
      defaultUnit: snowUnit,
      conv: {
        'cm': const WindyUnitConv(_id, 1),
        'in': const WindyUnitConv(_cmToIn, 1),
      },
    );

    final pressure = WindyMetric(
      ident: 'pressure',
      defaultUnit: 'hPa',
      conv: {
        'hPa': const WindyUnitConv(_paToHpa, 0),
        'mmHg': const WindyUnitConv(_paToMmhg, 0),
        'inHg': const WindyUnitConv(_paToInhg, 2),
      },
    );

    final metrics = <String, WindyMetric>{
      'temp': temp,
      'wind': wind,
      'rh': WindyMetric(
        ident: 'rh',
        defaultUnit: '%',
        conv: {'%': identity},
      ),
      'clouds': WindyMetric(
        ident: 'clouds',
        defaultUnit: 'rules',
        conv: {
          'rules': identity,
          '%': identity,
        },
      ),
      'pressure': pressure,
      'rain': rain,
      'snow': snow,
      'cape': WindyMetric(
        ident: 'cape',
        defaultUnit: 'J/kg',
        conv: {'J/kg': identity},
      ),
      'altitude': WindyMetric(
        ident: 'altitude',
        defaultUnit: 'm',
        conv: {
          'm': const WindyUnitConv(_id, -2),
          'ft': const WindyUnitConv(_mToFeet, -2),
        },
      ),
      'elevation': WindyMetric(
        ident: 'elevation',
        defaultUnit: 'm',
        conv: {
          'm': identity,
          'ft': const WindyUnitConv(_mToFeet, 0),
        },
      ),
      'waves': WindyMetric(
        ident: 'waves',
        defaultUnit: 'm',
        conv: {
          'm': const WindyUnitConv(_id, 1),
          'ft': const WindyUnitConv(_waveMToFt, 0),
        },
      ),
      'wavePower': WindyMetric(
        ident: 'wavePower',
        defaultUnit: 'kW/m',
        conv: {'kW/m': identity},
      ),
      'aqi': WindyMetric(
        ident: 'aqi',
        defaultUnit: 'AQI',
        conv: {'AQI': identity},
      ),
      'pm2p5': WindyMetric(
        ident: 'pm2p5',
        defaultUnit: 'µg/m³',
        conv: {'µg/m³': identity},
      ),
      'no2': WindyMetric(
        ident: 'no2',
        defaultUnit: 'µg/m³',
        conv: {'µg/m³': const WindyUnitConv(_id, 2)},
      ),
      'so2': WindyMetric(
        ident: 'so2',
        defaultUnit: 'µg/m³',
        conv: {'µg/m³': const WindyUnitConv(_id, 2)},
      ),
      'dust': WindyMetric(
        ident: 'dust',
        defaultUnit: 'µg/m³',
        conv: {'µg/m³': const WindyUnitConv(_id, 1)},
      ),
      'cosc': WindyMetric(
        ident: 'cosc',
        defaultUnit: 'ppbv',
        conv: {'ppbv': identity},
      ),
      'pollen': WindyMetric(
        ident: 'pollen',
        defaultUnit: 'gr./m³',
        conv: {'gr./m³': identity},
      ),
    };

    // `snowAccu` is an overlay whose metric is `snow`; the rain row reads
    // it with the snow metric conversions and shows the snow unit label.
    final snowAccu = WindyMetric(
      ident: 'snowAccu',
      defaultUnit: snowUnit,
      conv: snow.conv,
    );

    metrics['snowAccu'] = snowAccu;

    return WindyMetricSet._(metrics);
  }

  final Map<String, WindyMetric> byIdent;

  WindyMetric? operator [](String ident) => byIdent[ident];

  WindyMetric get temp => byIdent['temp']!;
  WindyMetric get wind => byIdent['wind']!;
  WindyMetric get rain => byIdent['rain']!;
  WindyMetric get snow => byIdent['snow']!;
  WindyMetric get snowAccu => byIdent['snowAccu']!;
  WindyMetric get pressure => byIdent['pressure']!;
  WindyMetric get altitude => byIdent['altitude']!;

  /// Reference conversion helper: uses the metric's `convertNumber` when the
  /// metric exists, otherwise identity (`metricObj ? convertNumber : e=>e`).
  double convert(String? metricIdent, double value) {
    final m = metricIdent == null ? null : byIdent[metricIdent];
    return m == null ? value : m.convertNumber(value);
  }
}

double _id(double v) => v;
double _kelvinToCelsius(double k) => k - 273.15;
double _kelvinToFahrenheit(double k) => k * 9 / 5 - 459.67;
double _msToKt(double v) => v * 1.943844;
double _msToKmh(double v) => v * 3.6;
double _msToMph(double v) => v * 2.236936;
double _msToBft(double v) {
  const thresholds = [
    0.3, 1.5, 3.3, 5.5, 8, 10.8, 13.9, 17.2, 20.7, 24.5, 28.4, 32.6,
  ];
  for (var i = 0; i < thresholds.length; i++) {
    if (v < thresholds[i]) return i.toDouble();
  }
  return 12;
}

double _mmToIn(double v) => v * 0.0394;
double _cmToIn(double v) => v * 0.39;
double _paToHpa(double v) => v / 100;
double _paToMmhg(double v) => v / 133.322387415;
double _paToInhg(double v) => v / 3386.389;
double _mToFeet(double v) => (v * 3.28084).roundToDouble();
double _waveMToFt(double v) => v * 3.28084;

// ── Colour gradients (`_shared-additional-colors.js`) ────────────────────────

/// Port of the reference `Color` class: a gradient of RGBA stops interpolated
/// through YUVA into a 256-entry colour table, addressing values by
/// `(value - min) / step`.
class WindyColorScale {
  WindyColorScale({
    required this.ident,
    required List<List<Object>> defaultGradient,
    this.steps = 256,
    this.opaque = true,
  }) : _stops = [
         for (final entry in defaultGradient)
           [entry[0] as double, _parseRgba(entry[1] as String)],
       ];

  final String ident;
  final int steps;
  final bool opaque;
  final List<List<Object>> _stops;

  List<int>? _colors;
  double min = 0;
  double max = 0;
  double step = 0;
  int maxIndex = 0;
  int neutralGrayIndex = 0;

  static List<double> _parseRgba(String value) {
    final match = RegExp(r'rgba?\(([^)]+)\)').firstMatch(value);
    if (match == null) {
      throw ArgumentError('Invalid color format: $value');
    }
    final n = match
        .group(1)!
        .split(',')
        .map((s) => double.parse(s.trim()))
        .toList();
    if (n.length == 3) {
      n.add(255);
    } else if (n.length == 4) {
      n[3] = math.min(255, 255 * n[3]);
    }
    return n;
  }

  void _ensureColors() {
    if (_colors != null) return;
    final gradient = _stops;
    min = gradient.first[0] as double;
    max = gradient.last[0] as double;
    final colors = List<int>.filled((steps + 1) * 4, 0);
    final o = (max - min) / (steps - 1);
    var c = 0;
    var l = 1;
    var uPos = gradient[0][0] as double;
    var u = gradient[0][1] as List<double>;
    var dPos = l < gradient.length ? gradient[l][0] as double : uPos;
    var d = l < gradient.length ? gradient[l][1] as List<double> : u;
    var f = dPos - uPos;
    var p = f != 0 ? 1 / f : 1.0;
    for (var n = 0; n < steps; n++) {
      final r = min + o * n;
      while (r > dPos && l < gradient.length) {
        u = d;
        uPos = dPos;
        d = gradient[l][1] as List<double>;
        dPos = gradient[l][0] as double;
        l++;
        final e = dPos - uPos;
        p = e != 0 ? 1 / e : 1.0;
      }
      final i = (r - uPos) * p;
      final f2 = _getGradientColorYUVA(u, d, i);
      colors[c++] = f2[0].round();
      colors[c++] = f2[1].round();
      colors[c++] = f2[2].round();
      colors[c++] = opaque ? 255 : f2[3].round();
    }
    neutralGrayIndex = c;
    colors[c++] = 128;
    colors[c++] = 128;
    colors[c++] = 128;
    colors[c++] = 255;
    _colors = colors;
    maxIndex = (steps - 1) << 2;
    step = (max - min) / steps;
  }

  static List<double> _mulArray(List<double> a, double t) =>
      [for (final v in a) v * t];

  static List<double> _lerpArray(List<double> a, List<double> b, double n) {
    final r = 1 - n;
    return [for (var i = 0; i < a.length; i++) a[i] * r + b[i] * n];
  }

  static double _hypot(double x, double y) => math.sqrt(x * x + y * y);

  static List<double> _rgba2yuva(List<double> rgba) {
    final r = rgba[0], g = rgba[1], b = rgba[2], a = rgba[3];
    final i = 0.299 * r + 0.587 * g + 0.114 * b;
    return [i, (b - i) * 0.565, (r - i) * 0.713, a];
  }

  static List<double> _yuva2rgba(List<double> y) => [
    y[0] + 1.403 * y[2],
    y[0] - 0.344 * y[1] - 0.714 * y[2],
    y[0] + 1.77 * y[1],
    y[3],
  ];

  static List<double> _gradYuva(
    List<double> e,
    List<double> t,
    double n,
    bool normalize,
  ) {
    final i = _lerpArray(e, t, n);
    if (normalize) {
      final r = _hypot(e[1], e[2]);
      final a = _hypot(t[1], t[2]);
      if (r > 0.05 && a > 0.05) {
        final cur = _hypot(i[1], i[2]);
        final total = r * (1 - n) + a * n;
        if (cur > 0.01) {
          final scale = total / cur;
          i[1] *= scale;
          i[2] *= scale;
        }
      }
    }
    return i;
  }

  static List<double> _getGradientColorYUVA(
    List<double> e,
    List<double> t,
    double n,
  ) {
    const r = 1 / 255;
    final a = _mulArray(e, r);
    final b = _mulArray(t, r);
    final o = _rgba2yuva(a);
    final s = _rgba2yuva(b);
    final c = _gradYuva(o, s, n, true);
    final l = _yuva2rgba(c);
    for (var i = 0; i < l.length; i++) {
      l[i] = math.max(0, math.min(l[i] * 256, 255));
    }
    return l;
  }

  int _value2index(double e) {
    _ensureColors();
    if (e.isNaN) return neutralGrayIndex;
    final raw = ((e - min) / step).truncate() * 4;
    return math.max(0, math.min(maxIndex, raw));
  }

  /// RGBA at [value].
  List<int> rgba(double value) {
    final idx = _value2index(value);
    final colors = _colors!;
    return [colors[idx], colors[idx + 1], colors[idx + 2], colors[idx + 3]];
  }

  /// Reference `color(e)`: `rgb(r,g,b)`.
  String color(double value) {
    final c = rgba(value);
    return 'rgb(${c[0]},${c[1]},${c[2]})';
  }

  List<int> rgb(double value) => rgba(value).sublist(0, 3);
}

List<List<Object>> _gradientStopsFromColors(
  List<String> colors,
  List<double> positions,
) => [
  for (var i = 0; i < colors.length; i++) [positions[i], colors[i]],
];

final List<String> _pmColors = [
  'rgb(9, 173, 249)',
  'rgb(125,182,209)',
  'rgb(170,183,189)',
  'rgb(194,195,125)',
  'rgb(255, 152, 27)',
  'rgb(255, 89, 47)',
  'rgb(236, 78, 231)',
];

/// Detail palettes used by the forecast-table cells.
final Map<String, WindyColorScale> windyDetailColors = {
  'windDetail': WindyColorScale(
    ident: 'windDetail',
    defaultGradient: const [
      [0.0, 'rgb(243,243,243)'],
      [3.0, 'rgb(243,243,243)'],
      [4.0, 'rgb(0,200,254)'],
      [6.0, 'rgb(0,230,0)'],
      [10.0, 'rgb(254,174,0)'],
      [19.0, 'rgb(254,0,150)'],
      [100.0, 'rgb(151,50,222)'],
    ],
  ),
  'wavesDetail': WindyColorScale(
    ident: 'wavesDetail',
    defaultGradient: const [
      [0.0, 'rgba(255,255,255,0)'],
      [0.1, 'rgba(255,255,255,0)'],
      [1.0, 'rgb(180,180,255)'],
      [2.5, 'rgb(254,174,0)'],
      [20.0, 'rgb(255,255,255)'],
    ],
  ),
  'periodDetail': WindyColorScale(
    ident: 'periodDetail',
    defaultGradient: const [
      [0.0, 'rgba(255,255,255,0)'],
      [5.0, 'rgba(255,255,255,0)'],
      [10.0, 'rgb(255,237,180)'],
      [20.0, 'rgb(180,255,180)'],
    ],
  ),
  'altitudeDetail': WindyColorScale(
    ident: 'altitudeDetail',
    defaultGradient: const [
      [0.0, 'rgb(255,197,254)'],
      [129.0, 'rgb(255,199,254)'],
      [149.0, 'rgb(255,167,179)'],
      [279.0, 'rgb(255,177,179)'],
      [299.0, 'rgb(175,203,255)'],
      [879.0, 'rgb(157,194,255)'],
      [914.0, 'rgb(159,255,170)'],
      [1499.0, 'rgb(163,255,172)'],
      [7999.0, 'rgb(255,255,255)'],
    ],
  ),
  'pmDetail': WindyColorScale(
    ident: 'pmDetail',
    defaultGradient: _gradientStopsFromColors(
      _pmColors,
      const [0, 10, 15, 25, 150, 200, 300],
    ),
  ),
  'dustDetail': WindyColorScale(
    ident: 'dustDetail',
    defaultGradient: const [
      [0.0, 'rgb(171,171,171)'],
      [10.0, 'rgb(148,137,118)'],
      [80.0, 'rgb(233, 187, 81)'],
      [1200.0, 'rgb(220, 86, 3)'],
    ],
  ),
  'coscDetail': WindyColorScale(
    ident: 'coscDetail',
    defaultGradient: const [
      [0.0, 'rgb(214, 214, 214)'],
      [70.0, 'rgb(124,124,108)'],
      [110.0, 'rgb(164,157,72)'],
      [200.0, 'rgb(136,113,47)'],
      [450.0, 'rgb(95, 73, 73)'],
      [2200.0, 'rgb(248, 112, 112)'],
    ],
  ),
  'no2Detail': WindyColorScale(
    ident: 'no2Detail',
    defaultGradient: _gradientStopsFromColors(
      _pmColors,
      const [0, 1.5, 2, 3, 30, 40, 100],
    ),
  ),
  'so2Detail': WindyColorScale(
    ident: 'so2Detail',
    defaultGradient: _gradientStopsFromColors(
      _pmColors,
      const [0, 1.5, 2, 3, 30, 40, 100],
    ),
  ),
  'pollenDetail': WindyColorScale(
    ident: 'pollenDetail',
    defaultGradient: const [
      [0.0, 'rgb(227, 252, 224)'],
      [10.0, 'rgb(175, 255, 146)'],
      [20.0, 'rgb(247, 252, 111)'],
      [50.0, 'rgb(255, 193, 87)'],
      [100.0, 'rgb(255, 130, 247)'],
    ],
  ),
  'wavePowerDetail': WindyColorScale(
    ident: 'wavePowerDetail',
    steps: 1024,
    defaultGradient: const [
      [0.0, 'rgb(196, 198, 246)'],
      [2.0, 'rgb(151, 191, 235)'],
      [10.0, 'rgb(158, 243, 210)'],
      [20.0, 'rgb(167, 191, 71)'],
      [30.0, 'rgb(229, 251, 141)'],
      [35.0, 'rgb(241, 206, 131)'],
      [70.0, 'rgb(245, 192, 169)'],
      [300.0, 'rgb(246, 179, 246)'],
    ],
  ),
};
