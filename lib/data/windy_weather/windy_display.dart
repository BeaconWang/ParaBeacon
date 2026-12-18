import 'windy_models.dart';

/// Windy forecast display/table definitions — ported from the reference
/// `_shared-forecast-table.js` (row sets `Y`/`Ct`/`X`/`wt`, model → display
/// map `Z`, display switch `Et`, product/display resolution `Gt.set`) and
/// `_shared-weather-rendering-utils.js` (row catalog `B`).

// ── Display types ────────────────────────────────────────────────────────────

const String windyDisplayTable = 'table';
const String windyDisplayAirq = 'airq';
const String windyDisplayWaves = 'waves';
const String windyDisplayWind = 'wind';
const String windyDisplayMeteogram = 'meteogram';
const String windyDisplayAirgram = 'airgram';

/// All display types in the reference display switch order (`Et`).
const List<String> windyDisplays = [
  windyDisplayTable,
  windyDisplayAirq,
  windyDisplayWaves,
  windyDisplayWind,
  windyDisplayMeteogram,
  windyDisplayAirgram,
];

/// Display switch entry: `type` + translation key (`text`/`textLong`).
class WindyDisplayOption {
  const WindyDisplayOption(this.type, this.text, {this.textLong});
  final String type;
  final String text;
  final String? textLong;
}

const List<WindyDisplayOption> windyDisplayOptions = [
  WindyDisplayOption(windyDisplayTable, 'ND_DISPLAY_BASIC'),
  WindyDisplayOption(
    windyDisplayAirq,
    'POLLEN_AIRQ',
    textLong: 'POLLEN_AIRQ_LONG',
  ),
  WindyDisplayOption(
    windyDisplayWaves,
    'WAVESTIDES',
    textLong: 'WAVESTIDES_LONG',
  ),
  WindyDisplayOption(windyDisplayWind, 'WIND'),
  WindyDisplayOption(windyDisplayMeteogram, 'Meteogram'),
  WindyDisplayOption(windyDisplayAirgram, 'Airgram'),
];

// ── Row identifiers ──────────────────────────────────────────────────────────

const String rowHour = 'hour';
const String rowHourNoSeparator = 'hourNoSeparator';
const String rowHourZulu = 'hourZulu';
const String rowIcon = 'icon';
const String rowIconSmall = 'iconSmall';
const String rowTemp = 'temp';
const String rowTempCombined = 'tempCombined';
const String rowPressure = 'pressure';
const String rowAirTemp = 'airTemp';
const String rowWind = 'wind';
const String rowWindCombined = 'windCombined';
const String rowWindAndDirection = 'windAndDirection';
const String rowGust = 'gust';
const String rowWindDir = 'windDir';
const String rowRain = 'rain';
const String rowRainClouds = 'rainClouds';
const String rowCbase = 'cbase';
const String rowWaves = 'waves';
const String rowSwell1 = 'swell1';
const String rowWavePower = 'wavePower';
const String rowSwell1Period = 'swell1Period';
const String rowTides = 'tides';
const String rowCapAlerts = 'capAlerts';
const String rowMyAlerts = 'myAlerts';
const String rowAqiIcons = 'aqiIcons';
const String rowAqi = 'aqi';
const String rowPm2p5 = 'pm2p5';
const String rowPm10 = 'pm10';
const String rowDust = 'dust';
const String rowCosc = 'cosc';
const String rowNo2 = 'no2';
const String rowSo2 = 'so2';

const String rowModelAndWindPrefix = 'modelAndWind/';

// ── Base row sets (`Y`, `Ct`, `X`, `wt`) ─────────────────────────────────────

const Map<String, List<String>> _windyDisplayY = {
  windyDisplayTable: [
    rowHour,
    rowIcon,
    rowTemp,
    rowRain,
    rowWind,
    rowGust,
    rowWindDir,
  ],
  windyDisplayWind: [rowHour],
  windyDisplayMeteogram: [
    rowHour,
    rowIconSmall,
    rowTempCombined,
    rowWindCombined,
    rowPressure,
    rowRainClouds,
  ],
  windyDisplayAirgram: [rowHour, rowAirTemp, rowPressure, rowRainClouds],
};

/// `Ct` = `Y` with the extended (`cbase`) meteogram row set.
const Map<String, List<String>> _windyDisplayCt = {
  windyDisplayTable: [
    rowHour,
    rowIcon,
    rowTemp,
    rowRain,
    rowWind,
    rowGust,
    rowWindDir,
  ],
  windyDisplayWind: [rowHour],
  windyDisplayMeteogram: [
    rowHour,
    rowIconSmall,
    rowTempCombined,
    rowWindCombined,
    rowPressure,
    rowRainClouds,
    rowCbase,
  ],
  windyDisplayAirgram: [rowHour, rowAirTemp, rowPressure, rowRainClouds],
};

const List<String> _windyDisplayWavesX = [
  rowHour,
  rowIconSmall,
  rowTemp,
  rowWindCombined,
  rowWaves,
  rowSwell1,
  rowSwell1Period,
  rowWavePower,
  rowTides,
];

const List<String> _windyDisplayAirqWt = [
  rowHourNoSeparator,
  rowAqiIcons,
  rowAqi,
  rowPm2p5,
  rowPm10,
  rowDust,
  rowCosc,
  rowNo2,
  rowSo2,
];

Map<String, List<String>> _copyDisplayMap(Map<String, List<String>> m) => {
  for (final e in m.entries) e.key: List<String>.of(e.value),
};

/// Model → display → rows map (`Z` in the reference).
final Map<String, Map<String, List<String>>> windyModelDisplays = {
  'ecmwf': _copyDisplayMap(_windyDisplayCt),
  'ecmwfWaves': {windyDisplayWaves: List.of(_windyDisplayWavesX)},
  'iconEu': _copyDisplayMap(_windyDisplayCt),
  'iconD2': _copyDisplayMap(_windyDisplayCt),
  'icon': _copyDisplayMap(_windyDisplayY),
  'iconEuWaves': {windyDisplayWaves: List.of(_windyDisplayWavesX)},
  'gfs': _copyDisplayMap(_windyDisplayY),
  'gfsWaves': {windyDisplayWaves: List.of(_windyDisplayWavesX)},
  'namConus': _copyDisplayMap(_windyDisplayY),
  'namAlaska': _copyDisplayMap(_windyDisplayY),
  'namHawaii': _copyDisplayMap(_windyDisplayY),
  'mblue': _copyDisplayMap(_windyDisplayY),
  'arome': {
    windyDisplayTable: List.of(_windyDisplayY[windyDisplayTable]!),
    windyDisplayWind: List.of(_windyDisplayY[windyDisplayWind]!),
  },
  'aromeAntilles': _copyDisplayMap(_windyDisplayY),
  'aromeFrance': _copyDisplayMap(_windyDisplayY),
  'aromeReunion': _copyDisplayMap(_windyDisplayY),
  'canHrdps': _copyDisplayMap(_windyDisplayY),
  'canRdwpsWaves': {windyDisplayWaves: List.of(_windyDisplayWavesX)},
  'czeAladin': _copyDisplayMap(_windyDisplayY),
  'hrrrConus': _copyDisplayMap(_windyDisplayY),
  'hrrrAlaska': _copyDisplayMap(_windyDisplayY),
  'bomAccess': _copyDisplayMap(_windyDisplayY),
  'bomAccessAd': _copyDisplayMap(_windyDisplayY),
  'bomAccessBn': _copyDisplayMap(_windyDisplayY),
  'bomAccessDn': _copyDisplayMap(_windyDisplayY),
  'bomAccessNq': _copyDisplayMap(_windyDisplayY),
  'bomAccessPh': _copyDisplayMap(_windyDisplayY),
  'bomAccessSy': _copyDisplayMap(_windyDisplayY),
  'bomAccessVt': _copyDisplayMap(_windyDisplayY),
  'drought': _copyDisplayMap(_windyDisplayY),
  'fireDanger': _copyDisplayMap(_windyDisplayY),
  'ukv': _copyDisplayMap(_windyDisplayY),
  'jmaMsm': _copyDisplayMap(_windyDisplayY),
  'jmaCwmWaves': {windyDisplayWaves: List.of(_windyDisplayWavesX)},
  'cams': {windyDisplayAirq: List.of(_windyDisplayAirqWt)},
  'camsEu': {windyDisplayAirq: List.of(_windyDisplayAirqWt)},
};

/// Reference `fn(product, display)`.
bool windyIsDisplaySupported(String product, String display) {
  final m = windyModelDisplays[product];
  return m != null && m.containsKey(display);
}

/// Reference `pn(product, display)`: the supported row list, or the ECMWF
/// table rows as fallback.
List<String> windyRowsFor(String product, String display) {
  final m = windyModelDisplays[product];
  if (m != null && m.containsKey(display)) return List.of(m[display]!);
  final fallback = windyModelDisplays['ecmwf']![windyDisplayTable]!;
  return List.of(fallback);
}

/// Result of resolving a display/product switch (see [windyResolveDisplayChange]).
class WindyDisplayState {
  const WindyDisplayState(this.product, this.display);
  final String product;
  final String display;

  @override
  bool operator ==(Object other) =>
      other is WindyDisplayState &&
      other.product == product &&
      other.display == display;

  @override
  int get hashCode => Object.hash(product, display);
}

/// Reference `Gt.set(display)` — resolving a display switch:
///  * `waves` → product = current product's preferred wave product,
///  * `airq` → product = `cams`,
///  * otherwise: if the current product is a wave or air-quality product,
///    switch back to its preferred air product; else when the current
///    product does not support the requested display, fall back to `ecmwf`.
///  * If the resulting product/display pair is still invalid, fall back to a
///    product that supports `table` (`ecmwf`) and display `table`.
WindyDisplayState windyResolveDisplayChange(
  String currentProduct,
  String requestedDisplay,
) {
  var product = currentProduct;
  switch (requestedDisplay) {
    case windyDisplayWaves:
      product = windyModelOf(currentProduct).preferredWaveProduct;
      break;
    case windyDisplayAirq:
      product = 'cams';
      break;
    default:
      final n = windyModelDisplays[product];
      if (windyWaveProducts.contains(product) ||
          windyAirQualityProducts.contains(product)) {
        product = windyModelOf(product).preferredAirProduct;
      } else if (!(n != null && n.containsKey(requestedDisplay))) {
        product = 'ecmwf';
      }
  }
  if (windyIsDisplaySupported(product, requestedDisplay)) {
    return WindyDisplayState(product, requestedDisplay);
  }
  if (!windyIsDisplaySupported(product, windyDisplayTable)) {
    product = 'ecmwf';
  }
  return WindyDisplayState(product, windyDisplayTable);
}

/// Reference location-change product reconciliation (`_` in `detail.js`):
/// keep [currentProduct] when available at the new location, otherwise use
/// its same-group sibling, otherwise `ecmwf`.
String windyReconcileProductForLocation(
  String currentProduct,
  List<String> availProducts,
) {
  if (availProducts.contains(currentProduct)) return currentProduct;
  return windyBestModelFromSameGroup(currentProduct, availProducts) ?? 'ecmwf';
}

// ── Row definitions (`B` in _shared-weather-rendering-utils.js) ─────────────

/// Static metadata of one forecast-table row.
class WindyRowDef {
  const WindyRowDef({
    required this.ident,
    required this.height,
    this.propName,
    this.metric,
    this.colors,
    this.legendName,
    this.legendIcon,
    this.legendMetricText,
    this.classIdent,
    this.acceptNullValues = false,
    this.displayLegend = true,
    this.displayDaySeparator = true,
    this.maxDivHeight,
    this.isModelAndWind = false,
    this.modelId,
    this.modelName,
    this.isRainClouds = false,
    this.isCbase = false,
    this.isWaveRow = false,
    this.isAirqRow = false,
    this.legendNameMinified,
    this.yieldRendering2SvelteParent = false,
    this.model,
  });

  final String ident;
  final double height;
  final String? propName;
  final String? metric;
  final String? colors;
  final String? legendName;
  final String? legendIcon;
  final String? legendMetricText;
  final String? classIdent;
  final bool acceptNullValues;
  final bool displayLegend;
  final bool displayDaySeparator;
  final double? maxDivHeight;
  final bool isModelAndWind;
  final String? modelId;
  final String? modelName;
  final bool isRainClouds;
  final bool isCbase;
  final bool isWaveRow;
  final bool isAirqRow;
  final String? legendNameMinified;

  /// Reference `yieldRendering2SvelteParent`: the table leaves these rows
  /// to the custom Svelte row renderer (tides, alerts, aqiIcons,
  /// `modelAndWind/*`).
  final bool yieldRendering2SvelteParent;

  /// Model ident for `modelAndWind/<model>` rows.
  final String? model;

  String get resolvedPropName => propName ?? ident;
  String get resolvedMetric => metric ?? ident;
  String get resolvedClassIdent => classIdent ?? ident;
}

/// Mobile height of the meteogram/airgram graph area (reference `isMobile`).
const double windyMobileGraphHeight = 300;
const double windyDesktopGraphHeight = 350;

/// Builds the row definition for a row identifier, including the derived
/// `modelAndWind/<model>` rows.
WindyRowDef windyRowDefFor(String ident, {bool isMobile = true}) {
  final base = _windyBaseRowDefs[ident];
  if (base != null) {
    if (ident == rowAirTemp && isMobile != true) {
      return WindyRowDef(
        ident: base.ident,
        height: windyDesktopGraphHeight,
        propName: base.propName,
        metric: base.metric,
        colors: base.colors,
        legendName: base.legendName,
        legendIcon: base.legendIcon,
        legendMetricText: base.legendMetricText,
        classIdent: base.classIdent,
        acceptNullValues: base.acceptNullValues,
        displayLegend: base.displayLegend,
        displayDaySeparator: base.displayDaySeparator,
        maxDivHeight: base.maxDivHeight,
        isRainClouds: base.isRainClouds,
        isCbase: base.isCbase,
        isWaveRow: base.isWaveRow,
        isAirqRow: base.isAirqRow,
        legendNameMinified: base.legendNameMinified,
        yieldRendering2SvelteParent: base.yieldRendering2SvelteParent,
        model: base.model,
      );
    }
    return base;
  }
  if (ident.startsWith(rowModelAndWindPrefix)) {
    final modelId = ident.substring(rowModelAndWindPrefix.length);
    final info = windyModels[modelId];
    final res = info?.modelResolution;
    final legendName =
        '${info?.modelName ?? modelId}${res == null ? '' : '&nbsp;${_formatResolution(res)}km'}';
    return WindyRowDef(
      ident: ident,
      height: 30,
      propName: 'wind',
      metric: 'wind',
      colors: 'windDetail',
      classIdent: 'windCombined',
      legendName: legendName,
      isModelAndWind: true,
      yieldRendering2SvelteParent: true,
      model: modelId,
      modelId: modelId,
      modelName: info?.modelName ?? modelId,
    );
  }
  final pollen = windyPollenProducts[ident];
  if (pollen != null) {
    return WindyRowDef(
      ident: ident,
      height: 16,
      metric: 'pollen',
      colors: 'pollenDetail',
      legendName: pollen[0],
      legendNameMinified: pollen[1],
      classIdent: 'airq',
      isAirqRow: true,
    );
  }
  // Unknown row: render nothing, zero height (defensive).
  return WindyRowDef(ident: ident, height: 0);
}

String _formatResolution(double res) =>
    res == res.roundToDouble() ? res.round().toString() : res.toString();

const Map<String, WindyRowDef> _windyBaseRowDefs = {
  rowHour: WindyRowDef(
    ident: rowHour,
    height: 23,
    legendName: 'D_HOURS',
    legendIcon: '',
    classIdent: 'hour',
    propName: 'hour',
  ),
  rowHourNoSeparator: WindyRowDef(
    ident: rowHourNoSeparator,
    height: 23,
    legendName: 'D_HOURS',
    legendIcon: '',
    classIdent: 'hour',
    propName: 'hour',
    displayDaySeparator: false,
  ),
  rowHourZulu: WindyRowDef(
    ident: rowHourZulu,
    height: 18,
    propName: 'ts',
  ),
  rowIcon: WindyRowDef(
    ident: rowIcon,
    height: 30,
    propName: 'icon',
    displayLegend: false,
  ),
  rowIconSmall: WindyRowDef(
    ident: rowIconSmall,
    height: 20,
    propName: 'icon',
    displayLegend: false,
  ),
  rowTemp: WindyRowDef(
    ident: rowTemp,
    height: 22,
    legendName: 'TEMP',
    metric: 'temp',
  ),
  rowTempCombined: WindyRowDef(
    ident: rowTempCombined,
    height: 32,
    propName: 'temp',
    metric: 'temp',
    legendName: 'TEMP<br>DEW_POINT',
  ),
  rowPressure: WindyRowDef(
    ident: rowPressure,
    height: 20,
    legendName: 'PRESS',
    metric: 'pressure',
  ),
  rowAirTemp: WindyRowDef(
    ident: rowAirTemp,
    height: windyMobileGraphHeight,
    metric: 'temp',
    legendName: 'TEMP',
    acceptNullValues: true,
  ),
  rowWind: WindyRowDef(
    ident: rowWind,
    height: 20,
    colors: 'windDetail',
    legendName: 'WIND',
    metric: 'wind',
  ),
  rowWindCombined: WindyRowDef(
    ident: rowWindCombined,
    height: 30,
    propName: 'wind',
    metric: 'wind',
    colors: 'windDetail',
    legendName: 'WIND<br>GUST',
  ),
  rowWindAndDirection: WindyRowDef(
    ident: rowWindAndDirection,
    height: 20,
    propName: 'wind',
    metric: 'wind',
    colors: 'windDetail',
    classIdent: 'windCombined',
    legendName: 'WIND',
  ),
  rowGust: WindyRowDef(
    ident: rowGust,
    height: 16,
    metric: 'wind',
    colors: 'windDetail',
    legendName: 'GUST',
  ),
  rowWindDir: WindyRowDef(
    ident: rowWindDir,
    height: 20,
    legendName: 'WIND_DIR',
    legendIcon: '',
  ),
  rowRain: WindyRowDef(
    ident: rowRain,
    height: 22,
    propName: 'mm',
    metric: 'rain',
    legendName: 'JUST_RAIN',
  ),
  rowRainClouds: WindyRowDef(
    ident: rowRainClouds,
    height: 90,
    propName: 'mm',
    metric: 'rain',
    legendName: 'CLOUDS',
    maxDivHeight: 50,
    isRainClouds: true,
  ),
  rowCbase: WindyRowDef(
    ident: rowCbase,
    height: 16,
    metric: 'altitude',
    colors: 'altitudeDetail',
    legendName: 'CLOUD_ALT',
    isCbase: true,
  ),
  rowWaves: WindyRowDef(
    ident: rowWaves,
    height: 22,
    metric: 'waves',
    colors: 'wavesDetail',
    legendName: 'WAVES',
    isWaveRow: true,
  ),
  rowSwell1: WindyRowDef(
    ident: rowSwell1,
    height: 22,
    metric: 'waves',
    colors: 'wavesDetail',
    legendName: 'SWELL1',
    isWaveRow: true,
  ),
  rowWavePower: WindyRowDef(
    ident: rowWavePower,
    height: 20,
    propName: 'wavesPower',
    metric: 'wavePower',
    colors: 'wavePowerDetail',
    legendName: 'WAVE_POWER',
  ),
  rowSwell1Period: WindyRowDef(
    ident: rowSwell1Period,
    height: 20,
    metric: 'period',
    colors: 'periodDetail',
    propName: 'swell1Period',
    legendName: 'SWELLPER',
    legendMetricText: 's',
  ),
  rowTides: WindyRowDef(
    ident: rowTides,
    height: 60,
    metric: 'waves',
    colors: 'windDetail',
    legendName: 'TIDES',
    yieldRendering2SvelteParent: true,
  ),
  rowCapAlerts: WindyRowDef(
    ident: rowCapAlerts,
    height: 20,
    legendName: 'WARNINGS',
    legendIcon: '',
    yieldRendering2SvelteParent: true,
  ),
  rowMyAlerts: WindyRowDef(
    ident: rowMyAlerts,
    height: 8,
    legendName: 'MY_ALERTS',
    yieldRendering2SvelteParent: true,
  ),
  rowAqiIcons: WindyRowDef(
    ident: rowAqiIcons,
    height: 50,
    legendName: 'AQI',
    legendIcon: '',
    yieldRendering2SvelteParent: true,
  ),
  rowAqi: WindyRowDef(
    ident: rowAqi,
    height: 20,
    propName: 'aqiUs',
    metric: 'aqi',
    classIdent: 'airq',
    displayLegend: false,
    displayDaySeparator: false,
  ),
  rowPm2p5: WindyRowDef(
    ident: rowPm2p5,
    height: 16,
    metric: 'pm2p5',
    legendName: 'PM2.5',
    colors: 'pmDetail',
    classIdent: 'airq',
    propName: 'pm2p5',
    isAirqRow: true,
  ),
  rowPm10: WindyRowDef(
    ident: rowPm10,
    height: 16,
    metric: 'pm2p5',
    legendName: 'PM10',
    colors: 'pmDetail',
    classIdent: 'airq',
    propName: 'pm10',
    isAirqRow: true,
  ),
  rowDust: WindyRowDef(
    ident: rowDust,
    height: 16,
    metric: 'dust',
    legendName: 'DUSTSM',
    propName: 'chemsDustsm',
    colors: 'dustDetail',
    classIdent: 'airq',
    isAirqRow: true,
  ),
  rowCosc: WindyRowDef(
    ident: rowCosc,
    height: 16,
    metric: 'cosc',
    legendName: 'CO',
    propName: 'chemsCosc',
    colors: 'dustDetail',
    classIdent: 'airq',
    isAirqRow: true,
  ),
  rowNo2: WindyRowDef(
    ident: rowNo2,
    height: 16,
    metric: 'no2',
    legendName: 'NO₂',
    colors: 'no2Detail',
    classIdent: 'airq',
    isAirqRow: true,
  ),
  rowSo2: WindyRowDef(
    ident: rowSo2,
    height: 16,
    metric: 'so2',
    propName: 'chemsSo2sm',
    legendName: 'SO₂',
    colors: 'so2Detail',
    classIdent: 'airq',
    isAirqRow: true,
  ),
};
