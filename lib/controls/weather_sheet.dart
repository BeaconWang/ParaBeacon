import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../data/flight_data_provider.dart';
import '../data/gcj02.dart';
import '../data/geocoding_service.dart';
import '../data/map_tile_cache.dart';
import '../data/offline_tiles_service.dart';
import '../data/chat_notification_service.dart';
import '../data/weather_alert_service.dart';
import '../data/weather_overlay_service.dart';
import '../data/weather_service.dart';
import '../data/weather_service_manager.dart';
import '../data/sensors/metar_observation.dart';
import '../data/sensors/metar_observation_service.dart';
import '../data/weather_favorites.dart';
import '../data/weather_providers.dart'
    show OpenMeteoProvider, WeatherFetchRequest, WeatherModel;
import '../data/weather_units.dart';
import '../data/windy_weather/windy_adapter.dart';
import '../data/windy_weather/windy_data.dart';
import '../data/windy_weather/windy_display.dart';
import '../data/windy_weather/windy_metrics.dart';
import '../data/windy_weather/windy_table.dart';
import '../l10n/app_localizations.dart';
import 'app_notice.dart';
import 'desktop_scrolling.dart';
import 'favorite_rename_dialog.dart';
import 'map_control.dart' show MapTileSource, MapTileSources;
import 'map_picker_sheet.dart';
import 'sheet_notice_host.dart';

/// Opens the Weather screen as a full-screen sheet: a nowcast panel, a
/// synchronized hourly detail table, a 16-day glance strip and a location
/// search bar (OpenStreetMap Nominatim).
///
/// All forecast state comes from the unified weather data layer
/// (weather_service_manager.dart): a single Open-Meteo request pulls the
/// full parameter set (with up to 92 past days and a selectable forecast
/// model) and fails over to the other providers if Open-Meteo is down.
Future<void> showWeatherSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: false,
    // Background driven by the theme's bottomSheetTheme (see other sheets).
    shape: const RoundedRectangleBorder(),
    constraints: const BoxConstraints.expand(),
    builder: (context) => const SheetNoticeHost(child: _WeatherSheet()),
  );
}

enum _Phase { loading, ready, error }

enum _ErrorKind { noFix, network }

enum _BottomTab { hourly, daily, profile }

/// Sentinel values for the favorites popup menu (the other entries carry a
/// [FavoritePlace]).
const String _kToggleFavorite = 'toggle-favorite';
const String _kRenameFavorite = 'rename-favorite';
const String _kManageFavorites = 'manage-favorites';
const String _kWeatherAlert = 'weather-alert';

class _WeatherSheet extends StatefulWidget {
  const _WeatherSheet();

  @override
  State<_WeatherSheet> createState() => _WeatherSheetState();
}

class _WeatherSheetState extends State<_WeatherSheet> {
  _Phase _phase = _Phase.loading;
  _ErrorKind _errorKind = _ErrorKind.noFix;
  WeatherData? _data;
  double? _lat;
  double? _lon;
  String? _placeName;

  // View / interaction state.
  int? _selectedHour; // null = "now" (current conditions)
  String _mapSourceId = MapPickerDefaults.tileSourceId;
  WeatherOverlayLayer _overlayLayer = WeatherOverlayLayer.none;
  WeatherOverlayGrid? _overlayGrid;
  bool _overlayLoading = false;
  String? _overlayKey;
  bool _showMetars = false;
  bool _metarsLoading = false;
  List<MetarObservation> _metars = const [];
  _BottomTab _bottomTab = _BottomTab.hourly;
  WeatherModel _model = WeatherModel.bestMatch;
  int _pastDays = 0;

  // Controller of the daily-glance strip, exposed to the mouse-wheel
  // horizontal scrolling helper (see MouseWheelHScroll).
  final ScrollController _dailyGlanceScroll = ScrollController();

  // Search state.
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  Timer? _searchDebounce;
  int _searchSeq = 0;
  bool _searchExpanded = false;
  bool _searching = false;
  bool _searchFailed = false;
  List<GeocodedPlace> _searchResults = const [];

  // True while a background re-fetch (model/unit/past-days/refresh/place)
  // updates the data — the previous forecast stays visible underneath.
  bool _refetching = false;

  // Saved locations (persisted across launches).
  final WeatherFavoritesStore _favorites = WeatherFavoritesStore.instance;

  // True while a device fix is being resolved for the "current location"
  // action.
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(_onSearchFocusChanged);
    _favorites.addListener(_onFavoritesChanged);
    _favorites.load();
    _load();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchFocus.removeListener(_onSearchFocusChanged);
    _searchController.dispose();
    _searchFocus.dispose();
    _dailyGlanceScroll.dispose();
    _favorites.removeListener(_onFavoritesChanged);
    super.dispose();
  }

  void _onFavoritesChanged() {
    if (mounted) setState(() {});
  }

  void _onSearchFocusChanged() {
    if (!mounted) return;
    if (_searchFocus.hasFocus) {
      if (!_searchExpanded) setState(() => _searchExpanded = true);
      return;
    }
    _searchDebounce?.cancel();
    _searchSeq++;
    setState(() {
      _searchExpanded = false;
      _searchResults = const [];
      _searchFailed = false;
      _searching = false;
    });
  }

  void _scheduleOverlayFetch(WeatherData? data) {
    final lat = _lat;
    final lon = _lon;
    if (_overlayLayer == WeatherOverlayLayer.none ||
        data == null ||
        lat == null ||
        lon == null) {
      return;
    }
    final slot = _selectedSlot ?? _nowSlot;
    if (slot == null) return;
    final key =
        '${_overlayLayer.name}|${_model.apiValue}|'
        '${lat.toStringAsFixed(4)}|${lon.toStringAsFixed(4)}|'
        '${slot.time.toIso8601String()}';
    if (key == _overlayKey) return;
    _overlayKey = key;
    final offset = data.utcOffsetSeconds ?? 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _overlayKey != key) return;
      _fetchOverlay(key, lat, lon, slot.time, offset);
    });
  }

  Future<void> _fetchOverlay(
    String key,
    double lat,
    double lon,
    DateTime time,
    int utcOffsetSeconds,
  ) async {
    setState(() => _overlayLoading = true);
    try {
      final grid = await WeatherOverlayService.instance.fetchGrid(
        lat: lat,
        lon: lon,
        localTime: time,
        utcOffsetSeconds: utcOffsetSeconds,
        layer: _overlayLayer,
        model: _model,
      );
      if (!mounted || _overlayKey != key) return;
      setState(() {
        _overlayGrid = grid;
        _overlayLoading = false;
      });
    } catch (_) {
      if (!mounted || _overlayKey != key) return;
      setState(() {
        _overlayGrid = null;
        _overlayLoading = false;
      });
    }
  }

  Future<void> _loadMetars() async {
    final lat = _lat;
    final lon = _lon;
    if (lat == null || lon == null) return;
    setState(() => _metarsLoading = true);
    final list = await MetarObservationService.instance.fetchNearby(
      lat: lat,
      lon: lon,
    );
    if (!mounted) return;
    setState(() {
      _metars = list;
      _metarsLoading = false;
    });
  }

  /// Expands the top bar into a full-width search line and focuses it.
  void _openSearch() {
    setState(() => _searchExpanded = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  // ── Data loading ─────────────────────────────────────────────────────────

  /// Resolves the location (searched place > live flight-data fix > one-shot
  /// device fix) and fetches the forecast for it.
  Future<void> _load({bool keepLocation = false}) async {
    if (!keepLocation || _lat == null || _lon == null) {
      setState(() {
        _phase = _Phase.loading;
        _data = null;
        _selectedHour = null;
      });

      // Read the live flight-data snapshot synchronously, before any await,
      // so the (possibly stale) context is only used while mounted.
      final fix = await _resolveCurrentFix();
      final lat = fix?.$1;
      final lon = fix?.$2;

      if (!mounted) return;
      if (lat == null || lon == null) {
        setState(() {
          _phase = _Phase.error;
          _errorKind = _ErrorKind.noFix;
        });
        return;
      }
      _lat = lat;
      _lon = lon;
      if (_placeName == null) {
        // Best-effort reverse geocode for a friendly header name.
        _reverseName(lat, lon);
      }
    } else {
      setState(() => _refetching = true);
    }

    try {
      final weather = await WeatherServiceManager.instance.fetch(
        lat: _lat!,
        lon: _lon!,
        pastDays: _pastDays,
        forecastDays: OpenMeteoHorizon.days,
        model: _model,
      );
      if (!mounted) return;
      setState(() {
        _phase = _Phase.ready;
        _data = weather;
        _selectedHour = null;
        _refetching = false;
      });
      if (_showMetars) unawaited(_loadMetars());
    } on WeatherException {
      if (!mounted) return;
      setState(() {
        if (_data == null) {
          _phase = _Phase.error;
          _errorKind = _ErrorKind.network;
        } else {
          // Keep showing the stale forecast; surface via the refetch flag.
          _refetching = false;
        }
      });
    }
  }

  /// Changes the query options and re-fetches (location unchanged).
  void _refetch({WeatherModel? model, int? pastDays}) {
    if (!mounted) return;
    setState(() {
      if (model != null) _model = model;
      if (pastDays != null) _pastDays = pastDays;
    });
    _load(keepLocation: true);
  }

  /// A unit preference changed: the API is re-requested with the new unit
  /// parameters (server-side conversion keeps the data exact).
  void _onUnitsChanged() {
    if (!mounted) return;
    if (_lat != null && _lon != null) _load(keepLocation: true);
  }

  Future<void> _reverseName(double lat, double lon) async {
    final name = await GeocodingService.instance.reverseName(
      lat: lat,
      lon: lon,
      language: _languageCode(),
    );
    if (!mounted || name == null || _placeName != null) return;
    setState(() => _placeName = name);
  }

  /// The device's current position: the live flight-data fix when it has one,
  /// otherwise a one-shot device fix. Null when neither is available.
  ///
  /// The flight-data snapshot is read synchronously (before any await) so the
  /// possibly-stale context is only touched while mounted.
  Future<(double, double)?> _resolveCurrentFix() async {
    final data = FlightDataProvider.transformerOf(context).data;
    final hasLiveFix =
        data.hasFix && (data.latitude != 0.0 || data.longitude != 0.0);
    if (hasLiveFix) return (data.latitude, data.longitude);
    return _oneShotFix();
  }

  /// One-shot device position fix; null when permissions/services are off or
  /// the platform cannot provide a fix (e.g. desktop without location).
  Future<(double, double)?> _oneShotFix() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 12),
        ),
      );
      return (pos.latitude, pos.longitude);
    } catch (_) {
      return null;
    }
  }

  // ── Search ───────────────────────────────────────────────────────────────

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    if (value.trim().isEmpty) {
      _searchSeq++;
      setState(() {
        _searchResults = const [];
        _searchFailed = false;
        _searching = false;
      });
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      _runSearch(value);
    });
  }

  /// Keyboard "search" action: skip the debounce and query right away while
  /// keeping the field focused so the results stay visible and selectable.
  void _onSearchSubmitted(String value) {
    _searchDebounce?.cancel();
    final query = value.trim();
    if (query.isEmpty) return;
    _runSearch(query);
  }

  Future<void> _runSearch(String query) async {
    if (!_searchExpanded) return;
    final seq = ++_searchSeq;
    setState(() {
      _searching = true;
      _searchFailed = false;
    });
    try {
      final results = await GeocodingService.instance.search(
        query,
        language: _languageCode(),
        lat: _lat ?? 0,
        lon: _lon ?? 0,
      );
      if (!mounted || !_searchExpanded || seq != _searchSeq) return;
      setState(() {
        _searching = false;
        _searchResults = results;
      });
    } on WeatherException {
      if (!mounted || !_searchExpanded || seq != _searchSeq) return;
      setState(() {
        _searching = false;
        _searchFailed = true;
        _searchResults = const [];
      });
    }
  }

  void _selectPlace(GeocodedPlace place) {
    _searchDebounce?.cancel();
    _searchSeq++;
    _searchFocus.unfocus();
    setState(() {
      _searchResults = const [];
      _searchController.text = place.name;
      _placeName = place.name;
      _lat = place.lat;
      _lon = place.lon;
      _overlayGrid = null;
      _overlayKey = null;
      _overlayLoading = false;
      _metars = const [];
      _metarsLoading = false;
    });
    _load(keepLocation: true);
  }

  /// Opens the map picker and, when the user confirms a spot, re-fetches the
  /// forecast for it. The picker hands back WGS-84 coordinates.
  Future<void> _pickOnMap() async {
    _searchFocus.unfocus();
    final picked = await showMapPickerSheet(
      context,
      initialLat: _lat,
      initialLon: _lon,
      initialTileSourceId: MapPickerDefaults.tileSourceId,
      resolveCurrentLocation: _resolveCurrentFix,
    );
    if (!mounted) return;
    // The picker may have changed the basemap; mirror it behind the forecast.
    final sourceId = MapPickerDefaults.tileSourceId;
    if (sourceId != _mapSourceId) setState(() => _mapSourceId = sourceId);
    if (picked == null) return;
    _applyLocation(picked.$1, picked.$2);
    await _load(keepLocation: true);
  }

  /// Points the forecast at [lat]/[lon] with [name] as the header label; when
  /// no name is given the coordinates show until a reverse geocode resolves.
  void _applyLocation(double lat, double lon, {String? name}) {
    setState(() {
      _searchResults = const [];
      _searchFailed = false;
      _searchController.clear();
      _lat = lat;
      _lon = lon;
      _placeName = name;
      _overlayGrid = null;
      _overlayKey = null;
      _overlayLoading = false;
      _metars = const [];
      _metarsLoading = false;
    });
    if (name == null) _reverseName(lat, lon);
  }

  /// Resets the forecast to the device's current position.
  Future<void> _useCurrentLocation() async {
    _searchFocus.unfocus();
    if (_locating) return;
    setState(() => _locating = true);
    final fix = await _resolveCurrentFix();
    if (!mounted) return;
    setState(() => _locating = false);
    final l10n = AppLocalizations.of(context);
    if (fix == null) {
      _snack(l10n.weatherNoGps);
      return;
    }
    _applyLocation(fix.$1, fix.$2);
    await _load(keepLocation: true);
  }

  // ── Favorites ────────────────────────────────────────────────────────────

  /// Saves the current location, or removes it when already saved.
  Future<void> _toggleFavorite() async {
    final lat = _lat;
    final lon = _lon;
    if (lat == null || lon == null) return;
    final l10n = AppLocalizations.of(context);
    if (_favorites.contains(lat, lon)) {
      await _favorites.removeSpot(lat, lon);
      if (mounted) _snack(l10n.weatherFavoriteRemoved);
      return;
    }
    final place = FavoritePlace.create(
      name: _placeName ?? _coordsLabel(),
      lat: lat,
      lon: lon,
    );
    if (place == null) return;
    await _favorites.add(place);
    if (mounted) _snack(l10n.weatherFavoriteSaved(place.name));
  }

  /// Opens the saved-locations list and loads the chosen entry.
  Future<void> _showFavoritesSheet() async {
    _searchFocus.unfocus();
    final picked = await showModalBottomSheet<FavoritePlace>(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        final l10n = AppLocalizations.of(sheetContext);
        return SafeArea(
          child: AnimatedBuilder(
            animation: _favorites,
            builder: (context, _) {
              final places = _favorites.places;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                    child: Text(
                      l10n.weatherFavorites,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  if (places.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                      child: Text(l10n.weatherFavoritesEmpty),
                    )
                  else
                    Flexible(
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: places.length,
                        itemBuilder: (context, i) {
                          final p = places[i];
                          return ListTile(
                            leading: const Icon(Icons.star, size: 20),
                            title: Text(
                              p.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(_formatCoords(p.lat, p.lon)),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(
                                    Icons.drive_file_rename_outline,
                                    size: 20,
                                  ),
                                  tooltip: l10n.weatherFavoriteRename,
                                  onPressed: () => _renameFavorite(p),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    size: 20,
                                  ),
                                  tooltip: l10n.delete,
                                  onPressed: () =>
                                      _favorites.removeSpot(p.lat, p.lon),
                                ),
                              ],
                            ),
                            onTap: () => Navigator.of(context).pop(p),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 8),
                ],
              );
            },
          ),
        );
      },
    );
    if (!mounted || picked == null) return;
    _applyLocation(picked.lat, picked.lon, name: picked.name);
    await _load(keepLocation: true);
  }

  /// Prompts for a new name for [place] and applies it. The header label
  /// follows along when the renamed favorite is the location on screen.
  Future<void> _renameFavorite(FavoritePlace place) async {
    final newName = await showFavoriteRenameDialog(
      context,
      place,
      coordsLabel: _formatCoords(place.lat, place.lon),
    );
    if (!mounted || newName == null) return;
    // Keep the header in sync when the renamed entry is the active spot.
    final lat = _lat;
    final lon = _lon;
    if (lat == null || lon == null) return;
    final activeIndex = _favorites.indexOfSpot(lat, lon);
    if (activeIndex >= 0 &&
        activeIndex == _favorites.indexOfSpot(place.lat, place.lon)) {
      setState(() => _placeName = newName);
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    AppNotice.show(message);
  }

  String _languageCode() => Localizations.localeOf(context).languageCode;

  // ── Derived state ────────────────────────────────────────────────────────

  WeatherUnits get _units => WeatherUnitSettings.instance.units;

  /// The hour the view is pointed at: the scrubbed slot, or null for "now".
  WeatherHour? get _selectedSlot {
    final data = _data;
    final idx = _selectedHour;
    if (data == null || idx == null) return null;
    if (idx < 0 || idx >= data.hourly.length) return null;
    return data.hourly[idx];
  }

  // ── Formatting ───────────────────────────────────────────────────────────

  String _fmtWind(double v) => '${v.round()} ${_units.wind.symbol}';
  String _fmtGust(double v) => 'G ${v.round()}';
  String _fmtTemp(double v) => '${v.round()}${_units.temperature.symbol}';

  String _fmtAmount(double v) =>
      '${v.toStringAsFixed(_units.precipitation == PrecipitationUnit.inch ? 2 : 1)} '
      '${_units.precipitation.symbol}';

  String _fmtHour(BuildContext context, DateTime t) {
    final locale = Localizations.localeOf(context).toString();
    return DateFormat('HH:mm', locale).format(t);
  }

  String _coordsLabel() {
    final lat = _lat;
    final lon = _lon;
    if (lat == null || lon == null) return '';
    return _formatCoords(lat, lon);
  }

  static String _formatCoords(double lat, double lon) {
    final latHemi = lat >= 0 ? 'N' : 'S';
    final lonHemi = lon >= 0 ? 'E' : 'W';
    return '${lat.abs().toStringAsFixed(3)}°$latHemi '
        '${lon.abs().toStringAsFixed(3)}°$lonHemi';
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AnimatedBuilder(
      animation: WeatherUnitSettings.instance,
      builder: (context, _) {
        final lat = _lat;
        final lon = _lon;
        final sourceId = _mapSourceId;
        final showMap =
            lat != null && lon != null && !MapTileSources.byId(sourceId).isNone;
        // Map backdrop centred on the forecast location, darkened by a scrim
        // so the white foreground chrome stays readable.
        _scheduleOverlayFetch(_data);
        return Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF0C1B3A), Color(0xFF040917)],
                ),
              ),
            ),
            if (showMap)
              _WeatherMapBackground(
                lat: lat,
                lon: lon,
                sourceId: sourceId,
                overlayLayer: _overlayLayer,
                overlayGrid: _overlayGrid,
                metars: _showMetars ? _metars : const [],
              ),
            if (showMap)
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x99101F3F),
                      Color(0xB30C1B3A),
                      Color(0xE6040917),
                    ],
                    stops: [0.0, 0.45, 1.0],
                  ),
                ),
              ),
            SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildTopBar(l10n),
                  if (_searchResults.isNotEmpty || _searchFailed)
                    TapRegion(
                      groupId: EditableText,
                      child: _buildSearchResults(l10n),
                    ),
                  Expanded(
                    child: switch (_phase) {
                      _Phase.loading => _buildLoading(l10n),
                      _Phase.error => _buildError(l10n),
                      _Phase.ready => _buildReady(l10n),
                    },
                  ),
                  _buildBottomPanel(l10n),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  // ── Top bar (search + actions) ───────────────────────────────────────────

  Widget _buildTopBar(AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 4),
      child: _searchExpanded
          ? Row(children: [Expanded(child: _buildSearchField(l10n))])
          : Row(
              children: [
                _actionButton(
                  icon: Icons.search,
                  tooltip: l10n.weatherSearchHint,
                  onPressed: _openSearch,
                ),
                const Spacer(),
                _actionButton(
                  icon: _locating ? null : Icons.my_location,
                  busy: _locating,
                  tooltip: l10n.mapPickerMyLocation,
                  onPressed: _locating ? null : _useCurrentLocation,
                ),
                _actionButton(
                  icon: Icons.pin_drop_outlined,
                  tooltip: l10n.weatherPickOnMap,
                  onPressed: _pickOnMap,
                ),
                _buildMapSourceButton(l10n),
                _buildFavoritesButton(l10n),
                _actionButton(
                  icon: Icons.straighten,
                  color: _refetching ? Colors.orangeAccent : Colors.white70,
                  tooltip: l10n.weatherUnits,
                  onPressed: _showUnitsSheet,
                ),
                _actionButton(
                  icon: Icons.refresh,
                  tooltip: l10n.weatherRefresh,
                  onPressed: _phase == _Phase.loading
                      ? null
                      : () => _load(keepLocation: true),
                ),
                _actionButton(
                  icon: Icons.close,
                  tooltip: l10n.close,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
    );
  }

  /// Compact top-bar action: the bar carries seven actions next to the search
  /// field, so the default IconButton padding would overflow narrow screens.
  Widget _actionButton({
    required IconData? icon,
    required String tooltip,
    required VoidCallback? onPressed,
    Color color = Colors.white70,
    bool busy = false,
  }) {
    return IconButton(
      icon: busy
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white70,
              ),
            )
          : Icon(icon, color: color),
      iconSize: 22,
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints.tightFor(width: 40, height: 40),
      tooltip: tooltip,
      onPressed: onPressed,
    );
  }

  /// Map-layer button: basemap, weather overlay and METAR toggle.
  Widget _buildMapSourceButton(AppLocalizations l10n) {
    return IconButton(
      tooltip: l10n.settingMapSource,
      padding: EdgeInsets.zero,
      iconSize: 22,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints.tightFor(width: 40, height: 40),
      icon: Icon(
        Icons.layers_outlined,
        color: _overlayLayer != WeatherOverlayLayer.none || _showMetars
            ? Colors.orangeAccent
            : Colors.white70,
      ),
      onPressed: _showMapLayersSheet,
    );
  }

  Future<void> _showMapLayersSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxHeight: 560),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          void refreshSheet() => setSheetState(() {});
          final l10n = AppLocalizations.of(sheetContext);
          return SafeArea(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              children: [
                Text(
                  'Weather overlay',
                  style: Theme.of(sheetContext).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final layer in WeatherOverlayLayer.values)
                      ChoiceChip(
                        label: Text(layer.label),
                        selected: _overlayLayer == layer,
                        onSelected: (_) {
                          setState(() {
                            _overlayLayer = layer;
                            _overlayKey = null;
                            _overlayGrid = null;
                            _overlayLoading = false;
                          });
                          refreshSheet();
                        },
                      ),
                  ],
                ),
                if (_overlayLoading)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: LinearProgressIndicator(minHeight: 2),
                  )
                else if (_overlayLayer != WeatherOverlayLayer.none)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '${_overlayLayer.label} · ${_overlayLayer.unit} · '
                      'Open-Meteo grid, synced with the selected hour',
                      style: Theme.of(sheetContext).textTheme.bodySmall,
                    ),
                  ),
                const SizedBox(height: 8),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.cloud_outlined),
                  title: const Text('Nearby METAR observations'),
                  subtitle: const Text(
                    'Decoded winds, clouds, visibility, QNH',
                  ),
                  value: _showMetars,
                  onChanged: (v) {
                    setState(() => _showMetars = v);
                    refreshSheet();
                    if (v) _loadMetars();
                  },
                ),
                const Divider(),
                Text(
                  l10n.settingMapSource,
                  style: Theme.of(sheetContext).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                for (final s in MapTileSources.all)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      s.id == _mapSourceId
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      size: 20,
                    ),
                    title: Text(_sourceLabel(l10n, s.id)),
                    onTap: () {
                      if (s.id == _mapSourceId) return;
                      MapPickerDefaults.rememberSource(s.id);
                      setState(() => _mapSourceId = s.id);
                      refreshSheet();
                    },
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Edits the saved-spot flyable-window alert rule for the active location.
  Future<void> _editWeatherAlert() async {
    final lat = _lat;
    final lon = _lon;
    if (lat == null || lon == null) return;
    await WeatherAlertStore.instance.load();
    if (!mounted) return;
    final existing = WeatherAlertStore.instance.ruleFor(lat, lon);
    var draft =
        existing ??
        WeatherAlertRule(
          name: _placeName ?? _coordsLabel(),
          lat: lat,
          lon: lon,
        );
    final saved = await showDialog<WeatherAlertRule>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Weather alert'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  draft.name,
                  style: Theme.of(dialogContext).textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  'Notify once a day when a daylight hour in the next 48 h '
                  'stays within all limits below.',
                  style: Theme.of(dialogContext).textTheme.bodySmall,
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Enabled'),
                  value: draft.enabled,
                  onChanged: (v) =>
                      setDialogState(() => draft = draft.copyWith(enabled: v)),
                ),
                _alertSlider(
                  dialogContext,
                  setDialogState,
                  'Max wind (km/h)',
                  draft.maxWindKmh,
                  5,
                  60,
                  (v) => draft = draft.copyWith(maxWindKmh: v),
                ),
                _alertSlider(
                  dialogContext,
                  setDialogState,
                  'Max gust (km/h)',
                  draft.maxGustKmh,
                  10,
                  90,
                  (v) => draft = draft.copyWith(maxGustKmh: v),
                ),
                _alertSlider(
                  dialogContext,
                  setDialogState,
                  'Max rain chance (%)',
                  draft.maxPrecipProb,
                  0,
                  100,
                  (v) => draft = draft.copyWith(maxPrecipProb: v),
                ),
                _alertSlider(
                  dialogContext,
                  setDialogState,
                  'Min CAPE (J/kg)',
                  draft.minCape,
                  0,
                  2000,
                  (v) => draft = draft.copyWith(minCape: v),
                ),
                if (existing != null)
                  TextButton.icon(
                    onPressed: () async {
                      await WeatherAlertStore.instance.removeRule(lat, lon);
                      if (dialogContext.mounted) {
                        Navigator.of(dialogContext).pop();
                      }
                    },
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('Delete alert'),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(draft),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (saved == null || !mounted) return;
    await WeatherAlertStore.instance.setRule(saved);
    if (saved.enabled) {
      await ChatNotificationService.instance.requestPermission();
      unawaited(WeatherAlertService.instance.checkNow());
    }
    if (mounted) AppNotice.show('Weather alert saved for ${saved.name}');
  }

  Widget _alertSlider(
    BuildContext context,
    StateSetter setDialogState,
    String label,
    double value,
    double min,
    double max,
    ValueChanged<double> onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(label)),
            Text('${value.round()}'),
          ],
        ),
        Slider(
          value: value.clamp(min, max).toDouble(),
          min: min,
          max: max,
          divisions: (max - min).round().clamp(1, 200),
          onChanged: (v) => setDialogState(() => onChanged(v)),
        ),
      ],
    );
  }

  Future<void> _showModelComparison() async {
    final lat = _lat;
    final lon = _lon;
    if (lat == null || lon == null) return;
    final slot = _selectedSlot ?? _nowSlot;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => _ModelComparisonSheet(
        lat: lat,
        lon: lon,
        units: _units,
        referenceTime: slot?.time,
      ),
    );
  }

  String _sourceLabel(AppLocalizations l10n, String id) => switch (id) {
    'none' => l10n.settingMapSourceNone,
    'osm' => l10n.settingMapSourceOsm,
    'osmfr' => l10n.settingMapSourceOsmFr,
    'carto-dark' => l10n.settingMapSourceCartoDark,
    'carto-voyager' => l10n.settingMapSourceCartoVoyager,
    'google' => l10n.settingMapSourceGoogle,
    'google-sat' => l10n.settingMapSourceGoogleSat,
    'amap' => l10n.settingMapSourceAmap,
    'amap-sat' => l10n.settingMapSourceAmapSat,
    _ => MapTileSources.byId(id).label,
  };

  /// Favorites menu: save/un-save the active location, plus the saved list
  /// (tap an entry to load its forecast).
  Widget _buildFavoritesButton(AppLocalizations l10n) {
    final lat = _lat;
    final lon = _lon;
    final hasLocation = lat != null && lon != null;
    final saved = hasLocation && _favorites.contains(lat, lon);
    final places = _favorites.places;
    return PopupMenuButton<Object>(
      icon: Icon(
        saved ? Icons.star : Icons.star_border,
        size: 22,
        color: saved ? Colors.amberAccent : Colors.white70,
      ),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 180, maxWidth: 320),
      tooltip: l10n.weatherFavorites,
      onSelected: (value) {
        if (value is FavoritePlace) {
          _applyLocation(value.lat, value.lon, name: value.name);
          _load(keepLocation: true);
        } else if (value == _kToggleFavorite) {
          _toggleFavorite();
        } else if (value == _kRenameFavorite) {
          if (lat == null || lon == null) return;
          final index = _favorites.indexOfSpot(lat, lon);
          if (index >= 0) _renameFavorite(_favorites.places[index]);
        } else if (value == _kWeatherAlert) {
          _editWeatherAlert();
        } else if (value == _kManageFavorites) {
          _showFavoritesSheet();
        }
      },
      itemBuilder: (context) => [
        if (hasLocation)
          PopupMenuItem<Object>(
            value: _kToggleFavorite,
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(saved ? Icons.star_outline : Icons.star, size: 20),
              title: Text(
                saved ? l10n.weatherFavoriteRemove : l10n.weatherFavoriteAdd,
              ),
            ),
          ),
        if (saved)
          PopupMenuItem<Object>(
            value: _kRenameFavorite,
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.drive_file_rename_outline, size: 20),
              title: Text(l10n.weatherFavoriteRename),
            ),
          ),
        if (hasLocation)
          PopupMenuItem<Object>(
            value: _kWeatherAlert,
            child: const ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.notifications_active_outlined, size: 20),
              title: Text('Weather alert for this spot'),
            ),
          ),
        if (places.isEmpty)
          PopupMenuItem<Object>(
            enabled: false,
            child: Text(l10n.weatherFavoritesEmpty),
          )
        else ...[
          const PopupMenuDivider(),
          for (final p in places)
            PopupMenuItem<Object>(
              value: p,
              child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          const PopupMenuDivider(),
          PopupMenuItem<Object>(
            value: _kManageFavorites,
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.edit_outlined, size: 20),
              title: Text(l10n.weatherFavoritesManage),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSearchField(AppLocalizations l10n) {
    return Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.black.withAlpha(90),
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        children: [
          const Icon(Icons.search, size: 20, color: Colors.white70),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocus,
              groupId: EditableText,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              textInputAction: TextInputAction.search,
              onTapOutside: (_) => _searchFocus.unfocus(),
              // Keep focus: the default submit behavior unfocuses on search,
              // which would collapse the bar and hide the results.
              onEditingComplete: () {},
              onSubmitted: _onSearchSubmitted,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: l10n.weatherSearchHint,
                hintStyle: TextStyle(color: Colors.white.withAlpha(110)),
              ),
            ),
          ),
          if (_searching)
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white70,
              ),
            )
          else if (_searchController.text.isNotEmpty)
            GestureDetector(
              onTap: () {
                _searchController.clear();
                _onSearchChanged('');
              },
              child: const Icon(Icons.close, size: 16, color: Colors.white54),
            ),
        ],
      ),
    );
  }

  Widget _buildSearchResults(AppLocalizations l10n) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      constraints: const BoxConstraints(maxHeight: 240),
      decoration: BoxDecoration(
        color: const Color(0xE6101B33),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white24),
      ),
      child: _searchFailed
          ? Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                l10n.weatherSearchFailed,
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
            )
          : _searchResults.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                l10n.weatherNoResults,
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
            )
          : ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 4),
              itemCount: _searchResults.length,
              itemBuilder: (context, i) {
                final place = _searchResults[i];
                return ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.place_outlined,
                    size: 18,
                    color: Colors.white54,
                  ),
                  title: Text(
                    place.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                  ),
                  subtitle: Text(
                    place.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withAlpha(130),
                      fontSize: 11,
                    ),
                  ),
                  onTap: () => _selectPlace(place),
                );
              },
            ),
    );
  }

  // ── Loading / error ──────────────────────────────────────────────────────

  Widget _buildLoading(AppLocalizations l10n) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(color: Colors.white70),
          const SizedBox(height: 12),
          Text(
            l10n.weatherSubtitle,
            style: TextStyle(color: Colors.white.withAlpha(160)),
          ),
        ],
      ),
    );
  }

  Widget _buildError(AppLocalizations l10n) {
    final (icon, message) = switch (_errorKind) {
      _ErrorKind.noFix => (Icons.location_disabled_outlined, l10n.weatherNoGps),
      _ErrorKind.network => (Icons.cloud_off_outlined, l10n.weatherLoadFailed),
    };
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: Colors.white70),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white.withAlpha(200)),
            ),
          ),
          const SizedBox(height: 16),
          // When there is no fix, offer the location search as the escape
          // hatch (desktop without GPS can still browse forecasts).
          if (_errorKind == _ErrorKind.noFix)
            OutlinedButton.icon(
              icon: const Icon(Icons.search, size: 18),
              label: Text(l10n.weatherSearchHint),
              style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
              onPressed: () => _searchFocus.requestFocus(),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.refresh, size: 18),
            label: Text(l10n.weatherRetry),
            style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
            onPressed: _load,
          ),
        ],
      ),
    );
  }

  // ── Ready layout ─────────────────────────────────────────────────────────

  Widget _buildReady(AppLocalizations l10n) {
    final data = _data!;
    final slot = _selectedSlot ?? _nowSlot;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_showMetars) ...[
            _MetarObservationCard(
              loading: _metarsLoading,
              observations: _metars,
              onRefresh: _loadMetars,
            ),
            const SizedBox(height: 10),
          ],
          if (_overlayLayer != WeatherOverlayLayer.none) ...[
            _buildOverlayBanner(),
            const SizedBox(height: 8),
          ],
          _NowcastPanel(
            data: data,
            slot: _selectedSlot,
            units: _units,
            placeName: _placeName ?? _coordsLabel(),
            timezone: data.timezone,
            fmtWind: _fmtWind,
            fmtGust: _fmtGust,
            fmtTemp: _fmtTemp,
            fmtHour: (t) => _fmtHour(context, t),
            onBackToNow: _selectedHour != null
                ? () => setState(() => _selectedHour = null)
                : null,
          ),
          if (data.daily.isNotEmpty) ...[
            const SizedBox(height: 10),
            _ForecastSection(
              days: data.daily,
              hours: data.hourly,
              anchorIndex: _hourlySelection,
              nowIndex: _nowIndex,
              timeLabel: _selectedSlot == null
                  ? l10n.weatherNow
                  : _fmtHour(context, _selectedSlot!.time),
              units: _units,
              locale: Localizations.localeOf(context).toString(),
              fmtWind: _fmtWind,
              fmtTemp: _fmtTemp,
              fmtAmount: _fmtAmount,
              elevation: data.elevation,
              currentTime: data.currentTime,
              selectedDate: slot?.time ?? data.daily.first.date,
              onSelectDay: _selectDay,
              onSelectHour: (i) => setState(() => _selectedHour = i),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOverlayBanner() {
    final layer = _overlayLayer;
    final grid = _overlayGrid;
    final values =
        grid?.values.whereType<double>().toList() ?? const <double>[];
    final min = values.isEmpty ? null : values.reduce(math.min);
    final max = values.isEmpty ? null : values.reduce(math.max);
    final text = _overlayLoading
        ? '${layer.label}: loading…'
        : grid == null || min == null || max == null
        ? '${layer.label}: overlay unavailable'
        : '${layer.label} (${layer.unit}) · '
              '${min.round()}–${max.round()} · synced with selected hour';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withAlpha(120),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        children: [
          const Icon(Icons.layers, size: 14, color: Colors.orangeAccent),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ),
          GestureDetector(
            onTap: () => setState(() {
              _overlayLayer = WeatherOverlayLayer.none;
              _overlayGrid = null;
              _overlayLoading = false;
              _overlayKey = null;
            }),
            child: const Padding(
              padding: EdgeInsets.all(2),
              child: Icon(Icons.close, size: 14, color: Colors.white54),
            ),
          ),
        ],
      ),
    );
  }

  /// The hourly sample covering "now": the first one not before the
  /// provider's current time.
  WeatherHour? get _nowSlot {
    final data = _data;
    final now = data?.currentTime;
    if (data == null || now == null) return null;
    for (final hour in data.hourly) {
      if (!hour.time.isBefore(now)) return hour;
    }
    return data.hourly.isEmpty ? null : data.hourly.last;
  }

  /// Index of [_nowSlot] in the hourly series, or -1 when unknown (the wind
  /// grid dims the columns before it).
  int get _nowIndex {
    final data = _data;
    final now = data?.currentTime;
    if (data == null || now == null) return -1;
    return data.hourly.indexWhere((h) => !h.time.isBefore(now));
  }

  /// Points the panel at [day], keeping the hour of day currently in view so
  /// the wind profile stays comparable from one day to the next.
  void _selectDay(DateTime day) {
    final data = _data;
    if (data == null) return;
    final reference = (_selectedSlot ?? _nowSlot)?.time ?? data.currentTime;
    final targetHour = reference?.hour ?? 12;
    var best = -1;
    var bestDelta = 1 << 30;
    for (var i = 0; i < data.hourly.length; i++) {
      final t = data.hourly[i].time;
      if (t.year != day.year || t.month != day.month || t.day != day.day) {
        continue;
      }
      final delta = (t.hour - targetHour).abs();
      if (delta < bestDelta) {
        bestDelta = delta;
        best = i;
      }
    }
    if (best >= 0) setState(() => _selectedHour = best);
  }

  // ── Bottom overlay panel (hourly detail / daily glance) ──────────────────

  Widget _buildBottomPanel(AppLocalizations l10n) {
    final data = _data;

    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withAlpha(120),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border(top: BorderSide(color: Colors.white.withAlpha(40))),
      ),
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Tab + settings row.
          Row(
            children: [
              _pillToggle(
                l10n.weatherHourlyDetail,
                selected: _bottomTab == _BottomTab.hourly,
                onTap: () => setState(() => _bottomTab = _BottomTab.hourly),
              ),
              const SizedBox(width: 6),
              _pillToggle(
                l10n.weatherTabDaily,
                selected: _bottomTab == _BottomTab.daily,
                onTap: () => setState(() => _bottomTab = _BottomTab.daily),
              ),
              const SizedBox(width: 4),
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => setState(() => _bottomTab = _BottomTab.profile),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: _bottomTab == _BottomTab.profile
                        ? Colors.white.withAlpha(50)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _bottomTab == _BottomTab.profile
                          ? Colors.white54
                          : Colors.white24,
                    ),
                  ),
                  child: const Icon(
                    Icons.show_chart,
                    size: 14,
                    color: Colors.white70,
                  ),
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Compare forecast models',
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(
                  width: 28,
                  height: 28,
                ),
                iconSize: 16,
                color: Colors.white70,
                icon: const Icon(Icons.compare_arrows),
                onPressed: _showModelComparison,
              ),
              const SizedBox(width: 2),
              _modelChip(l10n),
              const SizedBox(width: 4),
              _pastDaysChip(l10n),
            ],
          ),
          if (_refetching)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 2),
              child: LinearProgressIndicator(
                minHeight: 2,
                color: Colors.orangeAccent,
                backgroundColor: Colors.transparent,
              ),
            ),
          if (data != null) ...[
            const SizedBox(height: 2),
            SizedBox(
              height: switch (_bottomTab) {
                _BottomTab.hourly => _HourlyDetailTable.tableHeight,
                _BottomTab.daily => 118,
                _BottomTab.profile => 210,
              },
              child: switch (_bottomTab) {
                _BottomTab.hourly => _HourlyDetailTable(
                  hours: data.hourly,
                  currentTime: data.currentTime,
                  selectedIndex: _hourlySelection,
                  onSelect: (i) => setState(() => _selectedHour = i),
                ),
                _BottomTab.daily => MouseWheelHScroll(
                  controller: _dailyGlanceScroll,
                  child: ScrollConfiguration(
                    behavior: const MouseDragScrollBehavior(),
                    child: _buildDailyGlance(data, l10n),
                  ),
                ),
                _BottomTab.profile => _VerticalProfileChart(
                  data: data,
                  hour: _selectedSlot ?? _nowSlot,
                  units: _units,
                ),
              },
            ),
          ] else ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 60,
              child: Center(
                child: Text(
                  l10n.weatherSubtitle,
                  style: TextStyle(
                    color: Colors.white.withAlpha(140),
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ],
          _buildAttribution(l10n, data),
        ],
      ),
    );
  }

  /// Index the hourly detail selection points at: the scrubbed hour, or "now".
  int get _hourlySelection {
    final idx = _selectedHour;
    if (idx != null) return idx;
    final data = _data;
    final t = data?.currentTime;
    if (data == null || t == null) return 0;
    final i = data.hourly.indexWhere((h) => !h.time.isBefore(t));
    return i < 0 ? 0 : i;
  }

  Widget _pillToggle(
    String label, {
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        decoration: BoxDecoration(
          color: selected ? Colors.white.withAlpha(50) : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? Colors.white54 : Colors.white24),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : Colors.white70,
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }

  Widget _modelChip(AppLocalizations l10n) {
    return PopupMenuButton<WeatherModel>(
      tooltip: l10n.weatherModel,
      color: const Color(0xE6101B33),
      onSelected: (m) => _refetch(model: m),
      itemBuilder: (context) => [
        for (final m in WeatherModel.values)
          PopupMenuItem(
            value: m,
            child: Row(
              children: [
                Icon(
                  m == _model ? Icons.check : Icons.model_training,
                  size: 16,
                  color: m == _model ? Colors.orangeAccent : Colors.white54,
                ),
                const SizedBox(width: 8),
                Text(
                  m.label,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.model_training, size: 13, color: Colors.white70),
            const SizedBox(width: 4),
            Text(
              _model.label,
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pastDaysChip(AppLocalizations l10n) {
    final label = _pastDays == 0
        ? l10n.weatherPastDaysOff
        : l10n.weatherPastDaysShort(_pastDays);
    return PopupMenuButton<int>(
      tooltip: l10n.weatherPastDays,
      color: const Color(0xE6101B33),
      onSelected: (d) => _refetch(pastDays: d),
      itemBuilder: (context) => [
        for (final d in const [0, 3, 7, 30, 92])
          PopupMenuItem(
            value: d,
            child: Row(
              children: [
                Icon(
                  d == _pastDays ? Icons.check : Icons.history,
                  size: 16,
                  color: d == _pastDays ? Colors.orangeAccent : Colors.white54,
                ),
                const SizedBox(width: 8),
                Text(
                  d == 0
                      ? l10n.weatherPastDaysOff
                      : l10n.weatherPastDaysShort(d),
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.history, size: 13, color: Colors.white70),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  /// Daily glance: compact cards for the whole horizon (weather icon,
  /// max/min, precipitation probability, sunrise/sunset).
  Widget _buildDailyGlance(WeatherData data, AppLocalizations l10n) {
    final locale = Localizations.localeOf(context).toString();
    return ListView.separated(
      controller: _dailyGlanceScroll,
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      itemCount: data.daily.length,
      separatorBuilder: (_, _) => const SizedBox(width: 6),
      itemBuilder: (context, i) {
        final day = data.daily[i];
        final label = i == 0
            ? l10n.weatherToday
            : DateFormat.E(locale).format(day.date);
        final df = DateFormat('HH:mm', locale);
        return Container(
          width: 108,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withAlpha(16),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Icon(kindIcon(day.kind), size: 22, color: Colors.orangeAccent),
              Text(
                _fmtTemp(day.tMax),
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
              Text(
                _fmtTemp(day.tMin),
                style: TextStyle(
                  color: Colors.white.withAlpha(150),
                  fontSize: 11,
                ),
              ),
              if (day.precipProbability > 0)
                Text(
                  l10n.weatherPrecipProbability(day.precipProbability.round()),
                  style: const TextStyle(
                    color: Colors.lightBlueAccent,
                    fontSize: 10,
                  ),
                ),
              const Spacer(),
              if (day.sunrise != null)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.wb_twilight,
                      size: 10,
                      color: Colors.amberAccent,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      df.format(day.sunrise!),
                      style: TextStyle(
                        color: Colors.white.withAlpha(180),
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
              if (day.sunset != null)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.nightlight_outlined,
                      size: 10,
                      color: Colors.indigoAccent,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      df.format(day.sunset!),
                      style: TextStyle(
                        color: Colors.white.withAlpha(180),
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAttribution(AppLocalizations l10n, WeatherData? data) {
    final parts = <String>[];
    if (data != null) {
      parts.add(l10n.weatherSourceBy(data.source ?? 'Open-Meteo'));
    }
    final mapSource = MapTileSources.byId(_mapSourceId);
    if (!mapSource.isNone && mapSource.attribution.isNotEmpty) {
      parts.add(mapSource.attribution);
    }
    final coords = _coordsLabel();
    if (coords.isNotEmpty) parts.add(coords);
    if (data?.timezone != null) parts.add(data!.timezone!);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 1, 6, 1),
      child: Row(
        children: [
          if (data?.servedByFallback == true) ...[
            Icon(
              Icons.swap_horiz,
              size: 12,
              color: Colors.orangeAccent.withAlpha(200),
            ),
            const SizedBox(width: 4),
          ],
          Expanded(
            child: Text(
              parts.join('  ·  '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withAlpha(120),
                fontSize: 10,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Units sheet ──────────────────────────────────────────────────────────

  Future<void> _showUnitsSheet() async {
    final settings = WeatherUnitSettings.instance;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            final l10n = AppLocalizations.of(sheetContext);
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.weatherUnits,
                      style: Theme.of(sheetContext).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    _unitGroup<TemperatureUnit>(
                      title: l10n.weatherUnitTemperature,
                      values: TemperatureUnit.values,
                      selected: settings.temperature,
                      label: (u) => u.symbol,
                      onSelect: (u) {
                        settings
                            .setTemperature(u)
                            .then((_) => _onUnitsChanged());
                        setSheetState(() {});
                      },
                    ),
                    const Divider(height: 24),
                    _unitGroup<WindSpeedUnit>(
                      title: l10n.weatherUnitWindSpeed,
                      values: WindSpeedUnit.values,
                      selected: settings.wind,
                      label: (u) => u.symbol,
                      onSelect: (u) {
                        settings.setWind(u).then((_) => _onUnitsChanged());
                        setSheetState(() {});
                      },
                    ),
                    const Divider(height: 24),
                    _unitGroup<PrecipitationUnit>(
                      title: l10n.weatherUnitPrecipitation,
                      values: PrecipitationUnit.values,
                      selected: settings.precipitation,
                      label: (u) => u.symbol,
                      onSelect: (u) {
                        settings
                            .setPrecipitation(u)
                            .then((_) => _onUnitsChanged());
                        setSheetState(() {});
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _unitGroup<T extends Enum>({
    required String title,
    required List<T> values,
    required T selected,
    required String Function(T) label,
    required ValueChanged<T> onSelect,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final v in values)
              ChoiceChip(
                label: Text(label(v)),
                selected: v == selected,
                onSelected: (_) => onSelect(v),
              ),
          ],
        ),
      ],
    );
  }
}

// ── Nowcast panel ────────────────────────────────────────────────────────────

/// Top-left summary card: place, big temperature, condition, feels-like,
/// the pilot's primary instrument (wind) and a chip row of the extended
/// Open-Meteo metrics available for the selected hour.
class _NowcastPanel extends StatelessWidget {
  const _NowcastPanel({
    required this.data,
    required this.slot,
    required this.units,
    required this.placeName,
    required this.timezone,
    required this.fmtWind,
    required this.fmtGust,
    required this.fmtTemp,
    required this.fmtHour,
    this.onBackToNow,
  });

  final WeatherData data;
  final WeatherHour? slot;
  final WeatherUnits units;
  final String placeName;
  final String? timezone;
  final String Function(double) fmtWind;
  final String Function(double) fmtGust;
  final String Function(double) fmtTemp;
  final String Function(DateTime) fmtHour;
  final VoidCallback? onBackToNow;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cur = data.current;
    final temp = slot?.temperature ?? cur.temperature;
    final kind = slot?.kind ?? cur.kind;
    final isDay = slot?.isDay ?? cur.isDay;
    final wind = slot?.windSpeed ?? cur.windSpeed;
    final gusts = slot?.windGusts ?? cur.windGusts;
    final dir = slot?.windDirection ?? cur.windDirection;
    final feels = slot?.apparentTemperature ?? cur.apparentTemperature;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.black.withAlpha(100),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: place + scrub state.
          Row(
            children: [
              const Icon(
                Icons.location_on_outlined,
                size: 14,
                color: Colors.white54,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  placeName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (onBackToNow != null && slot != null)
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: onBackToNow,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.orangeAccent.withAlpha(60),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          fmtHour(slot!.time),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.close, size: 12, color: Colors.white),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          // Main readout.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${temp.round()}°',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 52,
                            fontWeight: FontWeight.w300,
                            height: 1.0,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Icon(
                            kindIcon(kind, isDay: isDay),
                            size: 32,
                            color: Colors.orangeAccent,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      kindLabel(l10n, kind),
                      style: TextStyle(
                        color: Colors.white.withAlpha(220),
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      l10n.weatherFeelsLike(feels.round()),
                      style: TextStyle(
                        color: Colors.white.withAlpha(150),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              _WindBadge(
                speed: fmtWind(wind),
                gusts: fmtGust(gusts),
                direction: dir,
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Extended metric chips (only the ones this data source provides).
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final chip in _chips(l10n))
                _MetricChip(label: chip.$1, value: chip.$2),
            ],
          ),
        ],
      ),
    );
  }

  List<(String, String)> _chips(AppLocalizations l10n) {
    final cur = data.current;
    final h = slot;
    final chips = <(String, String)>[
      (
        l10n.weatherHumidity,
        '${(h?.relativeHumidity ?? cur.humidity).round()}%',
      ),
      (l10n.weatherCloudCover, '${(h?.cloudCover ?? cur.cloudCover).round()}%'),
      (l10n.weatherPressure, '${cur.pressure.round()} hPa'),
      (
        l10n.weatherPrecipitation,
        _fmtAmount(h?.precipitation ?? cur.precipitation),
      ),
    ];
    if (h?.rain != null) chips.add((l10n.weatherRain, _fmtAmount(h!.rain!)));
    if (h?.snowfall != null) {
      chips.add((l10n.weatherSnowfall, _fmtAmount(h!.snowfall!)));
    }
    if (h?.visibility != null) {
      chips.add((
        l10n.weatherVisibility,
        '${(h!.visibility! / 1000).toStringAsFixed(1)} km',
      ));
    }
    if (h?.windSpeed80m != null) {
      chips.add((l10n.weatherWind80m, fmtWind(h!.windSpeed80m!)));
    }
    if (h?.windSpeed120m != null) {
      chips.add((l10n.weatherWind120m, fmtWind(h!.windSpeed120m!)));
    }
    if (h?.cape != null) {
      chips.add((l10n.weatherCape, '${h!.cape!.round()} J/kg'));
    }
    if (h?.soilTemperature != null) {
      chips.add((l10n.weatherSoilTemp, fmtTemp(h!.soilTemperature!)));
    }
    if (h?.shortwaveRadiation != null) {
      chips.add((
        l10n.weatherRadiation,
        '${h!.shortwaveRadiation!.round()} W/m²',
      ));
    }
    if (h?.soilMoisture != null) {
      chips.add((
        l10n.weatherSoilMoisture,
        '${(h!.soilMoisture! * 100).toStringAsFixed(1)}%',
      ));
    }
    if (h?.et0 != null) {
      chips.add((l10n.weatherEt0, _fmtAmount(h!.et0!)));
    }
    return chips;
  }

  String _fmtAmount(double v) =>
      '${v.toStringAsFixed(units.precipitation == PrecipitationUnit.inch ? 2 : 1)} '
      '${units.precipitation.symbol}';
}

// ── Forecast panels (daily forecast / wind speed) ──────────────────────────

/// The two swipeable forecast panels of the weather sheet:
///
/// * *Forecast daily* — one row per forecast day (up to [_ForecastSection
///   .maxDays] days), each with its condition, precipitation, gusts, wind
///   direction and sun times. Tapping a day moves the panel to that date
///   while keeping the hour of day in view.
/// * *Wind speed (time)* — a wind-aloft grid: one row per altitude (highest
///   on top, surface gusts and wind direction at the bottom) and one column
///   per hour, starting at the hour the sheet points at ("now", or the
///   scrubbed hour). Tapping a column scrubs the whole sheet to that hour.
///
/// Swipe left/right — or tap either title — to switch panel. Both pages live
/// in a fixed-height [PageView], so the sheet keeps a stable layout and the
/// panel itself stays the only vertical scrollable.
class _ForecastSection extends StatefulWidget {
  const _ForecastSection({
    required this.days,
    required this.hours,
    required this.anchorIndex,
    required this.timeLabel,
    required this.units,
    required this.locale,
    required this.fmtWind,
    required this.fmtTemp,
    required this.fmtAmount,
    required this.selectedDate,
    required this.onSelectDay,
    required this.onSelectHour,
    this.nowIndex = -1,
    this.elevation,
    this.currentTime,
  });

  /// The forecast horizon, oldest first (day1 … dayN). Only the first
  /// [maxDays] entries are rendered; the daily glance in the bottom panel
  /// still offers the full outlook.
  final List<WeatherDay> days;

  /// Upper bound on the rows of the daily panel: a week is enough to plan
  /// with and keeps the sheet from growing past the screen.
  static const int maxDays = 7;

  /// The full hourly series the wind grid reads its columns from (may include
  /// `past_days` history).
  final List<WeatherHour> hours;

  /// Index in [hours] of the leftmost wind-grid column: the scrubbed hour, or
  /// the hour covering "now". Also the highlighted column.
  final int anchorIndex;

  /// Index in [hours] of the hour covering "now", or -1 when unknown; earlier
  /// columns are dimmed.
  final int nowIndex;

  /// "Now", or the time of the anchor hour when the panel is scrubbed.
  final String timeLabel;

  final WeatherUnits units;

  /// Tag of the active locale, used for the day names.
  final String locale;

  final String Function(double) fmtWind;
  final String Function(double) fmtTemp;

  /// Precipitation amounts, unit-aware (mm or inch).
  final String Function(double) fmtAmount;

  /// Site elevation (m): pressure levels buried in the terrain are dropped.
  final double? elevation;

  /// Location-local "now", used to label the current day.
  final DateTime? currentTime;

  /// Date the panel points at; that day's row is highlighted.
  final DateTime selectedDate;

  /// Jumps the panel to that date, at the hour of day currently in view.
  final ValueChanged<DateTime> onSelectDay;

  /// Scrubs the sheet to the hour of the tapped wind-grid column.
  final ValueChanged<int> onSelectHour;

  @override
  State<_ForecastSection> createState() => _ForecastSectionState();
}

class _ForecastSectionState extends State<_ForecastSection> {
  static const double _dayRowHeight = 40;
  static const double _tabHeight = 26;
  static const double _indicatorHeight = 12;

  static const TextStyle _dimStyle = TextStyle(
    color: Colors.white54,
    fontSize: 11,
  );
  static const TextStyle _brightStyle = TextStyle(
    color: Colors.white,
    fontSize: 11,
    fontWeight: FontWeight.w600,
  );
  static const TextStyle _detailStyle = TextStyle(
    color: Colors.white54,
    fontSize: 10,
  );

  final PageController _controller = PageController();
  int _page = 0;

  /// Days actually rendered: the horizon capped at [_ForecastSection.maxDays].
  int get _dayCount => math.min(widget.days.length, _ForecastSection.maxDays);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final levels = windAloftLevels(elevationMeters: widget.elevation);
    final titles = <String>[
      l10n.weatherForecastDaily,
      l10n.weatherWindSpeedAt(widget.timeLabel),
    ];
    // Height of the tallest page: the sheet then keeps the same layout
    // whichever panel is on screen.
    final height = math.max(
      _dayCount * _dayRowHeight,
      _WindAloftGrid.heightFor(levels.length),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: _tabHeight,
          child: Row(
            children: [
              for (var i = 0; i < titles.length; i++)
                Expanded(child: _buildTab(titles[i], i)),
            ],
          ),
        ),
        _buildIndicator(),
        SizedBox(
          height: height,
          // Mouse drag swipes the panels on desktop too (touch always could);
          // wrapped via ScrollConfiguration so the PageView's own scrollbar
          // suppression keeps applying.
          child: ScrollConfiguration(
            behavior: const MouseDragScrollBehavior(),
            child: PageView(
              controller: _controller,
              onPageChanged: (i) => setState(() => _page = i),
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < _dayCount; i++)
                      _buildDayRow(context, i),
                  ],
                ),
                Align(
                  alignment: Alignment.topCenter,
                  child: _WindAloftGrid(
                    levels: levels,
                    hours: widget.hours,
                    anchorIndex: widget.anchorIndex,
                    nowIndex: widget.nowIndex,
                    units: widget.units,
                    locale: widget.locale,
                    onSelectHour: widget.onSelectHour,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Title of one panel; tapping it slides the [PageView] to that panel.
  Widget _buildTab(String title, int index) {
    final selected = _page == index;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _controller.animateToPage(
          index,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        ),
        child: Align(
          alignment: index == 0 ? Alignment.centerLeft : Alignment.centerRight,
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: selected ? Colors.white : Colors.white54,
              fontSize: 11,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              letterSpacing: 0.4,
            ),
          ),
        ),
      ),
    );
  }

  /// Two-dot pager under the titles.
  Widget _buildIndicator() {
    return SizedBox(
      height: _indicatorHeight,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < 2; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: _page == i ? 14 : 6,
              height: 4,
              decoration: BoxDecoration(
                color: _page == i ? Colors.orangeAccent : Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDayRow(BuildContext context, int index) {
    final l10n = AppLocalizations.of(context);
    final day = widget.days[index];
    final selected = _sameDay(day.date, widget.selectedDate);
    final label = _isToday(index, day)
        ? l10n.weatherToday
        : DateFormat('EEE d', widget.locale).format(day.date);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => widget.onSelectDay(day.date),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: _dayRowHeight,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? Colors.white.withAlpha(22) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected
                  ? Colors.orangeAccent.withAlpha(140)
                  : Colors.white10,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 58,
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 11),
                    ),
                  ),
                  Icon(
                    kindIcon(day.kind),
                    size: 14,
                    color: Colors.orangeAccent,
                  ),
                  const SizedBox(width: 8),
                  Text(widget.fmtTemp(day.tMin), style: _dimStyle),
                  const Text(' / ', style: _dimStyle),
                  Text(widget.fmtTemp(day.tMax), style: _brightStyle),
                  const Spacer(),
                  if (day.precipProbability > 0)
                    Text(
                      l10n.weatherPrecipProbability(
                        day.precipProbability.round(),
                      ),
                      style: const TextStyle(
                        color: Colors.lightBlueAccent,
                        fontSize: 10,
                      ),
                    ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 58,
                    child: Text(
                      widget.fmtWind(day.windMax),
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _gustHeatColor(
                          WeatherUnits.windToKmh(
                            day.windMax,
                            widget.units.wind,
                          ),
                        ),
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              _buildDetailLine(l10n, day),
            ],
          ),
        ),
      ),
    );
  }

  /// Second line of a day row: condition, precipitation amount, gusts,
  /// dominant wind direction and the sun times.
  Widget _buildDetailLine(AppLocalizations l10n, WeatherDay day) {
    final parts = <String>[
      kindLabel(l10n, day.kind),
      widget.fmtAmount(day.precipSum),
      l10n.weatherGustsShort(day.windGustsMax.round()),
    ];
    final snowfall = day.snowfallSum;
    if (snowfall != null && snowfall > 0) {
      parts.add('${l10n.weatherSnowfall} ${widget.fmtAmount(snowfall)}');
    }
    return Row(
      children: [
        Flexible(
          child: Text(
            parts.join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _detailStyle,
          ),
        ),
        const SizedBox(width: 6),
        _WindArrow(direction: day.windDirectionDominant, size: 10),
        const SizedBox(width: 2),
        Text('${day.windDirectionDominant.round()}°', style: _detailStyle),
        if (day.sunrise != null) ...[
          const SizedBox(width: 6),
          const Icon(Icons.wb_twilight, size: 10, color: Colors.amberAccent),
          Text(_sunTime.format(day.sunrise!), style: _detailStyle),
        ],
        if (day.sunset != null) ...[
          const SizedBox(width: 6),
          const Icon(
            Icons.nightlight_outlined,
            size: 10,
            color: Colors.indigoAccent,
          ),
          Text(_sunTime.format(day.sunset!), style: _detailStyle),
        ],
      ],
    );
  }

  DateFormat get _sunTime => DateFormat('HH:mm', widget.locale);

  bool _isToday(int index, WeatherDay day) {
    final now = widget.currentTime;
    if (now == null) return index == 0;
    return _sameDay(day.date, now);
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

// ── Wind-aloft grid (centre panel) ───────────────────────────────────────────

/// The detailed wind-speed panel: a compact wind-aloft grid reading the next
/// few hours of the forecast, starting at the hour the sheet points at.
///
/// Layout — a fixed altitude gutter plus one column per hour, every altitude
/// cell carrying an arrow that points where the wind at that level blows TO:
///
/// ```
///  km/h   14   15   16   17   18   19   20   ← hours from the anchor
///  5600m ↗35  ↗36  →38  →41  →43  ↘44  ↘45
///  3000m ↗22  ↗23  →25  →28  →30  →31  ↘30  ← one row per wind-aloft level,
///  1450m ↑14  ↗15  ↗17  →19  →21  →20  →18    highest on top
///   120m  ↑9  ↑10  ↗11  ↗13  ↗14  →13  →12
///    80m  ↑8   ↑9  ↑10  ↗12  ↗13  ↗12  →11
///    10m  ↑5   ↑6   ↑7   ↑8   ↑9   ↑8   ↗7  ← surface
///  Gusts  11   13   15   18   21   19   16
/// ```
///
/// Every cell is tinted by the same Beaufort-like heat scale used elsewhere in
/// the sheet, with the tint strength scaled against the fastest value on
/// screen, so a glance shows both *how strong* and *when* the wind builds —
/// and the arrow column shows how the wind veers with height and with time
/// (a strong shear between two rows is what a pilot is looking for).
/// Tapping a column scrubs the whole sheet to that hour.
class _WindAloftGrid extends StatelessWidget {
  const _WindAloftGrid({
    required this.levels,
    required this.hours,
    required this.anchorIndex,
    required this.units,
    required this.locale,
    required this.onSelectHour,
    this.nowIndex = -1,
  });

  /// Wind-aloft levels, lowest first (as [windAloftLevels] returns them); the
  /// grid renders them top-down highest-first.
  final List<WindAloftLevel> levels;

  /// The full hourly series.
  final List<WeatherHour> hours;

  /// Index in [hours] of the leftmost column; also the highlighted column.
  final int anchorIndex;

  /// Index in [hours] of "now" (-1 when unknown); earlier columns are dimmed.
  final int nowIndex;

  final WeatherUnits units;
  final String locale;

  /// Reports the hour index of the tapped column.
  final ValueChanged<int> onSelectHour;

  static const double _headerHeight = 18;
  static const double _rowHeight = 22;
  static const double _gutterWidth = 62;

  /// Narrowest a readable hour column gets (arrow + value); the count of
  /// visible hours is derived from the available width.
  static const double _minColumnWidth = 42;
  static const int _maxColumns = 10;

  /// Rows below the altitudes: the surface gust row.
  static const int _surfaceRows = 1;

  /// Fixed height of the panel for [levelCount] altitude rows.
  static double heightFor(int levelCount) =>
      _headerHeight + (levelCount + _surfaceRows) * _rowHeight;

  @override
  Widget build(BuildContext context) {
    if (hours.isEmpty || levels.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    // Highest altitude on top, surface at the bottom, right above the
    // surface gust row.
    final rows = levels.reversed.toList(growable: false);

    return LayoutBuilder(
      builder: (context, constraints) {
        final available = math.max(0.0, constraints.maxWidth - _gutterWidth);
        final fits = (available / _minColumnWidth).floor();
        final columns = math.min(
          math.min(math.max(1, fits), _maxColumns),
          hours.length,
        );
        // Keep the anchor hour leftmost, unless that would run past the end
        // of the series (then show the last full window).
        final start = math.min(
          math.max(0, anchorIndex),
          hours.length - columns,
        );
        final columnWidth = available / columns;
        final scaleMax = _scaleMax(start, columns, rows);

        return SizedBox(
          height: heightFor(rows.length),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildGutter(l10n, rows),
              for (var i = start; i < start + columns; i++)
                SizedBox(
                  width: columnWidth,
                  child: _buildColumn(i, rows, scaleMax),
                ),
            ],
          ),
        );
      },
    );
  }

  // ── Gutter (altitude labels) ───────────────────────────────────────────────

  Widget _buildGutter(AppLocalizations l10n, List<WindAloftLevel> rows) {
    return SizedBox(
      width: _gutterWidth,
      child: Column(
        children: [
          SizedBox(
            height: _headerHeight,
            child: Align(
              alignment: Alignment.bottomRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 6, bottom: 2),
                child: Text(
                  units.wind.symbol,
                  style: const TextStyle(color: Colors.white38, fontSize: 9),
                ),
              ),
            ),
          ),
          for (final level in rows)
            _gutterLabel(
              '${level.metersAgl} m',
              // The three levels Open-Meteo reports directly (10/80/120 m) are
              // the ones a pilot launches into: keep them brighter.
              bright: level.pressureHPa == null,
            ),
          _gutterLabel(l10n.weatherRowGusts, small: true),
        ],
      ),
    );
  }

  Widget _gutterLabel(String label, {bool bright = false, bool small = false}) {
    return SizedBox(
      height: _rowHeight,
      child: Padding(
        padding: const EdgeInsets.only(right: 6),
        child: Align(
          alignment: Alignment.centerRight,
          child: Text(
            label,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: bright ? Colors.white70 : Colors.white38,
              fontSize: small ? 9 : 10,
            ),
          ),
        ),
      ),
    );
  }

  // ── Hour columns ───────────────────────────────────────────────────────────

  Widget _buildColumn(int index, List<WindAloftLevel> rows, double? scaleMax) {
    final hour = hours[index];
    final selected = index == anchorIndex;
    final past = nowIndex >= 0 && index < nowIndex;
    final dayStart = index > 0 && hours[index - 1].time.day != hour.time.day;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onSelectHour(index),
      child: Opacity(
        opacity: past ? 0.45 : 1,
        child: Stack(
          children: [
            Column(
              children: [
                SizedBox(
                  height: _headerHeight,
                  child: Center(
                    child: Text(
                      DateFormat('HH', locale).format(hour.time),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: selected
                            ? Colors.orangeAccent
                            : (dayStart ? Colors.white : Colors.white54),
                      ),
                    ),
                  ),
                ),
                for (final level in rows)
                  _valueCell(
                    level.read(hour),
                    scaleMax,
                    direction: level.readDirection(hour),
                  ),
                _valueCell(hour.windGusts, scaleMax, gust: true),
              ],
            ),
            // Day boundary, so a column reading "01" is not mistaken for the
            // same afternoon.
            if (dayStart)
              const Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: 1,
                child: ColoredBox(color: Color(0x2EFFFFFF)),
              ),
            if (selected)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(7),
                        side: BorderSide(
                          color: Colors.orangeAccent.withAlpha(170),
                          width: 1.2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// One wind cell: an arrow pointing where the wind blows TO, followed by the
  /// rounded speed; tinted by the heat scale and shaded in proportion to the
  /// fastest value currently on screen.
  ///
  /// [direction] is the degrees the wind comes FROM (null when the level or
  /// the model carries no direction — the value is then shown on its own).
  /// The gust row has no direction of its own and reuses the surface arrow's
  /// absence, standing out through its outline instead.
  Widget _valueCell(
    double? value,
    double? scaleMax, {
    double? direction,
    bool gust = false,
  }) {
    if (value == null) {
      return const SizedBox(
        height: _rowHeight,
        child: Center(
          child: Text(
            '–',
            style: TextStyle(color: Colors.white24, fontSize: 10),
          ),
        ),
      );
    }
    final frac = scaleMax == null || scaleMax <= 0
        ? 0.0
        : (value / scaleMax).clamp(0.0, 1.0);
    final heat = _gustHeatColor(WeatherUnits.windToKmh(value, units.wind));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1.5, vertical: 1),
      child: Container(
        height: _rowHeight - 2,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: heat.withAlpha((55 + frac * 165).round()),
          borderRadius: BorderRadius.circular(4),
          border: gust
              ? Border.all(color: heat.withAlpha(190), width: 0.8)
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (direction != null) ...[
              // White, not the usual accent: the cell tint underneath already
              // carries the colour information.
              _WindArrow(direction: direction, size: 11, color: Colors.white),
              const SizedBox(width: 1),
            ],
            Text(
              '${value.round()}',
              maxLines: 1,
              style: TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: gust ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Tint scale of the visible window: the fastest value across the shown
  /// hours (all altitudes plus gusts), rounded up to a whole 5 units. Using
  /// the window — not the whole series — keeps a calm evening readable.
  double? _scaleMax(int start, int columns, List<WindAloftLevel> rows) {
    double? max;
    void consider(double? value) {
      if (value == null) return;
      if (max == null || value > max!) max = value;
    }

    for (var i = start; i < start + columns; i++) {
      final hour = hours[i];
      for (final level in rows) {
        consider(level.read(hour));
      }
      consider(hour.windGusts);
    }
    final peak = max;
    if (peak == null) return null;
    return math.max(5.0, ((peak / 5).ceil() * 5).toDouble());
  }
}

// ── Hourly detail table ──────────────────────────────────────────────────────

/// Windy-style hourly detail table for the bottom panel. Rows, row heights,
/// cell formatting, unit conversions and colour gradients are produced by the
/// ported Windy forecast-table logic (`windyRowsFor`, `WindyRowDef`,
/// `WindyRowRenderer`, `windySlicePayload`), driven by an adapter that maps
/// ParaBeacon's unified hourly model into Windy's canonical columns.
class _HourlyDetailTable extends StatefulWidget {
  const _HourlyDetailTable({
    required this.hours,
    required this.selectedIndex,
    required this.onSelect,
    this.currentTime,
  });

  /// The full hourly series (may include past days; the Windy day-slicing
  /// logic trims it to the current/forecast days).
  final List<WeatherHour> hours;

  /// The provider's current time (location-local): used to place the initial
  /// scroll position via Windy's timestamp→px mapping.
  final DateTime? currentTime;

  /// Selected hour index (into [hours]).
  final int selectedIndex;

  /// Reports the tapped hour index (into [hours]).
  final ValueChanged<int> onSelect;

  /// Windy day-header row height (`tr--days`).
  static const double _headerH = 28;

  /// Fixed label gutter width.
  static const double _gutterWidth = 80;

  /// Windy td width for mobile/tablet (`Tt = isMobileOrTablet ? 34 : 30`).
  static const double _colWidth = 34;

  /// Day header (28) + Windy "table" row heights:
  /// hour 23 + icon 30 + temp 22 + rain 22 + wind 20 + gust 16 + windDir 20.
  static const double tableHeight = 181;

  @override
  State<_HourlyDetailTable> createState() => _HourlyDetailTableState();
}

class _HourlyDetailTableState extends State<_HourlyDetailTable> {
  final ScrollController _scroll = ScrollController();
  bool _autoScrolled = false;

  @override
  void didUpdateWidget(_HourlyDetailTable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hours != widget.hours ||
        oldWidget.currentTime != widget.currentTime) {
      _autoScrolled = false;
    }
  }

  void _scheduleAutoScroll(WindyTablePayload payload) {
    if (_autoScrolled) return;
    _autoScrolled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) {
        _autoScrolled = false;
        return;
      }
      final now = widget.currentTime;
      double target = 0;
      if (now != null) {
        final nowTs = windyHourTs(now);
        final px = windyTimestampToPx(payload, nowTs);
        target = px - _scroll.position.viewportDimension / 2;
      }
      target = target.clamp(
        0.0,
        math.max(0, _scroll.position.maxScrollExtent).toDouble(),
      );
      _scroll.jumpTo(target);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final units = WeatherUnitSettings.instance.units;
    if (widget.hours.isEmpty) return const SizedBox.shrink();

    final is12h = !(MediaQuery.maybeOf(context)?.alwaysUse24HourFormat ?? true);
    final forecast = windyFromWeatherHours(
      widget.hours,
      units,
      currentTime: widget.currentTime,
    );
    final metrics = WindyMetricSet.fromUnits(units);
    final options = WindyTableOptions(
      display: windyDisplayTable,
      step: 1,
      days: 6,
      tdWidth: _HourlyDetailTable._colWidth,
      is12hFormat: is12h,
      isMobileOrTablet: true,
    );
    final payload = windySlicePayload(
      forecast,
      options,
      'forecast',
      now: windyNowForHours(widget.currentTime),
    );
    if (payload.dataLength <= 0) return const SizedBox.shrink();
    final dataLength = payload.dataLength;

    final rows = windyRowsFor('ecmwf', windyDisplayTable);
    final sliced = WindyForecastData(
      header: forecast.header,
      summary: payload.summary,
      data: payload.data,
      celestial: forecast.celestial,
      type: 'forecast',
    );
    final rendered = <String, WindyRenderedRow>{};
    for (final row in rows) {
      final def = windyRowDefFor(row);
      final renderer = WindyRowRenderer(
        def: def,
        metrics: metrics,
        options: options,
      );
      rendered[row] = renderer.renderTableRow(sliced, forecast.header);
    }

    // Map sliced columns back to indices in the caller's hours list.
    final tsCol = payload.data['ts'] ?? const <dynamic>[];
    final tsToOrig = <int, int>{};
    for (var i = 0; i < widget.hours.length; i++) {
      tsToOrig[windyHourTs(widget.hours[i].time)] = i;
    }
    final origIndices = <int>[
      for (final t in tsCol) tsToOrig[(t as num).toInt()] ?? -1,
    ];
    final selectedColumn = origIndices.indexOf(widget.selectedIndex);

    _scheduleAutoScroll(payload);

    final dayCol = payload.data['day'] ?? const <dynamic>[];
    final dayStartFlags = <bool>[
      for (var i = 0; i < dataLength; i++)
        i == 0 || dayCol[i] != dayCol[math.max(i - 1, 0)],
    ];
    final daySegments = <String, int>{};
    for (final key in payload.usedDays) {
      daySegments[key] = payload.summary[key]?.segments ?? 0;
    }

    return MouseWheelHScroll(
      controller: _scroll,
      child: ScrollConfiguration(
        behavior: const MouseDragScrollBehavior(),
        child: SizedBox(
          height: _HourlyDetailTable.tableHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildGutter(l10n, units, rows),
              Expanded(
                child: ListView.builder(
                  controller: _scroll,
                  scrollDirection: Axis.horizontal,
                  itemExtent: _HourlyDetailTable._colWidth,
                  itemCount: dataLength,
                  itemBuilder: (context, i) => _buildColumn(
                    i,
                    rows,
                    rendered,
                    payload,
                    origIndices,
                    selectedColumn,
                    locale,
                    dayStartFlags[i],
                    daySegments,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Gutter (fixed row labels, heights from Windy row definitions) ─────────

  Widget _gutterLabel(double height, String label, String? unit) {
    return SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.only(left: 6, right: 3),
        child: Row(
          children: [
            if (label.isNotEmpty)
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white54, fontSize: 10),
                ),
              ),
            if (unit != null) ...[
              const SizedBox(width: 2),
              Text(
                unit,
                style: const TextStyle(color: Colors.white38, fontSize: 8),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildGutter(
    AppLocalizations l10n,
    WeatherUnits units,
    List<String> rows,
  ) {
    Widget rowLabel(String row) {
      final height = windyRowDefFor(row).height;
      if (row == rowIcon || row == rowIconSmall) {
        return SizedBox(height: height);
      }
      final String label;
      String? unit;
      switch (row) {
        case rowHour:
        case rowHourNoSeparator:
        case rowHourZulu:
          label = l10n.weatherRowHours;
          break;
        case rowTemp:
        case rowTempCombined:
          label = l10n.weatherRowTemperature;
          unit = units.temperature.symbol;
          break;
        case rowRain:
          label = l10n.weatherRowRain;
          unit = units.precipitation.symbol;
          break;
        case rowWind:
          label = l10n.weatherRowWind;
          unit = units.wind.symbol;
          break;
        case rowGust:
          label = l10n.weatherRowGusts;
          unit = units.wind.symbol;
          break;
        case rowWindDir:
          label = l10n.weatherRowWindDir;
          break;
        default:
          label = row;
          break;
      }
      return _gutterLabel(height, label, unit);
    }

    return SizedBox(
      width: _HourlyDetailTable._gutterWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: _HourlyDetailTable._headerH),
          for (final row in rows) rowLabel(row),
        ],
      ),
    );
  }

  // ── Columns ───────────────────────────────────────────────────────────────

  WindyRenderedCell? _cellFor(WindyRenderedRow? row, int column) {
    if (row == null) return null;
    for (final c in row.cells) {
      if (c.column == column) return c;
    }
    if (column >= 0 && column < row.cells.length) return row.cells[column];
    return null;
  }

  Widget _buildColumn(
    int col,
    List<String> rows,
    Map<String, WindyRenderedRow> rendered,
    WindyTablePayload payload,
    List<int> origIndices,
    int selectedColumn,
    String locale,
    bool dayStart,
    Map<String, int> daySegments,
  ) {
    final selected = col == selectedColumn;
    final dayKey = (payload.data['day']?[col] ?? '').toString();
    final segments = daySegments[dayKey] ?? 0;
    final dayEnd = _cellFor(rendered[rowHour], col)?.dayEnd ?? false;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (col < origIndices.length && origIndices[col] >= 0) {
          widget.onSelect(origIndices[col]);
        }
      },
      child: SizedBox(
        width: _HourlyDetailTable._colWidth,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Column(
              children: [
                _headerCell(col, dayStart, dayEnd, dayKey, segments, locale),
                for (final row in rows)
                  _buildCell(
                    row,
                    col,
                    _cellFor(rendered[row], col),
                    payload,
                    dayStart,
                    dayEnd,
                  ),
              ],
            ),
            if (selected)
              Positioned(
                top: _HourlyDetailTable._headerH,
                left: 0,
                right: 0,
                bottom: 0,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: Colors.white.withAlpha(22),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                        side: BorderSide(
                          color: Colors.orangeAccent.withAlpha(180),
                          width: 1,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _headerCell(
    int col,
    bool dayStart,
    bool dayEnd,
    String dayKey,
    int segments,
    String locale,
  ) {
    Widget? title;
    if (dayStart && segments > 3) {
      final date = DateTime.tryParse(dayKey);
      final label = date == null
          ? dayKey
          : '${DateFormat('EEE', locale).format(date).toUpperCase()} '
                '${date.day}';
      title = Positioned(
        left: 4,
        top: 0,
        bottom: 0,
        width: segments * _HourlyDetailTable._colWidth - 4,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
          ),
        ),
      );
    }
    return SizedBox(
      height: _HourlyDetailTable._headerH,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (dayStart)
            const Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 1,
              child: ColoredBox(color: Color(0x2EFFFFFF)),
            ),
          if (dayEnd)
            const Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: 1,
              child: ColoredBox(color: Color(0x2EFFFFFF)),
            ),
          ?title,
        ],
      ),
    );
  }

  Widget _buildCell(
    String row,
    int col,
    WindyRenderedCell? cell,
    WindyTablePayload payload,
    bool dayStart,
    bool dayEnd,
  ) {
    final height = windyRowDefFor(row).height;
    if (cell == null) {
      return SizedBox(height: height, width: _HourlyDetailTable._colWidth);
    }
    final gradient = _gradientFromCss(cell.gradient);
    final content = _contentForCell(row, col, cell, payload);
    return SizedBox(
      height: height,
      width: _HourlyDetailTable._colWidth,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (gradient != null)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: gradient),
              ),
            ),
          if (dayStart)
            const Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 1,
              child: ColoredBox(color: Color(0x2EFFFFFF)),
            ),
          if (dayEnd)
            const Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: 1,
              child: ColoredBox(color: Color(0x2EFFFFFF)),
            ),
          if (cell.secondaryModel)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 1,
              child: const ColoredBox(color: Colors.white38),
            ),
          if (content != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1),
                child: FittedBox(fit: BoxFit.scaleDown, child: content),
              ),
            ),
        ],
      ),
    );
  }

  // ── Cell rendering ────────────────────────────────────────────────────────

  Widget? _contentForCell(
    String row,
    int col,
    WindyRenderedCell cell,
    WindyTablePayload payload,
  ) {
    if (cell.empty) return null;
    final html = cell.contentHtml;
    if (html.isEmpty) return null;

    if (row == rowIcon || row == rowIconSmall) {
      final kinds = payload.data['_kind'];
      final kindName = kinds != null && col < kinds.length
          ? kinds[col]?.toString()
          : null;
      var kind = WeatherKind.unknown;
      for (final k in WeatherKind.values) {
        if (k.name == kindName) {
          kind = k;
          break;
        }
      }
      final isDays = payload.data['isDay'];
      final isDay = isDays == null || col >= isDays.length
          ? true
          : (isDays[col] is num ? (isDays[col] as num) > 0 : true);
      return Icon(
        kindIcon(kind, isDay: isDay),
        size: row == rowIconSmall ? 15 : 18,
        color: Colors.orangeAccent,
      );
    }

    if (row == rowWindDir) {
      final m = RegExp(r'rotate\(([-\d.]+)deg\)').firstMatch(html);
      final deg = m != null ? double.tryParse(m.group(1)!) ?? 0 : 0.0;
      return _WindArrow(direction: deg, size: 11);
    }

    if (row == rowWindAndDirection ||
        row == rowWindCombined ||
        row.startsWith(rowModelAndWindPrefix)) {
      final m = RegExp(r'rotate\(([-\d.]+)deg\)').firstMatch(html);
      final deg = m != null ? double.tryParse(m.group(1)!) ?? 0 : 0.0;
      final rest = html.replaceFirst(
        RegExp(r'<div style="transform: rotate\([-\d.]+deg\);.*?</div>'),
        '',
      );
      final textColor = _textColorForGradient(cell.gradient);
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _WindArrow(direction: deg, size: 10),
          Flexible(child: _htmlContent(rest, 10, textColor)),
        ],
      );
    }

    final textColor = _textColorForGradient(cell.gradient);
    final fontSize = switch (row) {
      rowTemp => 11.5,
      rowTempCombined => 11.5,
      rowHour || rowHourNoSeparator || rowHourZulu => 10.0,
      rowGust => 10.0,
      _ => 10.5,
    };
    return _htmlContent(html, fontSize, textColor);
  }

  Widget _htmlContent(String html, double fontSize, Color color) {
    final spans = <InlineSpan>[];
    final re = RegExp(
      r'<small>(.*?)</small>|<div class="([^"]+)">(.*?)</div>|([^<]+)',
    );
    for (final m in re.allMatches(html)) {
      if (m.group(1) != null) {
        spans.add(
          TextSpan(
            text: m.group(1),
            style: TextStyle(
              fontSize: fontSize * 0.7,
              color: color.withAlpha(190),
            ),
          ),
        );
      } else if (m.group(2) != null) {
        final cls = m.group(2)!;
        final txt = m.group(3) ?? '';
        Color c = color;
        if (cls == 'snow') {
          c = const Color(0xFF8FD8FF);
        } else if (cls == 'td-m-snow') {
          c = const Color(0xFF8FD8E8);
        } else if (cls == 'td-m-rain') {
          c = const Color(0xFF9AC8FF);
        } else if (cls == 'td-m-conv') {
          c = const Color(0xFFD0B0FF);
        }
        spans.add(
          TextSpan(
            text: txt,
            style: TextStyle(fontSize: fontSize, color: c),
          ),
        );
      } else if (m.group(4) != null) {
        final txt = m.group(4)!;
        if (txt.isEmpty) continue;
        spans.add(
          TextSpan(
            text: txt,
            style: TextStyle(
              fontSize: fontSize,
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
        );
      }
    }
    if (spans.isEmpty) return const SizedBox.shrink();
    return RichText(
      text: TextSpan(
        style: TextStyle(fontSize: fontSize),
        children: spans,
      ),
      textAlign: TextAlign.center,
    );
  }

  static Color _textColorForGradient(String? gradientCss) {
    final colors = _parseGradientColors(gradientCss);
    if (colors.isEmpty) return Colors.white;
    var lumSum = 0.0;
    for (final c in colors) {
      lumSum += 0.299 * c.r + 0.587 * c.g + 0.114 * c.b;
    }
    return lumSum / colors.length > 0.55 ? Colors.black87 : Colors.white;
  }

  static List<Color> _parseGradientColors(String? css) {
    if (css == null) return const [];
    final out = <Color>[];
    for (final m in RegExp(r'rgba?\(([^)]+)\)').allMatches(css)) {
      final parts = m.group(1)!.split(',').map((s) => s.trim()).toList();
      if (parts.length < 3) continue;
      final r = int.tryParse(parts[0]) ?? 0;
      final g = int.tryParse(parts[1]) ?? 0;
      final b = int.tryParse(parts[2]) ?? 0;
      var a = 1.0;
      if (parts.length >= 4) {
        final av = double.tryParse(parts[3]) ?? 1.0;
        a = av > 1 ? av / 255 : av;
      }
      out.add(Color.fromRGBO(r, g, b, a));
    }
    return out;
  }

  static LinearGradient? _gradientFromCss(String? css) {
    final colors = _parseGradientColors(css);
    if (colors.isEmpty) return null;
    if (colors.length == 1) {
      return LinearGradient(colors: [colors[0], colors[0]]);
    }
    return LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: colors,
    );
  }
}

// ── Small widgets ────────────────────────────────────────────────────────────

class _WindBadge extends StatelessWidget {
  const _WindBadge({
    required this.speed,
    required this.gusts,
    required this.direction,
  });

  final String speed;
  final String gusts;
  final double direction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(20),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          _WindArrow(direction: direction, size: 28),
          const SizedBox(height: 4),
          Text(
            speed,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            gusts,
            style: TextStyle(color: Colors.white.withAlpha(150), fontSize: 10),
          ),
        ],
      ),
    );
  }
}

/// An arrow pointing where the wind is blowing TO (Open-Meteo's direction is
/// the direction the wind comes FROM, so we rotate by 180°).
class _WindArrow extends StatelessWidget {
  const _WindArrow({
    required this.direction,
    required this.size,
    this.color = Colors.orangeAccent,
  });

  final double direction;
  final double size;

  /// Arrow colour; the wind-aloft grid overrides it to white because its
  /// cells already carry a coloured tint.
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: (direction + 180) * math.pi / 180,
      child: Icon(Icons.arrow_upward, size: size, color: color),
    );
  }
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(16),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(color: Colors.white.withAlpha(140), fontSize: 10),
          ),
          const SizedBox(width: 5),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Shared helpers ───────────────────────────────────────────────────────────

/// Material icon for a [WeatherKind].
IconData kindIcon(WeatherKind kind, {bool isDay = true}) {
  switch (kind) {
    case WeatherKind.clear:
      return isDay ? Icons.wb_sunny_outlined : Icons.dark_mode_outlined;
    case WeatherKind.mainlyClear:
      return Icons.wb_cloudy_outlined;
    case WeatherKind.partlyCloudy:
      return Icons.filter_drama;
    case WeatherKind.overcast:
      return Icons.cloud;
    case WeatherKind.fog:
      return Icons.blur_on;
    case WeatherKind.drizzle:
      return Icons.grain;
    case WeatherKind.rain:
      return Icons.water_drop;
    case WeatherKind.freezing:
      return Icons.ac_unit;
    case WeatherKind.snow:
      return Icons.snowing;
    case WeatherKind.showers:
      return Icons.umbrella;
    case WeatherKind.thunder:
      return Icons.thunderstorm;
    case WeatherKind.unknown:
      return Icons.cloud_queue;
  }
}

/// Localized description for a [WeatherKind].
String kindLabel(AppLocalizations l10n, WeatherKind kind) {
  switch (kind) {
    case WeatherKind.clear:
      return l10n.weatherConditionClear;
    case WeatherKind.mainlyClear:
      return l10n.weatherConditionMainlyClear;
    case WeatherKind.partlyCloudy:
      return l10n.weatherConditionPartlyCloudy;
    case WeatherKind.overcast:
      return l10n.weatherConditionOvercast;
    case WeatherKind.fog:
      return l10n.weatherConditionFog;
    case WeatherKind.drizzle:
      return l10n.weatherConditionDrizzle;
    case WeatherKind.rain:
      return l10n.weatherConditionRain;
    case WeatherKind.freezing:
      return l10n.weatherConditionFreezing;
    case WeatherKind.snow:
      return l10n.weatherConditionSnow;
    case WeatherKind.showers:
      return l10n.weatherConditionShowers;
    case WeatherKind.thunder:
      return l10n.weatherConditionThunder;
    case WeatherKind.unknown:
      return l10n.weatherConditionUnknown;
  }
}

/// The forecast horizon requested from Open-Meteo (its documented max), so
/// the daily glance offers the full 16-day outlook.
class OpenMeteoHorizon {
  static const int days = 16;
}

Color _gustHeatColor(double kmh) {
  if (kmh < 15) return const Color(0xFF43A047);
  if (kmh < 30) return const Color(0xFF26C6DA);
  if (kmh < 45) return const Color(0xFFFFCA28);
  if (kmh < 60) return const Color(0xFFFF9800);
  return const Color(0xFFEF5350);
}

/// Paints the weather overlay grid in screen space on top of the tiles.
class _WeatherOverlayLayer extends StatelessWidget {
  const _WeatherOverlayLayer({required this.grid, required this.gcjShift});

  final WeatherOverlayGrid grid;
  final bool gcjShift;

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    return IgnorePointer(
      child: SizedBox.expand(
        child: CustomPaint(
          painter: _WeatherOverlayPainter(
            camera: camera,
            grid: grid,
            gcjShift: gcjShift,
          ),
        ),
      ),
    );
  }
}

class _WeatherOverlayPainter extends CustomPainter {
  _WeatherOverlayPainter({
    required this.camera,
    required this.grid,
    required this.gcjShift,
  });

  final MapCamera camera;
  final WeatherOverlayGrid grid;
  final bool gcjShift;

  Offset _screen(double lat, double lon) {
    if (!gcjShift) {
      return camera.getOffsetFromOrigin(LatLng(lat, lon));
    }
    final p = Gcj02.wgsToGcj(lat, lon);
    return camera.getOffsetFromOrigin(LatLng(p[0], p[1]));
  }

  ({double? value, double? direction}) _sample(double lat, double lon) {
    if (grid.cols < 2 || grid.rows < 2) {
      return (value: null, direction: null);
    }
    final fx = (lon - grid.west) / (grid.east - grid.west) * (grid.cols - 1);
    final fy = (lat - grid.south) / (grid.north - grid.south) * (grid.rows - 1);
    final x0 = fx.floor().clamp(0, grid.cols - 1);
    final y0 = fy.floor().clamp(0, grid.rows - 1);
    final x1 = (x0 + 1).clamp(0, grid.cols - 1);
    final y1 = (y0 + 1).clamp(0, grid.rows - 1);
    final tx = (fx - x0).clamp(0.0, 1.0);
    final ty = (fy - y0).clamp(0.0, 1.0);

    double? blend(double? Function(int ix, int iy) read) {
      var sum = 0.0;
      var weight = 0.0;
      void add(int ix, int iy, double w) {
        if (w <= 0) return;
        final v = read(ix, iy);
        if (v == null || !v.isFinite) return;
        sum += v * w;
        weight += w;
      }

      add(x0, y0, (1 - tx) * (1 - ty));
      add(x1, y0, tx * (1 - ty));
      add(x0, y1, (1 - tx) * ty);
      add(x1, y1, tx * ty);
      return weight <= 0 ? null : sum / weight;
    }

    return (value: blend(grid.valueAt), direction: blend(grid.directionAt));
  }

  @override
  void paint(Canvas canvas, Size size) {
    const divisions = 4;
    final cellsY = (grid.rows - 1) * divisions;
    final cellsX = (grid.cols - 1) * divisions;
    if (cellsX <= 0 || cellsY <= 0) return;
    final latStep = (grid.north - grid.south) / cellsY;
    final lonStep = (grid.east - grid.west) / cellsX;
    final fill = Paint()..style = PaintingStyle.fill;
    for (var iy = 0; iy < cellsY; iy++) {
      final south = grid.south + iy * latStep;
      final north = south + latStep;
      for (var ix = 0; ix < cellsX; ix++) {
        final west = grid.west + ix * lonStep;
        final east = west + lonStep;
        final value = _sample((south + north) / 2, (west + east) / 2).value;
        if (value == null) continue;
        final color = weatherOverlayColor(grid.layer, value);
        if (color.a <= 0) continue;
        fill.color = color;
        final sw = _screen(south, west);
        final se = _screen(south, east);
        final ne = _screen(north, east);
        final nw = _screen(north, west);
        final path = Path()
          ..moveTo(sw.dx, sw.dy)
          ..lineTo(se.dx, se.dy)
          ..lineTo(ne.dx, ne.dy)
          ..lineTo(nw.dx, nw.dy)
          ..close();
        canvas.drawPath(path, fill);
      }
    }

    if (grid.layer != WeatherOverlayLayer.wind &&
        grid.layer != WeatherOverlayLayer.gust) {
      return;
    }
    final arrowPaint = Paint()
      ..color = const Color(0xE6FFFFFF)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (var iy = 0; iy < grid.rows; iy++) {
      final lat = grid.south + (grid.north - grid.south) * iy / (grid.rows - 1);
      for (var ix = 0; ix < grid.cols; ix++) {
        final lon = grid.west + (grid.east - grid.west) * ix / (grid.cols - 1);
        final value = grid.valueAt(ix, iy);
        final dir = grid.directionAt(ix, iy);
        if (value == null || dir == null) continue;
        final centre = _screen(lat, lon);
        final len = 8 + (value.clamp(0, 60) / 60) * 8;
        // Meteorological direction is where the wind comes FROM; the arrow
        // points downwind.
        final rad = (dir + 180) * math.pi / 180;
        final delta = Offset(math.sin(rad), -math.cos(rad));
        final tip = centre + delta * len;
        final tail = centre - delta * len;
        canvas.drawLine(tail, tip, arrowPaint);
        final perp = Offset(-delta.dy, delta.dx);
        canvas.drawLine(tip, tip - delta * 4 + perp * 3, arrowPaint);
        canvas.drawLine(tip, tip - delta * 4 - perp * 3, arrowPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WeatherOverlayPainter oldDelegate) =>
      oldDelegate.grid != grid ||
      oldDelegate.camera != camera ||
      oldDelegate.gcjShift != gcjShift;
}

Color _metarCategoryColor(MetarFlightCategory category) => switch (category) {
  MetarFlightCategory.vfr => const Color(0xFF43A047),
  MetarFlightCategory.mvfr => const Color(0xFF1E88E5),
  MetarFlightCategory.ifr => const Color(0xFFE53935),
  MetarFlightCategory.lifr => const Color(0xFFAB47BC),
};

class _MetarMapBadge extends StatelessWidget {
  const _MetarMapBadge({required this.observation});

  final MetarObservation observation;

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _metarCategoryColor(observation.flightCategory).withAlpha(225),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: Colors.white70, width: 1),
        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 4)],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          observation.stationCode,
          style: const TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

/// Vertical airgram for the selected hour: pressure-level temperature,
/// dew point, wind, freezing level and terrain elevation.
class _VerticalProfileChart extends StatelessWidget {
  const _VerticalProfileChart({
    required this.data,
    required this.hour,
    required this.units,
  });

  final WeatherData data;
  final WeatherHour? hour;
  final WeatherUnits units;

  @override
  Widget build(BuildContext context) {
    final h = hour;
    if (h == null) {
      return const Center(
        child: Text(
          'Select an hour to see its vertical profile.',
          style: TextStyle(fontSize: 12, color: Colors.white54),
        ),
      );
    }
    final terrain = (data.elevation ?? 0).clamp(0.0, 9000.0).toDouble();
    final points = <_ProfilePoint>[
      _ProfilePoint(
        altMeters: terrain,
        temperature: h.temperature,
        dewPoint: _surfaceDewPoint(h, units),
        windSpeed: h.windSpeed,
        windDirection: h.windDirection,
      ),
    ];
    for (final hPa in kWindAloftPressureLevels) {
      final alt =
          h.geopotentialHeightByLevel?[hPa] ??
          pressureAltitudeMeters(hPa).toDouble();
      if (alt < terrain) continue;
      final temp = h.temperatureByLevel?[hPa];
      final dew = h.dewPointByLevel?[hPa];
      final ws = h.windSpeedByLevel?[hPa];
      final wd = h.windDirectionByLevel?[hPa];
      if (temp == null && ws == null) continue;
      points.add(
        _ProfilePoint(
          altMeters: alt,
          pressureHpa: hPa,
          temperature: temp,
          dewPoint: dew,
          windSpeed: ws,
          windDirection: wd,
        ),
      );
    }
    if (!points.any((p) => p.pressureHpa != null)) {
      return const Center(
        child: Text(
          'Upper-air profile is only available from Open-Meteo.',
          style: TextStyle(fontSize: 12, color: Colors.white54),
        ),
      );
    }
    points.sort((a, b) => a.altMeters.compareTo(b.altMeters));
    final freezing = h.freezingLevel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _profileLegend(const Color(0xFFFFB74D), 'T'),
            const SizedBox(width: 6),
            _profileLegend(const Color(0xFF4FC3F7), 'Td'),
            const SizedBox(width: 8),
            _profileLegend(Colors.white70, 'Wind ${units.wind.symbol}'),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '0°C ${freezing == null ? '--' : '${freezing.round()} m'} · '
                'Terrain ${terrain.round()} m',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: const TextStyle(fontSize: 10, color: Colors.white60),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) => CustomPaint(
              size: Size(constraints.maxWidth, constraints.maxHeight),
              painter: _VerticalProfilePainter(
                points: points,
                terrainMeters: terrain,
                freezingMeters: freezing,
              ),
            ),
          ),
        ),
      ],
    );
  }

  static Widget _profileLegend(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 3),
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: Colors.white60),
        ),
      ],
    );
  }

  static double? _surfaceDewPoint(WeatherHour h, WeatherUnits units) {
    if (h.dewPoint != null) return h.dewPoint;
    final rh = h.relativeHumidity;
    if (rh == null || rh <= 0) return null;
    final tC = WeatherUnits.temperatureToCelsius(
      h.temperature,
      units.temperature,
    );
    final clampedRh = rh.clamp(1.0, 100.0);
    const a = 17.62;
    const b = 243.12;
    final alpha = math.log(clampedRh / 100) + a * tC / (b + tC);
    final dpC = b * alpha / (a - alpha);
    return WeatherUnits.convertTemperature(
      dpC,
      TemperatureUnit.celsius,
      units.temperature,
    );
  }
}

class _ProfilePoint {
  const _ProfilePoint({
    required this.altMeters,
    this.pressureHpa,
    this.temperature,
    this.dewPoint,
    this.windSpeed,
    this.windDirection,
  });

  final double altMeters;
  final int? pressureHpa;
  final double? temperature;
  final double? dewPoint;
  final double? windSpeed;
  final double? windDirection;
}

class _VerticalProfilePainter extends CustomPainter {
  _VerticalProfilePainter({
    required this.points,
    required this.terrainMeters,
    required this.freezingMeters,
  });

  final List<_ProfilePoint> points;
  final double terrainMeters;
  final double? freezingMeters;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 38.0;
    const right = 44.0;
    const top = 6.0;
    const bottom = 18.0;
    final chart = Rect.fromLTRB(
      left,
      top,
      size.width - right,
      size.height - bottom,
    );
    if (chart.width <= 20 || chart.height <= 20) return;

    var maxAlt = terrainMeters;
    for (final p in points) {
      if (p.altMeters > maxAlt) maxAlt = p.altMeters;
    }
    maxAlt = math.max(maxAlt, terrainMeters + 500);
    final fz = freezingMeters;
    if (fz != null && fz > terrainMeters && fz < maxAlt * 1.3) {
      maxAlt = math.max(maxAlt, fz);
    }
    final altSpan = maxAlt - terrainMeters;

    double? lo;
    double? hi;
    for (final p in points) {
      for (final t in [p.temperature, p.dewPoint]) {
        if (t == null || !t.isFinite) continue;
        lo = lo == null ? t : math.min(lo, t);
        hi = hi == null ? t : math.max(hi, t);
      }
    }
    var rawLo = lo ?? -10;
    var rawHi = hi ?? 30;
    var span = rawHi - rawLo;
    if (span < 12) {
      final mid = (rawLo + rawHi) / 2;
      rawLo = mid - 6;
      rawHi = mid + 6;
      span = 12;
    }
    final tMin = rawLo - span * 0.08;
    final tMax = rawHi + span * 0.08;

    double xFor(double t) =>
        chart.left + (t - tMin) / (tMax - tMin) * chart.width;
    double yFor(double alt) =>
        chart.bottom - (alt - terrainMeters) / altSpan * chart.height;

    final gridPaint = Paint()
      ..color = Colors.white.withAlpha(28)
      ..strokeWidth = 0.7;
    for (var i = 1; i <= 2; i++) {
      final y = chart.top + chart.height * i / 3;
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), gridPaint);
      final x = chart.left + chart.width * i / 3;
      canvas.drawLine(Offset(x, chart.top), Offset(x, chart.bottom), gridPaint);
    }
    canvas.drawRect(
      chart,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..color = Colors.white.withAlpha(45),
    );

    for (var i = 0; i <= 2; i++) {
      final alt = terrainMeters + altSpan * i / 2;
      _text(
        canvas,
        '${alt.round()}',
        Offset(chart.left - 4, yFor(alt)),
        alignRight: true,
        alignCenterV: true,
        fontSize: 9,
        color: Colors.white54,
      );
      final t = tMin + (tMax - tMin) * i / 2;
      _text(
        canvas,
        '${t.round()}°',
        Offset(xFor(t), chart.bottom + 3),
        alignCenterH: true,
        fontSize: 9,
        color: Colors.white54,
      );
    }

    if (fz != null && fz > terrainMeters && fz <= maxAlt) {
      final y = yFor(fz);
      final dashPaint = Paint()
        ..color = const Color(0xFF81D4FA)
        ..strokeWidth = 1;
      const dashLen = 4.0;
      for (var x = chart.left; x < chart.right; x += dashLen * 2) {
        canvas.drawLine(
          Offset(x, y),
          Offset(math.min(x + dashLen, chart.right), y),
          dashPaint,
        );
      }
      _text(
        canvas,
        '0°',
        Offset(chart.right - 3, y - 2),
        alignRight: true,
        fontSize: 9,
        color: const Color(0xFF81D4FA),
      );
    }

    void drawSeries(
      double? Function(_ProfilePoint) read,
      Color color,
      double width,
    ) {
      final path = Path();
      var started = false;
      final dot = Paint()..color = color;
      for (final p in points) {
        final v = read(p);
        if (v == null || !v.isFinite) continue;
        final o = Offset(xFor(v), yFor(p.altMeters));
        if (!started) {
          path.moveTo(o.dx, o.dy);
          started = true;
        } else {
          path.lineTo(o.dx, o.dy);
        }
        canvas.drawCircle(o, 2.2, dot);
      }
      if (!started) return;
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      );
    }

    drawSeries((p) => p.temperature, const Color(0xFFFFB74D), 2);
    drawSeries((p) => p.dewPoint, const Color(0xFF4FC3F7), 1.6);

    final arrowPaint = Paint()
      ..color = Colors.white70
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    for (final p in points) {
      final ws = p.windSpeed;
      if (ws == null || !ws.isFinite) continue;
      final y = yFor(p.altMeters);
      final cx = chart.right + 12;
      _text(
        canvas,
        '${ws.round()}',
        Offset(chart.right + 20, y),
        alignCenterV: true,
        fontSize: 9,
        color: Colors.white70,
        maxWidth: right - 20,
      );
      final wd = p.windDirection;
      if (wd == null) {
        canvas.drawCircle(Offset(cx, y), 1.8, Paint()..color = Colors.white54);
        continue;
      }
      // Arrow points downwind (direction is where the wind comes FROM).
      final rad = (wd + 180) * math.pi / 180;
      final delta = Offset(math.sin(rad), -math.cos(rad));
      final tip = Offset(cx, y) + delta * 6;
      final tail = Offset(cx, y) - delta * 6;
      canvas.drawLine(tail, tip, arrowPaint);
      final perp = Offset(-delta.dy, delta.dx);
      canvas.drawLine(tip, tip - delta * 3 + perp * 2.5, arrowPaint);
      canvas.drawLine(tip, tip - delta * 3 - perp * 2.5, arrowPaint);
    }
  }

  void _text(
    Canvas canvas,
    String text,
    Offset anchor, {
    bool alignRight = false,
    bool alignCenterH = false,
    bool alignCenterV = false,
    double fontSize = 10,
    Color color = Colors.white70,
    double? maxWidth,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: fontSize, color: color),
      ),
      textDirection: ui.TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: maxWidth ?? double.infinity);
    var dx = anchor.dx;
    if (alignRight) dx -= tp.width;
    if (alignCenterH) dx -= tp.width / 2;
    var dy = anchor.dy;
    if (alignCenterV) dy -= tp.height / 2;
    tp.paint(canvas, Offset(dx, dy));
  }

  @override
  bool shouldRepaint(covariant _VerticalProfilePainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.terrainMeters != terrainMeters ||
      oldDelegate.freezingMeters != freezingMeters;
}

/// Side-by-side comparison of the Open-Meteo forecast models at one spot.
class _ModelComparisonSheet extends StatefulWidget {
  const _ModelComparisonSheet({
    required this.lat,
    required this.lon,
    required this.units,
    this.referenceTime,
  });

  final double lat;
  final double lon;
  final WeatherUnits units;
  final DateTime? referenceTime;

  @override
  State<_ModelComparisonSheet> createState() => _ModelComparisonSheetState();
}

class _ModelComparisonSheetState extends State<_ModelComparisonSheet> {
  static const List<WeatherModel> _models = [
    WeatherModel.bestMatch,
    WeatherModel.ecmwfIfs025,
    WeatherModel.gfsSeamless,
    WeatherModel.cmaRaeForecast,
  ];

  bool _loading = true;
  final Map<WeatherModel, WeatherData?> _data = {};
  final Set<WeatherModel> _failed = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed.clear();
    });
    final provider = OpenMeteoProvider();
    Future<(WeatherModel, WeatherData?)> loadModel(WeatherModel model) async {
      try {
        final data = await provider.fetch(
          WeatherFetchRequest(
            lat: widget.lat,
            lon: widget.lon,
            units: widget.units,
            forecastDays: 3,
            model: model,
          ),
        );
        return (model, data);
      } catch (_) {
        return (model, null);
      }
    }

    final results = await Future.wait(_models.map(loadModel));
    if (!mounted) return;
    setState(() {
      _loading = false;
      _data.clear();
      for (final (model, data) in results) {
        if (data == null) {
          _failed.add(model);
        } else {
          _data[model] = data;
        }
      }
    });
  }

  WeatherHour? _hourFor(WeatherData data) {
    if (data.hourly.isEmpty) return null;
    final ref = widget.referenceTime ?? data.currentTime;
    if (ref == null) return data.hourly.first;
    WeatherHour? best;
    var bestDelta = 1 << 60;
    for (final h in data.hourly) {
      final delta = h.time.difference(ref).inMinutes.abs();
      if (delta < bestDelta) {
        bestDelta = delta;
        best = h;
      }
    }
    return best;
  }

  String _timeLabel(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:'
      '${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ref = widget.referenceTime;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.68,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Compare forecast models',
                  style: theme.textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: _loading ? null : _load,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              '${widget.lat.toStringAsFixed(3)}, ${widget.lon.toStringAsFixed(3)}'
              '${ref == null ? '' : ' · ${_timeLabel(ref)}'}'
              ' · Open-Meteo models',
              style: theme.textTheme.bodySmall,
            ),
          ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            for (final model in _models) _buildCard(context, model),
        ],
      ),
    );
  }

  Widget _buildCard(BuildContext context, WeatherModel model) {
    final theme = Theme.of(context);
    final hour = _data[model] == null ? null : _hourFor(_data[model]!);
    final windUnit = widget.units.wind.symbol;
    final tempUnit = widget.units.temperature.symbol;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(model.label, style: theme.textTheme.titleSmall),
                ),
                if (hour != null)
                  Text(_timeLabel(hour.time), style: theme.textTheme.bodySmall),
              ],
            ),
            const SizedBox(height: 8),
            if (_failed.contains(model) || hour == null)
              Text(
                'Unavailable for this location.',
                style: theme.textTheme.bodySmall,
              )
            else
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  _metric(
                    Icons.air,
                    'Wind ${hour.windSpeed.round()} $windUnit',
                  ),
                  _metric(Icons.speed, 'Gust ${hour.windGusts.round()}'),
                  _metric(
                    Icons.thermostat,
                    '${hour.temperature.round()}$tempUnit',
                  ),
                  _metric(
                    Icons.water_drop_outlined,
                    'Rain ${hour.precipProbability.round()}%',
                  ),
                  _metric(
                    Icons.whatshot_outlined,
                    'CAPE ${hour.cape == null ? '--' : hour.cape!.round()}',
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _metric(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14),
        const SizedBox(width: 4),
        Text(text, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}

/// Decoded nearby METAR observations shown above the nowcast panel.
class _MetarObservationCard extends StatelessWidget {
  const _MetarObservationCard({
    required this.loading,
    required this.observations,
    required this.onRefresh,
  });

  final bool loading;
  final List<MetarObservation> observations;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: Colors.black.withAlpha(120),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.cloud_outlined, size: 16, color: Colors.white70),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Nearby METAR observations',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withAlpha(220),
                  ),
                ),
              ),
              if (loading)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white70,
                  ),
                )
              else
                GestureDetector(
                  onTap: onRefresh,
                  child: const Padding(
                    padding: EdgeInsets.all(2),
                    child: Icon(Icons.refresh, size: 16, color: Colors.white70),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          if (loading && observations.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Text(
                'Loading observations…',
                style: TextStyle(fontSize: 11, color: Colors.white54),
              ),
            )
          else if (observations.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Text(
                'No METAR stations found nearby.',
                style: TextStyle(fontSize: 11, color: Colors.white54),
              ),
            )
          else
            for (var i = 0; i < observations.length; i++) ...[
              if (i > 0) Divider(height: 14, color: Colors.white.withAlpha(24)),
              _MetarObservationTile(observation: observations[i]),
            ],
        ],
      ),
    );
  }
}

class _MetarObservationTile extends StatelessWidget {
  const _MetarObservationTile({required this.observation});

  final MetarObservation observation;

  @override
  Widget build(BuildContext context) {
    final o = observation;
    final metrics = <String>[];
    if (o.windSpeedKmh != null) {
      final dir = o.windVariable
          ? 'VRB '
          : o.windDirectionDeg == null
          ? ''
          : '${o.windDirectionDeg!.round().toString().padLeft(3, '0')}° ';
      final gust = o.windGustKmh == null ? '' : ' G ${o.windGustKmh!.round()}';
      metrics.add('Wind $dir${o.windSpeedKmh!.round()} km/h$gust');
    }
    if (o.visibilityMeters != null) {
      final km = o.visibilityMeters! / 1000;
      metrics.add('Vis ${km >= 10 ? '10+' : km.toStringAsFixed(1)} km');
    }
    if (o.temperatureC != null) {
      final dew = o.dewPointC == null ? '' : ' / ${o.dewPointC!.round()}';
      metrics.add('${o.temperatureC!.round()}$dew°C');
    }
    if (o.qnhHpa != null) metrics.add('QNH ${o.qnhHpa!.round()}');
    if (o.clouds.isNotEmpty) {
      metrics.add(o.clouds.map((c) => c.label).join(', '));
    }
    if (o.weather.isNotEmpty) metrics.add(o.weather.join(' '));
    final time = o.observedAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              o.stationCode,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: _metarCategoryColor(o.flightCategory).withAlpha(220),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                o.flightCategory.label,
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            if (time != null) ...[
              const SizedBox(width: 6),
              Text(
                '${time.hour.toString().padLeft(2, '0')}:'
                '${time.minute.toString().padLeft(2, '0')}',
                style: const TextStyle(fontSize: 10, color: Colors.white54),
              ),
            ],
          ],
        ),
        const SizedBox(height: 3),
        Text(
          metrics.isEmpty ? 'No decoded details.' : metrics.join(' · '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11, color: Colors.white70),
        ),
        const SizedBox(height: 2),
        Text(
          o.raw,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 9,
            color: Colors.white38,
            fontFamily: 'monospace',
          ),
        ),
      ],
    );
  }
}

/// Decorative basemap behind the weather sheet, centred on the forecast
/// location. Purely ambient: it ignores pointers so the forecast panels keep
/// receiving every gesture.
class _WeatherMapBackground extends StatefulWidget {
  const _WeatherMapBackground({
    required this.lat,
    required this.lon,
    required this.sourceId,
    required this.overlayLayer,
    required this.overlayGrid,
    required this.metars,
  });

  final double lat;
  final double lon;
  final String sourceId;
  final WeatherOverlayLayer overlayLayer;
  final WeatherOverlayGrid? overlayGrid;
  final List<MetarObservation> metars;

  @override
  State<_WeatherMapBackground> createState() => _WeatherMapBackgroundState();
}

class _WeatherMapBackgroundState extends State<_WeatherMapBackground> {
  static const double _zoom = 10;

  final MapController _map = MapController();
  MapTileCacheProvider? _onlineTileProvider;
  OfflineFirstTileProvider? _offlineFirstTileProvider;
  bool _ready = false;

  MapTileCacheProvider get _cachedTileProvider =>
      _onlineTileProvider ??= MapTileCacheProvider();

  OfflineFirstTileProvider get _tileProvider => _offlineFirstTileProvider ??=
      OfflineFirstTileProvider(onlineProvider: _cachedTileProvider);

  MapTileSource get _src => MapTileSources.byId(widget.sourceId);

  bool get _offlineActive => OfflineTilesService.instance.isActive;

  /// Forecast position in the basemap's coordinate system (GCJ-02 for the
  /// Chinese providers unless offline tiles are active).
  LatLng _displayPoint(
    double lat,
    double lon, {
    required bool offlineActive,
    required MapTileSource src,
  }) {
    if (offlineActive || !src.requiresGcjShift) {
      return LatLng(lat, lon);
    }
    final p = Gcj02.wgsToGcj(lat, lon);
    return LatLng(p[0], p[1]);
  }

  LatLng get _displayCenter => _displayPoint(
    widget.lat,
    widget.lon,
    offlineActive: _offlineActive,
    src: _src,
  );

  @override
  void didUpdateWidget(covariant _WeatherMapBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lat != widget.lat ||
        oldWidget.lon != widget.lon ||
        oldWidget.sourceId != widget.sourceId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_ready) return;
        _map.move(_displayCenter, _zoom);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: OfflineTilesService.instance.revision,
      builder: (context, _, _) {
        final offlineActive = _offlineActive;
        final src = _src;
        final displayCenter = _displayCenter;
        return IgnorePointer(
          child: FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: displayCenter,
              initialZoom: _zoom,
              minZoom: 2,
              maxZoom: src.maxZoom,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.none,
              ),
              onMapReady: () {
                _ready = true;
                _map.move(_displayCenter, _zoom);
              },
            ),
            children: [
              TileLayer(
                key: ValueKey<String>(
                  'weather-tiles-${src.id}-${offlineActive ? OfflineTilesService.instance.activeFileName : 'online'}-r${OfflineTilesService.instance.revision.value}',
                ),
                tileProvider: _tileProvider,
                urlTemplate: src.isNone ? null : src.urlTemplate,
                maxNativeZoom: offlineActive ? 19 : src.maxZoom.round(),
                userAgentPackageName: 'com.beacon.parabeacon',
              ),
              if (widget.overlayLayer != WeatherOverlayLayer.none &&
                  widget.overlayGrid != null &&
                  widget.overlayGrid!.layer == widget.overlayLayer)
                _WeatherOverlayLayer(
                  grid: widget.overlayGrid!,
                  gcjShift: !offlineActive && src.requiresGcjShift,
                ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: displayCenter,
                    width: 18,
                    height: 18,
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF7CC4FF),
                        border: Border.all(color: Colors.white, width: 2),
                        boxShadow: const [
                          BoxShadow(color: Colors.black54, blurRadius: 6),
                        ],
                      ),
                    ),
                  ),
                  for (final m in widget.metars)
                    if (m.latitude != null && m.longitude != null)
                      Marker(
                        point: _displayPoint(
                          m.latitude!,
                          m.longitude!,
                          offlineActive: offlineActive,
                          src: src,
                        ),
                        width: 44,
                        height: 20,
                        child: _MetarMapBadge(observation: m),
                      ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
