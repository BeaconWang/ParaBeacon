import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:parabeacon/data/weather_units.dart';
import 'package:parabeacon/data/windy_weather/windy_api.dart';
import 'package:parabeacon/data/windy_weather/windy_data.dart';
import 'package:parabeacon/data/windy_weather/windy_detail_controller.dart';
import 'package:parabeacon/data/windy_weather/windy_display.dart';
import 'package:parabeacon/data/windy_weather/windy_metrics.dart';
import 'package:parabeacon/data/windy_weather/windy_models.dart';
import 'package:parabeacon/data/windy_weather/windy_table.dart';

const int _hour = 3600000;
final int _start = DateTime.utc(2026, 1, 1).millisecondsSinceEpoch;
final DateTime _before = DateTime.utc(2025, 12, 31);

Map<String, dynamic> _fixture({
  int days = 2,
  List<num>? windOverride,
  List<dynamic>? snowOverride,
  List<dynamic>? mmOverride,
  List<dynamic>? windDirOverride,
}) {
  final n = days * 24;
  final ts = [for (var i = 0; i < n; i++) _start + i * _hour];
  final hour = [for (var i = 0; i < n; i++) i % 24];
  final day = [
    for (var i = 0; i < n; i++)
      () {
        final d = DateTime.fromMillisecondsSinceEpoch(ts[i], isUtc: true);
        return '${d.year.toString().padLeft(4, '0')}-'
            '${d.month.toString().padLeft(2, '0')}-'
            '${d.day.toString().padLeft(2, '0')}';
      }(),
  ];
  final summary = <String, dynamic>{};
  for (var d = 0; d < days; d++) {
    final date = day[d * 24];
    final dts = ts[d * 24];
    summary[date] = {
      'timestamp': dts,
      'date': date,
      'day': d + 1,
      'weekday': 'THU',
      'icon': 1,
      'tempMin': 273.15,
      'tempMax': 283.15,
      'warning': d == 1 ? 'SEVERE' : null,
      'index': d * 24,
      'segments': 24,
    };
  }
  return {
    'header': {'daysAvail': days + 2, 'hasWaves': false},
    'summary': summary,
    'celestial': {'TZoffset': 1, 'TZoffsetMin': 0, 'atSea': 0},
    'data': {
      'ts': ts,
      'hour': hour,
      'day': day,
      'isDay': [for (var i = 0; i < n; i++) 1],
      'moonPhase': [for (var i = 0; i < n; i++) 7],
      'icon': [for (var i = 0; i < n; i++) 1],
      'temp': [for (var i = 0; i < n; i++) 283.15],
      'dewPoint': [for (var i = 0; i < n; i++) 275.15],
      'mm': mmOverride ?? [for (var i = 0; i < n; i++) 0],
      'rain': [for (var i = 0; i < n; i++) 0],
      'snow': snowOverride ?? [for (var i = 0; i < n; i++) 0],
      'snowPrecip': [for (var i = 0; i < n; i++) 0],
      'convPrecip': [for (var i = 0; i < n; i++) 0],
      'wind': windOverride ?? [for (var i = 0; i < n; i++) 5],
      'windDir': windDirOverride ?? [for (var i = 0; i < n; i++) 180],
      'gust': [for (var i = 0; i < n; i++) 8],
      'pressure': [for (var i = 0; i < n; i++) 101325],
      'rh': [for (var i = 0; i < n; i++) 50],
      'cbase': [for (var i = 0; i < n; i++) 1200],
    },
  };
}

WindyForecastData _data({Map<String, dynamic>? json}) =>
    WindyForecastData.fromJson(json ?? _fixture());

class _FakeApi extends WindyApiClient {
  _FakeApi(this.payload);

  final Map<String, dynamic> payload;
  final List<String> calls = [];
  bool failGfs = false;

  @override
  Future<Map<String, dynamic>> getPointForecastData(
    String model, {
    required num lat,
    required num lon,
    int? step,
    bool interpolate = false,
    Map<String, Object?> extra = const {},
  }) async {
    calls.add('point:$model:${step ?? -1}:${extra['source']}');
    if (failGfs && model == 'gfs') {
      throw const WindyHttpException(400, 'HTTP 400', '{"error":"Out of model bounds"}');
    }
    return payload;
  }

  @override
  Future<Map<String, dynamic>> getMeteogramForecastData(
    String model, {
    required num lat,
    required num lon,
    int? step,
    Map<String, Object?> extra = const {},
  }) async {
    calls.add('meteogram:$model:${step ?? -1}:${extra['source']}');
    return payload;
  }

  @override
  Future<List<dynamic>> getCapAlertsSummary({
    required num lat,
    required num lon,
    String source = 'detail',
    String? lang,
  }) async {
    calls.add('cap:$source');
    return const [];
  }
}

void main() {
  group('Windy API URL builders', () {
    test('formatCoord rounds to 3 decimals', () {
      expect(windyFormatCoord(50.1234), '50.123');
      expect(windyFormatCoord(-3.5), '-3.500');
      expect(windyLatLonPath(50, 10.25), '50.000/10.250');
    });

    test('query string skips null/undefined and sorts keys', () {
      expect(
        windyQueryString({'step': 3, 'a': 'x', 'refTime': null, 'z': null}),
        'a=x&step=3',
      );
    });

    test('cap alerts and minifest paths', () {
      expect(
        windyCapAlertsSummaryPath(lat: 50, lon: 10, source: 'detail', lang: 'en'),
        '/capalerts/50.000/10.000?lang=en&maxCount=6&source=detail',
      );
      expect(
        windyCapAlertsDetailedPath(lat: 50, lon: 10, lang: 'en'),
        '/capalerts/50.000/10.000?detailed=true&lang=en',
      );
      expect(
        windyMinifestPath('ecmwf'),
        '/metadata/v1.0/forecast/ecmwf-hres/minifest.json',
      );
      expect(
        windyMinifestPath('ecmwf', premium: true),
        '/metadata/v1.0/forecast/ecmwf-hres/minifest.json?premium=true',
      );
    });

    WindyApiClient mockApi({
      Map<String, dynamic>? minifest,
      void Function(Uri)? onRequest,
    }) {
      return WindyApiClient(
        client: MockClient((request) async {
          onRequest?.call(request.url);
          if (request.url.path.endsWith('minifest.json')) {
            return http.Response(
              jsonEncode(minifest ?? const {}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 200);
        }),
      );
    }

    test('point forecast URL for non-minifest model omits refTime', () async {
      final api = mockApi();
      final url = await api.pointForecastUrl(
        'mblue',
        lat: 50,
        lon: 10,
        step: 3,
        extra: const {'source': 'detail'},
      );
      expect(
        url,
        '/forecast/point/mblue/v2.9/50.000/10.000?source=detail&step=3',
      );
    });

    test('point forecast URL includes minifest refTime', () async {
      final api = mockApi(
        minifest: {'ref': '2026-12-16T00:00:00Z'},
      );
      final url = await api.pointForecastUrl(
        'ecmwf',
        lat: 50,
        lon: 10,
        step: 3,
      );
      expect(
        url,
        startsWith('/forecast/point/ecmwf/v2.9/50.000/10.000?'),
      );
      expect(url, contains('refTime=2026-12-16T00:00:00Z'));
      expect(url, contains('step=3'));
    });

    test('air quality model uses airq endpoint', () async {
      final api = mockApi(minifest: {'ref': '2026-12-16T00:00:00Z'});
      final url = await api.pointForecastUrl('camsEu', lat: 50, lon: 10, step: 3);
      expect(url, startsWith('/forecast/airq/camsEu/v1.0/50.000/10.000?'));
    });

    test('refTime extraction caches minifest and formats YYYYMMDDHH', () async {
      var requests = 0;
      final api = mockApi(
        minifest: {'ref': '2026-12-16T05:00:00Z'},
        onRequest: (_) => requests++,
      );
      expect(await api.refTimeISOFormat('ecmwf'), '2026-12-16T05:00:00Z');
      expect(await api.refTimeISOFormat('ecmwf'), '2026-12-16T05:00:00Z');
      expect(requests, 1);
      expect(await api.refTime('ecmwf'), '2026121605');
    });
  });

  group('Windy models and products', () {
    test('availability always starts with the global product set', () {
      final avail = windyAvailProductsFor(50, 10);
      expect(
        avail.take(7).toList(),
        ['ecmwf', 'gfs', 'icon', 'mblue', 'ecmwfWaves', 'gfsWaves', 'cams'],
      );
    });

    test('same-group product fallback', () {
      expect(windyBestModelFromSameGroup('icon', ['iconEu']), 'iconEu');
      expect(windyBestModelFromSameGroup('iconEu', ['icon']), 'icon');
      expect(windyBestModelFromSameGroup('cams', ['camsEu']), 'camsEu');
      expect(windyBestModelFromSameGroup('ecmwf', ['gfs']), isNull);
    });

    test('point products start with global point models', () {
      final products = windyPointProductsFor(50, 10);
      expect(products.take(4).toList(), ['gfs', 'ecmwf', 'icon', 'mblue']);
    });

    test('row sets and heights match reference definitions', () {
      expect(
        windyRowsFor('ecmwf', windyDisplayTable),
        ['hour', 'icon', 'temp', 'rain', 'wind', 'gust', 'windDir'],
      );
      expect(windyRowDefFor(rowHour).height, 23);
      expect(windyRowDefFor(rowIcon).height, 30);
      expect(windyRowDefFor(rowTemp).height, 22);
      expect(windyRowDefFor('modelAndWind/gfs').height, 30);
      expect(
        windyRowsHeight(['hour', 'temp']),
        23 + 22 + 28,
      );
      expect(windyRowOffset('temp', ['hour', 'icon', 'temp']), 23 + 30);
    });
  });

  group('Windy metrics and colors', () {
    test('converts canonical SI values to display units', () {
      final m = WindyMetricSet.fromUnits(WeatherUnits.metric);
      expect(m.temp.convertNumber(273.15), 0);
      expect(m.temp.convertNumber(283.15), 10);
      expect(m.wind.convertNumber(10), 36);
      expect(m.pressure.convertNumber(101325), 1013);
      expect(m.rain.convertNumber(1.25), 1.3);

      final imperial = WindyMetricSet.fromUnits(
        const WeatherUnits(temperature: TemperatureUnit.fahrenheit),
      );
      expect(imperial.temp.unit, '°F');
      expect(imperial.temp.convertNumber(273.15), 32);
    });

    test('wind detail color scale matches Windy palette', () {
      final s = windyDetailColors['windDetail']!;
      expect(s.color(0), 'rgb(244,244,244)');
      expect(s.color(3), 'rgb(244,244,244)');
      expect(s.rgba(100).length, 4);
    });

    test('conversion rounds half up like JS Math.round', () {
      final m = WindyMetricSet.fromUnits(WeatherUnits.metric);
      expect(m.rain.convertNumber(1.05), 1.1);
    });
  });

  group('Windy table rendering', () {
    WindyRenderedRow render(String row, WindyForecastData data, {WindyTableOptions? options}) {
      final opts = options ?? const WindyTableOptions(
        display: windyDisplayTable,
        step: 1,
        days: 6,
        tdWidth: 34,
      );
      return WindyRowRenderer(
        def: windyRowDefFor(row),
        metrics: WindyMetricSet.fromUnits(WeatherUnits.metric),
        options: opts,
      ).renderTableRow(data, data.header);
    }

    test('hour cell marks day end and carries data-column', () {
      final data = _data();
      final row = render(rowHour, data);
      expect(row.cells.first.html, contains('data-column="0"'));
      expect(row.cells.first.contentHtml, '0');
      expect(row.cells[23].dayEnd, isTrue);
      expect(row.cells[23].html, contains('class="day-end"'));
      expect(row.cells[24].contentHtml, '0');
    });

    test('temperature, pressure and icon cells', () {
      final data = _data();
      final temp = render(rowTemp, data);
      expect(temp.cells.first.contentHtml, '10°');

      final pressure = render(rowPressure, data);
      // Flat pressure column -> no local extrema -> empty cells.
      expect(pressure.cells.first.contentHtml, '');

      final icon = render(rowIcon, data);
      expect(
        icon.cells.first.contentHtml,
        '<img src="/img/icons7/png_25px/1.png" '
        'srcset="/img/icons7/png_25@2x/1.png 2x">',
      );
    });

    test('windCombined renders rotation, speed and gust', () {
      final data = _data();
      final row = render(rowWindCombined, data);
      expect(
        row.cells.first.contentHtml,
        '<div style="transform: rotate(180deg); '
        '-webkit-transform:rotate(180deg);">#</div>18<small>29</small>',
      );
      expect(row.cells.first.gradient, startsWith('linear-gradient(to right,'));
    });

    test('rain uses snow branch and alert marker', () {
      final snowData = _data(
        json: _fixture(snowOverride: [1, 1, 1, 1], mmOverride: [2, 2, 2, 2]),
      );
      expect(
        render(rowRain, snowData).cells.first.contentHtml,
        '<div class="snow">2cm</div>',
      );

      final rainData = _data(
        json: _fixture(mmOverride: [3, 3, 3, 3]),
      );
      ((rainData.data['warnings'] ??= <dynamic>[]).add('SR'));
      expect(render(rowRain, rainData).cells.first.contentHtml, '3!');
    });

    test('cbase converts null to 100k placeholder and formats altitude', () {
      final data = _data();
      data.data['cbase']![0] = null;
      data.data['cbase']![1] = 12500;
      final row = render(rowCbase, data);
      expect(row.cells[0].contentHtml, '--');
      expect(row.cells[1].contentHtml, '12k');
    });
  });

  group('Windy slicing and fragments', () {
    test('slice payload covers selected days', () {
      final data = _data();
      final payload = windySlicePayload(
        data,
        const WindyTableOptions(
          display: windyDisplayTable,
          step: 1,
          days: 2,
          tdWidth: 34,
        ),
        'forecast',
        now: _before,
      );
      expect(payload.usedDays, ['2026-01-01', '2026-01-02']);
      expect(payload.dataLength, 48);
      expect(payload.data['ts']!.length, 48);
      expect(payload.pxWidth, 48 * 34);
      expect(payload.tsWidth, 48 * _hour);
      expect(payload.start, _start);
      expect(payload.end, _start + 47 * _hour);
    });

    test('fragment day layout, icon variants and border fix-up', () {
      final data = _data();
      final days = windyFragmentDays(
        data,
        days: 2,
        width: 400,
        now: _before,
      );
      expect(days.length, 2);
      expect(days[0].iconStr, '1');
      expect(days[1].iconStr, '1_alert');
      expect(days[0].compact, isFalse);
      expect(days[0].displayMinTemp, isTrue);
      expect(days[0].iconWidth, 27);
      expect(days[0].left, 0);
      expect(days[1].left, closeTo(400 * 24 / 47, 0.001));

      // Narrow first day + wide second day sets keepRightBorder on the first.
      final json = _fixture(days: 2);
      final summary = json['summary'] as Map<String, dynamic>;
      (summary['2026-01-02'] as Map<String, dynamic>)['timestamp'] =
          _start + 23 * _hour;
      final narrow = windyFragmentDays(
        WindyForecastData.fromJson(json),
        days: 2,
        width: 100,
        now: _before,
      );
      expect(narrow[0].dayWidth, lessThan(50));
      expect(narrow[1].dayWidth, greaterThanOrEqualTo(50));
      expect(narrow[0].keepRightBorder, isTrue);
      expect(narrow[0].iconWidth, 20);
      expect(narrow[1].compact, isFalse);
    });

    test('fragment slider gradient, rain icons and triggered alerts', () {
      final json = _fixture(
        days: 2,
        windOverride: [for (var i = 0; i < 48; i++) 0],
        snowOverride: [1, 0, 0, 0],
        mmOverride: [0.2, 0.6, 0.4, 0.0],
      );
      final data = WindyForecastData.fromJson(json);
      final slider = windyFragmentSlider(
        data,
        days: 2,
        width: 400,
        triggeredTimestamps: [_start + _hour],
        now: _before,
      );
      expect(slider.gradient, startsWith('linear-gradient(to right, rgb(244,244,244) 0px'));
      expect(slider.smallRainIcons, isFalse);
      expect(slider.rainIcons.length, 2);
      expect(slider.rainIcons[0].icon, '\uE000');
      expect(slider.rainIcons[1].icon, '\uE006');
      expect(slider.alertsGradient, contains('rgb(157, 3, 0)'));
      expect(slider.alertsGradient, contains('rgba(0,0,0,0)'));

      final small = windyFragmentSlider(
        data,
        days: 2,
        width: 30,
        now: _before,
      );
      expect(small.smallRainIcons, isTrue);
      expect(small.rainIcons, isEmpty);
    });

    test('cap alerts gradient uses severity colors', () {
      final data = _data();
      final slider = windyFragmentSlider(
        data,
        days: 2,
        width: 400,
        capAlerts: [
          {'severity': 'S', 'start': _start, 'end': _start + 10 * _hour},
        ],
        now: _before,
      );
      expect(
        slider.alertsGradient,
        startsWith('linear-gradient(to right, rgb(193, 125, 0) 0px'),
      );
    });

    test('extend forecast days fabricates remaining summary days', () {
      final data = _data();
      data.header.raw['daysAvail'] = 4;
      final extended = windyExtendForecastDays(data);
      expect(extended.summary.length, 4);
      expect(extended.summary.values.where((d) => d.isFake).length, 2);
      expect(extended.data['ts']!.length, greaterThan(48));
      for (final d in extended.summary.values) {
        expect(d.segments, greaterThan(0));
        expect(d.index, greaterThanOrEqualTo(0));
      }
    });

    test('multi-model merge trims to latest start and merges columns', () {
      final a = _data();
      final b = _data();
      final merged = windyMergeModels(a.data, [
        WindyMultiFcst(model: 'ecmwf', fcst: a),
        WindyMultiFcst(model: 'gfs', fcst: b),
      ]);
      expect(merged.length, 2);
      expect(merged[0].fcst.data.containsKey('wind'), isTrue);
    });
  });

  group('WindyDetailController', () {
    test('open loads point forecast and slices table rows', () async {
      final api = _FakeApi(_fixture());
      final c = WindyDetailController(
        api: api,
        now: () => _before,
        preferredProduct: 'ecmwf',
      );
      final notifications = <int>[];
      c.addListener(() => notifications.add(c.syncCounter));

      await c.open(lat: 50.0, lon: 10.0, name: 'Test');

      expect(c.display, windyDisplayTable);
      expect(c.product, 'ecmwf');
      expect(c.loading, isFalse);
      expect(c.loadedForecastData, isNotNull);
      expect(c.renderingData, isNotNull);
      expect(c.renderedParams, isNotNull);
      expect(c.renderedParams!.model, 'ecmwf');
      expect(c.renderedParams!.step, 3);
      expect(c.renderedParams!.days, 6);
      expect(c.rows, windyRowsFor('ecmwf', windyDisplayTable));
      expect(c.tableHeight, windyRowsHeight(c.rows));
      expect(c.location!.lat, 50.0);
      expect(
        api.calls,
        containsAll([
          'point:ecmwf:3:detail',
          'cap:detail',
        ]),
      );
      expect(notifications, isNotEmpty);
    });

    test('out-of-bounds product reverts to previous model with message', () async {
      final api = _FakeApi(_fixture());
      final c = WindyDetailController(api: api, now: () => _before);
      await c.open(lat: 50.0, lon: 10.0);
      expect(c.product, 'ecmwf');

      api.failGfs = true;
      await c.setProduct('gfs');

      expect(c.product, 'ecmwf');
      expect(c.topMessageCode, 'DETAIL_MODEL_UNAVAILABLE');
      expect(c.topMessageParams!['model'], windyModelOf('gfs').modelName);
      expect(c.topMessageParams!['prevModel'], windyModelOf('ecmwf').modelName);
      expect(c.renderedParams!.model, 'ecmwf');
    });

    test('display switch loads meteogram data and unsupported display falls back', () async {
      final api = _FakeApi(_fixture());
      final c = WindyDetailController(api: api, now: () => _before);
      await c.open(lat: 50.0, lon: 10.0);

      await c.setDisplay(windyDisplayMeteogram);
      expect(c.display, windyDisplayMeteogram);
      expect(c.loadedMeteogramData, isNotNull);
      expect(c.loading, isFalse);
      expect(api.calls.any((s) => s.startsWith('meteogram:ecmwf:3:detail')), isTrue);

      await c.setDisplay('not-a-display');
      expect(windyDisplays.contains(c.display), isTrue);
    });

    test('extended flag adjusts days and step, zulu inserts hourZulu row', () async {
      final api = _FakeApi(_fixture(days: 4));
      final c = WindyDetailController(
        api: api,
        now: () => _before,
        is12hFormat: true,
      );
      await c.open(lat: 50.0, lon: 10.0);
      expect(c.renderedParams!.days, 6);
      expect(c.renderedParams!.step, 3);

      await c.setDetail1h(true);
      expect(c.renderedParams!.step, 1);

      await c.setExtended(true);
      expect(c.renderedParams!.days, 20);
      expect(c.renderedParams!.extended, isTrue);

      await c.setZuluMode(true);
      expect(c.rows, contains(rowHourZulu));
    });

    test('cap alerts are appended as a row in table display', () async {
      final api = _FakeApi(_fixture());
      final alerts = [
        {'severity': 'S', 'start': _start, 'end': _start + _hour},
      ];
      final c = _CapController(api: api, now: () => _before, alerts: alerts);
      await c.open(lat: 50.0, lon: 10.0);
      expect(c.capAlertsData.length, 1);
      expect(c.rows, contains(rowCapAlerts));
      expect(c.tableHeight, windyRowsHeight(c.rows));
    });
  });
}

class _CapController extends WindyDetailController {
  _CapController({
    required super.api,
    required super.now,
    required this.alerts,
  });

  final List<dynamic> alerts;

  @override
  Future<List<dynamic>> fetchCapAlerts(WindyDetailParams p) async => alerts;
}
