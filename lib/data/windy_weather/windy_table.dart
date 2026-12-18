import 'dart:math' as math;

import 'windy_data.dart';
import 'windy_display.dart';
import 'windy_metrics.dart';
import 'windy_models.dart';

/// Forecast-table data preparation and cell rendering — ported 1:1 from
/// the reference `_shared-weather-rendering-utils.js` and
/// `_shared-forecast-table.js`.
///
/// The cell HTML produced here is byte-for-byte equivalent to the reference
/// templates (modulo insignificant whitespace), so it can be asserted in
/// tests and parsed by the Flutter table widget.

const String windyIconsDir = '/img/icons7';
const int windyTsHour = 3600000;
const int windyTsDay = 24 * 3600000;

// ── Table options / rendered cell models ────────────────────────────────────

class WindyTableOptions {
  const WindyTableOptions({
    required this.display,
    required this.step,
    required this.days,
    required this.tdWidth,
    this.is12hFormat = false,
    this.isMobileOrTablet = true,
  });

  final String display;
  final int step;
  final int days;
  final double tdWidth;

  /// Reference `store.get('hourFormat') === '12h'`.
  final bool is12hFormat;

  /// Reference `rootScope.isMobileOrTablet` (used for `data-column`).
  final bool isMobileOrTablet;

  Map<String, dynamic> toJson() => {
    'display': display,
    'step': step,
    'days': days,
    'tdWidth': tdWidth,
    'is12hFormat': is12hFormat,
    'isMobileOrTablet': isMobileOrTablet,
  };
}

class WindyRenderedCell {
  const WindyRenderedCell({
    required this.column,
    required this.empty,
    required this.html,
    this.contentHtml = '',
    this.dayEnd = false,
    this.secondaryModel = false,
    this.hasDataColumn = false,
    this.dataModel2,
    this.gradient,
  });

  /// Index of the cell in the data columns.
  final int column;

  /// `<td></td>` empty placeholder (null/NaN value without
  /// `acceptNullValues`).
  final bool empty;

  /// Exact `<td ...>...</td>` markup.
  final String html;

  /// Inner HTML of the cell (`renderTD` result).
  final String contentHtml;

  final bool dayEnd;
  final bool secondaryModel;
  final bool hasDataColumn;
  final String? dataModel2;

  /// CSS `linear-gradient(...)` value or null.
  final String? gradient;
}

class WindyRenderedRow {
  const WindyRenderedRow({required this.html, required this.cells});

  final String html;
  final List<WindyRenderedCell> cells;

  bool get isEmpty => html.isEmpty;
}

// ── Cell renderer (reference row classes j/M/N/F/I/L/R/z) ───────────────────

class WindyRowRenderer {
  WindyRowRenderer({
    required this.def,
    required this.metrics,
    required this.options,
  });

  final WindyRowDef def;
  final WindyMetricSet metrics;
  final WindyTableOptions options;

  WindyColorScale? get _colorScale =>
      def.colors == null ? null : windyDetailColors[def.colors];

  double convert(num raw) => metrics.convert(def.resolvedMetric, raw.toDouble());

  String? _get3Colors(List<dynamic> values, int n) {
    final cs = _colorScale;
    if (cs == null) return null;
    double orZero(Object? v) {
      if (v is num) return v.isNaN ? 0 : v.toDouble();
      if (v is String) {
        final p = double.tryParse(v);
        return p == null || p.isNaN ? 0 : p;
      }
      return 0;
    }

    final r = orZero(_colAt(values, math.max(n - 1, 0)));
    final i = orZero(_colAt(values, n));
    final a = orZero(_colAt(values, math.min(n + 1, values.length - 1)));
    final c1 = cs.color(0.5 * (i + r));
    final c2 = cs.color(i);
    final c3 = cs.color(0.5 * (i + a));
    return 'linear-gradient(to right,$c1,$c2,$c3)';
  }

  /// Reference `renderTableRow(e, t, n, r)` for one row, starting at data
  /// column [startColumn] (the table passes `index = rowStart + rowOffset`).
  WindyRenderedRow renderTableRow(
    WindyForecastData forecast,
    WindyHeader header, {
    int startColumn = 0,
  }) {
    final data = forecast.data;
    if (def.ident == rowCbase) {
      final cb = data['cbase'];
      if (cb != null) {
        for (var i = 0; i < cb.length; i++) {
          final t = cb[i];
          if (t == null || identical(t, windyUndef) || windyIsNaN(t)) {
            cb[i] = 1e5;
          }
        }
      }
    }

    final columnValues = data[def.resolvedPropName] ?? const <dynamic>[];
    final hourLength = (data['hour'] ?? const <dynamic>[]).length;
    final dayCol = data['day'] ?? const <dynamic>[];
    final tsCol = data['ts'] ?? const <dynamic>[];
    final isModelWindRow =
        options.display == windyDisplayWind &&
            def.ident.contains('modelAndWind') ||
        options.display != windyDisplayWind && def.ident == rowHour;

    final cells = <WindyRenderedCell>[];
    for (var r = 0; r < columnValues.length; r++) {
      final rawValue = columnValues[r];
      final isNullish =
          rawValue == null ||
          identical(rawValue, windyUndef) ||
          windyIsNaN(rawValue);
      if (isNullish && !def.acceptNullValues) {
        cells.add(
          WindyRenderedCell(
            column: startColumn + r,
            empty: true,
            html: '<td></td>',
          ),
        );
        continue;
      }

      final rawNum = windyToNumber(rawValue);
      final converted = convert(rawNum);
      final content = renderTD(rawNum, converted, forecast, r);
      final gradient = _get3Colors(columnValues, r);

      final classes = <String>[];
      final nextIdx = math.min(r + 1, hourLength - 1);
      if (_jsNotEquals(
            _colAt(dayCol, r),
            nextIdx < 0 ? windyUndef : _colAt(dayCol, nextIdx),
          ) &&
          def.displayDaySeparator) {
        classes.add('day-end');
      }
      final secondary =
          header.merged &&
          _jsStrictEquals(_colAt(tsCol, r), header.mergedModelStartTs);
      if (secondary) classes.add('secondary-model');

      final model2 = secondary && isModelWindRow
          ? '${_jsStr(header.mergedModelName)} ⇨'
          : null;
      final hasDataColumn = options.isMobileOrTablet;

      final buf = StringBuffer('<td');
      if (classes.isNotEmpty) {
        buf.write(' class="${classes.join(' ')}"');
      }
      if (hasDataColumn) {
        buf.write(' data-column="${startColumn + r}"');
      }
      if (model2 != null) {
        buf.write(' data-model2="$model2"');
      }
      if (gradient != null) {
        buf.write(' style="background: $gradient;"');
      }
      buf.write('>$content</td>');

      cells.add(
        WindyRenderedCell(
          column: startColumn + r,
          empty: false,
          html: buf.toString(),
          contentHtml: content,
          dayEnd: classes.contains('day-end'),
          secondaryModel: secondary,
          hasDataColumn: hasDataColumn,
          dataModel2: model2,
          gradient: gradient,
        ),
      );
    }

    return WindyRenderedRow(
      html: cells.map((c) => c.html).join(),
      cells: cells,
    );
  }

  /// Reference `renderTD(e, t, n, r)` (subclass dispatch).
  String renderTD(
    double raw,
    double converted,
    WindyForecastData forecast,
    int r,
  ) {
    final d = forecast.data;

    // M: windCombined / modelAndWind/<model>
    if (def.ident == rowWindCombined || def.isModelAndWind) {
      final dir = _jsStr(_colAt(d['windDir'], r));
      final gust = d.containsKey('gust')
          ? windyNumStr(convert(windyToNumber(_colAt(d['gust'], r))))
          : '-';
      return '<div style="transform: rotate(${dir}deg);'
          ' -webkit-transform:rotate(${dir}deg);">#</div>'
          '${windyNumStr(converted)}<small>$gust</small>';
    }

    // N: waves / swell1
    if (def.isWaveRow) {
      final dirCol = d['${def.resolvedPropName}Dir'];
      final dirVal = dirCol == null ? null : _colAt(dirCol, r);
      final dir = dirVal == null || identical(dirVal, windyUndef)
          ? '0'
          : _jsStr(dirVal);
      return '<div style="transform: rotate(${dir}deg);'
          ' -webkit-transform:rotate(${dir}deg);">#</div>'
          '${windyNumStr(converted)}';
    }

    // F: rainClouds
    if (def.isRainClouds) {
      return _renderRainClouds(forecast, r);
    }

    // I: icon / iconSmall
    if (def.ident == rowIcon || def.ident == rowIconSmall) {
      final isDay = windyToNumber(_colAt(d['isDay'], r));
      final moonPhase = _colAt(d['moonPhase'], r);
      final suffix =
          (1 > isDay && isDay > 0.5) || (-0.5 < isDay && isDay <= 0)
          ? '_night_${_jsStr(moonPhase)}'
          : '';
      final name = '${windyNumStr(raw)}$suffix';
      return '<img src="$windyIconsDir/png_25px/$name.png" '
          'srcset="$windyIconsDir/png_25@2x/$name.png 2x">';
    }

    // L: cbase
    if (def.isCbase) {
      if (converted > 5e4) return '--';
      if (converted > 1e4) return '${converted ~/ 1000}k';
      return windyNumStr(converted);
    }

    // z: hour (12h/24h)
    if (def.ident == rowHour || def.ident == rowHourNoSeparator) {
      if (options.is12hFormat) {
        final h = raw > 0 ? ((raw.toInt() + 11) % 12) + 1 : 0;
        final suffix = raw >= 12 ? 'PM' : 'AM';
        return '$h<small>$suffix</small>';
      }
      return windyNumStr(raw);
    }
    if (def.ident == rowHourZulu) {
      final dt = DateTime.fromMillisecondsSinceEpoch(
        raw.toInt(),
        isUtc: true,
      );
      return '${windyPad(dt.hour)}Z';
    }

    // temp
    if (def.ident == rowTemp) {
      return '${windyNumStr(converted)}°';
    }
    // tempCombined
    if (def.ident == rowTempCombined) {
      final dew = d['dewPoint'];
      var out = '${windyNumStr(converted)}°';
      if (dew != null) {
        final dewConv = convert(windyToNumber(_colAt(dew, r)));
        out += '<small>${windyNumStr(dewConv)}°</small>';
      }
      return out;
    }

    // pressure: only local extrema are shown
    if (def.ident == rowPressure) {
      final col = d['pressure'] ?? const <dynamic>[];
      final a = col.length - 1;
      final o = windyToNumber(_colAt(col, math.max(0, r - 1)));
      final s = windyToNumber(_colAt(col, math.min(a, r + 1)));
      if ((raw > o && raw > s) || (raw < o && raw < s)) {
        return windyNumStr(converted);
      }
      return '';
    }

    // airTemp: empty cell (graph rendered on canvas)
    if (def.ident == rowAirTemp) return '';

    // windDir
    if (def.ident == rowWindDir) {
      return '<div style="transform: rotate(${windyNumStr(raw)}deg); '
          '-webkit-transform:rotate(${windyNumStr(raw)}deg);">4</div>';
    }

    // windAndDirection
    if (def.ident == rowWindAndDirection) {
      final dir = _colAt(d['windDir'], r);
      final dirStr = _jsStr(dir);
      return '<div style="transform: rotate(${dirStr}deg); '
          '-webkit-transform:rotate(${dirStr}deg);">#</div>'
          '${windyNumStr(converted)}';
    }

    // rain
    if (def.ident == rowRain) {
      final warnings = d['warnings'];
      final warning = warnings == null ? null : _colAt(warnings, r);
      final warningStr = warning == null || identical(warning, windyUndef)
          ? ''
          : warning.toString();
      final isAlert =
          warningStr.isNotEmpty && RegExp(r'^[MSE][RT]').hasMatch(warningStr);
      final snowVal = _colAt(d['snow'], r);
      final rainVal = _colAt(d['rain'], r);
      final snowPrecipVal = _colAt(d['snowPrecip'], r);
      final useSnow =
          _jsTruthy(snowVal) &&
          (!_jsTruthy(rainVal) ||
              windyToNumber(snowPrecipVal) >
                  raw - windyToNumber(snowPrecipVal));
      if (useSnow) {
        final snowAccu = metrics.snowAccu;
        var n = snowAccu.convertNumber(raw);
        if (n > 1) n = windyJsRound(n).toDouble();
        return '<div class="snow">${windyNumStr(n)}${snowAccu.label}</div>';
      } else if (raw > 0.1) {
        var v = converted;
        if (v > 5) v = windyJsRound(v).toDouble();
        var s = windyNumStr(v);
        if (isAlert) s += '!';
        return s;
      }
      return '';
    }

    return windyNumStr(converted);
  }

  String _renderRainClouds(WindyForecastData forecast, int r) {
    final d = forecast.data;
    // Reference: `o = n.snow[r] && n.snowPrecip[r] || 0`
    final snowFlag = _colAt(d['snow'], r);
    final snowPrecipRaw = _colAt(d['snowPrecip'], r);
    final o =
        (_jsTruthy(snowFlag) ? _jsOrZero(snowPrecipRaw) : 0.0).toDouble();
    // Reference: `s = n.convPrecip && n.convPrecip[r] || 0`
    final convCol = d['convPrecip'];
    final s0 = convCol != null
        ? _jsOrZero(_colAt(convCol, r)).toDouble()
        : 0.0;
    final mmRaw = _jsOrZero(_colAt(d['mm'], r)).toDouble();
    var c = _jsOrZero(mmRaw - o - s0).toDouble();
    var s = s0;
    var l = o >= 0.1 ? (o < 5 ? o * 10 : 50 + (o - 5) * 2.5) : 0.0;
    var u = c >= 0.1 ? _rainHeight(c) : 0.0;
    var dd = s >= 0.1 ? _rainHeight(s) : 0.0;
    final maxDiv = def.maxDivHeight ?? 50;
    final f = (l + u + dd) / maxDiv;
    if (f > 1) {
      l /= f;
      u /= f;
      dd /= f;
    }
    var text = '';
    var bars = '';
    if (_jsTruthy(u)) {
      c = convert(c);
      if (c > 5) c = windyJsRound(c).toDouble();
      text = '<div class="td-m-rain">${windyNumStr(c)}</div>';
      bars = '<div class="td-m-rainbar" style="height: ${windyNumStr(u)}px;">'
          '</div>';
    }
    if (_jsTruthy(dd)) {
      s = convert(s);
      if (s > 5) s = windyJsRound(s).toDouble();
      text += '<div class="td-m-conv">${windyNumStr(s)}</div>';
      bars +=
          '<div class="td-m-convbar" style="height: ${windyNumStr(dd)}px;">'
          '</div>';
    }
    if (_jsTruthy(l)) {
      final snowAccu = metrics.snowAccu;
      var snowOut = snowAccu.convertNumber(o);
      if (snowOut > 1) snowOut = windyJsRound(snowOut).toDouble();
      text +=
          '<div class="td-m-snow">${windyNumStr(snowOut)}'
          '${snowAccu.label}</div>';
      bars +=
          '<div class="td-m-snowbar" style="height: ${windyNumStr(l)}px;">'
          '</div>';
    }
    return '$text$bars';
  }

  static double _rainHeight(double e) => e < 5 ? e * 7 : 35 + (e - 5);
}

// ── JS value helpers ─────────────────────────────────────────────────────────

Object? _colAt(List<dynamic>? col, int i) {
  if (col == null) return windyUndef;
  if (i < 0 || i >= col.length) return windyUndef;
  return col[i];
}

bool _jsTruthy(Object? v) {
  if (v == null) return false;
  if (identical(v, windyUndef)) return false;
  if (v is bool) return v;
  if (v is num) return !v.isNaN && v != 0;
  if (v is String) return v.isNotEmpty;
  return true;
}

double _jsOrZero(Object? v) {
  if (v == null || identical(v, windyUndef)) return 0;
  if (v is num) return v.isNaN ? 0 : v.toDouble();
  if (v is bool) return v ? 1 : 0;
  if (v is String) {
    if (v.isEmpty) return 0;
    return double.tryParse(v) ?? double.nan;
  }
  return 0;
}

String _jsStr(Object? v) {
  if (v == null) return 'null';
  if (identical(v, windyUndef)) return 'undefined';
  if (v is num) return windyNumStr(v);
  return v.toString();
}

bool _jsNotEquals(Object? a, Object? b) {
  if (identical(a, windyUndef) && identical(b, windyUndef)) return false;
  if (identical(a, windyUndef) || identical(b, windyUndef)) return true;
  return a != b;
}

bool _jsStrictEquals(Object? a, Object? b) {
  if (identical(a, windyUndef) || identical(b, windyUndef)) {
    return identical(a, windyUndef) && identical(b, windyUndef);
  }
  if (a is num && b is num) return a == b;
  return a == b;
}

// ── Data preparation (`_shared-weather-rendering-utils.js`) ──────────────────

class WindyDaySlice {
  const WindyDaySlice({
    required this.usedDays,
    required this.minIndex,
    required this.maxIndex,
    required this.lastDay,
    required this.minTs,
    required this.maxTs,
  });

  final List<String> usedDays;
  final int minIndex;
  final int maxIndex;
  final WindySummaryDay lastDay;
  final Object? minTs;
  final Object? maxTs;
}

/// Reference `V({summary, data}, n)`.
WindyDaySlice windyDaySlice(
  WindyForecastData forecast,
  int? days, {
  DateTime? now,
}) {
  final r = forecast.summary.keys.toList();
  final ts = forecast.data['ts'] ?? const <dynamic>[];
  final nowMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
  if (r.length > 1) {
    final secondTs = forecast.summary[r[1]]?.timestamp ?? 0;
    if (secondTs < nowMs) r.removeAt(0);
  }
  final a = days != null && r.length > days ? r.sublist(0, days) : r;
  final o = forecast.summary[a.last]!;
  final s = forecast.summary[a.first]!.index;
  final c = o.index + o.segments;
  final maxIdx = c > ts.length - 1 ? ts.length - 1 : c;
  return WindyDaySlice(
    usedDays: a,
    minIndex: s,
    maxIndex: c,
    lastDay: o,
    minTs: ts.length > s ? ts[s] : windyUndef,
    maxTs: maxIdx >= 0 && maxIdx < ts.length ? ts[maxIdx] : windyUndef,
  );
}

/// Reference `q(e, t, n)` — the sliced forecast-table payload.
class WindyTablePayload {
  WindyTablePayload({
    required this.data,
    required this.dataType,
    required this.start,
    required this.end,
    required this.tsWidth,
    required this.pxWidth,
    required this.px2ts,
    required this.usedDays,
    required this.dataLength,
    required this.utcOffset,
    required this.utcOffsetMinutes,
    required this.hasWaves,
    required this.summary,
    required this.tdWidth,
  });

  final Map<String, List<dynamic>> data;
  final String? dataType;
  final Object? start;
  final Object? end;
  final num tsWidth;
  final num pxWidth;
  final num px2ts;
  final List<String> usedDays;
  final int dataLength;
  final num utcOffset;
  final int utcOffsetMinutes;
  final bool hasWaves;
  final Map<String, WindySummaryDay> summary;
  final double tdWidth;
}

WindyTablePayload windySlicePayload(
  WindyForecastData forecast,
  WindyTableOptions options,
  String dataType, {
  DateTime? now,
}) {
  final r = options.days != 0 ? options.days : 7;
  final slice = windyDaySlice(forecast, r, now: now);
  final c = slice.minIndex;
  final l = slice.maxIndex;

  final d = <String, List<dynamic>>{};
  forecast.data.forEach((key, col) {
    d[key] = col.sublist(
      math.min(c, col.length),
      math.min(l, col.length),
    );
  });

  final f = l - c;
  final ts = d['ts'] ?? const <dynamic>[];
  final p = ts.isNotEmpty ? ts[0] : null;
  final m = f > 0 && f - 1 < ts.length ? ts[f - 1] : null;
  final h = f * options.step * windyTsHour;
  final g = f * options.tdWidth;
  return WindyTablePayload(
    data: d,
    dataType: dataType,
    start: p,
    end: m,
    tsWidth: h,
    pxWidth: g,
    px2ts: g == 0 ? double.nan : h / g,
    usedDays: slice.usedDays,
    dataLength: f,
    utcOffset: forecast.celestial.tzOffset,
    utcOffsetMinutes: forecast.celestial.tzOffsetMin,
    hasWaves: forecast.header.hasWaves,
    summary: forecast.summary,
    tdWidth: options.tdWidth,
  );
}

// ── Multi-model merging (`X`, `Z`) ───────────────────────────────────────────

/// Reference `X(models)` — trims every model to the latest model start
/// timestamp and recomputes summary day index/segments.
List<WindyMultiFcst> windyTrimToLatestModel(List<WindyMultiFcst> models) {
  if (models.isEmpty) return models;
  var latestStart = 0.0;
  for (final m in models) {
    final ts = m.fcst.data['ts'];
    if (ts != null && ts.isNotEmpty) {
      final start = windyToNumber(ts[0]);
      if (!start.isNaN && start > latestStart) latestStart = start;
    }
  }
  for (final m in models) {
    final data = m.fcst.data;
    final ts = data['ts'] ?? const <dynamic>[];
    var r = 0;
    while (r < ts.length && windyToNumber(ts[r]) < latestStart) {
      r++;
    }
    for (final key in data.keys.toList()) {
      final col = data[key]!;
      if (r >= col.length) {
        col.clear();
      } else {
        col.removeRange(0, r);
      }
    }
  }
  for (final m in models) {
    final data = m.fcst.data;
    final day = data['day'] ?? const <dynamic>[];
    final summary = m.fcst.summary;
    if (summary.isNotEmpty && day.isNotEmpty) {
      final firstKey = summary.keys.first;
      final day0 = day.isNotEmpty ? day[0].toString() : '';
      if (day0.compareTo(firstKey) > 0) {
        summary.remove(firstKey);
      }
    }
    for (final entry in summary.entries) {
      final key = entry.key;
      entry.value.index = day.indexWhere((d) => d == key);
      entry.value.segments = day.where((d) => d == key).length;
    }
  }
  return models;
}

/// Reference `Z(data, models)` — merges multi-model columns into each
/// model's `fcst.data` aligned on the primary model's `ts` array, filling
/// null gaps for non-`ts`/non-`day` columns by carrying the previous value.
List<WindyMultiFcst> windyMergeModels(
  Map<String, List<dynamic>> primaryData,
  List<WindyMultiFcst> models,
) {
  final n = primaryData['ts'] ?? const <dynamic>[];
  final r = n.length;
  for (final m in models) {
    final fcst = m.fcst;
    final data = fcst.data;
    final mergedModel = fcst.header.mergedModel;
    final mergedStart = fcst.header.mergedModelStart;
    if (mergedModel != null &&
        mergedStart != null &&
        mergedModel.contains('ecmwf')) {
      for (final key in data.keys.toList()) {
        final col = data[key]!;
        if (col.length > mergedStart) {
          col.removeRange(mergedStart, col.length);
        } else {
          while (col.length < mergedStart) {
            col.add(null);
          }
        }
      }
    }
    final t = data['ts'] ?? const <dynamic>[];
    final o = <dynamic, Map<String, dynamic>>{};
    for (var idx = 0; idx < t.length; idx++) {
      final row = <String, dynamic>{};
      data.forEach((key, col) {
        if (idx < col.length) row[key] = col[idx];
      });
      o[t[idx]] = row;
    }
    for (final key in data.keys.toList()) {
      final i = List<dynamic>.filled(r, null);
      for (var idx = 0; idx < n.length; idx++) {
        final row = o[n[idx]];
        if (row != null && row.containsKey(key)) {
          i[idx] = row[key];
        }
      }
      if (key != 'ts' && key != 'day') {
        for (var e = 0; e < i.length; e++) {
          if (i[e] == null) {
            dynamic prev;
            var hasPrev = false;
            for (var k = e - 1; k >= 0; k--) {
              if (i[k] != null) {
                prev = i[k];
                hasPrev = true;
                break;
              }
            }
            var hasNext = false;
            for (var k = e + 1; k < i.length; k++) {
              if (i[k] != null) {
                hasNext = true;
                break;
              }
            }
            if (hasPrev && hasNext) i[e] = prev;
          }
        }
      }
      data[key] = i;
    }
  }
  return models;
}

/// Reference `Q(data, rows, n = 0)` — rows whose data column has at least
/// one non-null value greater than [threshold].
List<String> windyRowsWithData(
  WindyForecastData forecast,
  List<String> rows, {
  double threshold = 0,
}) {
  final out = <String>[];
  for (final ident in rows) {
    final col = forecast.data[ident];
    if (col == null) continue;
    final has = col.any((v) {
      if (v == null || identical(v, windyUndef)) return false;
      if (v is num) return !v.isNaN && v > threshold;
      if (v is String) {
        final p = double.tryParse(v);
        return p != null && p > threshold;
      }
      return false;
    });
    if (has) out.add(ident);
  }
  return out;
}

/// Reference `J(ident, rows)` — vertical offset of a row from the top of the
/// table (sum of the heights of the rows before it).
double windyRowOffset(
  String ident,
  List<String> rows, {
  bool isMobile = true,
}) {
  var n = 0.0;
  for (final r in rows) {
    if (r == ident) break;
    final def = windyRowDefFor(r, isMobile: isMobile);
    n += def.height;
  }
  return n;
}

/// Reference `Y(rows)` — total table height (sum of row heights + 28px day
/// header).
double windyRowsHeight(List<String> rows, {bool isMobile = true}) =>
    rows.fold<double>(0, (sum, r) {
      final def = windyRowDefFor(r, isMobile: isMobile);
      return sum + def.height;
    }) +
    28;

// ── Time scale helpers ───────────────────────────────────────────────────────

/// Reference `scaleLinear({domain, range})` returned as a plain function.
double Function(double) windyScaleLinear(
  double domainMin,
  double domainMax,
  double rangeMin,
  double rangeMax,
) {
  final span = domainMax - domainMin;
  return (x) => rangeMin + (x - domainMin) * (rangeMax - rangeMin) / span;
}

/// Reference `G(scale, usedDays, summary, minTs, maxTs, dayIndex)` — width
/// in px of the day cell.
double windyDayCellWidth(
  double Function(double) scale,
  List<String> usedDays,
  Map<String, WindySummaryDay> summary,
  num minTs,
  num maxTs,
  int dayIndex,
) {
  final day = summary[usedDays[dayIndex]]!;
  final ts = (day.timestamp ?? 0).toDouble();
  if (dayIndex == 0) {
    final nextDay = summary[usedDays[dayIndex + 1]]!;
    return scale((nextDay.timestamp ?? 0).toDouble()) - scale(minTs.toDouble());
  }
  return scale(ts + windyTsDay) - scale(ts);
}

/// Reference `_n(payload, timestamp)` — maps a timestamp onto the table's
/// horizontal pixel coordinate.
double windyTimestampToPx(WindyTablePayload payload, num timestamp) {
  final ts = (payload.data['ts'] ?? const <dynamic>[])
      .map(windyToNumber)
      .toList();
  if (ts.isEmpty) return 0;
  var o = -1;
  for (var i = 0; i < ts.length; i++) {
    if (timestamp < ts[i]) {
      o = i - 1;
      break;
    }
  }
  if (o < 0) return timestamp < ts[0] ? 0 : payload.pxWidth.toDouble();
  var s = o / ts.length * payload.pxWidth;
  if (o >= 0 && o < ts.length - 1) {
    final e = payload.pxWidth / payload.dataLength;
    final c = ts[o + 1] - ts[o];
    final l = c / windyTsHour;
    final u = (timestamp - ts[o]) / c;
    final d = (payload.utcOffset % l + l) % l;
    s += (u + d / l) * e;
  }
  return s.ceilToDouble();
}

/// Reference `toLocalTime(ts, tzOffsetHours)`.
({
  int hour,
  int minute,
  int day,
  int weekDay,
  String yearMonthDay,
}) windyToLocalTime(num tsMs, num tzOffsetHours) {
  final n = DateTime.fromMillisecondsSinceEpoch(
    (tsMs + tzOffsetHours * windyTsHour).toInt(),
    isUtc: true,
  );
  final y = n.year.toString().padLeft(4, '0');
  final mo = n.month.toString().padLeft(2, '0');
  final da = n.day.toString().padLeft(2, '0');
  return (
    hour: n.hour,
    minute: n.minute,
    day: n.day,
    weekDay: n.weekday % 7, // Dart: Mon=1..Sun=7 → JS: Sun=0..Sat=6
    yearMonthDay: '$y-$mo-$da',
  );
}

const List<String> windyWeekdays = [
  'SUN',
  'MON',
  'TUE',
  'WED',
  'THU',
  'FRI',
  'SAT',
];

/// Reference `xn({header, summary, data, celestial})` — extends summary days
/// up to `header.daysAvail` with fake days and pads data columns with 6-hour
/// steps copied from 24 hours earlier.
WindyForecastData windyExtendForecastDays(
  WindyForecastData forecast, {
  List<String> weekdays = windyWeekdays,
}) {
  final header = forecast.header;
  final summary = forecast.summary;
  final data = forecast.data;
  final celestial = forecast.celestial;

  final days = summary.keys.toList();
  final daysAvail = header.daysAvail;
  final o = days.length;
  if (o < 2 || daysAvail <= o) {
    // Still recompute index/segments like the reference tail.
  } else {
    final s = summary[days[1]]!;
    final c = summary[days[0]]!.timestamp ?? 0;
    final l = c + daysAvail * windyTsDay;
    final u = celestial.tzOffset;
    for (var e = o; e < daysAvail; e++) {
      final n = c + e * windyTsDay;
      final local = windyToLocalTime(n + 12 * windyTsHour, u);
      final weekday = weekdays[local.weekDay];
      final copy = Map<String, dynamic>.from(s.raw)
        ..['timestamp'] = n
        ..['date'] = local.yearMonthDay
        ..['day'] = local.day
        ..['weekday'] = weekday
        ..remove('warning')
        ..['isFake'] = true;
      summary[local.yearMonthDay] = WindySummaryDay(copy);
    }
    const d = 6 * windyTsHour;
    final cols = data.keys
        .where((k) => k != 'ts' && k != 'hour' && k != 'day')
        .toList();
    final ts = data['ts'] ??= <dynamic>[];
    final hour = data['hour'] ??= <dynamic>[];
    final day = data['day'] ??= <dynamic>[];
    var p = (ts.isNotEmpty ? windyToNumber(ts.last) : 0) + d;
    while (p < l) {
      final local = windyToLocalTime(p, u);
      ts.add(p.toInt());
      hour.add(local.hour);
      day.add(local.yearMonthDay);
      final r = p - windyTsDay;
      final idx = ts.indexWhere((t) => windyToNumber(t) == r);
      for (final col in cols) {
        final arr = data[col]!;
        final t = idx >= 0 && idx < arr.length ? arr[idx] : null;
        arr.add(t);
      }
      p += d;
    }
  }
  final day = data['day'] ?? const <dynamic>[];
  for (final entry in summary.entries) {
    final n = entry.value;
    final r = n.date;
    n.index = day.indexWhere((d) => d == r);
    n.segments = day.where((d) => d == r).length;
  }
  return forecast;
}

/// Reference `Ut(data, pollenProductKeys, threshold)` — pollen rows that
/// have data above the threshold (`Object.keys(pollenProducts)`).
List<String> windyPollenRows(
  WindyForecastData forecast, {
  List<String>? pollenKeys,
  double threshold = 1.5,
}) {
  final keys = pollenKeys ?? windyPollenProducts.keys.toList();
  return windyRowsWithData(forecast, keys, threshold: threshold);
}

// ── Forecast-fragment helpers ────────────────────────────────────────────────

/// Cap-alert severity ranks (`_shared-cap-utils.js` `{A:0,M:1,S:2,E:3}`).
const Map<String, int> windyCapSeverityRank = {'A': 0, 'M': 1, 'S': 2, 'E': 3};

/// Map colour per cap-alert severity.
const Map<String, String> windyCapSeverityColor = {
  'A': 'rgb(128, 128, 128)',
  'M': 'rgb(179, 179, 0)',
  'S': 'rgb(193, 125, 0)',
  'E': 'rgb(165, 0, 0)',
};

const String windyCapDefaultColor = 'rgb(151, 180, 185)';

// ── Forecast fragment daily strip (`_shared-forecast-fragment.js`) ──────────

/// A single day entry of the compact daily forecast strip. The reference
/// copies every summary field and adds the layout fields below.
class WindyFragmentDay {
  WindyFragmentDay({
    required this.raw,
    required this.dayWidth,
    required this.iconWidth,
    required this.iconStr,
    required this.left,
    required this.compact,
    required this.displayMinTemp,
    this.keepRightBorder = false,
  });

  final Map<String, dynamic> raw;
  final double dayWidth;
  final double iconWidth;
  final String iconStr;
  final double left;
  final bool compact;
  final bool displayMinTemp;
  bool keepRightBorder;
}

/// Reference forecast-fragment day layout computation:
/// `usedDays.map((t, n) => { dayWidth: G(...), iconWidth, iconStr, left,
/// compact, displayMinTemp })` plus the `keepRightBorder` fix-up for the
/// first day when it is narrow and the second day is wide.
List<WindyFragmentDay> windyFragmentDays(
  WindyForecastData forecast, {
  int days = 7,
  required double width,
  double iconSize = 27,
  DateTime? now,
}) {
  final slice = windyDaySlice(forecast, days, now: now);
  final summary = forecast.summary;
  final minTs = windyToNumber(slice.minTs);
  final maxTs = windyToNumber(slice.maxTs);
  final scale = windyScaleLinear(minTs, maxTs, 0, width);
  final result = <WindyFragmentDay>[];
  for (var n = 0; n < slice.usedDays.length; n++) {
    final key = slice.usedDays[n];
    final day = summary[key]!;
    final dayWidth = windyDayCellWidth(
      scale,
      slice.usedDays,
      summary,
      minTs,
      maxTs,
      n,
    );
    final icon = day.raw['icon'];
    final warning = day.raw['warning'];
    final iconStr =
        '$icon${warning != null && RegExp(r'^[SE]').hasMatch(warning.toString()) ? '_alert' : ''}';
    final iconWidth = dayWidth < 30
        ? 15.0
        : dayWidth < 50
        ? 20.0
        : iconSize;
    final ts = windyToNumber(day.raw['timestamp']);
    result.add(
      WindyFragmentDay(
        raw: Map<String, dynamic>.from(day.raw),
        dayWidth: dayWidth,
        iconWidth: iconWidth,
        iconStr: iconStr,
        left: math.max(scale(ts), 0),
        compact: dayWidth < 50,
        displayMinTemp: dayWidth >= 60,
      ),
    );
  }
  if (result.length > 1 &&
      result[0].dayWidth < 50 &&
      result[1].dayWidth >= 50) {
    result[0].keepRightBorder = true;
  }
  return result;
}

/// Rain icon shown on the wind slider at a timestamp: snow icon `` when
/// snow and mm > 0.1, rain icon `` when no snow and mm > 0.5, otherwise
/// null.
String? windyFragmentRainIcon(Object? snow, Object? mm) {
  final n = windyToNumber(mm);
  if (_jsNonZero(snow) && n > 0.1) return '\uE000';
  if (!_jsNonZero(snow) && n > 0.5) return '\uE006';
  return null;
}

bool _jsNonZero(Object? v) {
  if (v == null) return false;
  if (v is num) return !v.isNaN && v != 0;
  if (v is bool) return v;
  return true;
}

class WindyFragmentRainIcon {
  const WindyFragmentRainIcon({required this.left, required this.icon});
  final String left;
  final String icon;
}

class WindyFragmentSlider {
  WindyFragmentSlider({
    required this.gradient,
    required this.rainIcons,
    required this.smallRainIcons,
    required this.alertsGradient,
  });

  final String gradient;
  final List<WindyFragmentRainIcon> rainIcons;
  final bool smallRainIcons;
  final String? alertsGradient;
}

/// Reference forecast-fragment slider/rain/alerts computation:
/// wind-color gradient from `minIndex..maxIndex`, per-timestamp rain icons
/// (suppressed when the width per day is below 20px), triggered-timestamp
/// overlay gradient, and CAP alerts gradient.
WindyFragmentSlider windyFragmentSlider(
  WindyForecastData forecast, {
  int days = 7,
  required double width,
  bool displayRain = true,
  List<dynamic>? triggeredTimestamps,
  String triggeredTimestampsColor = 'rgb(157, 3, 0)',
  List<Map<String, dynamic>>? capAlerts,
  DateTime? now,
}) {
  final slice = windyDaySlice(forecast, days, now: now);
  final dayCount = slice.usedDays.length;
  final smallRainIcons = dayCount > 0 && width / dayCount < 20;
  final minTs = windyToNumber(slice.minTs);
  final maxTs = windyToNumber(slice.maxTs);
  final scale = windyScaleLinear(minTs, maxTs, 0, width);
  final ts = forecast.data['ts'] ?? const <dynamic>[];
  final wind = forecast.data['wind'] ?? const <dynamic>[];
  final snow = forecast.data['snow'] ?? const <dynamic>[];
  final mm = forecast.data['mm'] ?? const <dynamic>[];
  final windColor = windyDetailColors['windDetail']!;
  final triggered = triggeredTimestamps?.map(windyToNumber).toSet();

  final windStops = <String>[];
  final rainIcons = <WindyFragmentRainIcon>[];
  final triggeredStops = <String>[];
  for (var e = slice.minIndex; e <= slice.maxIndex; e++) {
    if (e < 0 || e >= ts.length) continue;
    final px = scale(windyToNumber(ts[e]));
    if (px.isNaN) continue;
    final pos = '${windyNumStr(px)}px';
    windStops.add('${windColor.color(windyToNumber(wind[e]))} $pos');
    if (displayRain && !smallRainIcons) {
      final icon = windyFragmentRainIcon(
        e < snow.length ? snow[e] : null,
        e < mm.length ? mm[e] : null,
      );
      if (icon != null) rainIcons.add(WindyFragmentRainIcon(left: pos, icon: icon));
    }
    if (triggered != null) {
      triggeredStops.add(
        triggered.contains(windyToNumber(ts[e]))
            ? '$triggeredTimestampsColor $pos'
            : 'rgba(0,0,0,0) $pos',
      );
    }
  }
  final gradient =
      'linear-gradient(to right, ${windStops.join(', ')} )';
  String? alertsGradient;
  if (capAlerts != null && capAlerts.isNotEmpty) {
    alertsGradient = windyCapAlertsGradient(capAlerts, scale, ts);
  } else if (triggeredStops.isNotEmpty) {
    alertsGradient =
        'linear-gradient(to right, ${triggeredStops.join(', ')})';
  }
  return WindyFragmentSlider(
    gradient: gradient,
    rainIcons: rainIcons,
    smallRainIcons: smallRainIcons,
    alertsGradient: alertsGradient,
  );
}

/// Reference `K(alerts, scale, ts)` — CSS linear-gradient for the alerts
/// line under the daily strip.
String? windyCapAlertsGradient(
  List<Map<String, dynamic>> alerts,
  double Function(double) scale,
  List<dynamic> ts,
) {
  if (alerts.isEmpty) return null;
  final sorted = [...alerts]..sort((a, b) {
    final sa = windyCapSeverityRank[a['severity']] ?? -1;
    final sb = windyCapSeverityRank[b['severity']] ?? -1;
    return sb.compareTo(sa);
  });
  final withColor = [
    for (final a in sorted)
      {
        ...a,
        'color': windyCapSeverityColor[a['severity']] ?? windyCapDefaultColor,
      },
  ];
  final stops = ts.map((e) {
    final px = '${windyNumStr(scale(windyToNumber(e)))}px';
    final alert = withColor.cast<Map<String, dynamic>>().firstWhereOrNullHelper((a) {
      final start = windyToNumber(a['start']);
      final end = windyToNumber(a['end']);
      final t = windyToNumber(e);
      return start <= t && end >= t;
    });
    return alert == null
        ? 'rgba(0,0,0,0) $px'
        : '${alert['color']} $px';
  }).join(', ');
  return 'linear-gradient(to right, $stops)';
}

extension<T> on List<T> {
  T? firstWhereOrNullHelper(bool Function(T) test) {
    for (final e in this) {
      if (test(e)) return e;
    }
    return null;
  }
}
