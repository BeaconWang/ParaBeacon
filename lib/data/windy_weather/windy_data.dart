import 'dart:math' as math;

/// Windy point-forecast payload model and pure helpers.
///
/// The reference Windy app consumes column-oriented forecast JSON of the
/// shape produced by `/forecast/point/{model}/v2.9/{lat}/{lon}`:
///
/// ```json
/// {
///   "header": { "daysAvail": 10, "hasWaves": false, ... },
///   "summary": { "2026-12-16": { "timestamp": 1797... , "day": 16, ... } },
///   "data": { "ts": [...], "hour": [...], "temp": [...], ... },
///   "celestial": { "TZoffset": 1, "TZoffsetMin": 0, "atSea": 0 }
/// }
/// ```
///
/// This file keeps the exact column names and mutability semantics used by
/// the reference JS (columns can be sliced, spliced and merged in place).

class WindyHeader {
  WindyHeader({
    required this.daysAvail,
    this.hasWaves = false,
    this.sst,
    this.merged = false,
    this.mergedModel,
    this.mergedModelStart,
    this.mergedModelStartTs,
    this.mergedModelName,
    Map<String, dynamic>? raw,
  }) : raw = raw ?? <String, dynamic>{};

  factory WindyHeader.fromJson(Map<String, dynamic> j) {
    final daysAvail = _asInt(j['daysAvail']) ?? 0;
    final mergedModel = j['mergedModel']?.toString();
    final mergedModelStart = _asInt(j['mergedModelStart']);
    return WindyHeader(
      daysAvail: daysAvail,
      hasWaves: j['hasWaves'] == true,
      sst: _asDouble(j['sst']),
      merged: j['merged'] == true,
      mergedModel: mergedModel,
      mergedModelStart: mergedModelStart,
      mergedModelStartTs:
          _asInt(j['mergedModelStartTs']) ??
          _asInt(j['mergedModelStart']) ??
          mergedModelStart,
      mergedModelName:
          j['mergedModelName']?.toString() ?? mergedModel,
      raw: Map<String, dynamic>.from(j),
    );
  }

  final int daysAvail;
  final bool hasWaves;
  final double? sst;

  /// Reference rendering-utils header fields (`n.merged`,
  /// `n.mergedModelStartTs`, `n.mergedModelName`).
  final bool merged;
  final String? mergedModel;
  final int? mergedModelStart;
  final int? mergedModelStartTs;
  final String? mergedModelName;

  final Map<String, dynamic> raw;

  Map<String, dynamic> toJson() => Map<String, dynamic>.from(raw)
    ..['daysAvail'] = daysAvail
    ..['hasWaves'] = hasWaves;

  WindyHeader copy() => WindyHeader(
    daysAvail: daysAvail,
    hasWaves: hasWaves,
    sst: sst,
    merged: merged,
    mergedModel: mergedModel,
    mergedModelStart: mergedModelStart,
    mergedModelStartTs: mergedModelStartTs,
    mergedModelName: mergedModelName,
    raw: Map<String, dynamic>.from(raw),
  );
}

/// One summary day entry (`summary[date]`). Keeps the raw JSON fields plus
/// the mutable `index`/`segments` metadata that the reference recomputes.
class WindySummaryDay {
  WindySummaryDay(Map<String, dynamic> raw)
    : raw = Map<String, dynamic>.from(raw),
      index = _asInt(raw['index']) ?? 0,
      segments = _asInt(raw['segments']) ?? 0;

  final Map<String, dynamic> raw;
  int index;
  int segments;

  dynamic operator [](String key) => raw[key];

  int? get timestamp => _asInt(raw['timestamp']);
  String? get date => raw['date']?.toString();
  String? get day => raw['day']?.toString();
  String? get weekday => raw['weekday']?.toString();
  String? get icon => raw['icon']?.toString();
  String? get warning => raw['warning']?.toString();
  num? get tempMax => _asNum(raw['tempMax']);
  num? get tempMin => _asNum(raw['tempMin']);
  num? get wind => _asNum(raw['wind']);
  bool get isFake => raw['isFake'] == true;

  WindySummaryDay copy() => WindySummaryDay(raw)..index = index
    ..segments = segments;
}

class WindyCelestial {
  WindyCelestial({
    this.tzOffset = 0,
    this.tzOffsetMin = 0,
    this.atSea,
    Map<String, dynamic>? raw,
  }) : raw = raw ?? <String, dynamic>{};

  factory WindyCelestial.fromJson(Map<String, dynamic> j) => WindyCelestial(
    tzOffset: _asNum(j['TZoffset']) ?? 0,
    tzOffsetMin: _asInt(j['TZoffsetMin']) ?? 0,
    atSea: _asInt(j['atSea']) ?? _asNum(j['atSea'])?.toInt(),
    raw: Map<String, dynamic>.from(j),
  );

  /// Local timezone offset in hours (`celestial.TZoffset`).
  final num tzOffset;

  /// Local timezone offset in minutes (`celestial.TZoffsetMin`).
  final int tzOffsetMin;

  /// 1 when the location is on the sea (tide/wave locations).
  final int? atSea;

  final Map<String, dynamic> raw;

  WindyCelestial copy() => WindyCelestial(
    tzOffset: tzOffset,
    tzOffsetMin: tzOffsetMin,
    atSea: atSea,
    raw: Map<String, dynamic>.from(raw),
  );
}

/// Column-oriented forecast data with the exact Windy column names.
class WindyForecastData {
  WindyForecastData({
    required this.header,
    required this.summary,
    required this.data,
    required this.celestial,
    this.type,
    this.raw,
  });

  factory WindyForecastData.fromJson(
    Map<String, dynamic> j, {
    String? type,
  }) {
    final headerJson = _asMap(j['header']);
    final summaryJson = _asMap(j['summary']);
    final dataJson = _asMap(j['data']);
    final celestialJson = _asMap(j['celestial']);

    final summary = <String, WindySummaryDay>{};
    summaryJson.forEach((k, v) {
      if (v is Map) {
        summary[k] = WindySummaryDay(v.cast<String, dynamic>());
      }
    });

    final data = <String, List<dynamic>>{};
    dataJson.forEach((k, v) {
      if (v is List) {
        data[k] = List<dynamic>.from(v);
      }
    });

    return WindyForecastData(
      header: WindyHeader.fromJson(headerJson),
      summary: summary,
      data: data,
      celestial: WindyCelestial.fromJson(celestialJson),
      type: type ?? j['type']?.toString(),
      raw: Map<String, dynamic>.from(j),
    );
  }

  WindyHeader header;
  Map<String, WindySummaryDay> summary;
  Map<String, List<dynamic>> data;
  WindyCelestial celestial;

  /// `airq` for air-quality responses, `forecast` otherwise.
  String? type;

  Map<String, dynamic>? raw;

  List<dynamic>? operator [](String column) => data[column];

  List<dynamic> column(String name) => data[name] ?? const [];

  int get length => data['ts']?.length ?? 0;

  bool hasColumn(String name) => data.containsKey(name);

  /// Reference `'gust' in data`.
  bool get hasGust => data.containsKey('gust');

  Map<String, dynamic> toJson() {
    final out = <String, dynamic>{};
    if (raw != null) out.addAll(raw!);
    out['header'] = header.toJson();
    out['summary'] = {
      for (final e in summary.entries) e.key: Map<String, dynamic>.from(e.value.raw)
        ..['index'] = e.value.index
        ..['segments'] = e.value.segments,
    };
    out['data'] = {
      for (final e in data.entries) e.key: List<dynamic>.from(e.value),
    };
    out['celestial'] = Map<String, dynamic>.from(celestial.raw);
    if (type != null) out['type'] = type;
    return out;
  }

  /// Deep copy so the reference's in-place transforms (`xt`, `X`, `Z`)
  /// never mutate the cached raw payload.
  WindyForecastData copy() {
    final out = WindyForecastData(
      header: header.copy(),
      summary: {for (final e in summary.entries) e.key: e.value.copy()},
      data: {
        for (final e in data.entries) e.key: List<dynamic>.from(e.value),
      },
      celestial: celestial.copy(),
      type: type,
      raw: raw == null ? null : Map<String, dynamic>.from(raw!),
    );
    return out;
  }
}

/// One model entry in a multi-model load (`{model, fcst}`).
class WindyMultiFcst {
  const WindyMultiFcst({required this.model, required this.fcst});

  final String model;
  final WindyForecastData fcst;
}

// ── JSON coercion helpers ────────────────────────────────────────────────────

Map<String, dynamic> _asMap(Object? v) {
  if (v is Map<String, dynamic>) return v;
  if (v is Map) return v.cast<String, dynamic>();
  return <String, dynamic>{};
}

int? _asInt(Object? v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? double.tryParse(v)?.toInt();
  return null;
}

double? _asDouble(Object? v) => _asNum(v)?.toDouble();

num? _asNum(Object? v) {
  if (v is num) return v;
  if (v is String) return num.tryParse(v);
  return null;
}

/// Sentinel mirroring JS `undefined` for missing array entries/fields.
class WindyUndef {
  const WindyUndef();
  @override
  String toString() => 'undefined';
}

const WindyUndef windyUndef = WindyUndef();

/// JS `Number(v)` for table cell values.
double windyToNumber(Object? v) {
  if (identical(v, windyUndef)) return double.nan;
  if (v is num) return v.toDouble();
  if (v is String) {
    final t = v.trim();
    if (t.isEmpty) return 0;
    return double.tryParse(t) ?? double.nan;
  }
  if (v == null) return 0;
  return double.nan;
}

/// JS `isNaN(t)` check replicated for null/string/num cell values.
bool windyIsNaN(Object? v) {
  if (v == null || identical(v, windyUndef)) return false;
  if (v is num) return v.isNaN;
  if (v is String) {
    final t = v.trim();
    if (t.isEmpty) return false;
    final parsed = double.tryParse(t);
    return parsed == null || parsed.isNaN;
  }
  return double.tryParse(v.toString())?.isNaN ?? true;
}

/// JS `Math.round` for doubles (rounds half toward +∞, unlike Dart's
/// `round()` which rounds half away from zero).
int windyJsRound(num v) {
  if (v.isNaN || v.isInfinite) return v.toInt();
  return (v + 0.5).floor();
}

/// JS number→string formatting used inside cell templates (`${t}`).
String windyNumStr(num v) {
  if (v.isNaN) return 'NaN';
  if (v.isInfinite) return v.isNegative ? '-Infinity' : 'Infinity';
  if (v == v.truncateToDouble()) {
    // Avoid `-0`.
    if (v == 0) return '0';
    return v.truncate().toString();
  }
  return v.toString();
}

/// JS `Math.floor`.
int windyJsFloor(num v) => v.floor();

/// Reference `pad(e, t = 2)` from `@windyCore` utils.
String windyPad(Object? e, [int t = 2]) {
  var n = e.toString();
  while (n.length < t) {
    n = '0$n';
  }
  return n;
}

/// Degree formatting helper used by the temperature rows.
String windyFmtTemp(num v) => '${windyNumStr(v)}°';

/// Exposed for tests/callers that need decimal rounding.
double windyRoundTo(double v, int digits) {
  final p = math.pow(10, digits).toDouble();
  return (v * p).roundToDouble() / p;
}
