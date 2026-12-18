import 'dart:math' as math;

/// Windy forecast-model catalog, product (model) switching rules and
/// geographic coverage — ported from the reference Windy app
/// (`_shared-models.js` + the core `mobile.js` model classes and product
/// lists).
///
/// Everything in this file mirrors the reference logic 1:1:
///  * the model metadata (name, resolution, provider, meteogram support,
///    preferred product / wave product / air product, provider info),
///  * the product lists (`globalProducts`, `localProducts`, `waveProducts`,
///    `airQualityProducts`, `globalPointProducts`, `pointProducts`,
///    `airPointProducts`),
///  * model bounds polygons + point-in-polygon test,
///  * [windyBestModelFromSameGroup] and [windyAvailProductsFor] (the
///    `getPointProducts` / detail availability logic),
///  * [windyIsModelInProductSwitch] and the per-model display capability
///    checks used by the forecast-table model switch.

/// One forecast model / product definition.
class WindyModelInfo {
  const WindyModelInfo({
    required this.ident,
    required this.modelName,
    this.modelResolution,
    this.provider,
    this.supportsMeteogram = true,
    this.preferredProduct = 'ecmwf',
    this.preferredWaveProduct = 'ecmwfWaves',
    this.preferredAirProduct = 'ecmwf',
    this.url,
    this.desc,
    this.hasMinifest = true,
    this.hideProductSwitch = false,
    this.freeProduct = false,
    this.modelIdent,
    this.category = 'forecast',
    this.directory,
  });

  /// Product identifier (e.g. `ecmwf`, `gfs`, `iconEu`, `ecmwfWaves`).
  final String ident;

  /// Model name shown in the model switch (`ECMWF`, `GFS`, `ICON-EU` …).
  final String modelName;

  /// Grid resolution in km, when the reference defines one.
  final double? modelResolution;

  /// Data provider (`ECMWF`, `NOAA`, `DWD`, …).
  final String? provider;

  /// Whether the model can render the meteogram / airgram displays.
  final bool supportsMeteogram;

  /// Product used when switching away from a wave / air-quality product.
  final String preferredProduct;

  /// Wave product paired with this model.
  final String preferredWaveProduct;

  /// Air-quality / normal product paired with this model.
  final String preferredAirProduct;

  /// Provider attribution URL (reference `_shared-models.js`).
  final String? url;

  /// Model description (reference `_shared-models.js`).
  final String? desc;

  final bool hasMinifest;
  final bool hideProductSwitch;
  final bool freeProduct;

  /// Reference core model identifiers (`modelIdent` / `category`), from
  /// which the minifest `directory` is derived (`category/modelIdent`).
  final String? modelIdent;
  final String? category;
  final String? directory;

  /// Reference `directory`: `${category}/${modelIdent}` unless overridden.
  String get resolvedDirectory =>
      directory ?? (modelIdent != null ? '${category ?? 'forecast'}/$modelIdent' : '');

  /// Label rendered by the reference model switch (`Nr`):
  /// `${modelName} ${resolution}km` — or `${modelName} AI forecast` for the
  /// AI Meteoblue model (`mblue`).
  String get switchLabel {
    if (ident == 'mblue') return '$modelName AI forecast';
    final res = modelResolution;
    if (res == null) return modelName;
    final resText = res == res.roundToDouble()
        ? res.round().toString()
        : res.toString();
    return '$modelName ${resText}km';
  }
}

/// Product lists, exactly the arrays assembled in the Windy core bundle.
const List<String> windyGlobalProducts = [
  'gfs',
  'ecmwf',
  'ecmwfAnalysis',
  'radar',
  'ecmwfWaves',
  'gfsWaves',
  'icon',
  'capAlerts',
  'avalancheDanger',
  'cams',
  'efi',
  'satellite',
  'cmems',
  'drought',
  'fireDanger',
  'activeFires',
  'topoMap',
];

const List<String> windyLocalProducts = [
  'namConus',
  'namHawaii',
  'namAlaska',
  'iconD2',
  'iconEu',
  'iconEuWaves',
  'arome',
  'aromeAntilles',
  'aromeFrance',
  'aromeReunion',
  'canHrdps',
  'canRdwpsWaves',
  'czeAladin',
  'hrrrAlaska',
  'hrrrConus',
  'bomAccess',
  'bomAccessAd',
  'bomAccessBn',
  'bomAccessDn',
  'bomAccessNq',
  'bomAccessPh',
  'bomAccessSy',
  'bomAccessVt',
  'ukv',
  'jmaMsm',
  'jmaCwmWaves',
  'camsEu',
];

const List<String> windyWaveProducts = [
  'ecmwfWaves',
  'gfsWaves',
  'iconEuWaves',
  'jmaCwmWaves',
  'canRdwpsWaves',
];

const List<String> windyAirQualityProducts = ['cams', 'camsEu'];

/// `pollenProducts` in the reference core: column ident → `[legendName,
/// legendNameMinified]` translation keys.
const Map<String, List<String>> windyPollenProducts = {
  'pollenAlder': ['POLLEN_ALDER', 'POLLEN_ALDER_SHORT'],
  'pollenBirch': ['POLLEN_BIRCH', 'POLLEN_BIRCH_SHORT'],
  'pollenGrass': ['POLLEN_GRASS', 'POLLEN_GRASS_SHORT'],
  'pollenMugwort': ['POLLEN_MUGWORT', 'POLLEN_MUGWORT_SHORT'],
  'pollenOlive': ['POLLEN_OLIVE', 'POLLEN_OLIVE_SHORT'],
  'pollenRagweed': ['POLLEN_RAGWEED', 'POLLEN_RAGWEED_SHORT'],
};

const List<String> windyGlobalPointProducts = ['gfs', 'ecmwf', 'icon', 'mblue'];

/// `pointProducts` = global point products + local products.
const List<String> windyPointProducts = [
  ...windyGlobalPointProducts,
  ...windyLocalProducts,
];

/// `airPointProducts` = point products minus wave products and air-quality
/// products.
final List<String> windyAirPointProducts = windyPointProducts
    .where(
      (p) =>
          !windyWaveProducts.contains(p) &&
          !windyAirQualityProducts.contains(p),
    )
    .toList(growable: false);

/// The user-facing model catalog (`_shared-models.js`) merged with the core
/// model metadata (resolution, provider, preferences, meteogram support).
final Map<String, WindyModelInfo> windyModels = {
  'ecmwf': const WindyModelInfo(
    ident: 'ecmwf',
    modelIdent: 'ecmwf-hres',
    modelName: 'ECMWF',
    modelResolution: 9,
    provider: 'ECMWF',
    preferredProduct: 'ecmwf',
    preferredWaveProduct: 'ecmwfWaves',
    preferredAirProduct: 'ecmwf',
    url: 'https://www.ecmwf.int/',
    desc: 'Very accurate model provided by European Centre for Medium-Range '
        'Weather Forecasts. Clear winner compared to other forecast models. '
        'Since the model is commercial, only few companies in the World '
        'offer it.',
  ),
  'ecmwfAnalysis': const WindyModelInfo(
    ident: 'ecmwfAnalysis',
    modelIdent: 'ecmwf-hres',
    category: 'analysis',
    modelName: 'ECMWF',
    modelResolution: 9,
    provider: 'ECMWF',
    preferredProduct: 'ecmwf',
    preferredWaveProduct: 'ecmwfWaves',
    preferredAirProduct: 'ecmwf',
  ),
  'gfs': const WindyModelInfo(
    ident: 'gfs',
    modelIdent: 'gfs',
    modelName: 'GFS',
    modelResolution: 22,
    provider: 'NOAA',
    preferredProduct: 'gfs',
    preferredWaveProduct: 'gfsWaves',
    preferredAirProduct: 'ecmwf',
    url: 'https://www.noaa.gov/',
    desc: 'Basic free model provided by National Oceanic and Atmospheric '
        'Administration with not so good resolution. Compared to other '
        'models GFS can fail in mountain areas, and by forecasting clouds '
        'and precipitation. Since the model is free, majority of weather '
        'applications use GFS.',
  ),
  'mblue': const WindyModelInfo(
    ident: 'mblue',
    modelName: 'METEOBLUE',
    modelResolution: null,
    provider: 'meteoblue',
    supportsMeteogram: true,
    hasMinifest: false,
    hideProductSwitch: true,
    url: 'https://www.meteoblue.com/?utm_source=windy.com&utm_medium='
        'referral&utm_campaign=forecast-model-comparison',
    desc: 'Ensemble of multiple global and local forecast models using AI. '
        'Developed by Swiss company Meteoblue beats other models in '
        'temperatures and wind. Excells especially in Alpine areas.',
  ),
  'namConus': const WindyModelInfo(
    ident: 'namConus',
    modelIdent: 'nam-conus',
    modelName: 'NAM',
    modelResolution: 5,
    provider: 'NOAA',
    url: 'https://www.noaa.gov/',
    desc: 'Regional mesoscale model run by NCEP. Provides better resolution '
        'than global models.',
  ),
  'namAlaska': const WindyModelInfo(
    ident: 'namAlaska',
    modelIdent: 'nam-alaska',
    modelName: 'NAM-AK',
    modelResolution: 6,
    provider: 'NOAA',
    url: 'https://www.noaa.gov/',
    desc: 'Regional mesoscale model run by NCEP. Provides better resolution '
        'than global models.',
  ),
  'namHawaii': const WindyModelInfo(
    ident: 'namHawaii',
    modelIdent: 'nam-hawaii',
    modelName: 'NAM-HI',
    modelResolution: 3,
    provider: 'NOAA',
    url: 'https://www.noaa.gov/',
    desc: 'Regional mesoscale model run by NCEP. Provides better resolution '
        'than global models.',
  ),
  'icon': const WindyModelInfo(
    ident: 'icon',
    modelIdent: 'icon-global',
    modelName: 'ICON',
    modelResolution: 13,
    provider: 'DWD',
    preferredProduct: 'icon',
    preferredWaveProduct: 'ecmwfWaves',
    preferredAirProduct: 'ecmwf',
    url: 'https://www.dwd.de/',
    desc: 'Global model developed and operated by German DWD. One of the '
        'most modern forecast models delivering very good results.',
  ),
  'iconEu': const WindyModelInfo(
    ident: 'iconEu',
    modelIdent: 'icon-eu',
    modelName: 'ICON-EU',
    modelResolution: 7,
    provider: 'DWD',
    preferredProduct: 'icon',
    preferredWaveProduct: 'iconEuWaves',
    preferredAirProduct: 'ecmwf',
    url: 'https://www.dwd.de/',
    desc: 'High resolution model developed and operated by German DWD. One '
        'of the most modern forecast models delivering very good results in '
        'Europe.',
  ),
  'iconD2': const WindyModelInfo(
    ident: 'iconD2',
    modelIdent: 'icon-d2',
    modelName: 'ICON-D2',
    modelResolution: 2.2,
    provider: 'DWD',
    preferredProduct: 'iconEu',
    preferredWaveProduct: 'iconEuWaves',
    preferredAirProduct: 'ecmwf',
    url: 'https://www.dwd.de/',
    desc: 'High resolution model developed and operated by German DWD. One '
        'of the most modern forecast models delivering very good results in '
        'central Europe.',
  ),
  'arome': const WindyModelInfo(
    ident: 'arome',
    modelIdent: 'arome',
    modelName: 'AROME-HD',
    modelResolution: 1.3,
    provider: 'MF',
    supportsMeteogram: false,
    url: 'http://www.meteofrance.com/',
    desc: 'High resolution model developed and operated by Meteo France.',
  ),
  'aromeAntilles': const WindyModelInfo(
    ident: 'aromeAntilles',
    modelIdent: 'arome-antilles',
    modelName: 'AROME ANT',
    modelResolution: 2.5,
    provider: 'MF',
    supportsMeteogram: false,
    url: 'http://www.meteofrance.com/',
    desc: 'High resolution model developed and operated by Meteo France.',
  ),
  'aromeFrance': const WindyModelInfo(
    ident: 'aromeFrance',
    modelIdent: 'arome-france',
    modelName: 'AROME',
    modelResolution: 2.5,
    provider: 'MF',
    supportsMeteogram: false,
    url: 'http://www.meteofrance.com/',
    desc: 'High resolution model developed and operated by Meteo France.',
  ),
  'aromeReunion': const WindyModelInfo(
    ident: 'aromeReunion',
    modelIdent: 'arome-reunion',
    modelName: 'AROME REU',
    modelResolution: 2.5,
    provider: 'MF',
    supportsMeteogram: false,
    url: 'http://www.meteofrance.com/',
    desc: 'High resolution model developed and operated by Meteo France.',
  ),
  'canHrdps': const WindyModelInfo(
    ident: 'canHrdps',
    modelIdent: 'can-hrdps',
    modelName: 'HRDPS',
    modelResolution: 2.5,
    provider: 'MSC',
    preferredProduct: 'ecmwf',
    preferredWaveProduct: 'canRdwpsWaves',
    url: 'https://eccc-msc.github.io/open-data/msc-data/nwp_hrdps/readme_'
        'hrdps-datamart_en/',
    desc: 'High Resolution Deterministic Prediction System (HRDPS) run by '
        'MSC.',
  ),
  'canRdwpsWaves': const WindyModelInfo(
    ident: 'canRdwpsWaves',
    modelIdent: 'can-rdwps',
    modelName: 'RDWPS',
    modelResolution: 2.5,
    provider: 'MSC',
    preferredAirProduct: 'canHrdps',
    url: 'https://eccc-msc.github.io/open-data/msc-data/nwp_rdwps/readme_'
        'rdwps-datamart_en/',
    desc: 'Regional Deterministic Wave Prediction System (RDWPS) run by MSC.',
  ),
  'czeAladin': const WindyModelInfo(
    ident: 'czeAladin',
    modelIdent: 'cze-aladin',
    modelName: 'ALADIN',
    modelResolution: 2.3,
    provider: 'CHMI',
    preferredProduct: 'ecmwf',
    preferredWaveProduct: 'ecmwfWaves',
    url: 'https://geoportal.gov.cz/php/micka/record/basic/'
        '664b1c63-c510-40b8-9a84-313264c0a8017c',
    desc: 'Short-term weather forecast calculated by the numerical prediction '
        'model ALADIN (Aire Limitée Adaptation dynamique Développement '
        'InterNational). Developed by Meteo-France, operated by CHMI.',
  ),
  'hrrrAlaska': const WindyModelInfo(
    ident: 'hrrrAlaska',
    modelIdent: 'hrrr-alaska',
    modelName: 'HRRR-AK',
    modelResolution: 3,
    provider: 'NCEP',
    url: 'https://www.noaa.gov/',
    desc: 'High-Resolution Rapid Refresh (HRRR) model run by NCEP.',
  ),
  'hrrrConus': const WindyModelInfo(
    ident: 'hrrrConus',
    modelIdent: 'hrrr-conus',
    modelName: 'HRRR',
    modelResolution: 3,
    provider: 'NCEP',
    url: 'https://www.noaa.gov/',
    desc: 'High-Resolution Rapid Refresh (HRRR) model run by NCEP.',
  ),
  'bomAccess': const WindyModelInfo(
    ident: 'bomAccess',
    modelIdent: 'bom-access',
    modelName: 'ACCESS',
    modelResolution: 12,
    provider: 'BOM',
    url: 'http://www.bom.gov.au/nwp/doc/access/NWPData.shtml',
    desc: 'Australian Community Climate and Earth-System Simulator (ACCESS) '
        'model run by Bureau of Meteorology (BoM).',
  ),
  'bomAccessAd': const WindyModelInfo(
    ident: 'bomAccessAd',
    modelIdent: 'bom-access-c-ad',
    modelName: 'ACCESS-C AD',
    modelResolution: 1.5,
    provider: 'BOM',
    url: 'http://www.bom.gov.au/nwp/doc/access/NWPData.shtml',
    desc: 'Australian Community Climate and Earth-System Simulator (ACCESS) '
        'model run by Bureau of Meteorology (BoM).',
  ),
  'bomAccessBn': const WindyModelInfo(
    ident: 'bomAccessBn',
    modelIdent: 'bom-access-c-bn',
    modelName: 'ACCESS-C BN',
    modelResolution: 1.5,
    provider: 'BOM',
    url: 'http://www.bom.gov.au/nwp/doc/access/NWPData.shtml',
    desc: 'Australian Community Climate and Earth-System Simulator (ACCESS) '
        'model run by Bureau of Meteorology (BoM).',
  ),
  'bomAccessDn': const WindyModelInfo(
    ident: 'bomAccessDn',
    modelIdent: 'bom-access-c-dn',
    modelName: 'ACCESS-C DN',
    modelResolution: 1.5,
    provider: 'BOM',
    url: 'http://www.bom.gov.au/nwp/doc/access/NWPData.shtml',
    desc: 'Australian Community Climate and Earth-System Simulator (ACCESS) '
        'model run by Bureau of Meteorology (BoM).',
  ),
  'bomAccessNq': const WindyModelInfo(
    ident: 'bomAccessNq',
    modelIdent: 'bom-access-c-nq',
    modelName: 'ACCESS-C NQ',
    modelResolution: 1.5,
    provider: 'BOM',
    url: 'http://www.bom.gov.au/nwp/doc/access/NWPData.shtml',
    desc: 'Australian Community Climate and Earth-System Simulator (ACCESS) '
        'model run by Bureau of Meteorology (BoM).',
  ),
  'bomAccessPh': const WindyModelInfo(
    ident: 'bomAccessPh',
    modelIdent: 'bom-access-c-ph',
    modelName: 'ACCESS-C PH',
    modelResolution: 1.5,
    provider: 'BOM',
    url: 'http://www.bom.gov.au/nwp/doc/access/NWPData.shtml',
    desc: 'Australian Community Climate and Earth-System Simulator (ACCESS) '
        'model run by Bureau of Meteorology (BoM).',
  ),
  'bomAccessSy': const WindyModelInfo(
    ident: 'bomAccessSy',
    modelIdent: 'bom-access-c-sy',
    modelName: 'ACCESS-C SY',
    modelResolution: 1.5,
    provider: 'BOM',
    url: 'http://www.bom.gov.au/nwp/doc/access/NWPData.shtml',
    desc: 'Australian Community Climate and Earth-System Simulator (ACCESS) '
        'model run by Bureau of Meteorology (BoM).',
  ),
  'bomAccessVt': const WindyModelInfo(
    ident: 'bomAccessVt',
    modelIdent: 'bom-access-c-vt',
    modelName: 'ACCESS-C VT',
    modelResolution: 1.5,
    provider: 'BOM',
    url: 'http://www.bom.gov.au/nwp/doc/access/NWPData.shtml',
    desc: 'Australian Community Climate and Earth-System Simulator (ACCESS) '
        'model run by Bureau of Meteorology (BoM).',
  ),
  'ukv': const WindyModelInfo(
    ident: 'ukv',
    modelIdent: 'ukv',
    modelName: 'UKV',
    modelResolution: 2,
    provider: 'Met Office',
    url: 'https://www.metoffice.gov.uk',
    desc: 'A post processed regional downscaled configuration of the Unified '
        'Model, covering the UK and Ireland, with hourly forecast data. With '
        'a resolution of approximately 0.018 degrees hourly data is produced '
        'at surface level and at standard pressure levels.',
  ),
  'jmaMsm': const WindyModelInfo(
    ident: 'jmaMsm',
    modelIdent: 'jma-msm',
    modelName: 'MSM',
    modelResolution: 5,
    provider: 'JMA',
    preferredWaveProduct: 'jmaCwmWaves',
    url: 'https://www.jma.go.jp/jma/indexe.html',
    desc: 'Meso-Scale Model (MSM) run by JMA providing very short-range '
        'precipitation and aviation forecasts covering Japan and its environs.',
  ),
  'jmaCwmWaves': const WindyModelInfo(
    ident: 'jmaCwmWaves',
    modelIdent: 'jma-cwm',
    modelName: 'CWM',
    modelResolution: 5,
    provider: 'JMA',
    preferredAirProduct: 'jmaMsm',
    url: 'https://www.jma.go.jp/jma/indexe.html',
    desc: 'Coastal Wave Model (CWM) run by JMA providing very short-range '
        'wave, wind wave and swell forecasts covering ocean and sea around '
        'Japan.',
  ),
  'ecmwfWaves': const WindyModelInfo(
    ident: 'ecmwfWaves',
    modelIdent: 'ecmwf-wam',
    modelName: 'ECMWF WAM',
    modelResolution: 9,
    provider: 'ECMWF',
    preferredAirProduct: 'ecmwf',
  ),
  'gfsWaves': const WindyModelInfo(
    ident: 'gfsWaves',
    modelIdent: 'gfs-wave',
    modelName: 'GFS WAVE',
    modelResolution: 22,
    provider: 'NOAA',
    preferredProduct: 'gfs',
    preferredAirProduct: 'gfs',
  ),
  'iconEuWaves': const WindyModelInfo(
    ident: 'iconEuWaves',
    modelIdent: 'icon-ewam',
    modelName: 'ICON-EU EWAM',
    modelResolution: 7,
    provider: 'DWD',
    preferredProduct: 'iconEu',
    preferredAirProduct: 'iconEu',
  ),
  'cams': const WindyModelInfo(
    ident: 'cams',
    modelIdent: 'cams-global',
    modelName: 'CAMS',
    modelResolution: 40,
    provider: 'Copernicus',
    supportsMeteogram: false,
  ),
  'camsEu': const WindyModelInfo(
    ident: 'camsEu',
    modelIdent: 'cams-eu',
    modelName: 'CAMS EU',
    modelResolution: 10,
    provider: 'Copernicus',
    supportsMeteogram: false,
  ),
  'cmems': const WindyModelInfo(
    ident: 'cmems',
    modelIdent: 'cmems',
    modelName: 'CMEMS',
    modelResolution: 9,
    provider: 'Copernicus',
    hideProductSwitch: true,
  ),
  'nems': const WindyModelInfo(
    ident: 'nems',
    modelIdent: 'mbeurope',
    modelName: 'NEMS',
    modelResolution: 4,
    provider: 'Meteoblue.com',
  ),
  'drought': const WindyModelInfo(
    ident: 'drought',
    modelIdent: 'intersucho',
    modelName: 'CzechGlobe',
    modelResolution: 9,
    provider: 'CzechGlobe',
    freeProduct: true,
    hideProductSwitch: true,
  ),
  'fireDanger': const WindyModelInfo(
    ident: 'fireDanger',
    modelIdent: 'intersucho-firerisk',
    modelName: 'CzechGlobe',
    modelResolution: 9,
    provider: 'CzechGlobe',
    freeProduct: true,
    hideProductSwitch: true,
  ),
};

/// Lookup helper returning the catalog entry (or a synthetic identity entry
/// for unknown product ids, mirroring the reference defaults).
WindyModelInfo windyModelOf(String ident) =>
    windyModels[ident] ?? WindyModelInfo(ident: ident, modelName: ident);

/// Geographic coverage polygons per local model, ported from the reference
/// model classes (`bounds`).
const Map<String, List<List<List<double>>>> windyModelBounds = {
  'camsEu': [
    [
      [72, -25], [72, 45], [30, 45], [30, -25],
    ],
  ],
  'iconEu': [
    [
      [70.5, -23.5], [70.5, 62.5], [29.5, 62.5], [29.5, -23.5],
    ],
  ],
  'iconD2': [
    [
      [57.32, -3.88], [57.83, 2.23], [58.03, 8.64], [57.93, 15.41], [57.66, 20.27], [54.3, 19.48], [51.13, 18.84], [47.6, 18.24], [43.38, 17.56], [43.6, 14.16], [43.68, 9.15], [43.5, 3.7], [43.2, -0.3], [47.6, -1.2], [51.13, -2.05], [54.3, -2.9],
    ],
  ],
  'iconEuWaves': [
    [
      [66, -10.525], [66, 42.025], [29.95, 42.025], [29.95, -10.525],
    ],
  ],
  'bomAccess': [
    [
      [-65, 65], [-65, 180], [17, 180], [17, 65],
    ],
    [
      [-65, -180], [-65, -175], [17, -175], [17, -180],
    ],
  ],
  'bomAccessAd': [
    [
      [-29.47, 130], [-29.47, 142], [-39.5, 142], [-39.5, 130],
    ],
  ],
  'bomAccessBn': [
    [
      [-21.47, 145], [-21.47, 157], [-31.5, 157], [-31.5, 145],
    ],
  ],
  'bomAccessDn': [
    [
      [-7.97, 127], [-7.97, 139], [-18, 139], [-18, 127],
    ],
  ],
  'bomAccessNq': [
    [
      [-12.47, 139], [-12.47, 151], [-22.5, 151], [-22.5, 139],
    ],
  ],
  'bomAccessPh': [
    [
      [-26.97, 112], [-26.97, 124], [-37, 124], [-37, 112],
    ],
  ],
  'bomAccessSy': [
    [
      [-27.97, 144], [-27.97, 156], [-38, 156], [-38, 144],
    ],
  ],
  'bomAccessVt': [
    [
      [-33, 139], [-33, 151], [-46, 151], [-46, 139],
    ],
  ],
  'aromeAntilles': [
    [
      [22.9, -75.3], [22.9, -51.7], [9.7, -51.7], [9.7, -75.3],
    ],
  ],
  'aromeFrance': [
    [
      [54.676, -11.999], [55.248, -4.269], [55.389, 2.579], [55.209, 9.148], [54.679, 15.998], [46.483, 13.903], [37.5, 12.197], [37.85, 7.621], [38, 2.208], [37.879, -3.009], [37.497, -8.173], [46.095, -9.792],
    ],
  ],
  'aromeReunion': [
    [
      [-3.45, 32.73], [-3.45, 67.61], [-25.9, 67.61], [-25.9, 32.73],
    ],
  ],
  'arome': [
    [
      [54.676, -11.999], [55.248, -4.269], [55.389, 2.579], [55.209, 9.148], [54.679, 15.998], [46.483, 13.903], [37.5, 12.197], [37.85, 7.621], [38, 2.208], [37.879, -3.009], [37.497, -8.173], [46.095, -9.792],
    ],
  ],
  'nems': [
    [
      [58.08, -19.79], [58.08, 33.76], [32.01, 33.76], [32.01, -19.79],
    ],
  ],
  'namConus': [
    [
      [47.78, -134], [49.9, -125.15], [51.27, -116.89], [52.19, -107.7], [52.57, -98.94], [52.29, -88.68], [51.43, -79.14], [49.95, -69.97], [47.78, -61.1], [41.6, -64.6], [32, -68.75], [21.4, -72.4], [23.7, -84.83], [24.6, -97.7], [23.74, -110], [21.4, -122.7], [32, -126.2], [41.6, -130.5],
    ],
  ],
  'namHawaii': [
    [
      [23.09, -161.56], [23.09, -153.88], [18.08, -153.88], [18.08, -161.56],
    ],
  ],
  'namAlaska': [
    [
      [71.3, 171.8], [57.7, 160.9], [51, 172], [47.8, 180], [73, 180],
    ],
    [
      [47.8, -180], [43.2, -172.1], [46.1, -157], [45.7, -142.4], [49.7, -128.6], [51.5, -116.8], [53.2, -114.9], [66.6, -119], [73.6, -124], [75.3, -153.4], [73, -180],
    ],
  ],
  'hrrrConus': [
    [
      [47.78, -134], [49.9, -125.15], [51.27, -116.89], [52.19, -107.7], [52.57, -98.94], [52.29, -88.68], [51.43, -79.14], [49.95, -69.97], [47.78, -61.1], [41.6, -64.6], [32, -68.75], [21.4, -72.4], [23.7, -84.83], [24.6, -97.7], [23.74, -110], [21.4, -122.7], [32, -126.2], [41.6, -130.5],
    ],
  ],
  'hrrrAlaska': [
    [
      [55.7, 157], [51.2, 170.4], [46, 180], [71.6, 180], [65.8, 167],
    ],
    [
      [46, -180], [41.8, -175], [48.8, -160], [51.7, -145], [52, -129], [64.9, -125], [76, -116.5], [76, -158], [71.6, -180],
    ],
  ],
  'ukv': [
    [
      [61.3, -24.4], [62.7, -11], [62.9, 0.1], [61.85, 15.1], [54.7, 11.85], [45.1, 9.1], [45.6, 0.4], [45.6, -7.8], [44.7, -17], [54.7, -20.5],
    ],
  ],
  'jmaMsm': [
    [
      [47.6, 120], [47.6, 150], [22.4, 150], [22.4, 120],
    ],
  ],
  'jmaCwmWaves': [
    [
      [50, 120], [50, 150], [20, 150], [20, 120],
    ],
  ],
  'canHrdps': [
    [
      [66.57, -152.72], [69.81, -132.09], [70.59, -114.36], [68.37, -85.63], [64.55, -69.5], [59.07, -56.36], [47.91, -40.71], [39.15, -54.6], [27.27, -66.95], [36.52, -84.95], [40.39, -99.88], [41.54, -111.45], [39.62, -133.64], [55.16, -141.29],
    ],
  ],
  'canRdwpsWaves': [
    [
      [66.57, -152.72], [69.81, -132.09], [70.59, -114.36], [68.37, -85.63], [64.55, -69.5], [59.07, -56.36], [47.91, -40.71], [39.15, -54.6], [27.27, -66.95], [36.52, -84.95], [40.39, -99.88], [41.54, -111.45], [39.62, -133.64], [55.16, -141.29],
    ],
  ],
  'czeAladin': [
    [
      [56.139, 34.244], [56.674, 29.323], [56.975, 25.126], [57.178, 19.589], [57.178, 14.381], [56.975, 8.844], [56.674, 4.647], [56.262, 0.582], [55.547, -4.581], [52.382, -3.109], [48.582, -1.615], [44.174, -0.143], [38.694, 1.373], [39.07, 4.01], [39.462, 7.614], [39.716, 11.019], [39.851, 14.337], [39.868, 18.402], [39.783, 21.61], [39.462, 26.378], [39.104, 29.432], [48.305, 31.608],
    ],
  ],
};

/// Reference `pointIsInsidePolygon(point, polygon)`: ray casting on
/// `[lat, lon]` pairs.
bool windyPointInPolygon(double lat, double lon, List<List<double>> polygon) {
  var inside = false;
  for (var i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
    final ai = polygon[i][0], bi = polygon[i][1];
    final aj = polygon[j][0], bj = polygon[j][1];
    if ((bi > lon) != (bj > lon) &&
        lat < (aj - ai) * (lon - bi) / (bj - bi) + ai) {
      inside = !inside;
    }
  }
  return inside;
}

/// Reference `pointIsInBounds`: true when the point falls inside any of the
/// model's bounds polygons, or the model has no bounds.
bool windyPointInModelBounds(String ident, double lat, double lon) {
  final bounds = windyModelBounds[ident];
  if (bounds == null) return true;
  for (final poly in bounds) {
    if (windyPointInPolygon(lat, lon, poly)) return true;
  }
  return false;
}

/// Reference `betterProducts(coords, true)`: local products whose bounds
/// contain the point, in [windyLocalProducts] order.
List<String> windyBetterProducts(double lat, double lon) => [
  for (final p in windyLocalProducts)
    if (windyPointInModelBounds(p, lat, lon)) p,
];

/// Reference detail availability (`gt` in `detail.js`):
/// `['ecmwf','gfs','icon','mblue','ecmwfWaves','gfsWaves','cams',
///   ...betterProducts(coords, true)]`.
List<String> windyAvailProductsFor(double lat, double lon) => [
  'ecmwf',
  'gfs',
  'icon',
  'mblue',
  'ecmwfWaves',
  'gfsWaves',
  'cams',
  ...windyBetterProducts(lat, lon),
];

/// Reference `bestModelFromSameGroup(current, products)`.
String? windyBestModelFromSameGroup(String current, List<String> products) {
  if (current == 'icon' && products.contains('iconEu')) return 'iconEu';
  if (current == 'iconEu' && products.contains('icon')) return 'icon';
  if (current.contains('aromeFrance') &&
      products.contains('arome') &&
      current != 'arome') {
    // Reference: `e.includes('aromeFrance') && e.includes('arome')` — only
    // `aromeFrance` satisfies both includes checks (it contains 'arome').
    return 'arome';
  }
  if (current == 'cams' && products.contains('camsEu')) return 'camsEu';
  if (current == 'camsEu' && products.contains('cams')) return 'cams';
  return null;
}

/// Reference `getPointProducts(coords)`: in-bounds local air-point products
/// plus the global point products.
List<String> windyPointProductsFor(double lat, double lon) => [
  ...windyGlobalPointProducts,
  for (final p in windyBetterProducts(lat, lon))
    if (windyAirPointProducts.contains(p)) p,
];

/// Reference `hasMoreProducts(overlay)` / `getDefaultProduct(overlay)` —
/// lists the products supporting an overlay in [windyGlobalProducts] order
/// (kept for completeness of the model catalog logic).
String? windyDefaultProductForOverlay(
  String overlay,
  Map<String, List<String>> overlaysByProduct,
) {
  final supporting = [
    for (final p in windyGlobalProducts)
      if (overlaysByProduct[p]?.contains(overlay) ?? false) p,
  ];
  if (supporting.isEmpty) return null;
  return supporting.contains('ecmwf') ? 'ecmwf' : supporting.first;
}

/// Reference `isModelInProductSwitch(display, model)` (`Nr.l`):
///  * waves → wave products only,
///  * airq  → air-quality products only,
///  * else  → neither wave nor air-quality products.
bool windyIsModelInProductSwitch(String display, String model) {
  switch (display) {
    case 'waves':
      return windyWaveProducts.contains(model);
    case 'airq':
      return windyAirQualityProducts.contains(model);
    default:
      return !windyAirQualityProducts.contains(model) &&
          !windyWaveProducts.contains(model);
  }
}

/// Models offered by the reference model switch for [display]: the
/// availability list filtered by [windyIsModelInProductSwitch].
List<WindyModelInfo> windyModelsForDisplay(
  String display,
  List<String> availProducts,
) => [
  for (final p in availProducts)
    if (windyIsModelInProductSwitch(display, p))
      windyModels[p] ?? WindyModelInfo(ident: p, modelName: p),
];

/// Whether the model switch entry is disabled for [display]
/// (`['airgram','meteogram'].includes(display) && !supportsMeteogram`).
bool windyModelDisabledForDisplay(WindyModelInfo model, String display) =>
    (display == 'airgram' || display == 'meteogram') &&
    !model.supportsMeteogram;

/// Reference `(lat, lon)` normalization used by `getProduct`-style helpers.
(double, double) windyNormalizeLatLon(double lat, double lon) {
  var la = lat, lo = lon;
  while (lo > 180) {
    lo -= 360;
  }
  while (lo < -180) {
    lo += 360;
  }
  la = math.max(-90, math.min(90, la));
  return (la, lo);
}
