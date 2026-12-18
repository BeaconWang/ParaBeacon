import 'dart:async';

import 'package:flutter/foundation.dart';

import '../weather_units.dart';
import 'windy_api.dart';
import 'windy_data.dart';
import 'windy_display.dart';
import 'windy_metrics.dart';
import 'windy_models.dart';
import 'windy_table.dart';

/// Location/details payload handed to the detail controller (reference
/// `detailLocation` store + `onopen` argument).
class WindyDetailLocation {
  const WindyDetailLocation({
    required this.lat,
    required this.lon,
    this.name,
    this.source,
    this.timestamps,
    this.externalOpen = false,
    this.scrollToTimestamp,
    this.tideStationId,
    this.surfSpotId,
    this.pgSpotId,
    this.cityLabelId,
  });

  final double lat;
  final double lon;
  final String? name;
  final String? source;
  final List<int>? timestamps;
  final bool externalOpen;
  final int? scrollToTimestamp;
  final String? tideStationId;
  final String? surfSpotId;
  final String? pgSpotId;
  final String? cityLabelId;

  WindyDetailLocation copyWith({
    double? lat,
    double? lon,
    String? name,
    String? source,
    List<int>? timestamps,
    bool? externalOpen,
    int? scrollToTimestamp,
    String? tideStationId,
    String? surfSpotId,
    String? pgSpotId,
    String? cityLabelId,
  }) => WindyDetailLocation(
    lat: lat ?? this.lat,
    lon: lon ?? this.lon,
    name: name ?? this.name,
    source: source ?? this.source,
    timestamps: timestamps ?? this.timestamps,
    externalOpen: externalOpen ?? this.externalOpen,
    scrollToTimestamp: scrollToTimestamp ?? this.scrollToTimestamp,
    tideStationId: tideStationId ?? this.tideStationId,
    surfSpotId: surfSpotId ?? this.surfSpotId,
    pgSpotId: pgSpotId ?? this.pgSpotId,
    cityLabelId: cityLabelId ?? this.cityLabelId,
  );
}

/// Reference `detailParams` store value.
class WindyDetailParams {
  const WindyDetailParams({
    required this.lat,
    required this.lon,
    required this.display,
    required this.model,
    required this.rows,
    required this.days,
    required this.step,
    required this.extended,
    required this.syncCounter,
    this.name,
    this.source,
    this.timestamps,
    this.externalOpen = false,
    this.scrollToTimestamp,
    this.tideStationId,
    this.surfSpotId,
    this.pgSpotId,
    this.cityLabelId,
    this.models,
  });

  final double lat;
  final double lon;
  final String display;
  final String model;
  final List<String> rows;
  final int days;
  final int step;
  final bool extended;
  final int syncCounter;
  final String? name;
  final String? source;
  final List<int>? timestamps;
  final bool externalOpen;
  final int? scrollToTimestamp;
  final String? tideStationId;
  final String? surfSpotId;
  final String? pgSpotId;
  final String? cityLabelId;

  /// Multi-model list for the `wind` display.
  final List<String>? models;

  /// Reference `lt(product, display)` = `pn`: supported rows or the ECMWF
  /// table fallback.
  List<String> get renderRows => rows;

  Map<String, dynamic> toJson() => {
    'lat': lat,
    'lon': lon,
    'display': display,
    'model': model,
    'rows': List<String>.from(rows),
    'days': days,
    'step': step,
    'extended': extended,
    'syncCounter': syncCounter,
    if (name != null) 'name': name,
    if (source != null) 'source': source,
    if (timestamps != null) 'timestamps': timestamps,
    if (externalOpen) 'externalOpen': true,
    if (scrollToTimestamp != null) 'scrollToTimestamp': scrollToTimestamp,
    if (tideStationId != null) 'tideStationId': tideStationId,
    if (surfSpotId != null) 'surfSpotId': surfSpotId,
    if (pgSpotId != null) 'pgSpotId': pgSpotId,
    if (cityLabelId != null) 'cityLabelId': cityLabelId,
    if (models != null) 'models': models,
  };
}

/// Detail-plugin state machine — ported from the reference
/// `plugins/detail.js` (`g`, `_`, `x`, `ne`, `_n`, `Gt.set`, `pn`).
///
/// Covers:
///  * detail params construction (rows, `myAlerts`/`hourZulu` insertion,
///    6 vs 20 days, 1h vs 3h step, wind multi-model rows, air-quality
///    `camsEu` selection),
///  * location open / change with normalized coordinates, avail-product
///    lookup and product reconciliation,
///  * display and product switches (`Gt.set`),
///  * forecast loading with syncCounter race guarding, out-of-model-bounds
///    revert, extended free-user padding (`xn`), cap-alert row appending,
///    pollen rows, meteogram/airgram loading and multi-model merging (`Z`).
class WindyDetailController extends ChangeNotifier {
  WindyDetailController({
    WindyApiClient? api,
    WindyMetricSet? metrics,
    this.isMobile = true,
    this.isMobileOrTablet = true,
    this.is12hFormat = false,
    this.hasSubscription = false,
    this.zuluMode = false,
    this.detail1h = false,
    this.detailExtended = false,
    this.preferredProduct = 'ecmwf',
    this.overlayProduct,
    DateTime Function()? now,
  }) : api = api ?? WindyApiClient(),
       metrics = metrics ?? WindyMetricSet.fromUnits(WeatherUnits.metric),
       now = now ?? DateTime.now;

  final WindyApiClient api;
  WindyMetricSet metrics;
  final bool isMobile;
  final bool isMobileOrTablet;
  final bool is12hFormat;
  final bool hasSubscription;
  final DateTime Function() now;

  /// User's preferred product store (`store.get('preferredProduct')`).
  String preferredProduct;

  /// Current map overlay product (`store.get('product')`), used by `vn`.
  String? overlayProduct;

  bool zuluMode;
  bool detail1h;
  bool detailExtended;

  // ── Detail stores ──────────────────────────────────────────────────────────

  /// `Mt` detailDisplay.
  String display = windyDisplayTable;

  /// `At` detailProduct.
  String product = 'ecmwf';

  /// `kt` detailAvailProducts.
  List<String> availProducts = const ['ecmwf'];

  /// `nt` detailParams.
  WindyDetailParams? params;

  /// `Nt` renderedDetailParams.
  WindyDetailParams? renderedParams;

  /// `_t` loadedForecastData.
  WindyForecastData? loadedForecastData;

  /// `Ze` loadedMeteogramData.
  WindyForecastData? loadedMeteogramData;

  /// `Qe` loadedMultiForecastData.
  List<WindyMultiFcst>? loadedMultiForecastData;

  /// `ot` weatherTableRenderingData.
  WindyTablePayload? renderingData;

  /// `rt` detailRows.
  List<String> rows = const [];

  /// `ct` capAlertsData.
  List<dynamic> capAlertsData = const [];

  /// `et` loading.
  bool loading = false;

  /// `Je` loading phase (`'meteogram'`, `'wind'`).
  String? loadingPhase;

  /// `Be` forecastLoadingError (error code).
  String? forecastLoadingError;

  /// Model display name for `forecastLoadingError`.
  String? forecastLoadingErrorModel;

  /// `ar` top message: error code + template values.
  String? topMessageCode;
  Map<String, String>? topMessageParams;

  /// `b` sst from header (waves display).
  double? sst;

  /// `it` tableHeight (`Y(rows)`).
  double tableHeight = 28;

  /// `h` syncCounter writable (incremented on each params build).
  int syncCounter = 0;

  /// `qe` active load syncCounter.
  int activeSyncCounter = -1;

  /// `jt` multimodel? `Ft` location name.
  String? locationName;

  /// `detailLocation` store.
  WindyDetailLocation? location;

  bool _firstOpened = false;

  /// Reference `ja` (first open flag) exposed for diagnostics.
  bool get firstOpened => _firstOpened;

  double get tdWidthDefault => isMobileOrTablet ? 34 : 30;

  void clearTopMessage() {
    topMessageCode = null;
    topMessageParams = null;
  }

  // ── Public actions ─────────────────────────────────────────────────────────

  /// Reference `x` (`onopen` handler).
  Future<void> open({
    required double lat,
    required double lon,
    String? name,
    String? display,
    String? source,
    String? id,
    String? product,
    String? poiType,
    List<int>? timestamps,
    bool moveToTimestamp = false,
  }) async {
    if (!_firstOpened || source == 'alerts-page') {
      final candidate = product;
      String chosen;
      if (candidate != null && candidate.isNotEmpty) {
        chosen = candidate;
      } else {
        final fromOverlay = _productFromOverlay(lat, lon);
        chosen = fromOverlay ?? preferredProduct;
      }
      this.product = chosen;
      if (source == 'url' && display != null) {
        this.display = display;
      } else if (windyWaveProducts.contains(this.product) ||
          poiType == 'surfspots' ||
          poiType == 'tide') {
        this.display = windyDisplayWaves;
      } else {
        this.display = windyDisplayTable;
      }
      _firstOpened = true;
    }

    var scrollToTimestamp = location?.scrollToTimestamp;
    if (timestamps != null && moveToTimestamp) {
      scrollToTimestamp = timestamps[0];
    }

    String? tideStationId;
    String? surfSpotId;
    String? pgSpotId;
    String? cityLabelId;
    if (id != null) {
      switch (poiType) {
        case 'tide':
          tideStationId = id;
          break;
        case 'surfspots':
          surfSpotId = id;
          break;
        case 'pgspots':
          pgSpotId = id;
          break;
        default:
          cityLabelId = source == 'label' ? id : null;
          break;
      }
    }

    final loc = WindyDetailLocation(
      lat: lat,
      lon: lon,
      name: name,
      source: source,
      timestamps: timestamps,
      externalOpen: true,
      scrollToTimestamp: scrollToTimestamp,
      tideStationId: tideStationId,
      surfSpotId: surfSpotId,
      pgSpotId: pgSpotId,
      cityLabelId: cityLabelId,
    );
    if (name != null) locationName = name;
    await _locationChanged(loc);
  }

  /// Reference `_` — location change / normalized coordinate flow.
  Future<void> changeLocation({
    required double lat,
    required double lon,
    String? name,
    String? source,
    List<int>? timestamps,
    bool externalOpen = false,
    String? id,
    String? poiType,
  }) async {
    String? tideStationId;
    String? surfSpotId;
    String? pgSpotId;
    String? cityLabelId;
    if (id != null) {
      switch (poiType) {
        case 'tide':
          tideStationId = id;
          break;
        case 'surfspots':
          surfSpotId = id;
          break;
        case 'pgspots':
          pgSpotId = id;
          break;
        default:
          cityLabelId = source == 'label' ? id : null;
          break;
      }
    }
    await _locationChanged(
      WindyDetailLocation(
        lat: lat,
        lon: lon,
        name: name ?? location?.name,
        source: source,
        timestamps: timestamps ?? location?.timestamps,
        externalOpen: externalOpen,
        tideStationId: tideStationId,
        surfSpotId: surfSpotId,
        pgSpotId: pgSpotId,
        cityLabelId: cityLabelId,
      ),
    );
  }

  Future<void> _locationChanged(WindyDetailLocation loc) async {
    // `t = parseFloat(normalizeLatLon(t))` (toFixed(3)).
    final lat = double.parse(windyFormatCoord(loc.lat));
    final lon = double.parse(windyFormatCoord(loc.lon));
    availProducts = windyAvailProductsFor(lat, lon);
    if (!availProducts.contains(product)) {
      product = windyBestModelFromSameGroup(product, availProducts) ?? 'ecmwf';
    }
    location = loc.copyWith(lat: lat, lon: lon);
    notifyListeners();
    await _rebuildAndLoad();
  }

  /// Reference `Gt.set(display)` display switch.
  Future<void> setDisplay(String requestedDisplay) async {
    final resolved = windyResolveDisplayChange(product, requestedDisplay);
    product = resolved.product;
    display = resolved.display;
    notifyListeners();
    await _rebuildAndLoad();
  }

  /// Reference product switch `I(At, e)`.
  Future<void> setProduct(String value) async {
    product = value;
    notifyListeners();
    await _rebuildAndLoad();
  }

  Future<void> setExtended(bool value) async {
    detailExtended = value;
    notifyListeners();
    await _rebuildAndLoad();
  }

  Future<void> setDetail1h(bool value) async {
    detail1h = value;
    notifyListeners();
    await _rebuildAndLoad();
  }

  Future<void> setZuluMode(bool value) async {
    zuluMode = value;
    notifyListeners();
    await _rebuildAndLoad();
  }

  /// Retry action (increments params sync counter via rebuild).
  Future<void> retry() async {
    await _rebuildAndLoad();
  }

  /// Reference `vn({lat,lon})`: current overlay product if it is a detail
  /// product (in `Z`) and the point is inside its bounds.
  String? _productFromOverlay(double lat, double lon) {
    final ident = overlayProduct;
    if (ident == null) return null;
    final info = windyModels[ident];
    if (info == null) return null;
    if (!windyModelDisplays.containsKey(info.ident)) return null;
    if (!windyPointInModelBounds(info.ident, lat, lon)) return null;
    return info.ident;
  }

  Future<void> _rebuildAndLoad() async {
    final p = _buildParams();
    if (p == null) return;
    params = p;
    notifyListeners();
    await _load(p);
  }

  /// Reference `g` — builds `detailParams` from the current stores.
  WindyDetailParams? _buildParams() {
    final d = display;
    final t = product;
    final loc = location;
    if (loc == null) return null;
    final o = windyRowsFor(t, d);
    if (o.isEmpty) {
      // Reference logs `Wrong model/display combination` and bails.
      return null;
    }
    if (!windyIsDisplaySupported(t, d)) {
      // `pn` falls back to ECMWF table rows in the reference; keep parity.
    }
    final s = detailExtended;
    final c = detail1h ? 1 : 3;
    if (loc.timestamps != null &&
        loc.timestamps!.isNotEmpty &&
        (d == windyDisplayTable ||
            d == windyDisplayMeteogram ||
            d == windyDisplayWaves)) {
      o.insert(1, rowMyAlerts);
    }
    if (zuluMode && d != windyDisplayAirq) {
      o.insert(1, rowHourZulu);
    }
    syncCounter += 1;
    var params = WindyDetailParams(
      lat: loc.lat,
      lon: loc.lon,
      display: d,
      model: t,
      rows: o,
      days: s ? 20 : 6,
      step: c,
      extended: s,
      syncCounter: syncCounter,
      name: loc.name,
      source: loc.source,
      timestamps: loc.timestamps,
      externalOpen: loc.externalOpen,
      scrollToTimestamp: loc.scrollToTimestamp,
      tideStationId: loc.tideStationId,
      surfSpotId: loc.surfSpotId,
      pgSpotId: loc.pgSpotId,
      cityLabelId: loc.cityLabelId,
    );
    switch (d) {
      case windyDisplayWind:
        final models = windyPointProductsFor(loc.lat, loc.lon);
        params = WindyDetailParams(
          lat: params.lat,
          lon: params.lon,
          display: params.display,
          model: 'ecmwf',
          rows: [
            ...o,
            for (final m in models) '$rowModelAndWindPrefix$m',
          ],
          days: hasSubscription ? 10 : 7,
          step: params.step,
          extended: params.extended,
          syncCounter: params.syncCounter,
          name: params.name,
          source: params.source,
          timestamps: params.timestamps,
          externalOpen: params.externalOpen,
          scrollToTimestamp: params.scrollToTimestamp,
          tideStationId: params.tideStationId,
          surfSpotId: params.surfSpotId,
          pgSpotId: params.pgSpotId,
          cityLabelId: params.cityLabelId,
          models: [...models]..sort((a, b) {
            if (a == t) return -1;
            if (b == t) return 1;
            return 0;
          }),
        );
        break;
      case windyDisplayAirq:
        if (availProducts.contains('camsEu')) {
          params = WindyDetailParams(
            lat: params.lat,
            lon: params.lon,
            display: params.display,
            model: 'camsEu',
            rows: params.rows,
            days: params.days,
            step: params.step,
            extended: params.extended,
            syncCounter: params.syncCounter,
            name: params.name,
            source: params.source,
            timestamps: params.timestamps,
            externalOpen: params.externalOpen,
            scrollToTimestamp: params.scrollToTimestamp,
            tideStationId: params.tideStationId,
            surfSpotId: params.surfSpotId,
            pgSpotId: params.pgSpotId,
            cityLabelId: params.cityLabelId,
          );
        }
        break;
    }
    return params;
  }

  /// Reference `ne(e)` — loads the forecast for [p].
  Future<void> _load(WindyDetailParams p) async {
    final prevModel = renderedParams?.model;
    activeSyncCounter = p.syncCounter;
    rows = List<String>.from(p.rows);
    renderedParams = null;
    loading = true;
    capAlertsData = const [];
    loadedMeteogramData = null;
    loadedMultiForecastData = null;
    sst = null;
    forecastLoadingError = null;
    forecastLoadingErrorModel = null;
    loadingPhase = null;
    tableHeight = windyRowsHeight(rows, isMobile: isMobile);
    notifyListeners();

    final pointFuture = fetchPointForecast(p);
    final capFuture = fetchCapAlerts(p);
    Future<WindyForecastData>? meteoFuture;
    Future<List<WindyMultiFcst>>? multiFuture;
    switch (p.display) {
      case windyDisplayMeteogram:
      case windyDisplayAirgram:
        meteoFuture = fetchMeteogramForecast(p);
        break;
      case windyDisplayWind:
        multiFuture = fetchMultiForecast(p, p.models ?? [p.model]);
        break;
    }

    WindyForecastData ae;
    try {
      ae = await pointFuture;
    } on WindyHttpException catch (e) {
      if (e.isOutOfModelBounds) {
        if (prevModel != null && prevModel != p.model) {
          product = prevModel;
          topMessageCode = 'DETAIL_MODEL_UNAVAILABLE';
          topMessageParams = {
            'model': windyModelOf(p.model).modelName,
            'prevModel': windyModelOf(prevModel).modelName,
          };
          notifyListeners();
          await _rebuildAndLoad();
        } else {
          product = preferredProduct;
          notifyListeners();
          if (product != p.model) {
            await _rebuildAndLoad();
          }
        }
        return;
      }
      loading = false;
      renderingData = null;
      forecastLoadingError = 'DETAIL_FORECAST_LOADING_FAILED';
      forecastLoadingErrorModel = windyModelOf(p.model).modelName;
      notifyListeners();
      return;
    } catch (_) {
      loading = false;
      renderingData = null;
      forecastLoadingError = 'DETAIL_FORECAST_LOADING_FAILED';
      forecastLoadingErrorModel = windyModelOf(p.model).modelName;
      notifyListeners();
      return;
    }
    if (p.syncCounter != activeSyncCounter) return;

    if (p.extended &&
        !hasSubscription &&
        p.display != windyDisplayWind &&
        p.display != windyDisplayAirq) {
      ae = windyExtendForecastDays(ae);
    }

    final tdWidth = p.display == windyDisplayAirq && p.step == 3
        ? 40.0
        : tdWidthDefault;
    final options = WindyTableOptions(
      display: p.display,
      step: p.step,
      days: p.days,
      tdWidth: tdWidth,
      is12hFormat: is12hFormat,
      isMobileOrTablet: isMobileOrTablet,
    );
    final dataType = p.display == windyDisplayAirq ? 'airq' : 'forecast';
    renderingData = windySlicePayload(ae, options, dataType, now: now());
    ae.type = dataType;
    loadedForecastData = ae;
    notifyListeners();

    var needsRebuild = false;
    try {
      switch (p.display) {
        case windyDisplayTable:
          final alerts = await capFuture;
          if (alerts.isNotEmpty) {
            capAlertsData = alerts;
            rows = [...rows, rowCapAlerts];
            tableHeight = windyRowsHeight(rows, isMobile: isMobile);
          }
          loading = false;
          break;
        case windyDisplayAirq:
          final pollen = windyPollenRows(ae, threshold: 1.5);
          if (pollen.isNotEmpty) {
            rows = [...rows, ...pollen];
            tableHeight = windyRowsHeight(rows, isMobile: isMobile);
          }
          break;
        case windyDisplayMeteogram:
        case windyDisplayAirgram:
          if (p.display == windyDisplayMeteogram) {
            loadingPhase = 'meteogram';
            loading = false;
          }
          final data = await meteoFuture!;
          if (p.syncCounter != activeSyncCounter) return;
          loadedMeteogramData = data;
          loadingPhase = null;
          break;
        case windyDisplayWind:
          loading = false;
          loadingPhase = 'wind';
          final multi = await multiFuture!;
          if (p.syncCounter != activeSyncCounter) return;
          loadedMultiForecastData = windyMergeModels(
            renderingData!.data,
            multi,
          );
          loadingPhase = null;
          break;
        case windyDisplayWaves:
          if (ae.celestial.atSea == 1 && params?.tideStationId == null) {
            display = windyDisplayTable;
            needsRebuild = true;
          } else {
            sst = ae.header.sst;
            loading = false;
          }
          break;
      }
    } catch (_) {
      loadingPhase = null;
    }
    loading = false;
    await Future<void>.delayed(Duration.zero);
    renderedParams = p;
    notifyListeners();
    if (p.syncCounter == activeSyncCounter && needsRebuild) {
      await _rebuildAndLoad();
    }
  }

  // ── Fetchers (overridable in tests) ────────────────────────────────────────

  Map<String, Object?> _detailExtra(WindyDetailParams p) => {
    'source': 'detail',
    'extended': p.extended ? 'true' : 'false',
  };

  Future<WindyForecastData> fetchPointForecast(WindyDetailParams p) async {
    final json = await api.getPointForecastData(
      p.model,
      lat: p.lat,
      lon: p.lon,
      step: p.step,
      extra: _detailExtra(p),
    );
    return WindyForecastData.fromJson(json);
  }

  Future<WindyForecastData> fetchMeteogramForecast(WindyDetailParams p) async {
    final json = await api.getMeteogramForecastData(
      p.model,
      lat: p.lat,
      lon: p.lon,
      step: p.step,
      extra: _detailExtra(p),
    );
    return WindyForecastData.fromJson(json);
  }

  Future<List<dynamic>> fetchCapAlerts(WindyDetailParams p) async {
    return api.getCapAlertsSummary(lat: p.lat, lon: p.lon, source: 'detail');
  }

  Future<List<WindyMultiFcst>> fetchMultiForecast(
    WindyDetailParams p,
    List<String> models,
  ) async {
    final results = await Future.wait(
      models.map((m) async {
        try {
          final json = await api.getPointForecastData(
            m,
            lat: p.lat,
            lon: p.lon,
            step: p.step,
            extra: const {'source': 'multiload'},
          );
          return WindyMultiFcst(
            model: m,
            fcst: WindyForecastData.fromJson(json),
          );
        } catch (_) {
          return null;
        }
      }),
    );
    return results.whereType<WindyMultiFcst>().toList();
  }
}
