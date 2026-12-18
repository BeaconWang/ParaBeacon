import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../audio/vario_audio_service.dart';
import '../audio/vario_sound_settings.dart';
import '../data/airspace_alert/airspace_alert_engine.dart';
import '../data/airspace_alert_store.dart';
import '../data/airspace_editor_store.dart';
import '../data/airspace_store.dart';
import '../data/competition/competition_task.dart';
import '../data/competition/competition_task_server_service.dart';
import '../data/competition/competition_task_store.dart';
import '../data/debug_settings.dart';
import '../data/flight_data.dart';
import '../data/flight_data_provider.dart';
import '../data/flight_recorder.dart';
import '../data/flight_state.dart';
import '../data/gcj02.dart';
import '../data/landing_point_store.dart';
import '../data/takeoff_reference.dart';
import '../data/offline_tiles_service.dart';
import '../data/live_tracking_service.dart' as server_tracking;
import '../data/live_tracking_settings.dart';
import '../data/parabeacon_account_service.dart';
import '../data/pilot_course.dart';
import '../data/map_tile_cache.dart';
import '../data/map_source.dart' show defaultMapSourceIdForLocale;
import '../data/solar_position.dart';
import '../data/thermal_detector.dart';
import '../data/vario_color_palette.dart';
import '../data/vario_color_scale.dart';
import '../data/vario_color_settings.dart';
import '../data/wind_estimator.dart';
import '../data/xcontest_live_tracking_service.dart';
import '../live/peer_location_interpolator.dart';
import '../l10n/app_localizations.dart';
import 'airspace_overlay.dart';
import 'decimal_places.dart';
import 'live_pilot_map_marker.dart';
import 'thermal_assist.dart';

// Keep the geographic point aligned to the ball center, with its label below.
const double _savedPointBallDiameter = 15;
const double _savedPointMarkerHeight = 64;
const Alignment _savedPointMarkerAlignment = Alignment(
  0,
  1 - _savedPointBallDiameter / _savedPointMarkerHeight,
);

String _formatMapNumber(
  double value,
  DecimalPlaceRange? precision, {
  required int autoDecimals,
}) => formatDecimalValue(value, autoDecimals: autoDecimals, range: precision);

bool shouldShowXContestPilots({
  required bool showOtherPilots,
  required int channelNumber,
  required String? pinnedTaskOwnerId,
}) => showOtherPilots && channelNumber == 0 && pinnedTaskOwnerId == null;

bool shouldShowOfflinePilot({
  required bool isOffline,
  required bool showOfflinePilots,
}) => showOfflinePilots || !isOffline;

class PilotMapColorAllocator {
  PilotMapColorAllocator({math.Random? random})
    : _random = random ?? math.Random();

  final math.Random _random;
  final Map<String, Color> _colorsByIdentity = <String, Color>{};
  final Set<int> _allocatedColorValues = <int>{};

  Color colorFor(String pilotIdentity) {
    final existing = _colorsByIdentity[pilotIdentity];
    if (existing != null) return existing;

    late Color color;
    do {
      color = HSVColor.fromAHSV(
        1,
        _random.nextDouble() * 360,
        0.72 + _random.nextDouble() * 0.25,
        0.85 + _random.nextDouble() * 0.15,
      ).toColor();
    } while (!_allocatedColorValues.add(color.toARGB32()));

    _colorsByIdentity[pilotIdentity] = color;
    return color;
  }
}

final PilotMapColorAllocator _pilotMapColorAllocator = PilotMapColorAllocator();

Color _pilotMapColor(String source, String identity) =>
    _pilotMapColorAllocator.colorFor('$source:$identity');

int pilotTrailAlpha(double opacity) => (opacity.clamp(0.0, 1.0) * 255).round();

/// Muted tint for pilots that stopped reporting but still share their last
/// known position and flight trail.
const Color offlinePilotColor = Color(0xff9aa0a6);

Color _publicPilotColor(server_tracking.PublicPilotLocation pilot) =>
    pilot.isOnline
    ? _pilotMapColor('parabeacon', pilot.trackingIdentity)
    : offlinePilotColor;

double? _publicPilotCourse(
  server_tracking.PublicPilotLocation pilot,
  DateTime now,
) {
  final headingCourse = PilotCourse.fromHeading(
    headingDegrees: pilot.headingDegrees,
    speedMetersPerSecond: pilot.groundSpeedMetersPerSecond,
  );
  if (headingCourse != null) return headingCourse;

  server_tracking.LiveTrackpoint? current;
  for (var index = pilot.path.length - 1; index >= 0; index--) {
    final point = pilot.path[index];
    if (!PilotCourse.isFresh(point.timestamp, now)) continue;
    final laterPoint = current;
    if (laterPoint == null) {
      current = point;
      continue;
    }
    final course = PilotCourse.fromPositions(
      previousLatitude: point.latitude,
      previousLongitude: point.longitude,
      previousTimestamp: point.timestamp,
      latitude: laterPoint.latitude,
      longitude: laterPoint.longitude,
      timestamp: laterPoint.timestamp,
      now: now,
    );
    if (course != null) return course;
    current = point;
  }
  return null;
}

String formatPilotFlightInfo({
  double? altitudeMeters,
  double? groundSpeedMetersPerSecond,
  required bool showAltitude,
  required bool showSpeed,
}) {
  final fields = <String>[];
  if (showAltitude && altitudeMeters != null) {
    fields.add('${altitudeMeters.round()} m');
  }
  if (showSpeed && groundSpeedMetersPerSecond != null) {
    fields.add('${(groundSpeedMetersPerSecond * 3.6).round()} km/h');
  }
  return fields.join(' · ');
}

/// A raster map tile source available to the [MapControl].
@immutable
class MapTileSource {
  const MapTileSource({
    required this.id,
    required this.label,
    required this.urlTemplate,
    required this.attribution,
    this.requiresGcjShift = false,
    this.maxZoom = 18,
    this.isNone = false,
  });

  final String id;
  final String label;
  final String urlTemplate;
  final String attribution;

  /// Chinese providers (AMap) publish GCJ-02 tiles; the WGS-84 aircraft
  /// position must be shifted to GCJ-02 to align with the streets.
  final bool requiresGcjShift;

  final double maxZoom;

  /// When true, no basemap tiles are drawn at all: the map renders overlays
  /// (track, thermal, airspace, position marker) on a plain background.
  final bool isNone;
}

/// All map sources available to the Map control (ported from the reference
/// ParaBeacon `MapTileSourceCatalog`).
///
/// Note: flutter_map >= 6 requires the `{s}` subdomain placeholder to appear
/// only in the URL path, not the hostname, so each source uses a fixed
/// hostname.
class MapTileSources {
  MapTileSources._();

  static const List<MapTileSource> all = [
    MapTileSource(
      id: 'none',
      label: 'None (no basemap)',
      urlTemplate: '',
      attribution: '',
      isNone: true,
    ),
    MapTileSource(
      id: 'osm',
      label: 'OpenStreetMap',
      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      attribution: '© OpenStreetMap',
    ),
    MapTileSource(
      id: 'osmfr',
      label: 'OSM France (CN-friendly)',
      urlTemplate: 'https://a.tile.openstreetmap.fr/osmfr/{z}/{x}/{y}.png',
      attribution: '© OpenStreetMap France',
    ),
    MapTileSource(
      id: 'carto-dark',
      label: 'Carto Dark Matter',
      urlTemplate: 'https://basemaps.cartocdn.com/dark_all/{z}/{x}/{y}.png',
      attribution: '© OSM · CARTO',
    ),
    MapTileSource(
      id: 'carto-voyager',
      label: 'Carto Voyager',
      urlTemplate:
          'https://basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}.png',
      attribution: '© OSM · CARTO',
    ),
    MapTileSource(
      id: 'google',
      label: 'Google Maps',
      urlTemplate: 'https://mt1.google.com/vt/lyrs=m&x={x}&y={y}&z={z}&hl=en',
      attribution: '© Google',
      maxZoom: 20,
    ),
    MapTileSource(
      id: 'google-sat',
      label: 'Google Satellite',
      urlTemplate: 'https://mt1.google.com/vt/lyrs=s&x={x}&y={y}&z={z}&hl=en',
      attribution: '© Google',
      maxZoom: 20,
    ),
    MapTileSource(
      id: 'amap',
      label: '高德地图 (China)',
      urlTemplate:
          'https://webrd01.is.autonavi.com/appmaptile?lang=zh_cn&size=1&scale=1&style=8&x={x}&y={y}&z={z}',
      attribution: '© AutoNavi',
      requiresGcjShift: true,
    ),
    MapTileSource(
      id: 'amap-sat',
      label: '高德卫星 (China Satellite)',
      urlTemplate:
          'https://webst01.is.autonavi.com/appmaptile?style=6&x={x}&y={y}&z={z}',
      attribution: '© AutoNavi',
      requiresGcjShift: true,
    ),
  ];

  /// Looks up a source by id, defaulting to the active locale's satellite map.
  static MapTileSource byId(String id) {
    return all.firstWhere(
      (s) => s.id == id,
      orElse: () =>
          all.firstWhere((s) => s.id == defaultMapSourceIdForLocale()),
    );
  }
}

/// A live slippy-map control that follows the current flight position.
///
/// Renders raster map tiles (see [MapTileSources]) via `flutter_map` and
/// overlays a heading arrow at the current position. When [follow] is on the
/// map re-centers on the aircraft as it moves; the user can pan/zoom freely,
/// and a re-center button restores following.
///
/// Overlays (all optional, controlled by flags): the recorded flight track
/// coloured by vertical speed, a thermal/climb-assistant ring, airspace
/// polygons coloured by proximity, plus HDG/ALT, zoom-level and required-L/D
/// readouts. Offline `.mbtiles` basemaps are used automatically when the user
/// has activated one via [OfflineTilesService].
///
/// Position comes from the unified [FlightDataProvider] feed. On mobile the
/// real device GPS is streamed into that feed by a top-level bridge (see
/// `GpsFlightDataBridge`), so both the map and every other control see the
/// same live position without opening their own geolocator stream. On desktop
/// (where GPS isn't available) the feed simply falls back to the BLE sensor
/// or the debug simulator.
class MapControl extends StatefulWidget {
  /// Configured zoom level, applied at mount and when changed in map settings.
  final double initialZoom;

  /// Optional initial map center for location-picking dialogs.
  final LatLng? initialCenter;

  /// Whether the map re-centers on the current position as it updates.
  final bool follow;

  /// Explicit tile source id, or the current locale default when omitted.
  final String? _tileSource;

  String get tileSource => _tileSource ?? defaultMapSourceIdForLocale();

  /// Draw the recorded flight track (coloured by vertical speed).
  final bool showTrack;

  /// Auto-zoom the map (and show the turn hints) while the pilot circles in
  /// strong lift.
  final bool thermalZoom;

  /// Draw the climb-coloured bubble trail over the recorded track.
  final bool thermalBubbles;

  /// Whether detected thermal cores (the current core ring and the previously
  /// worked cores) are marked on the map.
  final bool thermalDetect;

  /// True when the assistant runs at all (auto-zoom, hints, chips).
  bool get thermalAssistEnabled => thermalZoom || thermalBubbles;

  /// True when the strong-lift auto-zoom is part of the assistant.
  bool get thermalZoomEnabled => thermalZoom;

  /// True when the bubble trail is part of the assistant.
  bool get thermalBubblesEnabled => thermalBubbles;

  /// Play a chime when the assistant detects a strong climb.
  final bool thermalActionSound;

  /// How long, in seconds, a trail bubble takes to grow from nothing to its
  /// own diameter. 0 disables the grow-in. Bounded by
  /// [kDefaultBubbleGrowSeconds]/[kMaxBubbleGrowSeconds] on the settings side.
  final double bubbleGrowSeconds;

  /// Draw airspace volumes: the OpenAir file *and* the pilot's own
  /// airspace-editor library. Toggled by the control's "Show airspace" setting;
  /// when false no airspace layer is built at all.
  final bool showAirspace;

  /// Maximum number of airspaces to plot, chosen as the *nearest N* to the
  /// current position. 0 draws none. Mirrors XCTrack's bounded airspace draw:
  /// only the closest volumes are rendered so a large dataset stays legible
  /// and fast.
  final int airspaceCount;

  /// Rotate the map so the current heading points up ("track up"). When false
  /// the map stays north-up. Ported from XCTrack's Thermal Assistant rotation
  /// setting.
  final bool trackUp;

  /// Draw a small fixed North indicator (arrow + "N") in the top-right, which
  /// is useful when the map is rotated (track-up).
  final bool showNorth;

  /// Multiplier for the pilot position arrow size (1.0 == default). Mirrors
  /// XCTrack's "Pilot arrow size coefficient".
  final double pilotArrowCoef;

  /// Multiplier for the flight-track / bearing line stroke width (1.0 ==
  /// default). Mirrors XCTrack's "Thickness of lines".
  final double lineThickness;

  /// Only draw the most recent N minutes of the flight track. 0 means draw the
  /// whole track. Mirrors XCTrack's "Tracklog length".
  final double tracklogMinutes;

  /// Number of previously-worked thermal cores to mark on the map. 0 hides
  /// them. Mirrors XCTrack's "Show N latest thermals".
  final int latestThermals;

  /// How wind is included in the thermal computation: 'none', 'classic' or
  /// 'particle'. Mirrors XCTrack's "How to include wind into computation".
  final String windAlgorithm;

  /// Draw a wind indicator (arrow + speed) in the corner.
  final bool showWind;

  /// Draw a sun-position marker at the sun's azimuth on the map edge.
  final bool showSun;

  /// Draw a bearing (course) line from the aircraft along its ground track.
  final bool showBearing;

  /// Draw the selected competition task (cylinders, route and turnpoints).
  final bool showTask;

  /// Filter public ParaBeacon pilots by the current server-pinned task.
  /// If no task is pinned, only the server's channel-code filter applies.
  final bool filterByCurrentTask;

  /// Draw a straight line from the current position back to the take-off
  /// point (the first fixed sample of the in-progress flight).
  final bool showTakeoffLine;

  final bool showTakeoffPoint;
  final bool showDefaultLandingPoint;
  final bool showNearestLandingPoint;
  final bool showDefaultLandingLine;
  final bool showNearestLandingLine;
  final Color takeoffPointColor;
  final Color defaultLandingPointColor;
  final Color nearestLandingPointColor;
  final Color takeoffLineColor;
  final Color defaultLandingLineColor;
  final Color nearestLandingLineColor;

  /// Draw the ground-distance scale ruler (bottom-left).
  final bool showScale;

  /// Show the vario colour-scale legend (bottom-centre).
  final bool showLegend;

  /// Show the zoom-level readout chip (top-right).
  final bool showZoomLevel;

  /// Show the map attribution / offline-source chip (top-right).
  final bool showAttribution;

  /// Show the HDG/ALT readout and the "No GPS fix" status chip (top-left).
  final bool showStatus;

  /// Whether this map is the currently active/selected widget. The operation
  /// buttons (zoom in/out, re-center, reset-north) are only shown while the
  /// map is selected; when it isn't, the map is a static readout with no
  /// controls, matching the rest of the dashboard.
  final bool active;

  /// Reports a tapped map location in WGS-84. Consumers decide how to use it;
  /// MapControl never creates or persists landing points.
  final ValueChanged<LatLng>? onMapTap;

  /// Draw public XContest pilots and opted-in ParaBeacon pilots. ParaBeacon
  /// locations are fetched only for the current map viewport and signed-in
  /// users; the setting controls the overlay and its refresh requests.
  final bool showOtherPilots;
  final bool showOfflinePilots;
  final bool showPilotName;
  final bool showPilotAltitude;
  final bool showPilotSpeed;
  final double pilotTrailOpacity;

  /// Optional WGS-84 location marker, for map-based selection flows.
  final LatLng? selectionMarker;

  const MapControl({
    super.key,
    this.initialZoom = 17.0,
    this.initialCenter,
    this.follow = true,
    String? tileSource,
    this.showTrack = true,
    this.thermalZoom = true,
    this.thermalBubbles = true,
    this.thermalDetect = true,
    this.thermalActionSound = false,
    this.bubbleGrowSeconds = kDefaultBubbleGrowSeconds,
    this.showAirspace = true,
    this.airspaceCount = 20,
    this.trackUp = false,
    this.showNorth = false,
    this.pilotArrowCoef = 1.0,
    this.lineThickness = 1.0,
    this.tracklogMinutes = 0.0,
    this.latestThermals = 8,
    this.windAlgorithm = 'classic',
    this.showWind = true,
    this.showSun = false,
    this.showBearing = false,
    this.showTask = true,
    this.filterByCurrentTask = false,
    this.showTakeoffLine = false,
    this.showTakeoffPoint = true,
    this.showDefaultLandingPoint = true,
    this.showNearestLandingPoint = true,
    this.showDefaultLandingLine = false,
    this.showNearestLandingLine = false,
    this.takeoffPointColor = const Color(0xFF43A047),
    this.defaultLandingPointColor = const Color(0xFFF44336),
    this.nearestLandingPointColor = const Color(0xFF9C27B0),
    this.takeoffLineColor = const Color(0xFF43A047),
    this.defaultLandingLineColor = const Color(0xFFF44336),
    this.nearestLandingLineColor = const Color(0xFF9C27B0),
    this.showScale = true,
    this.showLegend = false,
    this.showZoomLevel = true,
    this.showAttribution = true,
    this.showStatus = true,
    this.active = false,
    this.onMapTap,
    this.showOtherPilots = true,
    this.showOfflinePilots = false,
    this.showPilotName = true,
    this.showPilotAltitude = true,
    this.showPilotSpeed = true,
    this.pilotTrailOpacity = 0.5,
    this.selectionMarker,
  }) : _tileSource = tileSource;

  @override
  State<MapControl> createState() => _MapControlState();
}

class _MapControlState extends State<MapControl> {
  final MapController _map = MapController();
  MapTileCacheProvider? _onlineTileProvider;
  OfflineFirstTileProvider? _offlineFirstTileProvider;

  MapTileCacheProvider get _cachedTileProvider =>
      _onlineTileProvider ??= MapTileCacheProvider();

  OfflineFirstTileProvider get _tileProvider => _offlineFirstTileProvider ??=
      OfflineFirstTileProvider(onlineProvider: _cachedTileProvider);

  /// Broadcast stream used to force [TileLayer] to drop error tiles and
  /// re-fetch them after a transient network failure. See [_onTileLoadError]
  /// for why this exists and how the retry backoff works.
  final StreamController<void> _tileResetCtrl =
      StreamController<void>.broadcast();

  /// Backoff timer for the tile-reload retry. Coalesces bursts of tile errors
  /// (e.g. dozens of tiles failing at once on Wi-Fi drop) into a single reset.
  Timer? _tileRetryTimer;

  /// Growing backoff (seconds) between successive resets while errors persist,
  /// so we don't hammer the network. Reset to the base on the first successful
  /// build after a reset.
  int _tileRetrySeconds = 2;

  /// Monotonic retry generation. Folded into the [TileLayer] key so that each
  /// retry recreates the layer and forces a full re-request of the visible
  /// tiles. This is the reliable recovery path: flutter_map's `reset` stream
  /// subscription is a `late final` that is effectively never activated during
  /// normal operation, so a first-load failure would otherwise never heal.
  int _tileRetryGen = 0;

  /// Timestamp of the last tile-load error, used to reset the retry backoff
  /// once errors have stopped for a while (fresh transient blip should not
  /// inherit an old exponential delay).
  DateTime _lastTileError = DateTime.fromMillisecondsSinceEpoch(0);

  /// Whether the map is currently following the aircraft. Turned off when the
  /// user pans/zooms manually, restored by the re-center button.
  late bool _follow = widget.follow;

  /// Whether the map widget has been laid out and is ready for programmatic
  /// moves (calling [MapController.move] before the first frame throws).
  bool _ready = false;

  /// Current map rotation in degrees (0 = north up), mirrored from
  /// [MapCamera.rotation].
  ///
  /// Convention: a positive rotation turns the map content clockwise on screen
  /// (flutter_map wraps every layer in `Transform.rotate(angle: rotationRad)`),
  /// so a map bearing `b` is drawn at the screen angle `b + rotation`. Screen
  /// fixed overlays that must keep pointing at a true bearing therefore have to
  /// be rotated by `+rotation` too - not by `-rotation`.
  double _rotationDeg = 0.0;

  /// Current zoom level, mirrored from the camera so the readout and zoom
  /// buttons stay in sync with pinch gestures.
  late double _zoom = widget.initialZoom;
  double? _pendingConfiguredZoom;

  /// Last WGS-84 position pushed to the map (for re-center / follow).
  LatLng? _lastWgs;

  /// Last heading (deg) seen from the feed, used for track-up rotation and the
  /// bearing line.
  double _lastHeading = 0.0;
  List<server_tracking.PublicPilotLocation> _serverPilotLocations = const [];
  final Map<String, PeerLocationInterpolator> _serverPilotMotion = {};
  final Map<String, PeerLocationInterpolator> _xContestPilotMotion = {};
  Timer? _otherPilotAnimationTimer;
  Timer? _serverPilotRefreshTimer;
  Timer? _serverPilotDebounceTimer;
  Timer? _currentTaskOwnerRefreshTimer;
  int _serverPilotRequestId = 0;
  String? _accountUserId;

  /// Self-contained thermal detector fed from the flight-data / GPS feed.
  final ThermalDetector _thermalDetector = ThermalDetector();
  ThermalHint? _thermal;

  /// Most recent wind estimate mirrored from the shared flight-data feed
  /// (sensor-provided when available, otherwise a GPS circling estimate
  /// computed in [FlightDataTransformer]). Null when wind is unknown. Used to
  /// draw the wind indicator and to drift-compensate the thermal core.
  WindEstimate? _wind;
  FlightData? _lastProcessedData;

  // Thermal assistant.
  /// Whether the climb currently counts as strong lift. Latched with the
  /// hysteresis in [thermal_assist.dart] so the zoom does not hunt.
  bool _thermalStrongLift = false;

  /// Zoom ramp: 0 means the zoom the pilot had, 1 means fully zoomed in.
  double _thermalZoomProgress = 0.0;

  /// Zoom captured when the assistant took over, restored when the lift fades.
  double? _thermalZoomBase;

  /// Drives [_thermalZoomProgress]; only alive while a ramp is in flight.
  Timer? _thermalZoomTimer;

  /// Repaints the trail while the newest bubble is still growing in. Only
  /// alive during the [MapControl.bubbleGrowSeconds] that follow a recorded
  /// sample.
  Timer? _bubbleGrowTimer;

  /// Drives only the live growth overlay, so the grow timer does not rebuild
  /// (or re-project) the whole trail on every frame.
  final ValueNotifier<int> _bubbleGrowTick = ValueNotifier<int>(0);

  /// Memoised track layers plus the signature they were built from. Long
  /// flights must not re-project thousands of points on every vario tick.
  Object? _trackLayerSignature;
  List<Widget> _trackLayerCache = const [];

  /// Index, in the recorder's full sample list, of the first sample the last
  /// built bubble trail left out. The live grow overlay draws exactly
  /// `[start, samples.length)`, so the two layers always add up to the whole
  /// trail: even while the cached trail lags behind, no bubble can be in
  /// neither layer.
  int _trailGrowingStart = 0;

  /// Simplification tolerance that last produced a trail inside the vertex
  /// budget. Starting the next rebuild from it usually needs a single pass,
  /// instead of doubling up from [_trackSimplifyToleranceM] every second.
  double _trackToleranceHint = _trackSimplifyToleranceM;

  /// Render caps for the on-screen trail. Full samples are still kept for
  /// storage, replay and export; only this display geometry is thinned.
  static const int _maxTrackPoints = 1200;
  static const int _maxTrackBubbles = 800;

  /// Trail recorded this recently is drawn sample by sample. It is the stretch
  /// the pilot is actually reading, and the only one that is not faded to
  /// [kBubbleFloorOpacity], so the vertex budget is never spent before it is
  /// covered - a three-hour flight used to thin its own last minute.
  static const Duration _trackDetailWindow = Duration(minutes: 5);

  /// Longest silence a single stroke may bridge, so a GPS dropout is drawn as a
  /// break instead of one straight line across it.
  static const Duration _trackBridgeGap = Duration(seconds: 30);

  /// Douglas-Peucker tolerance (metres) the older trail starts at. It is
  /// doubled until the simplification fits the vertex budget, so a short flight
  /// is reproduced almost exactly and a long one keeps the shape of its
  /// thermals instead of flattening them into chords.
  static const double _trackSimplifyToleranceM = 1.5;

  /// Ceiling on the samples handed to the simplifier in one pass, so a
  /// day-long flight cannot make the trail rebuild quadratic.
  static const int _maxTrackSimplifyInput = 20000;

  /// Upper bound for the live growth overlay. A dense raw feed can put many
  /// samples inside the grow window, and only this many newest bubbles are
  /// animated; older ones are folded into the cached trail.
  static const int _maxGrowingBubbles = 60;

  /// Turn hint shown while circling a known core, if any.
  ThermalTurnHint? _thermalHint;

  /// Rate-limits the action chime so a wobbling vario cannot machine-gun it.
  DateTime _lastThermalChime = DateTime.fromMillisecondsSinceEpoch(0);

  /// Latest airspace proximity list (drives boundary colouring).
  List<AirspaceProximity> _airspaceProximity = const [];
  StreamSubscription<List<AirspaceProximity>>? _airspaceSub;

  /// Memoised airspace layers plus the signature they were built from, so a
  /// rebuild triggered by unrelated state does not re-plot the airspace set.
  Object? _airspaceLayerSignature;
  List<Widget> _airspaceLayerCache = const [];

  /// Identity-keyed proximity lookup, rebuilt only when a new list arrives.
  List<AirspaceProximity>? _airspaceProximityCacheKey;
  Map<Airspace, AirspaceProximity> _airspaceProximityIndex = const {};

  /// Live vario thresholds used by the map legend. The track and gradient
  /// colors use the shared Vario bar palette.
  late VarioColorScale _varioScale = _buildVarioScale();

  VarioColorScale _buildVarioScale() {
    final s = VarioSoundSettings.instance;
    return VarioColorScale(
      sinkThreshold: s.sinkThreshold,
      liftThreshold: s.liftThreshold,
    );
  }

  @override
  void initState() {
    super.initState();
    _airspaceProximity = AirspaceStore.instance.lastProximity;
    _airspaceSub = AirspaceStore.instance.proximityStream.listen((l) {
      if (mounted) setState(() => _airspaceProximity = l);
    });
    // Rebuild the tile layer when the active offline source changes, and when
    // the recorder appends new track points.
    OfflineTilesService.instance.revision.addListener(_onExternalChange);
    FlightRecorder.instance.addListener(_onExternalChange);
    LandingPointStore.instance.addListener(_onExternalChange);
    TakeoffReference.instance.addListener(_onExternalChange);
    CompetitionTaskStore.instance.addListener(_onExternalChange);
    // Airspaces come from two sources: the OpenAir file loaded at startup and
    // the pilot's own library from the airspace editor. Repaint when either
    // changes so newly drawn or enabled volumes appear without user action.
    AirspaceStore.instance.addListener(_onExternalChange);
    AirspaceEditorStore.instance.addListener(_onExternalChange);
    // Highlight the volume that is currently triggering an airspace alert (the
    // store publishes one deduplicated state per evaluation, not per fix).
    AirspaceAlertStore.instance.addListener(_onExternalChange);
    unawaited(CompetitionTaskStore.instance.load());
    CompetitionTaskServerService.currentTaskOwnerId.addListener(
      _onCurrentTaskOwnerChanged,
    );
    if (widget.filterByCurrentTask) _startCurrentTaskOwnerRefresh();
    // The task overlay is only drawn once a flight has started, so repaint on
    // flight start/stop.
    FlightState.instance.addListener(_onExternalChange);
    // Refresh the legend when the vario thresholds change.
    VarioSoundSettings.instance.addListener(_onThresholdsChanged);
    VarioColorSettings.instance.addListener(_onExternalChange);
    unawaited(VarioColorSettings.instance.load());
    // React to the debug simulator being toggled on/off: when it turns on the
    // map should immediately switch to the simulated position (highest
    // priority), and when it turns off fall back to real device GPS / BLE.
    DebugSettings.instance.addListener(_onExternalChange);
    // Smooth public XContest position samples before rebuilding their markers.
    XContestLiveTrackingService.instance.addListener(_onXContestPilotsChanged);
    _onXContestPilotsChanged();
    LiveTrackingSettings.instance.addListener(_onExternalChange);
    _accountUserId = ParaBeaconAccountService.instance.user?.id;
    ParaBeaconAccountService.instance.addListener(_onPublicPilotAccountChanged);
    if (widget.showOtherPilots) _startPublicPilotRefreshTimer();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final data = FlightDataProvider.of(context);
    if (identical(data, _lastProcessedData)) return;
    _lastProcessedData = data;
    _processFlightData(data);
  }

  void _processFlightData(FlightData data) {
    _lastHeading = data.heading;
    if (data.hasFix) {
      final wgs = LatLng(data.latitude, data.longitude);
      _maybeFollow(wgs);
      _thermal = _thermalDetector.add(
        lat: wgs.latitude,
        lon: wgs.longitude,
        climbMps: data.verticalSpeed,
      );
      _updateThermalAssistant(wgs, data);
      AirspaceStore.instance.updatePosition(
        wgs.latitude,
        wgs.longitude,
        data.altitude,
      );
      // Advance competition-task progress so the next turnpoint stays
      // highlighted on the map even when the Competition Task control is not
      // on the dashboard. Deferred to a post-frame callback because
      // updatePosition may notify listeners (an unsafe mutation mid-build).
      if (CompetitionTaskStore.instance.hasTask) {
        final lat = wgs.latitude;
        final lon = wgs.longitude;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          CompetitionTaskStore.instance.updatePosition(lat, lon);
        });
      }
    }
    _wind = data.windSpeed > 0.1
        ? WindEstimate(
            fromDirectionDeg: data.windDirection,
            speedMps: data.windSpeed / 3.6,
            confident: true,
          )
        : null;
  }

  /// Feeds one GPS sample into the assistant: latches strong lift and derives
  /// the turn hint. The path itself is drawn as the bubble trail on the track
  /// layer, not here.
  void _updateThermalAssistant(LatLng position, FlightData data) {
    if (!widget.thermalAssistEnabled) {
      if (_thermalStrongLift) {
        _thermalStrongLift = false;
        _startThermalZoomRamp();
      }
      _thermalHint = null;
      return;
    }

    final climb = data.verticalSpeed;
    final strong = _thermalStrongLift
        ? climb >= kThermalStrongLiftReleaseMps
        : climb >= kThermalStrongLiftMps;
    if (strong != _thermalStrongLift) {
      _thermalStrongLift = strong;
      // Only the zoom leg needs the ramp; when it is off the camera must not
      // move, but an in-flight ramp still has to finish restoring the zoom.
      if (widget.thermalZoom || _thermalZoomBase != null) {
        _startThermalZoomRamp();
      }
    }

    _updateThermalHint(position, data);
  }

  /// Chooses between "tighten the turn" (core ahead of the nose) and "flatten
  /// the turn" (core inside the circle), and chimes when the pilot enters a
  /// strong core if the action sound is switched on.
  void _updateThermalHint(LatLng position, FlightData data) {
    final core = _thermal;
    if (core == null || data.verticalSpeed < 0.5) {
      _thermalHint = null;
      return;
    }
    final bearing = _bearingBetween(
      position,
      LatLng(core.centerLat, core.centerLon),
    );
    final delta = _angleDifference(data.heading, bearing);
    final hint = delta.abs() <= 55
        ? ThermalTurnHint.tighten
        : ThermalTurnHint.flatten;
    if (hint == _thermalHint) return;
    _thermalHint = hint;
    if (widget.thermalActionSound && _thermalStrongLift) _playThermalChime();
  }

  void _playThermalChime() {
    final now = DateTime.now();
    if (now.difference(_lastThermalChime) < const Duration(seconds: 4)) return;
    _lastThermalChime = now;
    unawaited(VarioAudioService.instance.playChime());
  }

  /// Starts (or keeps) the zoom ramp running. The ramp also runs on the way
  /// back out, so the zoom returns to the pilot's own level.
  void _startThermalZoomRamp() {
    if (!_ready || !_follow) return;
    _thermalZoomTimer ??= Timer.periodic(
      const Duration(milliseconds: 90),
      (_) => _tickThermalZoom(),
    );
  }

  void _tickThermalZoom() {
    if (!mounted || !_ready || !_follow) {
      _stopThermalZoom();
      return;
    }
    final target = (widget.thermalZoom && _thermalStrongLift) ? 1.0 : 0.0;
    // Remember the zoom the pilot was using before the assistant took over.
    _thermalZoomBase ??= _map.camera.zoom;
    final base = _thermalZoomBase!;
    _thermalZoomProgress += (target - _thermalZoomProgress) * 0.2;
    if ((target - _thermalZoomProgress).abs() < 0.01) {
      _thermalZoomProgress = target;
    }
    final maxZoom = MapTileSources.byId(widget.tileSource).maxZoom;
    final zoom = (base + kThermalZoomLevels * _thermalZoomProgress).clamp(
      2.0,
      maxZoom,
    );
    _map.move(_map.camera.center, zoom.toDouble());
    if (_thermalZoomProgress == target) {
      if (target == 0) _thermalZoomBase = null;
      _stopThermalZoom();
    }
  }

  void _stopThermalZoom() {
    _thermalZoomTimer?.cancel();
    _thermalZoomTimer = null;
  }

  /// Initial great-circle bearing from [from] to [to], in degrees.
  double _bearingBetween(LatLng from, LatLng to) {
    final lat1 = from.latitude * math.pi / 180;
    final lat2 = to.latitude * math.pi / 180;
    final dLon = (to.longitude - from.longitude) * math.pi / 180;
    final y = math.sin(dLon) * math.cos(lat2);
    final x =
        math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLon);
    return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  }

  /// Signed difference between two bearings, in [-180, 180].
  double _angleDifference(double a, double b) {
    var delta = (a - b + 540) % 360 - 180;
    if (delta < -180) delta += 360;
    return delta;
  }

  String? get _pilotTaskOwnerId => widget.filterByCurrentTask
      ? CompetitionTaskServerService.currentTaskOwnerId.value
      : null;

  CompetitionTask? get _selectedMapTask => CompetitionTaskStore.instance.task;

  void _startCurrentTaskOwnerRefresh() {
    if (!widget.filterByCurrentTask ||
        !ParaBeaconAccountService.instance.isSignedIn) {
      return;
    }
    unawaited(_refreshCurrentTaskOwner());
    _currentTaskOwnerRefreshTimer ??= Timer.periodic(
      const Duration(seconds: 30),
      (_) => unawaited(_refreshCurrentTaskOwner()),
    );
  }

  void _stopCurrentTaskOwnerRefresh() {
    _currentTaskOwnerRefreshTimer?.cancel();
    _currentTaskOwnerRefreshTimer = null;
  }

  Future<void> _refreshCurrentTaskOwner() async {
    if (!widget.filterByCurrentTask ||
        !ParaBeaconAccountService.instance.isSignedIn) {
      return;
    }
    try {
      await CompetitionTaskServerService.instance.refreshCurrentTaskOwner();
    } catch (_) {
      // Keep the last known pin; if none is known, the map remains channel-only.
    }
  }

  void _onCurrentTaskOwnerChanged() {
    if (!mounted || !widget.filterByCurrentTask) return;
    _serverPilotRequestId++;
    _serverPilotDebounceTimer?.cancel();
    _clearServerPilotMotion();
    _serverPilotLocations = const [];
    if (widget.showOtherPilots) _schedulePublicPilotRefresh(Duration.zero);
  }

  @override
  void didUpdateWidget(covariant MapControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filterByCurrentTask != widget.filterByCurrentTask) {
      if (widget.filterByCurrentTask) {
        _startCurrentTaskOwnerRefresh();
      } else {
        _stopCurrentTaskOwnerRefresh();
      }
      _serverPilotRequestId++;
      _serverPilotDebounceTimer?.cancel();
      _clearServerPilotMotion();
      _serverPilotLocations = const [];
      if (widget.showOtherPilots) _schedulePublicPilotRefresh(Duration.zero);
    }
    if (oldWidget.follow != widget.follow) {
      _follow = widget.follow;
      // Follow can be restored from outside the map (layout switch); resume a
      // thermal zoom ramp that was paused while the pilot was panning.
      if (_follow && _thermalZoomBase != null) _startThermalZoomRamp();
    }
    if (oldWidget.initialZoom != widget.initialZoom) {
      final requestedZoom = widget.initialZoom;
      if (_ready) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _applyConfiguredZoom(requestedZoom);
        });
      } else {
        _pendingConfiguredZoom = requestedZoom;
      }
    }
    if (oldWidget.showOtherPilots != widget.showOtherPilots) {
      _serverPilotRequestId++;
      _serverPilotDebounceTimer?.cancel();
      if (widget.showOtherPilots) {
        _startPublicPilotRefreshTimer();
        _schedulePublicPilotRefresh(Duration.zero);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _onXContestPilotsChanged();
        });
      } else {
        _serverPilotRefreshTimer?.cancel();
        _serverPilotRefreshTimer = null;
        _serverPilotLocations = const [];
        _clearOtherPilotMotion();
      }
    }
    // Switching rotation mode: snap back to north-up when leaving track-up, and
    // re-apply the heading rotation when entering it.
    if (oldWidget.trackUp != widget.trackUp) {
      if (!widget.trackUp && _ready) {
        // "North up" must really be north up: clear any rotation left over from
        // track-up or from a two-finger twist.
        _snapToNorth();
      } else if (widget.trackUp) {
        final p = _lastWgs;
        if (p != null) _maybeFollow(p);
      }
    }
    // Turning the assistant off must clear its overlay and give the pilot
    // their zoom back instead of leaving the map zoomed in.
    if (oldWidget.thermalAssistEnabled && !widget.thermalAssistEnabled) {
      _thermalHint = null;
      _thermalStrongLift = false;
    }
    // Ease to the new zoom target instead of jumping: zoom in when the toggle
    // came on during strong lift, or back out when it went off while a ramp
    // was in flight.
    if (oldWidget.thermalZoom != widget.thermalZoom &&
        ((widget.thermalZoom && _thermalStrongLift) ||
            _thermalZoomBase != null)) {
      _startThermalZoomRamp();
    }
  }

  @override
  void dispose() {
    _stopThermalZoom();
    _bubbleGrowTimer?.cancel();
    _bubbleGrowTimer = null;
    _bubbleGrowTick.dispose();
    _tileRetryTimer?.cancel();
    _serverPilotRefreshTimer?.cancel();
    _serverPilotDebounceTimer?.cancel();
    _stopCurrentTaskOwnerRefresh();
    CompetitionTaskServerService.currentTaskOwnerId.removeListener(
      _onCurrentTaskOwnerChanged,
    );
    _clearOtherPilotMotion();
    _serverPilotRequestId++;
    _tileResetCtrl.close();
    _airspaceSub?.cancel();
    AirspaceStore.instance.removeListener(_onExternalChange);
    AirspaceEditorStore.instance.removeListener(_onExternalChange);
    AirspaceAlertStore.instance.removeListener(_onExternalChange);
    OfflineTilesService.instance.revision.removeListener(_onExternalChange);
    FlightRecorder.instance.removeListener(_onExternalChange);
    LandingPointStore.instance.removeListener(_onExternalChange);
    TakeoffReference.instance.removeListener(_onExternalChange);
    CompetitionTaskStore.instance.removeListener(_onExternalChange);
    FlightState.instance.removeListener(_onExternalChange);
    VarioSoundSettings.instance.removeListener(_onThresholdsChanged);
    VarioColorSettings.instance.removeListener(_onExternalChange);
    DebugSettings.instance.removeListener(_onExternalChange);
    XContestLiveTrackingService.instance.removeListener(
      _onXContestPilotsChanged,
    );
    LiveTrackingSettings.instance.removeListener(_onExternalChange);
    ParaBeaconAccountService.instance.removeListener(
      _onPublicPilotAccountChanged,
    );
    super.dispose();
  }

  /// Called by [TileLayer.errorTileCallback] whenever a tile fails to load
  /// (transient DNS failure, captive portal, cellular blip, HTTP 5xx …).
  ///
  /// Without this, flutter_map keeps the failed tile as a permanent hole:
  /// the tile stays in the image cache tagged `loadError = true` and is only
  /// re-fetched when the camera moves enough to evict it. That is the root
  /// cause of the "map sometimes doesn't load" bug — a couple of tiles fail
  /// during startup, the user isn't panning yet, and the holes never heal.
  ///
  /// The fix: coalesce error bursts into a single delayed reset broadcast
  /// on [_tileResetCtrl], which [TileLayer] listens to and reacts to by
  /// dropping all tiles (per its `evictErrorTileStrategy`) and re-requesting
  /// the visible range. Backoff grows on repeated failures so we don't hammer
  /// an offline network.
  void _onTileLoadError(dynamic tile, Object error, StackTrace? _) {
    if (!mounted) return;
    final now = DateTime.now();
    // If it's been quiet for > 15s since the last error, treat this as a
    // fresh incident and start over from the base backoff — otherwise a long
    // idle followed by one blip would inherit a 30s cooldown.
    if (now.difference(_lastTileError) > const Duration(seconds: 15)) {
      _tileRetrySeconds = 2;
    }
    _lastTileError = now;
    if (_tileRetryTimer?.isActive ?? false) return;
    final delay = Duration(seconds: _tileRetrySeconds);
    _tileRetryTimer = Timer(delay, () {
      if (!mounted || _tileResetCtrl.isClosed) return;
      // Belt-and-suspenders: broadcast on the reset stream (in case a future
      // flutter_map version wires it up reliably)...
      _tileResetCtrl.add(null);
      // ...and, the part that actually recovers a first-load failure: bump the
      // retry generation so the TileLayer key changes and the layer is rebuilt
      // from scratch, re-requesting every visible tile.
      setState(() => _tileRetryGen++);
      // Exponential-ish backoff, capped at 30s so recovery stays snappy once
      // connectivity comes back but idle retries don't spam the radio.
      _tileRetrySeconds = math.min(_tileRetrySeconds * 2, 30);
    });
  }

  void _onExternalChange() {
    if (!mounted) return;
    setState(() {});
    _startBubbleGrowAnimation();
  }

  /// True while the latest recorded sample is still inside its grow-in window,
  /// i.e. while its bubble is expanding towards its own diameter.
  bool _hasGrowingBubble() {
    if (!(widget.bubbleGrowSeconds > 0)) return false;
    final track = FlightRecorder.instance.currentTrack;
    if (track == null || track.samples.isEmpty) return false;
    final ageSeconds =
        DateTime.now().difference(track.samples.last.time).inMilliseconds /
        1000.0;
    return ageSeconds >= 0 && ageSeconds < widget.bubbleGrowSeconds;
  }

  /// Animates the newest bubbles while they grow in.
  ///
  /// The recorder appends samples at roughly 1 Hz, so without this the newest
  /// bubble would step from zero to full size once per sample instead of
  /// expanding smoothly. Only the small live-growth overlay listens to the
  /// [ValueNotifier], so the cached trail layers are not rebuilt on every tick.
  void _startBubbleGrowAnimation() {
    if (_bubbleGrowTimer != null) return;
    if (!mounted || !widget.showTrack || !widget.thermalBubblesEnabled) return;
    if (!_hasGrowingBubble()) return;
    _bubbleGrowTimer = Timer.periodic(kBubbleGrowFrameInterval, (timer) {
      final done =
          !mounted ||
          !widget.showTrack ||
          !widget.thermalBubblesEnabled ||
          !_hasGrowingBubble();
      if (done) {
        timer.cancel();
        if (identical(_bubbleGrowTimer, timer)) _bubbleGrowTimer = null;
        // The overlay's last frame is now full size; fold these bubbles into
        // the cached static trail right away instead of waiting for the next
        // recorded sample.
        if (mounted) _invalidateTrackLayers();
        return;
      }
      final samples = FlightRecorder.instance.currentTrack?.samples;
      if (samples == null || samples.isEmpty) return;
      if (_growingStartIndex(samples, DateTime.now()) > _trailGrowingStart) {
        // A bubble has just left the grow window. Refresh the cached trail now
        // so it paints that bubble itself and the overlay can stop drawing it.
        // The overlay only ever draws what the cached trail omitted, so this is
        // about keeping the trail current, not about covering a gap.
        _invalidateTrackLayers();
        return;
      }
      _bubbleGrowTick.value++;
    });
  }

  /// Rebuilds the memoised trail on the next frame and repaints.
  void _invalidateTrackLayers() {
    _trackLayerSignature = null;
    setState(() {});
  }

  void _onThresholdsChanged() {
    if (!mounted) return;
    setState(() => _varioScale = _buildVarioScale());
  }

  /// (Device GPS is streamed at app scope by `GpsFlightDataBridge` and merged
  /// into the unified [FlightDataProvider] feed, so the map reads it through
  /// the shared source with no per-widget subscription.)

  /// Re-centers the map on [pos] when following (and ready). In track-up mode
  /// the camera is also rotated so the current heading points up.
  void _maybeFollow(LatLng pos) {
    _lastWgs = pos;
    if (!_follow || !_ready) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_ready || !_follow) return;
      final shifted = _shift(pos, widget.tileSource);
      if (widget.trackUp) {
        // A map bearing is drawn at screen angle `bearing + rotation`, so a
        // positive camera rotation turns the map clockwise. To bring the
        // heading (clockwise from north) to the top we need to turn the map
        // the other way, i.e. rotate by -heading.
        _map.moveAndRotate(shifted, _map.camera.zoom, -_lastHeading);
      } else {
        _map.move(shifted, _map.camera.zoom);
      }
    });
  }

  /// Applies the GCJ-02 offset when the active [sourceId] needs it, so the
  /// WGS-84 [wgs] position aligns with the tiles. Offline mbtiles are assumed
  /// WGS-84 (no shift).
  LatLng _shift(LatLng wgs, String sourceId) {
    if (_offlineActive) return wgs;
    final src = MapTileSources.byId(sourceId);
    if (!src.requiresGcjShift) return wgs;
    final p = Gcj02.wgsToGcj(wgs.latitude, wgs.longitude);
    return LatLng(p[0], p[1]);
  }

  /// Converts a tapped tile coordinate back to WGS-84 for the caller.
  LatLng _unshift(LatLng mapPosition, String sourceId) {
    if (_offlineActive) return mapPosition;
    final source = MapTileSources.byId(sourceId);
    if (!source.requiresGcjShift) return mapPosition;
    final wgs = Gcj02.gcjToWgs(mapPosition.latitude, mapPosition.longitude);
    return LatLng(wgs[0], wgs[1]);
  }

  void _startPublicPilotRefreshTimer() {
    _serverPilotRefreshTimer ??= Timer.periodic(
      const Duration(seconds: 3),
      (_) => _schedulePublicPilotRefresh(Duration.zero),
    );
  }

  void _animateServerPilotLocations(
    List<server_tracking.PublicPilotLocation> locations,
  ) {
    final activePilotIds = locations
        .map((pilot) => pilot.trackingIdentity)
        .toSet();
    _serverPilotMotion.removeWhere(
      (pilotId, _) => !activePilotIds.contains(pilotId),
    );
    for (final pilot in locations) {
      final motion = _serverPilotMotion.putIfAbsent(
        pilot.trackingIdentity,
        PeerLocationInterpolator.new,
      );
      motion.update(
        latitude: pilot.latitude,
        longitude: pilot.longitude,
        timestamp: pilot.observedAt,
        speedMetersPerSecond: pilot.groundSpeedMetersPerSecond,
        headingDegrees: pilot.headingDegrees,
      );
    }
    _startOtherPilotAnimationTimer();
  }

  void _animateXContestPilots(List<LiveOtherPilot> pilots) {
    final activePilotIds = pilots.map((pilot) => pilot.flightId).toSet();
    _xContestPilotMotion.removeWhere(
      (pilotId, _) => !activePilotIds.contains(pilotId),
    );
    for (final pilot in pilots) {
      final timestamp = pilot.time;
      if (timestamp == null) continue;
      // XContest samples don't expose reliable ground speed here, so bridge
      // its position-only updates across most of the expected one-second gap.
      final motion = _xContestPilotMotion.putIfAbsent(
        pilot.flightId,
        () => PeerLocationInterpolator(
          interpolationDuration: const Duration(milliseconds: 900),
        ),
      );
      motion.update(
        latitude: pilot.lat,
        longitude: pilot.lon,
        timestamp: timestamp,
        headingDegrees: pilot.headingDegrees,
      );
    }
    _startOtherPilotAnimationTimer();
  }

  void _onXContestPilotsChanged() {
    if (!mounted || !widget.showOtherPilots) return;
    final now = DateTime.now().toUtc();
    final pilots = XContestLiveTrackingService.instance.otherPilots
        .where(
          (pilot) =>
              pilot.time != null && PilotCourse.isFresh(pilot.time!, now),
        )
        .toList(growable: false);
    _animateXContestPilots(pilots);
    setState(() {});
  }

  void _startOtherPilotAnimationTimer() {
    if (_otherPilotAnimationTimer != null) return;
    final now = DateTime.now();
    final animating =
        _serverPilotMotion.values.any(
          (motion) => motion.needsAnimationAt(now),
        ) ||
        _xContestPilotMotion.values.any(
          (motion) => motion.needsAnimationAt(now),
        );
    if (!mounted || !widget.showOtherPilots || !animating) return;
    _otherPilotAnimationTimer = Timer.periodic(
      const Duration(milliseconds: 16),
      (timer) {
        final now = DateTime.now();
        final animating =
            _serverPilotMotion.values.any(
              (motion) => motion.needsAnimationAt(now),
            ) ||
            _xContestPilotMotion.values.any(
              (motion) => motion.needsAnimationAt(now),
            );
        if (!mounted || !widget.showOtherPilots || !animating) {
          timer.cancel();
          if (identical(_otherPilotAnimationTimer, timer)) {
            _otherPilotAnimationTimer = null;
          }
          return;
        }
        setState(() {});
      },
    );
  }

  void _clearServerPilotMotion() {
    _serverPilotMotion.clear();
  }

  void _clearOtherPilotMotion() {
    _otherPilotAnimationTimer?.cancel();
    _otherPilotAnimationTimer = null;
    _serverPilotMotion.clear();
    _xContestPilotMotion.clear();
  }

  LatLng _xContestPilotPosition(LiveOtherPilot pilot) {
    final interpolated = _xContestPilotMotion[pilot.flightId]?.positionAt(
      DateTime.now(),
    );
    return LatLng(
      interpolated?.latitude ?? pilot.lat,
      interpolated?.longitude ?? pilot.lon,
    );
  }

  LatLng _serverPilotPosition(server_tracking.PublicPilotLocation pilot) {
    final interpolated = _serverPilotMotion[pilot.trackingIdentity]?.positionAt(
      DateTime.now(),
    );
    return LatLng(
      interpolated?.latitude ?? pilot.latitude,
      interpolated?.longitude ?? pilot.longitude,
    );
  }

  void _schedulePublicPilotRefresh([
    Duration delay = const Duration(milliseconds: 500),
  ]) {
    if (!widget.showOtherPilots ||
        !ParaBeaconAccountService.instance.isSignedIn) {
      return;
    }
    _serverPilotDebounceTimer?.cancel();
    _serverPilotDebounceTimer = Timer(delay, () {
      _serverPilotDebounceTimer = null;
      unawaited(_refreshPublicPilotLocations());
    });
  }

  void _onPublicPilotAccountChanged() {
    final account = ParaBeaconAccountService.instance;
    final currentUserId = account.user?.id;
    final accountChanged = currentUserId != _accountUserId;
    _accountUserId = currentUserId;
    if (accountChanged) CompetitionTaskServerService.resetCurrentTaskOwner();
    if (!account.isSignedIn) {
      _serverPilotRequestId++;
      _serverPilotRefreshTimer?.cancel();
      _serverPilotRefreshTimer = null;
      _serverPilotDebounceTimer?.cancel();
      _serverPilotDebounceTimer = null;
      _stopCurrentTaskOwnerRefresh();
      CompetitionTaskServerService.resetCurrentTaskOwner();
      _clearServerPilotMotion();
      if (mounted) setState(() => _serverPilotLocations = const []);
      return;
    }
    _serverPilotRequestId++;
    _serverPilotDebounceTimer?.cancel();
    _clearServerPilotMotion();
    if (mounted) setState(() => _serverPilotLocations = const []);
    if (widget.filterByCurrentTask) _startCurrentTaskOwnerRefresh();
    if (widget.showOtherPilots) _startPublicPilotRefreshTimer();
    _schedulePublicPilotRefresh(Duration.zero);
  }

  Future<void> _refreshPublicPilotLocations() async {
    if (!mounted ||
        !_ready ||
        !widget.showOtherPilots ||
        !ParaBeaconAccountService.instance.isSignedIn) {
      return;
    }
    final requestId = ++_serverPilotRequestId;
    try {
      final bounds = _map.camera.visibleBounds;
      final middleLatitude = (bounds.north + bounds.south) / 2;
      final westWgs = _unshift(
        LatLng(middleLatitude, bounds.west),
        widget.tileSource,
      ).longitude;
      final eastWgs = _unshift(
        LatLng(middleLatitude, bounds.east),
        widget.tileSource,
      ).longitude;
      final corners = [
        LatLng(bounds.south, bounds.west),
        LatLng(bounds.south, bounds.east),
        LatLng(bounds.north, bounds.west),
        LatLng(bounds.north, bounds.east),
      ].map((point) => _unshift(point, widget.tileSource));
      final latitudes = corners.map((point) => point.latitude).toList();
      final southLatitude = latitudes.reduce((a, b) => a < b ? a : b);
      final northLatitude = latitudes.reduce((a, b) => a > b ? a : b);
      double wrapLongitude(double value) =>
          ((value + 180) % 360 + 360) % 360 - 180;
      final longitudePadding = (bounds.east - bounds.west).abs() >= 359.9
          ? 0.0
          : 0.05;
      final west = longitudePadding == 0
          ? -180.0
          : wrapLongitude(westWgs - longitudePadding);
      final east = longitudePadding == 0
          ? 180.0
          : wrapLongitude(eastWgs + longitudePadding);
      final locations = await server_tracking.LiveTrackingService.instance
          .loadPublicPilotLocations(
            west: west,
            south: (southLatitude - 0.05).clamp(-90, 90).toDouble(),
            east: east,
            north: (northLatitude + 0.05).clamp(-90, 90).toDouble(),
            taskOwnerId: _pilotTaskOwnerId,
          );
      if (!mounted ||
          requestId != _serverPilotRequestId ||
          !widget.showOtherPilots) {
        return;
      }
      _animateServerPilotLocations(locations);
      setState(() => _serverPilotLocations = locations);
    } on Object {
      if (!mounted || requestId != _serverPilotRequestId) return;
      setState(() {});
    }
  }

  bool get _offlineActive => OfflineTilesService.instance.isActive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final offlineFileName = OfflineTilesService.instance.activeFileName;
    final headingPrecision = DecimalPlacesScope.rangeOf(
      context,
      'mapHeadingDecimals',
    );
    final altitudePrecision = DecimalPlacesScope.rangeOf(
      context,
      'mapAltitudeDecimals',
    );
    final windSpeedPrecision = DecimalPlacesScope.rangeOf(
      context,
      'mapWindSpeedDecimals',
    );
    final zoomPrecision = DecimalPlacesScope.rangeOf(
      context,
      'mapZoomDecimals',
    );
    final gridDistancePrecision = DecimalPlacesScope.rangeOf(
      context,
      'mapGridDistanceDecimals',
    );
    final scaleDistancePrecision = DecimalPlacesScope.rangeOf(
      context,
      'mapScaleDistanceDecimals',
    );
    final varioColorMinPrecision = DecimalPlacesScope.rangeOf(
      context,
      'mapVarioColorMinDecimals',
    );
    final varioSinkPrecision = DecimalPlacesScope.rangeOf(
      context,
      'mapVarioSinkDecimals',
    );
    final varioLiftPrecision = DecimalPlacesScope.rangeOf(
      context,
      'mapVarioLiftDecimals',
    );
    final varioColorMaxPrecision = DecimalPlacesScope.rangeOf(
      context,
      'mapVarioColorMaxDecimals',
    );
    final data = FlightDataProvider.of(context);
    final src = MapTileSources.byId(widget.tileSource);

    // Position source: everything now flows through the unified flight-data
    // feed. The GPS bridge (see `GpsFlightDataBridge`) pushes device GPS into
    // that feed at app scope, the BLE sensor pushes barometric/vertical-speed
    // fields, and the debug simulator (when enabled) supplies its synthetic
    // position. Whatever won inside [FlightDataProvider] is what we render.
    LatLng? wgs;
    final double heading = data.heading;
    final double altMsl = data.altitude;
    if (data.hasFix) {
      wgs = LatLng(data.latitude, data.longitude);
    }
    final hasFix = wgs != null;

    // Render position in the tile coordinate system (GCJ-shifted if needed).
    final centerWgs =
        widget.initialCenter ?? wgs ?? const LatLng(46.5197, 6.6323);
    final renderPos = _shift(centerWgs, widget.tileSource);

    // "None" basemap (with no offline source standing in for it) renders only
    // the overlays on a transparent background, so the dashboard/theme behind
    // the map shows through instead of flutter_map's default opaque grey fill.
    final bool blankBasemap = src.isNone && !_offlineActive;
    final landingStore = LandingPointStore.instance;
    final defaultLanding = landingStore.defaultPoint;
    final nearestLanding = hasFix
        ? landingStore.nearestPointTo(data.latitude, data.longitude)
        : null;
    final nearestIsDifferent =
        defaultLanding != null &&
        nearestLanding != null &&
        nearestLanding.id != defaultLanding.id;
    final nearestIsSeparate =
        nearestLanding != null &&
        (defaultLanding == null || nearestLanding.id != defaultLanding.id);
    final defaultLandingPos = defaultLanding == null
        ? null
        : _shift(
            LatLng(defaultLanding.latitude, defaultLanding.longitude),
            widget.tileSource,
          );
    final nearestLandingPos = nearestLanding == null
        ? null
        : _shift(
            LatLng(nearestLanding.latitude, nearestLanding.longitude),
            widget.tileSource,
          );
    final takeoff = TakeoffReference.instance.point;
    final takeoffPos = takeoff?.latitude != null && takeoff?.longitude != null
        ? _shift(
            LatLng(takeoff!.latitude!, takeoff.longitude!),
            widget.tileSource,
          )
        : null;
    final connectionLines = <Polyline>[];
    if (hasFix && widget.showTakeoffLine) {
      final line = _buildTakeoffLine(renderPos, widget.takeoffLineColor);
      if (line != null) connectionLines.add(line);
    }
    if (hasFix && widget.showDefaultLandingLine && defaultLandingPos != null) {
      connectionLines.add(
        _buildConnectionLine(
          renderPos,
          defaultLandingPos,
          widget.defaultLandingLineColor,
        ),
      );
    }
    if (hasFix &&
        widget.showNearestLandingLine &&
        nearestLandingPos != null &&
        (nearestIsDifferent || !widget.showDefaultLandingLine)) {
      connectionLines.add(
        _buildConnectionLine(
          renderPos,
          nearestLandingPos,
          widget.nearestLandingLineColor,
        ),
      );
    }
    final pointMarkers = <Marker>[
      if (widget.showTakeoffPoint && takeoffPos != null)
        Marker(
          point: takeoffPos,
          width: 62,
          height: _savedPointMarkerHeight,
          alignment: _savedPointMarkerAlignment,
          child: _SavedPointMarker(
            label: l10n.mapTakeoffLabel,
            color: widget.takeoffPointColor,
            heart: true,
          ),
        ),
      if (widget.showDefaultLandingPoint && defaultLandingPos != null)
        Marker(
          point: defaultLandingPos,
          width: 70,
          height: _savedPointMarkerHeight,
          alignment: _savedPointMarkerAlignment,
          child: _SavedPointMarker(
            label: defaultLanding!.name,
            color: widget.defaultLandingPointColor,
            heart: true,
          ),
        ),
      if (widget.showNearestLandingPoint &&
          nearestLandingPos != null &&
          (nearestIsSeparate || !widget.showDefaultLandingPoint))
        Marker(
          point: nearestLandingPos,
          width: 70,
          height: _savedPointMarkerHeight,
          alignment: _savedPointMarkerAlignment,
          child: _SavedPointMarker(
            label: nearestLanding!.name,
            color: widget.nearestLandingPointColor,
            heart: false,
          ),
        ),
      if (widget.selectionMarker != null)
        Marker(
          point: _shift(widget.selectionMarker!, widget.tileSource),
          width: 48,
          height: 48,
          alignment: Alignment.topCenter,
          child: Icon(
            Icons.location_pin,
            color: theme.colorScheme.error,
            size: 44,
          ),
        ),
    ];

    // Other public/followed pilots from XContest and consented ParaBeacon
    // sessions. Server locations are shown only while their fix is fresh.
    final publicPilotNow = DateTime.now().toUtc();
    final ownLiveRoomId =
        server_tracking.LiveTrackingService.instance.sessionId;
    final account = ParaBeaconAccountService.instance;
    final channelNumber =
        account.user?.channelNumber ?? (account.isSignedIn ? -1 : 0);
    final freshXContestPilots =
        shouldShowXContestPilots(
          showOtherPilots: widget.showOtherPilots,
          channelNumber: channelNumber,
          pinnedTaskOwnerId: _pilotTaskOwnerId,
        )
        ? XContestLiveTrackingService.instance.otherPilots
              .where(
                (pilot) =>
                    pilot.time != null &&
                    PilotCourse.isFresh(pilot.time!, publicPilotNow) &&
                    shouldShowOfflinePilot(
                      isOffline: pilot.landed,
                      showOfflinePilots: widget.showOfflinePilots,
                    ),
              )
              .toList(growable: false)
        : const <LiveOtherPilot>[];
    final freshServerPilots = widget.showOtherPilots
        ? _serverPilotLocations
              .where(
                (pilot) => pilot.isVisibleOnMap(
                  now: publicPilotNow,
                  ownLiveRoomId: ownLiveRoomId,
                  showOfflinePilots: widget.showOfflinePilots,
                ),
              )
              .toList(growable: false)
        : const <server_tracking.PublicPilotLocation>[];
    final otherPilotTrails = <Polyline>[
      for (final pilot in freshServerPilots)
        if (pilot.path.isNotEmpty)
          Polyline(
            points: [
              for (final point in pilot.path)
                _shift(
                  LatLng(point.latitude, point.longitude),
                  widget.tileSource,
                ),
            ],
            strokeWidth: 3.0 * widget.lineThickness,
            color: _publicPilotColor(
              pilot,
            ).withAlpha(pilotTrailAlpha(widget.pilotTrailOpacity)),
          ),
    ];
    final otherPilotMarkers = <Marker>[
      for (final pilot in freshXContestPilots)
        Marker(
          point: _shift(_xContestPilotPosition(pilot), widget.tileSource),
          width: LivePilotMapMarker.markerWidth,
          height: LivePilotMapMarker.markerHeight,
          alignment: LivePilotMapMarker.markerAlignment,
          child: LivePilotMapMarker(
            name: pilot.name,
            showName: widget.showPilotName,
            color: _pilotMapColor('xcontest', pilot.flightId),
            landed: pilot.landed,
            flightInfo: formatPilotFlightInfo(
              altitudeMeters: pilot.altitude.toDouble(),
              showAltitude: widget.showPilotAltitude,
              showSpeed: false,
            ),
            headingDegrees: pilot.headingDegrees,
            // The marker is already inside flutter_map's rotated layer, so the
            // camera rotation must not be applied a second time here.
            screenRotationDegrees: 0,
          ),
        ),
      for (final pilot in freshServerPilots)
        Marker(
          point: _shift(_serverPilotPosition(pilot), widget.tileSource),
          width: LivePilotMapMarker.markerWidth,
          height: LivePilotMapMarker.markerHeight,
          alignment: LivePilotMapMarker.markerAlignment,
          child: LivePilotMapMarker(
            name: pilot.pilotName,
            showName: widget.showPilotName,
            color: _publicPilotColor(pilot),
            landed: false,
            offline: !pilot.isOnline,
            avatarId: pilot.avatarId,
            profileImageUrl: pilot.profileImageUrl,
            flightInfo: formatPilotFlightInfo(
              altitudeMeters: pilot.altitudeMeters,
              groundSpeedMetersPerSecond: pilot.groundSpeedMetersPerSecond,
              showAltitude: widget.showPilotAltitude,
              showSpeed: widget.showPilotSpeed,
            ),
            headingDegrees: _publicPilotCourse(pilot, publicPilotNow),
            // See the note above: the layer rotation is applied by flutter_map.
            screenRotationDegrees: 0,
          ),
        ),
    ];
    final mapTask = widget.showTask ? _selectedMapTask : null;
    final localStore = CompetitionTaskStore.instance;
    final taskRoute = widget.showTask && wgs != null && mapTask != null
        ? localStore.liveRouteToGoal(wgs.latitude, wgs.longitude)
        : null;
    final nextTurnpointIndex = FlightState.instance.isFlying
        ? localStore.nextTurnpointIndex
        : null;
    final taskMarkers = widget.showTask
        ? _buildTaskMarkers(mapTask, nextTurnpointIndex)
        : const <Marker>[];

    return _SuppressPageSwipe(
      child: Stack(
        children: [
          Positioned.fill(
            child: FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: renderPos,
                initialZoom: widget.initialZoom,
                minZoom: 2,
                maxZoom: src.maxZoom,
                // "North up" is a promise: no two-finger twist may knock the
                // map off north (a slight accidental rotation used to leave the
                // north arrow pointing somewhere else). Track-up drives the
                // rotation itself, so gestures stay free there.
                interactionOptions: InteractionOptions(
                  flags: widget.trackUp
                      ? InteractiveFlag.all
                      : InteractiveFlag.all & ~InteractiveFlag.rotate,
                  cursorKeyboardRotationOptions: widget.trackUp
                      ? const CursorKeyboardRotationOptions()
                      : CursorKeyboardRotationOptions.disabled(),
                ),
                onTap: widget.onMapTap == null
                    ? null
                    : (tapPosition, point) =>
                          widget.onMapTap!(_unshift(point, widget.tileSource)),
                // Transparent when there is no basemap so the grid overlay
                // floats over the dashboard; otherwise keep flutter_map's
                // default opaque grey tile backdrop.
                backgroundColor: blankBasemap
                    ? Colors.transparent
                    : const Color(0xFFE0E0E0),
                onPositionChanged: (camera, hasGesture) {
                  if (hasGesture && _follow) {
                    setState(() => _follow = false);
                  }
                  // Keep the reset-north button + zoom readout in sync with the
                  // live camera. Rebuild only when values actually change to
                  // avoid per-frame setState churn while panning.
                  final rotChanged =
                      (camera.rotation - _rotationDeg).abs() > 0.01;
                  final zoomChanged = (camera.zoom - _zoom).abs() > 0.01;
                  if (rotChanged || zoomChanged) {
                    setState(() {
                      _rotationDeg = camera.rotation;
                      _zoom = camera.zoom;
                    });
                  }
                  _schedulePublicPilotRefresh();
                },
                onMapReady: () {
                  _ready = true;
                  // A map recreated while "North up" is selected must not
                  // inherit a rotation from the previous camera.
                  if (!widget.trackUp && _map.camera.rotation != 0) {
                    _map.rotate(0);
                    _rotationDeg = 0;
                  }
                  final pendingZoom = _pendingConfiguredZoom;
                  _pendingConfiguredZoom = null;
                  if (pendingZoom != null) _applyConfiguredZoom(pendingZoom);
                  final p = _lastWgs;
                  if (p != null) _maybeFollow(p);
                  _schedulePublicPilotRefresh(Duration.zero);
                },
              ),
              children: [
                _buildTileLayer(src),

                // "None" basemap: draw a dashed reference grid so the user
                // still has a sense of scale and orientation on the blank
                // transparent background. Skipped when an offline basemap is
                // active (it provides its own imagery).
                if (blankBasemap)
                  _DashedGridLayer(
                    color: theme.colorScheme.onSurface.withAlpha(90),
                    labelColor: theme.colorScheme.onSurfaceVariant,
                    distancePrecision: gridDistancePrecision,
                    labelBottom: widget.showScale ? 62 : 34,
                  ),

                // Airspace polygons (below track/markers so labels stay legible).
                // Covers both the OpenAir file and the pilot's editor library.
                ..._buildAirspaceLayers(),

                // Competition task: show its cylinders and turnpoint markers,
                // plus a single live-optimized route from the current position
                // through the remaining course. Small route dots mark its
                // optimized checkpoint touch points.
                if (widget.showTask && mapTask != null) ...[
                  CircleLayer(
                    circles: _buildTaskCircles(mapTask, nextTurnpointIndex),
                  ),
                  if (taskRoute != null) ...[
                    PolylineLayer(
                      polylines: _buildLiveRoutePolylines(taskRoute),
                    ),
                    MarkerLayer(markers: _buildRouteTouchMarkers(taskRoute)),
                  ],
                  if (taskMarkers.isNotEmpty) MarkerLayer(markers: taskMarkers),
                ],

                // Bearing (course) line projected ahead along the ground track.
                if (widget.showBearing && hasFix)
                  PolylineLayer(
                    polylines: [_buildBearingLine(renderPos, heading)],
                  ),

                if (connectionLines.isNotEmpty)
                  PolylineLayer(polylines: connectionLines),

                // Recorded flight path, drawn exactly like the prototype:
                // a cased vario-coloured line with the bubble trail on top.
                // Memoised, so unrelated rebuilds do not re-project the trail.
                ..._buildTrackLayers(),
                // Only the bubbles still growing in are rebuilt by the grow
                // timer; the rest of the trail stays cached.
                if (widget.showTrack &&
                    widget.thermalBubblesEnabled &&
                    widget.bubbleGrowSeconds > 0)
                  ValueListenableBuilder<int>(
                    valueListenable: _bubbleGrowTick,
                    builder: (context, _, _) => CircleLayer(
                      key: const ValueKey('map-track-growing-bubbles'),
                      circles: _buildGrowingBubbles(),
                    ),
                  ),
                if (otherPilotTrails.isNotEmpty)
                  PolylineLayer(polylines: otherPilotTrails),

                // XCTrack-style Thermal Assistant: estimated position ring +
                // climb-coloured core dots (current + N latest thermals).
                if (widget.thermalDetect)
                  CircleLayer(circles: _buildThermalCircles()),

                // Other public pilots (drawn under our own position marker).
                if (otherPilotMarkers.isNotEmpty)
                  MarkerLayer(markers: otherPilotMarkers),

                if (hasFix && widget.initialCenter == null)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: renderPos,
                        width: 40 * widget.pilotArrowCoef,
                        height: 40 * widget.pilotArrowCoef,
                        child: _HeadingMarker(
                          // Markers sit inside flutter_map's rotated layer, so
                          // the bearing is expressed in map space: the layer
                          // rotation already places it correctly on screen in
                          // both north-up and track-up mode.
                          heading: heading,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),

                if (pointMarkers.isNotEmpty) MarkerLayer(markers: pointMarkers),

                // Sun-position marker: a sun glyph placed along its azimuth
                // bearing from the aircraft, so the pilot can read where the
                // sun is relative to the terrain.
                if (widget.showSun && hasFix)
                  MarkerLayer(markers: _buildSunMarkers(wgs, renderPos)),

                // Ground-distance scale ruler (bottom-left), screen-fixed.
                if (widget.showScale)
                  _ScaleBarLayer(
                    color: theme.colorScheme.onSurface.withAlpha(200),
                    background: theme.colorScheme.surface.withAlpha(150),
                    distancePrecision: scaleDistancePrecision,
                  ),
              ],
            ),
          ),

          if (!hasFix && widget.showStatus)
            Positioned(
              left: 8,
              top: 8,
              child: _glassChip(
                theme,
                icon: Icons.gps_off,
                label: l10n.locationNoFix,
              ),
            ),

          // Top-left: HDG / ALT readout (only with a fix).
          if (hasFix && widget.showStatus)
            Positioned(
              left: 8,
              top: 8,
              child: _glassChip(
                theme,
                label:
                    '${l10n.mapHeading} ${_formatMapNumber(heading, headingPrecision, autoDecimals: 0)}°  ·  ${l10n.mapAltitude} ${_formatMapNumber(altMsl, altitudePrecision, autoDecimals: 0)}m',
                small: true,
              ),
            ),

          // Wind indicator (arrow pointing the way the wind blows *to*, plus
          // the speed it comes *from*). Sits under the HDG/ALT chip when that
          // is shown, otherwise at the top-left corner.
          if (widget.showWind && hasFix && _wind != null)
            Positioned(
              left: 8,
              top: (hasFix && widget.showStatus) ? 34 : 8,
              child: _WindIndicator(
                wind: _wind!,
                // On a rotated (track-up) map the arrow follows the camera
                // rotation so it still points at the true wind direction.
                mapRotationDeg: _rotationDeg,
                color: theme.colorScheme.onSurfaceVariant,
                background: theme.colorScheme.surface.withAlpha(180),
                speedPrecision: windSpeedPrecision,
              ),
            ),

          // Thermal assistant: what the assistant is doing right now - the
          // strong-lift latch, the zoom multiplier and the turn hint. Top
          // centre, so it never collides with the status or zoom chips.
          if (widget.thermalAssistEnabled &&
              (_thermalStrongLift ||
                  _thermalZoomProgress > 0.01 ||
                  _thermalHint != null))
            Positioned(
              top: 8,
              left: 0,
              right: 0,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_thermalStrongLift)
                      _thermalChip(
                        theme,
                        l10n.mapThermalStrongLift,
                        accent: const Color(0xFFE53935),
                      ),
                    if (_thermalZoomProgress > 0.01) ...[
                      if (_thermalStrongLift) const SizedBox(height: 4),
                      _thermalChip(
                        theme,
                        l10n.mapThermalZoom(
                          (1 + kThermalZoomLevels * _thermalZoomProgress)
                              .toStringAsFixed(2),
                        ),
                      ),
                    ],
                    if (_thermalHint != null) ...[
                      const SizedBox(height: 4),
                      _thermalChip(
                        theme,
                        _thermalHint == ThermalTurnHint.tighten
                            ? l10n.mapThermalTighten
                            : l10n.mapThermalFlatten,
                      ),
                    ],
                  ],
                ),
              ),
            ),

          // Bottom-center: vario colour-scale legend (feature 20 legend).
          // Requires the track layer to be enabled (the legend explains the
          // track's colours) and its own toggle; hidden by default.
          if (widget.showTrack && widget.showLegend)
            Positioned(
              left: 0,
              right: 0,
              bottom: 8,
              child: Center(
                child: _VarioLegend(
                  scale: _varioScale,
                  background: theme.colorScheme.surface.withAlpha(180),
                  textColor: theme.colorScheme.onSurfaceVariant,
                  colorMinPrecision: varioColorMinPrecision,
                  sinkPrecision: varioSinkPrecision,
                  liftPrecision: varioLiftPrecision,
                  colorMaxPrecision: varioColorMaxPrecision,
                ),
              ),
            ),

          // Top-right: zoom-level readout (feature 32) + attribution. Each has
          // its own toggle; the whole column is omitted when both are hidden.
          if (widget.showZoomLevel || widget.showAttribution)
            Positioned(
              right: 4,
              top: 4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (widget.showNorth) ...[
                    _NorthIndicator(
                      rotationDeg: _rotationDeg,
                      color: theme.colorScheme.onSurfaceVariant,
                      background: theme.colorScheme.surface.withAlpha(180),
                    ),
                    const SizedBox(height: 4),
                  ],
                  if (widget.showZoomLevel)
                    _glassChip(
                      theme,
                      label:
                          'Z ${_formatMapNumber(_zoom, zoomPrecision, autoDecimals: 1)}',
                      small: true,
                    ),
                  if (widget.showZoomLevel && widget.showAttribution)
                    const SizedBox(height: 4),
                  if (widget.showAttribution)
                    _glassChip(
                      theme,
                      label: _offlineActive
                          ? offlineFileName == null || offlineFileName.isEmpty
                                ? l10n.mapOfflineNoFilename
                                : l10n.mapOffline(offlineFileName)
                          : src.isNone
                          ? l10n.mapNoBasemap
                          : src.attribution,
                      small: true,
                    ),
                ],
              ),
            ),

          // Standalone North indicator when both zoom + attribution are hidden
          // (otherwise it lives in that top-right column above).
          if (widget.showNorth &&
              !(widget.showZoomLevel || widget.showAttribution))
            Positioned(
              right: 4,
              top: 4,
              child: _NorthIndicator(
                rotationDeg: _rotationDeg,
                color: theme.colorScheme.onSurfaceVariant,
                background: theme.colorScheme.surface.withAlpha(180),
              ),
            ),

          // Column of map affordances stacked in the bottom-right corner.
          // Only shown while the map widget is selected/active; otherwise the
          // map is a static readout with no operation buttons.
          if (widget.active)
            Positioned(
              right: 8,
              bottom: 8,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (_rotationDeg.abs() > 0.5) ...[
                    _CompassButton(
                      rotationDeg: _rotationDeg,
                      onTap: _resetNorth,
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (!_follow) ...[
                    _MapButton(
                      icon: Icons.my_location,
                      tooltip: l10n.mapRecenterTooltip,
                      onTap: () {
                        setState(() => _follow = true);
                        final p = _lastWgs;
                        if (p != null && _ready) {
                          _map.move(
                            _shift(p, widget.tileSource),
                            _map.camera.zoom,
                          );
                        }
                        // Resume a zoom ramp that was paused by the manual pan.
                        if (_thermalZoomBase != null) _startThermalZoomRamp();
                      },
                    ),
                    const SizedBox(height: 8),
                  ],
                  // Zoom in / out buttons (feature 15).
                  _MapButton(
                    icon: Icons.add,
                    tooltip: l10n.mapZoomInTooltip,
                    onTap: () => _zoomBy(1),
                  ),
                  const SizedBox(height: 8),
                  _MapButton(
                    icon: Icons.remove,
                    tooltip: l10n.mapZoomOutTooltip,
                    onTap: () => _zoomBy(-1),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// Builds a single tile layer that reads offline first and requests online
  /// only for tiles absent from the active `.mbtiles` file.
  Widget _buildTileLayer(MapTileSource src) {
    final useOffline = _offlineActive;
    if (src.isNone && !useOffline) return const SizedBox.shrink();

    // Keep flutter_map's package identity configured as a fallback. The shared
    // map-cache client applies the user's configured User-Agent immediately
    // before transport; platforms may still rewrite or reject custom headers.
    //
    // Retry / recovery: transient network errors (cell handoff, Wi-Fi drop,
    // captive portal) leave individual tiles in a permanent `loadError` state
    // in flutter_map's cache. The callback and reset stream evict failures and
    // re-request visible tiles after a short backoff.
    return TileLayer(
      key: ValueKey(
        '${src.id}-${useOffline ? 'offline-${OfflineTilesService.instance.activeFileName}-r${OfflineTilesService.instance.revision.value}' : 'online'}-r$_tileRetryGen',
      ),
      tileProvider: _tileProvider,
      urlTemplate: src.isNone ? null : src.urlTemplate,
      maxNativeZoom: useOffline ? 19 : src.maxZoom.round(),
      evictErrorTileStrategy: EvictErrorTileStrategy.notVisibleRespectMargin,
      keepBuffer: 3,
      panBuffer: 2,
      userAgentPackageName: 'com.beacon.parabeacon',
      errorTileCallback: _onTileLoadError,
      reset: _tileResetCtrl.stream,
    );
  }

  void _applyConfiguredZoom(double requestedZoom) {
    if (!_ready) {
      _pendingConfiguredZoom = requestedZoom;
      return;
    }
    final src = MapTileSources.byId(widget.tileSource);
    final next = requestedZoom.clamp(2.0, src.maxZoom).toDouble();
    if ((_map.camera.zoom - next).abs() > 0.01) {
      _map.move(_map.camera.center, next);
    } else if ((_zoom - next).abs() > 0.01) {
      setState(() => _zoom = next);
    }
  }

  /// Zooms in/out by [delta] levels, clamped to the source's range.
  void _zoomBy(double delta) {
    if (!_ready) return;
    final src = MapTileSources.byId(widget.tileSource);
    final next = (_map.camera.zoom + delta).clamp(2.0, src.maxZoom);
    _map.move(_map.camera.center, next);
    setState(() => _zoom = next);
  }

  /// Rotates the map back to north-up. No-op when the map isn't ready or is
  /// already aligned.
  void _resetNorth() => _snapToNorth();

  /// Forces the camera back to 0° rotation, which is what "North up" means.
  /// Safe to call before the map is ready: the camera is already unrotated.
  void _snapToNorth() {
    final cameraRotated = _ready && _map.camera.rotation != 0;
    if (_rotationDeg == 0 && !cameraRotated) return;
    if (_ready) _map.rotate(0);
    if (_rotationDeg != 0) setState(() => _rotationDeg = 0);
  }

  // ── Overlay builders ───────────────────────────────────────────────────────

  /// Memoised track layers. The signature covers everything the trail depends
  /// on, plus a coarse fade bucket, so a vario tick or an unrelated rebuild
  /// reuses the already built widgets instead of re-projecting thousands of
  /// points.
  List<Widget> _buildTrackLayers() {
    if (!widget.showTrack) {
      _trackLayerSignature = null;
      _trackLayerCache = const [];
      return const [];
    }
    final track = FlightRecorder.instance.currentTrack;
    final lastSampleTime = track == null || track.samples.isEmpty
        ? null
        : track.samples.last.time;
    final signature = (
      track?.localId,
      track?.samples.length ?? 0,
      lastSampleTime,
      widget.tracklogMinutes,
      widget.lineThickness,
      widget.tileSource,
      _offlineActive,
      Theme.of(context).brightness,
      widget.thermalAssistEnabled,
      widget.thermalBubblesEnabled,
      widget.bubbleGrowSeconds,
      // Fade is a slow function of age; a coarse bucket refreshes it without
      // reintroducing per-tick rebuilds.
      DateTime.now().millisecondsSinceEpoch ~/ 5000,
    );
    if (signature == _trackLayerSignature) return _trackLayerCache;

    _trackLayerSignature = signature;
    // Geometry is shared by the line and the bubbles: both are derived from
    // the same simplified, gap-split strokes, so they can never disagree.
    final samples = _trackSamples();
    final strokes = _simplifiedStrokes(samples);
    _trackLayerCache = [
      PolylineLayer(
        key: const ValueKey('map-track-polylines'),
        polylines: _buildTrackPolylines(samples, strokes),
      ),
      if (widget.thermalBubblesEnabled)
        CircleLayer(
          key: const ValueKey('map-track-bubbles'),
          circles: _buildTrackBubbles(samples, strokes),
        ),
    ];
    return _trackLayerCache;
  }

  /// The recorded track samples inside the "tracklog length" window.
  ///
  /// `tracklogMinutes == 0` keeps the whole flight; otherwise only the most
  /// recent N minutes are returned (one sample of lead-in kept so the path
  /// still reaches the window edge).
  List<FlightSample> _trackSamples() {
    final track = FlightRecorder.instance.currentTrack;
    final all = track?.samples ?? const <FlightSample>[];
    if (all.isEmpty || widget.tracklogMinutes <= 0) return all;
    final cutoff = DateTime.now().subtract(
      Duration(seconds: (widget.tracklogMinutes * 60).round()),
    );
    final start = _firstSampleAtOrAfter(all, cutoff);
    if (start <= 0) return all;
    return all.sublist(math.max(0, start - 1));
  }

  /// Index of the first sample at or after [cutoff]. Samples are time-ordered,
  /// so this is a binary search rather than a full scan.
  static int _firstSampleAtOrAfter(
    List<FlightSample> samples,
    DateTime cutoff,
  ) {
    var low = 0;
    var high = samples.length;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (samples[mid].time.isBefore(cutoff)) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }

  /// The on-screen trail as sample-index strokes: one list per unbroken piece
  /// of valid positions, in flight order.
  ///
  /// Selection is geometric (Douglas-Peucker on the local metre plane) instead
  /// of a fixed index stride. That matters on long recordings: an index stride
  /// spaces vertices by `samples / budget`, which after three hours is one
  /// vertex per ~9 s - longer than a thermal turn - so circles were drawn as
  /// chords and the bubble trail collapsed into a handful of dots. Simplifying
  /// by shape keeps a circling track round with far fewer vertices, spends
  /// almost nothing on straight glides, and leaves the newest
  /// [_trackDetailWindow] at full sample resolution.
  List<List<int>> _simplifiedStrokes(List<FlightSample> samples) {
    if (samples.length < 2) return const [];
    final strokes = _validStrokes(samples);
    if (strokes.isEmpty) return const [];

    // The detail window is anchored to the newest sample, not to the wall
    // clock, so a paused recording keeps its precise tail.
    final detailCutoff = samples.last.time.subtract(_trackDetailWindow);
    var tolerance = math.max(_trackSimplifyToleranceM, _trackToleranceHint);
    var result = const <List<int>>[];
    for (var attempt = 0; attempt < 12; attempt++) {
      result = [
        for (final stroke in strokes)
          _simplifyStroke(stroke, samples, detailCutoff, tolerance),
      ];
      final vertices = _vertexCount(result);
      if (vertices <= _maxTrackPoints) {
        // Keep the working tolerance for the next rebuild, but relax it again
        // once the trail has room to spare (a shorter flight, a trimmed one).
        _trackToleranceHint = vertices * 2 < _maxTrackPoints
            ? math.max(_trackSimplifyToleranceM, tolerance / 2)
            : tolerance;
        return result;
      }
      tolerance *= 2;
    }
    _trackToleranceHint = tolerance;
    return _trimToBudget(result, _maxTrackPoints);
  }

  /// Splits the trail into strokes of consecutive, trustworthy positions.
  ///
  /// A stroke ends at a sample without a GPS fix (the bubbles have always
  /// skipped those, the line used to draw through them - a manual start before
  /// the first fix therefore painted a line to latitude 0, longitude 0) and at
  /// a silence longer than [_trackBridgeGap] or a recorded data gap, so the
  /// path shows a break instead of a straight line across missing data.
  List<List<int>> _validStrokes(List<FlightSample> samples) {
    final track = FlightRecorder.instance.currentTrack;
    final strokes = <List<int>>[];
    var run = <int>[];
    for (var i = 0; i < samples.length; i++) {
      final sample = samples[i];
      if (sample.data.hasFix != true) {
        if (run.length >= 2) strokes.add(run);
        run = <int>[];
        continue;
      }
      if (run.isNotEmpty) {
        final previous = samples[run.last];
        final broken =
            sample.time.difference(previous.time) > _trackBridgeGap ||
            (track?.crossesDataGap(previous.time, sample.time) ?? false);
        if (broken) {
          if (run.length >= 2) strokes.add(run);
          run = <int>[];
        }
      }
      run.add(i);
    }
    if (run.length >= 2) strokes.add(run);
    return strokes;
  }

  /// Simplifies the part of [stroke] older than [detailCutoff] and keeps every
  /// sample recorded since, so the trail being flown is never thinned.
  ///
  /// The simplification runs per vario-colour span rather than over the whole
  /// stroke: Douglas-Peucker drops the first and last sample of a straight
  /// glide along with the glide's interior, which would steal the sink colour
  /// from the glides of a long flight. Splitting on the colour first keeps every
  /// colour boundary a real vertex, and only the vertices inside one colour are
  /// reduced.
  static List<int> _simplifyStroke(
    List<int> stroke,
    List<FlightSample> samples,
    DateTime detailCutoff,
    double tolerance,
  ) {
    if (stroke.length < 3) return stroke;
    var detail = stroke.length; // whole stroke is older than the window
    for (var k = 0; k < stroke.length; k++) {
      if (!samples[stroke[k]].time.isBefore(detailCutoff)) {
        detail = k;
        break;
      }
    }
    if (detail == 0) return stroke; // whole stroke inside the window
    var old = stroke.sublist(0, detail);
    if (old.length > _maxTrackSimplifyInput) {
      // Bound the simplifier's input on a multi-day recording; the kept tail
      // (the detail window) is untouched by this.
      final step = old.length / _maxTrackSimplifyInput;
      old = [
        for (var i = 0; i < _maxTrackSimplifyInput; i++)
          old[(i * step).floor()],
        old.last,
      ];
    }
    if (old.length < 3) return stroke;

    final kept = <int>[];
    var spanStart = 0;
    var spanColor = thermalPathColorFor(samples[old[0]].data.verticalSpeed);

    void flushSpan(int endExclusive) {
      final positions = _douglasPeucker(
        old.sublist(spanStart, endExclusive),
        samples,
        tolerance,
      );
      for (final position in positions) {
        final index = old[spanStart + position];
        if (kept.isEmpty || kept.last != index) kept.add(index);
      }
    }

    for (var k = 1; k < old.length; k++) {
      final color = thermalPathColorFor(samples[old[k]].data.verticalSpeed);
      if (color == spanColor) continue;
      flushSpan(k);
      spanStart = k;
      spanColor = color;
    }
    flushSpan(old.length);
    return [...kept, for (var k = detail; k < stroke.length; k++) stroke[k]];
  }

  /// Douglas-Peucker over the samples named by [indices] (metres plane),
  /// returning positions into [indices].
  static List<int> _douglasPeucker(
    List<int> indices,
    List<FlightSample> samples,
    double toleranceM,
  ) {
    final count = indices.length;
    if (count < 3) return [for (var i = 0; i < count; i++) i];
    final points = _metresOf(indices, samples);
    final keep = List<bool>.filled(count, false);
    keep[0] = true;
    keep[count - 1] = true;
    final toleranceSq = toleranceM * toleranceM;
    final stack = <List<int>>[
      [0, count - 1],
    ];
    while (stack.isNotEmpty) {
      final span = stack.removeLast();
      final first = span[0];
      final last = span[1];
      if (last - first < 2) continue;
      var worstSq = -1.0;
      var worst = -1;
      for (var i = first + 1; i < last; i++) {
        final distanceSq = _segmentDistanceSq(
          points[first],
          points[last],
          points[i],
        );
        if (distanceSq > worstSq) {
          worstSq = distanceSq;
          worst = i;
        }
      }
      if (worst < 0 || worstSq <= toleranceSq) continue;
      keep[worst] = true;
      stack
        ..add([first, worst])
        ..add([worst, last]);
    }
    return [
      for (var i = 0; i < count; i++)
        if (keep[i]) i,
    ];
  }

  /// Projects the samples named by [indices] onto a local metre plane, so
  /// tolerances are expressed in metres instead of degrees.
  static List<Offset> _metresOf(List<int> indices, List<FlightSample> samples) {
    const metresPerDegLat = 111320.0;
    final origin = samples[indices.first].data;
    final metresPerDegLon =
        metresPerDegLat * math.cos(origin.latitude * math.pi / 180.0).abs();
    final lonScale = metresPerDegLon < 1.0 ? 1.0 : metresPerDegLon;
    return [
      for (final index in indices)
        Offset(
          (samples[index].data.longitude - origin.longitude) * lonScale,
          (samples[index].data.latitude - origin.latitude) * metresPerDegLat,
        ),
    ];
  }

  /// Squared distance from [point] to the segment [a]-[b].
  static double _segmentDistanceSq(Offset a, Offset b, Offset point) {
    final dx = b.dx - a.dx;
    final dy = b.dy - a.dy;
    final lengthSq = dx * dx + dy * dy;
    if (lengthSq <= 1e-9) {
      final px = point.dx - a.dx;
      final py = point.dy - a.dy;
      return px * px + py * py;
    }
    final t = (((point.dx - a.dx) * dx + (point.dy - a.dy) * dy) / lengthSq)
        .clamp(0.0, 1.0);
    final cx = a.dx + dx * t - point.dx;
    final cy = a.dy + dy * t - point.dy;
    return cx * cx + cy * cy;
  }

  static int _vertexCount(List<List<int>> strokes) {
    var total = 0;
    for (final stroke in strokes) {
      total += stroke.length;
    }
    return total;
  }

  /// Last resort when even the coarsest tolerance cannot fit the budget (a
  /// very dense feed inside the detail window): drop whole old strokes from the
  /// take-off end, never from the newest one.
  static List<List<int>> _trimToBudget(List<List<int>> strokes, int budget) {
    final kept = <List<int>>[];
    var remaining = budget;
    for (var i = strokes.length - 1; i >= 0; i--) {
      if (remaining < 2) break;
      final stroke = strokes[i];
      if (stroke.length >= remaining) {
        kept.add(stroke.sublist(stroke.length - remaining));
        remaining = 0;
        break;
      }
      kept.add(stroke);
      remaining -= stroke.length;
    }
    return kept.reversed.toList();
  }

  /// Builds the recorded flight path line exactly like the prototype: a dark
  /// casing stroke under a vario-coloured stroke, per segment, with round caps.
  ///
  /// Widths follow the prototype's two states: 5.2 px casing over a 3.2 px line
  /// while the thermal assistant is on, 4.2/2.6 when it is off. Both scale with
  /// the "thickness of lines" setting. Adjacent segments of the same colour are
  /// merged into runs to keep the layer element count low.
  ///
  /// Like the bubbles, the line fades with age: a segment recorded now is fully
  /// opaque and it reaches [kBubbleFloorOpacity] after [kBubbleFadeSpan], so
  /// the recent minute of flight stands out and older track recedes.
  ///
  /// The vertices come from [_simplifiedStrokes], which keeps the current
  /// thermal's shape at full resolution however long the flight has been and
  /// never connects two strokes across a missing fix.
  List<Polyline> _buildTrackPolylines(
    List<FlightSample> samples,
    List<List<int>> strokes,
  ) {
    if (samples.length < 2 || strokes.isEmpty) return const [];

    LatLng at(int i) {
      final d = samples[i].data;
      return _shift(LatLng(d.latitude, d.longitude), widget.tileSource);
    }

    double vario(int i) => samples[i].data.verticalSpeed;

    final assistantOn = widget.thermalAssistEnabled;
    final strokeWidth = (assistantOn ? 3.2 : 2.6) * widget.lineThickness;
    final casingWidth = (assistantOn ? 5.2 : 4.2) * widget.lineThickness;
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Casing tint: a slightly translucent dark rim that also fades with age.
    final casingBase = dark ? const Color(0xFF020617) : const Color(0xFF1E293B);
    final casingAlpha = dark ? 0.85 : 0.72;

    final now = DateTime.now();
    double opacityAt(int i) {
      final sample = samples[i];
      final age = now.difference(sample.time).inMilliseconds / 1000.0;
      return thermalBubbleOpacity(age);
    }

    // Quantise the fade into a dozen buckets so a long track does not turn
    // into one polyline per sample; runs still split on every colour change.
    const fadeSteps = 12;
    int fadeStepAt(int i) => ((1.0 - opacityAt(i)) * fadeSteps).round();

    final casing = <Polyline>[];
    final lines = <Polyline>[];

    for (final stroke in strokes) {
      if (stroke.length < 2) continue;
      // `stroke` holds sample indices; runs are built over its positions so a
      // break between strokes stays a break on screen.
      var runStart = 0;
      var runColor = thermalPathColorFor(vario(stroke[0]));
      var runStep = fadeStepAt(stroke[0]);
      var runOpacity = opacityAt(stroke[0]);

      void flush(int endExclusive) {
        if (endExclusive - runStart < 2) return;
        final points = [
          for (var i = runStart; i < endExclusive; i++) at(stroke[i]),
        ];
        casing.add(
          Polyline(
            points: points,
            strokeWidth: casingWidth,
            color: casingBase.withValues(alpha: casingAlpha * runOpacity),
            strokeCap: StrokeCap.round,
            strokeJoin: StrokeJoin.round,
          ),
        );
        lines.add(
          Polyline(
            points: points,
            strokeWidth: strokeWidth,
            color: runColor.withValues(alpha: runOpacity),
            strokeCap: StrokeCap.round,
            strokeJoin: StrokeJoin.round,
          ),
        );
      }

      for (var i = 1; i < stroke.length; i++) {
        final color = thermalPathColorFor(vario(stroke[i]));
        final step = fadeStepAt(stroke[i]);
        if (color != runColor || step != runStep) {
          flush(i);
          runStart = i - 1; // share the endpoint for visual continuity
          runColor = color;
          runStep = step;
          runOpacity = opacityAt(stroke[runStart]);
        }
      }
      flush(stroke.length);
    }
    // All casings first so every rim sits under every coloured stroke.
    return [...casing, ...lines];
  }

  /// Builds the bubble trail along the recorded path, with the prototype's
  /// geometry and colours.
  ///
  /// Every sampled position becomes a circle sized by its climb rate (2.6-16.4
  /// px, linear in between) and tinted with the prototype's see-you ramp. The
  /// trail keeps growing for as long as the flight is recorded: bubbles never
  /// drift with the wind - they stay exactly on the path - and only fade with
  /// age down to [kBubbleFloorOpacity] (20 %) over [kBubbleFadeSpan] (one
  /// minute).
  ///
  /// Each bubble also grows in: it starts as a transparent point when its
  /// sample is recorded and expands at a constant rate while fading up to full
  /// opacity, reaching both its own size and 100 % opacity together - which for
  /// the strongest climb (vario peaking at [kBubbleGrowPeakVarioMps]) happens
  /// within [MapControl.bubbleGrowSeconds]. From then on its diameter is fixed -
  /// it only fades with age, never resizes.
  ///
  /// Each bubble is a dark rim disc with the coloured disc drawn on top, rather
  /// than a `borderStrokeWidth`: flutter_map paints a faded circle's border
  /// *under* its fill, which hides the inner half of the stroke, so a stroked
  /// border nearly vanishes on the translucent trail.
  ///
  /// Bubbles sit on the same vertices as the line, so they are spaced along the
  /// path (dense while circling, sparse on a glide) instead of by sample index.
  /// Only trail older than [_trackDetailWindow] is thinned to the budget, which
  /// keeps the thermal being worked readable on a long flight.
  List<CircleMarker> _buildTrackBubbles(
    List<FlightSample> samples,
    List<List<int>> strokes,
  ) {
    final all = FlightRecorder.instance.currentTrack?.samples;
    if (samples.isEmpty) {
      _trailGrowingStart = 0;
      return const [];
    }

    final now = DateTime.now();
    final dark = Theme.of(context).brightness == Brightness.dark;
    final rim = dark ? const Color(0xFF020617) : const Color(0xFF1E293B);

    // Bubbles still inside their grow-in window are drawn by the live growth
    // overlay so they can animate without rebuilding the whole trail. Only the
    // newest [_maxGrowingBubbles] are excluded; any older ones are already
    // almost fully grown and stay in the cached trail.
    final end = _growingStartIndex(samples, now);
    // Stored against the full sample list, because the overlay reads that one:
    // `_trackSamples()` may have trimmed the head of the flight.
    _trailGrowingStart = (all?.length ?? samples.length) - samples.length + end;
    if (end == 0) return const [];

    final vertices = <int>[
      for (final stroke in strokes)
        for (final i in stroke)
          if (i < end) i,
    ];
    if (vertices.isEmpty) return const [];

    // Never thin the detail window to nothing: the flight being flown must not
    // lose bubbles just because the recording is long. It keeps up to half the
    // budget (a feed denser than 1 Hz is thinned within the window instead),
    // and the older, faded trail shares whatever is left.
    final detailCutoff = samples.last.time.subtract(_trackDetailWindow);
    var older = 0;
    while (older < vertices.length &&
        samples[vertices[older]].time.isBefore(detailCutoff)) {
      older++;
    }
    final recent = vertices.length - older;
    final recentCap = _maxTrackBubbles ~/ 2;
    final recentStride = recent <= recentCap ? 1 : (recent / recentCap).ceil();
    final olderBudget = math.max(
      1,
      _maxTrackBubbles - (recent / recentStride).ceil(),
    );
    final olderStride = older <= olderBudget ? 1 : (older / olderBudget).ceil();

    final rims = <CircleMarker>[];
    final bubbles = <CircleMarker>[];
    for (var k = 0; k < vertices.length; k++) {
      if (k < older) {
        if (k % olderStride != 0) continue;
      } else if ((k - older) % recentStride != 0) {
        continue;
      }
      _addBubbleMarkers(rims, bubbles, samples[vertices[k]], now, rim);
    }

    // Rims are listed first. flutter_map groups circles by colour and draws
    // those groups in first-seen order, so every rim is painted before any
    // coloured disc and none of them is buried under its own bubble.
    return [...rims, ...bubbles];
  }

  /// Bubbles the cached trail does not contain yet. Rebuilt on the grow timer's
  /// [ValueNotifier] so only these few markers repaint, not the whole trail.
  ///
  /// The range comes from [_trailGrowingStart] rather than from a fresh age
  /// test on purpose: the overlay then draws exactly what the trail left out.
  /// Judging each layer by its own clock left a frame - sometimes two - where a
  /// bubble that had just left the grow window was already gone from the
  /// overlay but not yet in the cached trail, which showed up as a flicker.
  List<CircleMarker> _buildGrowingBubbles() {
    if (widget.bubbleGrowSeconds <= 0) return const [];
    final track = FlightRecorder.instance.currentTrack;
    if (track == null || track.samples.isEmpty) return const [];
    final samples = track.samples;
    final start = _trailGrowingStart.clamp(0, samples.length);
    if (start >= samples.length) return const [];

    final now = DateTime.now();
    final dark = Theme.of(context).brightness == Brightness.dark;
    final rim = dark ? const Color(0xFF020617) : const Color(0xFF1E293B);
    final rims = <CircleMarker>[];
    final bubbles = <CircleMarker>[];
    for (var i = start; i < samples.length; i++) {
      _addBubbleMarkers(rims, bubbles, samples[i], now, rim);
    }
    return [...rims, ...bubbles];
  }

  bool _isBubbleGrowing(FlightSample sample, DateTime now) {
    if (widget.bubbleGrowSeconds <= 0) return false;
    final ageSeconds = now.difference(sample.time).inMilliseconds / 1000.0;
    return ageSeconds >= 0 && ageSeconds < widget.bubbleGrowSeconds;
  }

  /// Index of the oldest sample still inside the grow-in window. The cached
  /// trail omits `[start, samples.length)` and the grow overlay redraws that
  /// same range until the next trail build; [start] equals `samples.length`
  /// when no bubble is growing.
  int _growingStartIndex(List<FlightSample> samples, DateTime now) {
    var start = samples.length;
    var growing = 0;
    while (start > 0 && growing < _maxGrowingBubbles) {
      if (!_isBubbleGrowing(samples[start - 1], now)) break;
      start--;
      growing++;
    }
    return start;
  }

  /// Appends the rim + coloured disc for one bubble. Shared by the cached
  /// trail and the live growth overlay so both stay visually identical.
  void _addBubbleMarkers(
    List<CircleMarker> rims,
    List<CircleMarker> bubbles,
    FlightSample sample,
    DateTime now,
    Color rim,
  ) {
    final data = sample.data;
    if (data.hasFix != true) return;
    final ageSeconds = now.difference(sample.time).inMilliseconds / 1000.0;
    final vario = data.verticalSpeed;
    final point = _shift(
      LatLng(data.latitude, data.longitude),
      widget.tileSource,
    );
    // Pixels, not metres: the bubbles keep their on-screen size (2.6 px of
    // sink up to 16.4 px of strong lift) at any zoom.
    final targetRadius = thermalBubbleRadiusPx(vario);
    // A fresh sample grows in from nothing; older ones are already at their
    // target radius and never change again.
    final radius = thermalBubbleGrowthRadiusPx(
      targetRadius,
      ageSeconds,
      durationSeconds: widget.bubbleGrowSeconds,
    );
    if (radius <= 0) return;
    // The grow-in also fades the disc in: fully transparent at birth, fully
    // opaque once it is fully grown, then only the age fade applies.
    final opacity =
        thermalBubbleOpacity(ageSeconds) *
        thermalBubbleGrowFraction(
          targetRadius,
          ageSeconds,
          durationSeconds: widget.bubbleGrowSeconds,
        );
    // How much of the rim stays visible around the coloured disc.
    const rimWidth = 0.75;
    rims.add(
      CircleMarker(
        point: point,
        radius: radius + rimWidth,
        color: rim.withValues(alpha: opacity),
      ),
    );
    bubbles.add(
      CircleMarker(
        point: point,
        radius: radius,
        color: thermalPathColorFor(vario).withValues(alpha: opacity),
      ),
    );
  }

  /// Builds a bearing (course) line extending ahead of the aircraft along its
  /// current ground track, so the pilot can see where the current heading
  /// leads. Length scales inversely with zoom so it stays a sensible on-screen
  /// size.
  Polyline _buildBearingLine(LatLng from, double headingDeg) {
    // Ground distance for the line: longer when zoomed out, shorter zoomed in.
    final meters = (2000.0 * math.pow(2, 15 - _zoom)).clamp(150.0, 20000.0);
    const mPerDegLat = 111320.0;
    final mPerDegLon =
        mPerDegLat * math.cos(from.latitude * math.pi / 180.0).abs();
    final rad = headingDeg * math.pi / 180.0;
    // In tile space we've already GCJ-shifted `from`; project the endpoint in
    // the same (shifted) frame so the line stays anchored to the marker.
    final dLat = (meters * math.cos(rad)) / mPerDegLat;
    final dLon =
        (meters * math.sin(rad)) / (mPerDegLon < 1e-6 ? 1e-6 : mPerDegLon);
    final to = LatLng(from.latitude + dLat, from.longitude + dLon);
    return Polyline(
      points: [from, to],
      strokeWidth: 2.5 * widget.lineThickness,
      color: const Color(0xFF2196F3),
    );
  }

  /// Builds a straight line from the current position [to] back to the
  /// take-off point of the in-progress flight, or null when there is no
  /// take-off reference yet (no recording, or no fixed sample recorded).
  ///
  /// The take-off point is the first recorded sample that carries a GPS fix.
  /// Its coordinates are GCJ-shifted the same way as the live position so the
  /// line stays anchored to the tiles on AMap sources.
  Polyline? _buildTakeoffLine(LatLng to, Color lineColor) {
    final track = FlightRecorder.instance.currentTrack;
    final samples = track?.samples ?? const [];
    if (samples.isEmpty) return null;

    dynamic takeoff;
    for (final s in samples) {
      if (s.data.hasFix == true) {
        takeoff = s;
        break;
      }
    }
    // Fall back to the very first sample if none is flagged as fixed.
    takeoff ??= samples.first;

    final d = takeoff.data;
    final from = _shift(
      LatLng(d.latitude as double, d.longitude as double),
      widget.tileSource,
    );
    return Polyline(
      points: [from, to],
      strokeWidth: 2.0 * widget.lineThickness,
      color: lineColor.withAlpha(255),
      pattern: StrokePattern.dashed(segments: const [8, 6]),
    );
  }

  Polyline _buildConnectionLine(LatLng from, LatLng to, Color color) =>
      Polyline(
        points: [from, to],
        strokeWidth: 2.0 * widget.lineThickness,
        color: color.withAlpha(255),
        pattern: StrokePattern.dashed(segments: const [8, 6]),
      );

  /// XCTrack's climb→colour ramp (`theme.a.H`): grey (sink) → green (weak
  /// lift) → yellow (~1–2 m/s) → red (strong lift). [fade] ∈ [0,1] drives the
  /// alpha exactly as XCTrack fades aged markers (0 = newest/opaque,
  /// 1 = oldest → alpha 55).
  Color _xcThermalColor(double climbMps, double fade) =>
      thermalColorFor(climbMps, fade);

  /// XCTrack's thermal-core marker (`theme.a.Z`): three stacked, screen-sized
  /// circles — a black r=8 outline, a white r=6 halo, and a centre dot r=4
  /// coloured by the core's climb strength ([_xcThermalColor]). Pixel-sized so
  /// the marker stays constant on screen regardless of zoom.
  List<CircleMarker> _buildCoreDot(LatLng pos, double climbMps, double fade) {
    final f = fade.clamp(0.0, 1.0);
    final outlineAlpha = (255 - f * 200).clamp(0.0, 255.0).round();
    return [
      CircleMarker(
        point: pos,
        radius: 8,
        color: Color.fromARGB(outlineAlpha, 0, 0, 0),
      ),
      CircleMarker(
        point: pos,
        radius: 6,
        color: Color.fromARGB(outlineAlpha, 255, 255, 255),
      ),
      CircleMarker(point: pos, radius: 4, color: _xcThermalColor(climbMps, f)),
    ];
  }

  // ── Competition task overlay ───────────────────────────────────────────
  static const Color _taskRouteColor = Color(0xFFFF6D00);

  /// Translucent cylinders for every turnpoint, tinted by role.
  List<CircleMarker> _buildTaskCircles(CompetitionTask task, int? nextIndex) {
    final out = <CircleMarker>[];
    for (var i = 0; i < task.turnpoints.length; i++) {
      final tp = task.turnpoints[i];
      final isNext = i == nextIndex;
      // The next turnpoint's cylinder is drawn brighter and thicker so the
      // active leg target reads at a glance.
      final color = isNext
          ? _TaskPointMarker._nextAccent
          : _taskRoleColor(tp.role);
      out.add(
        CircleMarker(
          point: _shift(LatLng(tp.latitude, tp.longitude), widget.tileSource),
          radius: tp.radiusMeters,
          useRadiusInMeter: true,
          color: color.withAlpha(isNext ? 52 : 28),
          borderColor: color.withAlpha(isNext ? 255 : 220),
          borderStrokeWidth: (isNext ? 3.0 : 2.0) * widget.lineThickness,
        ),
      );
    }
    return out;
  }

  /// The single real-time shortest route from the current position through
  /// the remaining turnpoints to the finish. Returns an empty list when there
  /// is no task or it is complete.
  List<Polyline> _buildLiveRoutePolylines(List<(double, double)>? route) {
    if (route == null || route.length < 2) return const [];

    return [
      Polyline(
        points: [
          for (final point in route)
            _shift(LatLng(point.$1, point.$2), widget.tileSource),
        ],
        strokeWidth: 3.0 * widget.lineThickness,
        color: _taskRouteColor.withAlpha(235),
        pattern: StrokePattern.dashed(segments: const [12, 8]),
      ),
    ];
  }

  /// Small dots at the optimized route's touch point on each remaining
  /// turnpoint cylinder. The first route coordinate is the aircraft position.
  List<Marker> _buildRouteTouchMarkers(List<(double, double)>? route) {
    if (route == null || route.length < 2) return const [];
    return [
      for (final point in route.skip(1))
        Marker(
          point: _shift(LatLng(point.$1, point.$2), widget.tileSource),
          width: 12,
          height: 12,
          alignment: Alignment.center,
          child: Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: _taskRouteColor,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: const [
                BoxShadow(color: Colors.black54, blurRadius: 2),
              ],
            ),
          ),
        ),
    ];
  }

  /// Numbered labels at every turnpoint centre.
  List<Marker> _buildTaskMarkers(CompetitionTask? task, int? nextIndex) {
    if (task == null) return const [];
    final markers = <Marker>[];
    for (var i = 0; i < task.turnpoints.length; i++) {
      final tp = task.turnpoints[i];
      final highlighted = i == nextIndex;
      // The next turnpoint gets a larger footprint so its glow ring has room.
      final size = highlighted ? 46.0 : 30.0;
      markers.add(
        Marker(
          point: _shift(LatLng(tp.latitude, tp.longitude), widget.tileSource),
          width: size,
          height: size,
          child: _TaskPointMarker(
            label: '${i + 1}',
            color: _taskRoleColor(tp.role),
            highlighted: highlighted,
          ),
        ),
      );
    }
    return markers;
  }

  Color _taskRoleColor(TurnpointRole role) {
    switch (role) {
      case TurnpointRole.takeoff:
        return const Color(0xFF43A047);
      case TurnpointRole.sss:
        return const Color(0xFF1E88E5);
      case TurnpointRole.ess:
        return const Color(0xFFF4511E);
      case TurnpointRole.turnpoint:
        return const Color(0xFF6A1B9A);
    }
  }

  /// Builds the whole XCTrack-style Thermal Assistant overlay as one ordered
  /// list of circles: faded core dots for the N most-recent worked thermals
  /// (bottom), then the current core's estimated blue position ring, then the
  /// current core dot on top.
  List<CircleMarker> _buildThermalCircles() {
    final out = <CircleMarker>[];

    // Previously-worked cores ("Show N latest thermals"): older = more faded.
    if (widget.latestThermals > 0) {
      final history = _thermalDetector.history;
      final take = history.length > widget.latestThermals
          ? widget.latestThermals
          : history.length;
      final start = history.length - take;
      for (int i = start; i < history.length; i++) {
        final t = history[i];
        final age = take <= 0 ? 1.0 : (i - start) / take; // 0 oldest..~1 newest
        final fade = (1.0 - age).clamp(0.0, 0.7);
        final drifted = _applyWindDrift(t.centerLat, t.centerLon);
        out.addAll(
          _buildCoreDot(
            _shift(LatLng(drifted[0], drifted[1]), widget.tileSource),
            t.avgClimbMps,
            fade,
          ),
        );
      }
    }

    // Current core: XCTrack's estimated-position ring (semi-transparent blue,
    // `theme.a.Y` → argb(224,64,64,160)) then an opaque core dot on top.
    final cur = _thermal;
    if (cur != null) {
      out.add(_buildThermalCircle(cur));
      final drifted = _applyWindDrift(cur.centerLat, cur.centerLon);
      out.addAll(
        _buildCoreDot(
          _shift(LatLng(drifted[0], drifted[1]), widget.tileSource),
          cur.avgClimbMps,
          0.0,
        ),
      );
    }
    return out;
  }

  /// XCTrack's estimated thermal-position ring (`theme.a.Y`): a stroked,
  /// semi-transparent blue circle around the current core, no fill.
  CircleMarker _buildThermalCircle(ThermalHint t) {
    final drifted = _applyWindDrift(t.centerLat, t.centerLon);
    final pos = _shift(LatLng(drifted[0], drifted[1]), widget.tileSource);
    return CircleMarker(
      point: pos,
      radius: t.radiusM,
      useRadiusInMeter: true,
      color: const Color(0x00000000), // no fill
      borderColor: const Color(0xE04040A0), // argb(224, 64, 64, 160) bluish
      borderStrokeWidth: 2,
    );
  }

  /// Applies wind-drift compensation to a thermal core position according to
  /// [MapControl.windAlgorithm] and the current [_wind] estimate.
  ///
  /// A thermal drifts downwind as it rises, so the lift a climbing pilot is
  /// actually working sits slightly *upwind* of the raw circling centroid.
  /// Shifting the drawn core upwind keeps the ring centred on the useful lift.
  /// Returns `[lat, lon]`.
  List<double> _applyWindDrift(double lat, double lon) {
    final w = _wind;
    if (w == null || widget.windAlgorithm == 'none' || w.speedMps < 0.5) {
      return [lat, lon];
    }
    // Shift distance: a few seconds of wind travel. Particle-drift uses a
    // longer horizon than classic, matching XCTrack's stronger correction.
    final seconds = widget.windAlgorithm == 'particle' ? 12.0 : 6.0;
    final shiftM = w.speedMps * seconds;
    // Move upwind: the wind comes *from* `fromDirectionDeg`, so upwind is
    // towards that bearing.
    final rad = w.fromDirectionDeg * math.pi / 180.0;
    const mPerDegLat = 111320.0;
    final mPerDegLon = mPerDegLat * math.cos(lat * math.pi / 180.0).abs();
    final dLat = (shiftM * math.cos(rad)) / mPerDegLat;
    final dLon =
        (shiftM * math.sin(rad)) / (mPerDegLon < 1e-6 ? 1e-6 : mPerDegLon);
    return [lat + dLat, lon + dLon];
  }

  /// Builds the sun-position marker(s): a sun glyph placed a fixed on-screen
  /// distance from the aircraft along the sun's azimuth. Hidden when the sun
  /// is below the horizon.
  List<Marker> _buildSunMarkers(LatLng wgs, LatLng renderPos) {
    final sun = SolarCalculator.at(wgs.latitude, wgs.longitude);
    if (!sun.isUp) return const [];
    // Place the glyph a distance ahead along the azimuth that scales with
    // zoom, so it stays a comfortable distance from the pilot marker.
    final meters = (600.0 * math.pow(2, 15 - _zoom)).clamp(80.0, 8000.0);
    const mPerDegLat = 111320.0;
    final mPerDegLon =
        mPerDegLat * math.cos(renderPos.latitude * math.pi / 180.0).abs();
    final rad = sun.azimuthDeg * math.pi / 180.0;
    final dLat = (meters * math.cos(rad)) / mPerDegLat;
    final dLon =
        (meters * math.sin(rad)) / (mPerDegLon < 1e-6 ? 1e-6 : mPerDegLon);
    final sunPos = LatLng(
      renderPos.latitude + dLat,
      renderPos.longitude + dLon,
    );
    return [
      Marker(
        point: sunPos,
        width: 34,
        height: 34,
        child: _SunMarker(elevationDeg: sun.elevationDeg),
      ),
    ];
  }

  /// Airspace overlays: OpenAir polygons plus the pilot's editor library
  /// (polygons and circles). Hidden entirely when the control's
  /// "Show airspace" toggle is off.
  ///
  /// The built layers are memoised on a cheap signature so unrelated rebuilds
  /// (vario ticks, peer pilots, timers) do not rebuild thousands of polygons.
  List<Widget> _buildAirspaceLayers() {
    if (!widget.showAirspace) {
      _airspaceLayerSignature = null;
      _airspaceLayerCache = const [];
      return const [];
    }
    final store = AirspaceStore.instance;
    final editor = AirspaceEditorStore.instance;
    final alert = AirspaceAlertStore.instance.state;
    final signature = (
      store.revision,
      store.positionToken,
      editor.revision,
      widget.airspaceCount,
      widget.tileSource,
      _offlineActive,
      // A new proximity list means new boundary colours; the record compares
      // lists by identity, so this invalidates exactly when it should.
      _airspaceProximity,
      // AirspaceAlertState implements == on a rounded signature, so this only
      // invalidates when the highlighted volume or tier actually changes.
      alert,
    );
    if (signature == _airspaceLayerSignature) return _airspaceLayerCache;

    final selection = _selectAirspacesToDraw();
    final shift = (point) => _shift(point, widget.tileSource);
    final circles = buildEditorAirspaceCircles(
      entries: selection.editor,
      shift: shift,
    );
    _airspaceLayerSignature = signature;
    _airspaceLayerCache = [
      PolygonLayer(polygons: _buildAirspacePolygons(selection)),
      if (circles.isNotEmpty) CircleLayer(circles: circles),
      ..._buildAirspaceAlertLayers(alert, shift),
    ];
    return _airspaceLayerCache;
  }

  /// Draws the volume that is currently triggering an airspace alert on top of
  /// the regular airspace layer: amber while approaching, orange when entry is
  /// imminent, solid red once the aircraft is inside the band.
  List<Widget> _buildAirspaceAlertLayers(
    AirspaceAlertState alert,
    LatLng Function(LatLng point) shift,
  ) {
    final zone = alert.zone;
    if (zone == null || !alert.tier.isAlert) return const [];
    final polygons = buildAirspaceAlertPolygons(
      zone: zone,
      tier: alert.tier,
      shift: shift,
    );
    final circles = buildAirspaceAlertCircles(
      zone: zone,
      tier: alert.tier,
      shift: shift,
    );
    return [
      if (polygons.isNotEmpty) PolygonLayer(polygons: polygons),
      if (circles.isNotEmpty) CircleLayer(circles: circles),
    ];
  }

  /// Picks the bounded set of volumes the map actually draws.
  ///
  /// The *nearest N* volumes of each source are selected (N ==
  /// [MapControl.airspaceCount]): a huge OpenAir file or a whole national
  /// dataset imported into the editor library therefore costs at most `2 × N`
  /// polygons per frame instead of one per stored volume. A small hand-drawn
  /// library is always drawn in full, so a freshly created airspace shows up on
  /// the map without the pilot having to fly near it.
  ({List<Airspace> openAir, List<AirspaceEntry> editor})
  _selectAirspacesToDraw() {
    final count = widget.airspaceCount;
    if (count <= 0) return (openAir: const [], editor: const []);
    final wgs = _lastWgs;
    final editorStore = AirspaceEditorStore.instance;
    final editorTotal = editorStore.activeCount;
    final editorBudget = editorTotal <= count ? editorTotal : count;
    final selectedEditor = editorBudget <= 0
        ? const <AirspaceEntry>[]
        : editorStore.nearestActive(
            editorBudget,
            lat: wgs?.latitude,
            lon: wgs?.longitude,
          );
    return (
      openAir: AirspaceStore.instance.nearest(count),
      editor: selectedEditor,
    );
  }

  /// Builds altitude-aware airspace polygons (feature 19).
  ///
  /// Plots the selection produced by [_selectAirspacesToDraw] rather than an
  /// arbitrary slice of the data, so the volumes the pilot is approaching are
  /// always drawn even when the dataset is large.
  List<Polygon> _buildAirspacePolygons(
    ({List<Airspace> openAir, List<AirspaceEntry> editor}) selection,
  ) {
    final proximity = _proximityByAirspace();
    final out = <Polygon>[];
    for (final a in selection.openAir) {
      if (a.polygon.length < 3) continue;
      final color = _airspaceColor(a, proximity);
      out.add(
        Polygon(
          points: a.polygon
              .map((pt) => _shift(LatLng(pt[0], pt[1]), widget.tileSource))
              .toList(growable: false),
          borderColor: color,
          borderStrokeWidth: a.severity == AirspaceSeverity.high ? 2 : 1,
          color: color.withAlpha(20),
        ),
      );
    }
    out.addAll(
      buildEditorAirspacePolygons(
        entries: selection.editor,
        shift: (point) => _shift(point, widget.tileSource),
      ),
    );
    return out;
  }

  /// Proximity lookup keyed by airspace identity, rebuilt only when a new
  /// proximity list arrives. [Airspace] does not override equality, so the map
  /// keys on object identity — exactly the match the previous linear scan did.
  Map<Airspace, AirspaceProximity> _proximityByAirspace() {
    if (identical(_airspaceProximity, _airspaceProximityCacheKey)) {
      return _airspaceProximityIndex;
    }
    _airspaceProximityCacheKey = _airspaceProximity;
    _airspaceProximityIndex = {
      for (final proximity in _airspaceProximity) proximity.airspace: proximity,
    };
    return _airspaceProximityIndex;
  }

  /// Picks a boundary colour by proximity: inside = red, near = orange,
  /// else grey (bolder for high-severity classes).
  Color _airspaceColor(Airspace a, Map<Airspace, AirspaceProximity> proximity) {
    final pr = proximity[a];
    if (pr == null) {
      return a.severity == AirspaceSeverity.high
          ? const Color(0xFF9E9E9E)
          : const Color(0x889E9E9E);
    }
    if (pr.inside) return const Color(0xFFFF3B30); // red: penetrating
    if (pr.horizontalM < 1000 || pr.verticalM < 200) {
      return const Color(0xFFFF9800); // orange: about to enter
    }
    return a.severity == AirspaceSeverity.high
        ? const Color(0xFF9E9E9E)
        : const Color(0x889E9E9E);
  }

  Widget _glassChip(
    ThemeData theme, {
    IconData? icon,
    required String label,
    bool small = false,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: small ? 6 : 8, vertical: 3),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withAlpha(180),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style:
                (small
                        ? theme.textTheme.labelSmall
                        : theme.textTheme.labelMedium)
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  /// Thermal-assistant chip. [accent] gives it a solid background (used for
  /// the strong-lift badge), otherwise it follows the glass chip styling.
  Widget _thermalChip(ThemeData theme, String label, {Color? accent}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: (accent ?? theme.colorScheme.surface).withAlpha(
          accent == null ? 190 : 225,
        ),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: accent == null
              ? theme.colorScheme.onSurfaceVariant
              : Colors.white,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// A map layer that paints a dashed reference grid, used as a stand-in for the
/// basemap when the "None" tile source is selected.
///
/// The grid step is chosen as a "nice" ground distance (1-2-5 series in metres)
/// from the visible span, then converted to latitude/longitude degree steps at
/// the view centre so that each cell represents the *same ground distance*
/// horizontally and vertically. Because Web-Mercator is locally conformal
/// (isotropic scale), equal ground distance projects to equal screen pixels, so
/// the cells render square. A scale label (bottom-left) states the distance one
/// cell edge represents. Lines are projected through the live [MapCamera] via
/// `getOffsetFromOrigin`, so the grid pans, zooms and rotates with the map.
class _DashedGridLayer extends StatelessWidget {
  const _DashedGridLayer({
    required this.color,
    required this.labelColor,
    required this.distancePrecision,
    required this.labelBottom,
  });

  final Color color;
  final Color labelColor;
  final DecimalPlaceRange? distancePrecision;
  final double labelBottom;

  /// Picks a "nice" ground distance (metres) from a 1-2-5 series such that the
  /// visible span is divided into a comfortable number of cells.
  static double _niceMeters(double spanMeters) {
    const targetCells = 6;
    final raw = spanMeters / targetCells;
    if (raw <= 0) return 0;
    final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    final norm = raw / mag; // 1..10
    final double stepNorm;
    if (norm < 1.5) {
      stepNorm = 1;
    } else if (norm < 3.5) {
      stepNorm = 2;
    } else if (norm < 7.5) {
      stepNorm = 5;
    } else {
      stepNorm = 10;
    }
    return stepNorm * mag;
  }

  /// Formats a metric [meters] distance for the scale label.
  static String _formatDistance(double meters, DecimalPlaceRange? precision) {
    if (meters >= 1000) {
      final km = meters / 1000.0;
      final s = _formatMapNumber(km, precision, autoDecimals: km >= 10 ? 0 : 1);
      return '$s km';
    }
    if (meters >= 1) {
      return '${_formatMapNumber(meters, precision, autoDecimals: 0)} m';
    }
    return '${_formatMapNumber(meters * 100, precision, autoDecimals: 0)} cm';
  }

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    final bounds = camera.visibleBounds;
    final centerLat = camera.center.latitude;

    // Ground metres spanned by the visible view (N-S), used to size the step.
    const metersPerDegLat = 111320.0;
    final latSpanM = (bounds.north - bounds.south).abs() * metersPerDegLat;
    final stepMeters = _niceMeters(latSpanM);

    // Degree steps that represent `stepMeters` of ground distance in each
    // direction at the view centre (equal ground distance => square on screen).
    final cosLat = math.cos(centerLat * math.pi / 180.0).abs();
    final latStepDeg = stepMeters / metersPerDegLat;
    final lonStepDeg =
        stepMeters / (metersPerDegLat * (cosLat < 1e-6 ? 1e-6 : cosLat));

    return Positioned.fill(
      child: Stack(
        children: [
          MobileLayerTransformer(
            child: CustomPaint(
              size: Size.infinite,
              painter: _DashedGridPainter(
                camera: camera,
                color: color,
                latStepDeg: latStepDeg,
                lonStepDeg: lonStepDeg,
              ),
            ),
          ),
          // Scale label: rendered outside the transformer so it stays upright
          // and screen-fixed regardless of map rotation.
          Positioned(
            left: 8,
            bottom: labelBottom,
            child: _GridScaleLabel(
              text: 'Grid ${_formatDistance(stepMeters, distancePrecision)}',
              color: labelColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// Small upright chip stating the grid cell size (see [_DashedGridLayer]).
class _GridScaleLabel extends StatelessWidget {
  const _GridScaleLabel({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withAlpha(180),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.grid_4x4, size: 14, color: color),
          const SizedBox(width: 4),
          Text(text, style: theme.textTheme.labelSmall?.copyWith(color: color)),
        ],
      ),
    );
  }
}

class _DashedGridPainter extends CustomPainter {
  _DashedGridPainter({
    required this.camera,
    required this.color,
    required this.latStepDeg,
    required this.lonStepDeg,
  });

  final MapCamera camera;
  final Color color;
  final double latStepDeg;
  final double lonStepDeg;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = camera.visibleBounds;
    final south = bounds.south;
    final north = bounds.north;
    final west = bounds.west;
    final east = bounds.east;

    if (latStepDeg <= 0 || lonStepDeg <= 0) return;
    if ((north - south).abs() <= 0 || (east - west).abs() <= 0) return;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // Latitude lines (constant lat, spanning west→east). Projecting both
    // endpoints and drawing a straight dashed segment keeps the grid correct
    // even when the map is rotated.
    final firstLat = (south / latStepDeg).ceil() * latStepDeg;
    for (double lat = firstLat; lat <= north; lat += latStepDeg) {
      final a = camera.getOffsetFromOrigin(LatLng(lat, west));
      final b = camera.getOffsetFromOrigin(LatLng(lat, east));
      _drawDashedLine(canvas, a, b, paint);
    }

    // Longitude lines (constant lon, spanning south→north).
    final firstLon = (west / lonStepDeg).ceil() * lonStepDeg;
    for (double lon = firstLon; lon <= east; lon += lonStepDeg) {
      final a = camera.getOffsetFromOrigin(LatLng(south, lon));
      final b = camera.getOffsetFromOrigin(LatLng(north, lon));
      _drawDashedLine(canvas, a, b, paint);
    }
  }

  /// Draws a dashed line from [a] to [b] using a fixed dash/gap pattern.
  void _drawDashedLine(Canvas canvas, Offset a, Offset b, Paint paint) {
    const dash = 6.0;
    const gap = 5.0;
    final total = (b - a).distance;
    if (total <= 0) return;
    final dir = (b - a) / total;
    double drawn = 0.0;
    while (drawn < total) {
      final start = a + dir * drawn;
      final end = a + dir * math.min(drawn + dash, total);
      canvas.drawLine(start, end, paint);
      drawn += dash + gap;
    }
  }

  @override
  bool shouldRepaint(_DashedGridPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.latStepDeg != latStepDeg ||
      oldDelegate.lonStepDeg != lonStepDeg ||
      oldDelegate.camera.center != camera.center ||
      oldDelegate.camera.zoom != camera.zoom ||
      oldDelegate.camera.rotation != camera.rotation;
}

/// Absorbs horizontal drag gestures so panning the map does not bubble up to a
/// parent horizontally-scrolling `PageView` (which would flip dashboard pages
/// mid-pan). Implements feature 17 ("page-swipe lock").
///
/// It claims the horizontal-drag gesture arena with a no-op recognizer that
/// always wins, so flutter_map still receives the pointer for panning while the
/// enclosing PageView never does.
class _SuppressPageSwipe extends StatelessWidget {
  const _SuppressPageSwipe({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return RawGestureDetector(
      behavior: HitTestBehavior.translucent,
      gestures: {
        _AlwaysWinHorizontalDragRecognizer:
            GestureRecognizerFactoryWithHandlers<
              _AlwaysWinHorizontalDragRecognizer
            >(() => _AlwaysWinHorizontalDragRecognizer(), (instance) {}),
      },
      child: child,
    );
  }
}

/// A horizontal-drag recognizer that eagerly accepts the gesture (so the
/// ancestor PageView loses the arena) but performs no action itself.
class _AlwaysWinHorizontalDragRecognizer
    extends HorizontalDragGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }

  @override
  String get debugDescription => 'suppressPageSwipe';
}

class _SavedPointMarker extends StatelessWidget {
  const _SavedPointMarker({
    required this.label,
    required this.color,
    required this.heart,
  });

  final String label;
  final Color color;
  final bool heart;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: _savedPointBallDiameter,
          height: _savedPointBallDiameter,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 1),
            boxShadow: const [
              BoxShadow(
                color: Colors.black54,
                blurRadius: 2,
                offset: Offset(0, 1),
              ),
            ],
          ),
          child: Icon(
            heart ? Icons.favorite : Icons.circle,
            size: heart ? 8.5 : 6,
            color: Colors.white,
          ),
        ),
        if (label.isNotEmpty)
          Container(
            constraints: const BoxConstraints(maxWidth: 68),
            margin: const EdgeInsets.only(top: 2),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            decoration: BoxDecoration(
              color: Colors.black.withAlpha(175),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}

/// A north-up map marker: a filled arrow rotated to the current [heading].
class _TaskPointMarker extends StatelessWidget {
  const _TaskPointMarker({
    required this.label,
    required this.color,
    required this.highlighted,
  });

  final String label;
  final Color color;
  final bool highlighted;

  /// Accent used to make the next turnpoint pop regardless of its role colour.
  static const Color _nextAccent = Color(0xFFFFC400);

  @override
  Widget build(BuildContext context) {
    final dot = Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: highlighted
            ? Border.all(color: Colors.white, width: 2.5)
            : null,
        boxShadow: const [
          BoxShadow(color: Color(0x66000000), blurRadius: 3, spreadRadius: 0.5),
        ],
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    if (!highlighted) return dot;
    // Draw an amber glow ring behind the dot so the "next" turnpoint stands
    // out against any basemap and role colour.
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _nextAccent.withAlpha(60),
        border: Border.all(color: _nextAccent, width: 2),
        boxShadow: [
          BoxShadow(
            color: _nextAccent.withAlpha(160),
            blurRadius: 8,
            spreadRadius: 1,
          ),
        ],
      ),
      child: dot,
    );
  }
}

class _HeadingMarker extends StatelessWidget {
  final double heading;
  final Color color;

  const _HeadingMarker({required this.heading, required this.color});

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: heading * math.pi / 180.0,
      child: CustomPaint(
        size: const Size(40, 40),
        painter: _ArrowPainter(color: color),
      ),
    );
  }
}

class _ArrowPainter extends CustomPainter {
  final Color color;

  _ArrowPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;

    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final stroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeJoin = StrokeJoin.round;

    // A chevron/arrow pointing "up" (north); rotation is applied by the parent.
    final path = Path()
      ..moveTo(cx, h * 0.12) // tip
      ..lineTo(w * 0.80, h * 0.85) // bottom-right
      ..lineTo(cx, h * 0.66) // notch
      ..lineTo(w * 0.20, h * 0.85) // bottom-left
      ..close();

    canvas.drawShadow(path, Colors.black54, 2.0, false);
    canvas.drawPath(path, fill);
    canvas.drawPath(path, stroke);
  }

  @override
  bool shouldRepaint(_ArrowPainter oldDelegate) => oldDelegate.color != color;
}

/// A compact legend for the vario colour [scale].
///
/// Renders the gradient bar plus SINK / NEUTRAL / LIFT captions and the tick
/// labels -10 · sinkThreshold · 0 · liftThreshold · +10. The threshold values
/// are read live from the scale, so the legend updates whenever the user
/// changes them.
class _VarioLegend extends StatelessWidget {
  const _VarioLegend({
    required this.scale,
    required this.background,
    required this.textColor,
    required this.colorMinPrecision,
    required this.sinkPrecision,
    required this.liftPrecision,
    required this.colorMaxPrecision,
  });

  final VarioColorScale scale;
  final Color background;
  final Color textColor;
  final DecimalPlaceRange? colorMinPrecision;
  final DecimalPlaceRange? sinkPrecision;
  final DecimalPlaceRange? liftPrecision;
  final DecimalPlaceRange? colorMaxPrecision;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final labelStyle = theme.textTheme.labelSmall?.copyWith(
      color: textColor,
      fontSize: 9,
      height: 1.0,
    );
    final captionStyle = theme.textTheme.labelSmall?.copyWith(
      color: textColor,
      fontSize: 9,
      height: 1.0,
      fontWeight: FontWeight.w600,
    );

    String fmt(double value, DecimalPlaceRange? precision) {
      final formatted = formatDecimalValue(
        value,
        autoDecimals: 1,
        range: precision,
      );
      return value > 0 ? '+$formatted' : formatted;
    }

    // Fractions (0..1 over the visualisation range) at which the threshold
    // ticks sit, so the labels line up with the gradient bar.
    double frac(double mps) =>
        ((mps - varioColorMinSpeed) / (varioColorMaxSpeed - varioColorMinSpeed))
            .clamp(0.0, 1.0);

    const barWidth = 220.0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // SINK / NEUTRAL / LIFT captions.
          SizedBox(
            width: barWidth,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(l10n.varioLegendSink, style: captionStyle),
                Text(l10n.varioLegendNeutral, style: captionStyle),
                Text(l10n.varioLegendLift, style: captionStyle),
              ],
            ),
          ),
          const SizedBox(height: 3),
          // Gradient bar sampled from the Vario bar palette.
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: Container(
              width: barWidth,
              height: 8,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: sampleVarioColorGradient(24)),
              ),
            ),
          ),
          const SizedBox(height: 2),
          // Tick labels: colorMin · sink · 0 · lift · colorMax, positioned to
          // align with their value on the Vario bar palette. Thresholds remain
          // live from the scale.
          SizedBox(
            width: barWidth,
            height: 11,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                _tick(
                  0.0,
                  fmt(varioColorMinSpeed, colorMinPrecision),
                  labelStyle,
                  barWidth,
                  Alignment.centerLeft,
                ),
                _tick(
                  frac(scale.effectiveSinkThreshold),
                  fmt(scale.effectiveSinkThreshold, sinkPrecision),
                  labelStyle,
                  barWidth,
                  Alignment.center,
                ),
                _tick(frac(0), '0', labelStyle, barWidth, Alignment.center),
                _tick(
                  frac(scale.effectiveLiftThreshold),
                  fmt(scale.effectiveLiftThreshold, liftPrecision),
                  labelStyle,
                  barWidth,
                  Alignment.center,
                ),
                _tick(
                  1.0,
                  fmt(varioColorMaxSpeed, colorMaxPrecision),
                  labelStyle,
                  barWidth,
                  Alignment.centerRight,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Positions a tick [label] at horizontal [fraction] (0..1) of [barWidth].
  Widget _tick(
    double fraction,
    String label,
    TextStyle? style,
    double barWidth,
    Alignment align,
  ) {
    const halfLabel = 14.0;
    double left = fraction * barWidth - halfLabel;
    left = left.clamp(0.0, barWidth - 2 * halfLabel);
    return Positioned(
      left: left,
      top: 0,
      child: SizedBox(
        width: 2 * halfLabel,
        child: Text(label, style: style, textAlign: TextAlign.center),
      ),
    );
  }
}

/// Small circular glass button used for map affordances (re-center, zoom).
class _MapButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _MapButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: theme.colorScheme.surface.withAlpha(210),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(icon, size: 20, color: theme.colorScheme.primary),
          ),
        ),
      ),
    );
  }
}

/// A compass affordance that shows the current map [rotationDeg] and, when
/// tapped, snaps the map back to north-up. Same visual style as [_MapButton]
/// but rotates its icon so the "N" needle always points at true north.
class _CompassButton extends StatelessWidget {
  final double rotationDeg;
  final VoidCallback onTap;

  const _CompassButton({required this.rotationDeg, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // A positive camera rotation turns the map clockwise, so north sits at the
    // screen angle `+rotation`. The needle starts pointing up (north) and is
    // rotated by that same angle - rotating it the other way made it point to
    // the mirrored bearing instead of north.
    final iconAngleRad = PilotCourse.screenRadians(
      courseDegrees: 0,
      mapRotationDegrees: rotationDeg,
    );
    return Tooltip(
      message: 'Reset north',
      child: Material(
        color: theme.colorScheme.surface.withAlpha(210),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Transform.rotate(
              angle: iconAngleRad,
              child: Icon(
                Icons.explore,
                size: 20,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A small, non-interactive North indicator: an upward arrow labelled "N",
/// rotated by the current map rotation so it always points at true north.
/// Useful when the map is track-up. Ported from XCTrack's "Display North
/// direction" option.
class _NorthIndicator extends StatelessWidget {
  final double rotationDeg;
  final Color color;
  final Color background;

  const _NorthIndicator({
    required this.rotationDeg,
    required this.color,
    required this.background,
  });

  @override
  Widget build(BuildContext context) {
    // The map is drawn rotated clockwise by `rotationDeg`, so true north sits
    // at that same screen angle. Rotating the arrow by `+rotationDeg` keeps it
    // on north (negating the angle mirrored it to the wrong bearing).
    final angle = PilotCourse.screenRadians(
      courseDegrees: 0,
      mapRotationDegrees: rotationDeg,
    );
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Transform.rotate(
            angle: angle,
            child: Icon(Icons.navigation, size: 16, color: color),
          ),
          Text(
            'N',
            style: TextStyle(
              fontSize: 9,
              height: 1.0,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// A screen-fixed ground-distance scale ruler drawn in the bottom-left, sized
/// to a "nice" 1-2-5 series distance for the current zoom. Ported from
/// XCTrack's "Display map scale" option.
class _ScaleBarLayer extends StatelessWidget {
  const _ScaleBarLayer({
    required this.color,
    required this.background,
    required this.distancePrecision,
  });

  final Color color;
  final Color background;
  final DecimalPlaceRange? distancePrecision;

  /// Picks a "nice" distance (metres) from a 1-2-5 series near [target].
  static double _niceMeters(double target) {
    if (target <= 0) return 0;
    final mag = math.pow(10, (math.log(target) / math.ln10).floor()).toDouble();
    final norm = target / mag; // 1..10
    final double stepNorm;
    if (norm < 1.5) {
      stepNorm = 1;
    } else if (norm < 3.5) {
      stepNorm = 2;
    } else if (norm < 7.5) {
      stepNorm = 5;
    } else {
      stepNorm = 10;
    }
    return stepNorm * mag;
  }

  static String _fmt(double meters, DecimalPlaceRange? precision) {
    if (meters >= 1000) {
      final km = meters / 1000.0;
      final value = _formatMapNumber(
        km,
        precision,
        autoDecimals: km >= 10 ? 0 : 1,
      );
      return '$value km';
    }
    return '${_formatMapNumber(meters, precision, autoDecimals: 0)} m';
  }

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    final center = camera.center;

    // Metres per screen pixel at the view centre (Web-Mercator ground
    // resolution): 156543.03 * cos(lat) / 2^zoom.
    final metersPerPixel =
        156543.03392 *
        math.cos(center.latitude * math.pi / 180.0).abs() /
        math.pow(2, camera.zoom);
    if (!metersPerPixel.isFinite || metersPerPixel <= 0) {
      return const SizedBox.shrink();
    }

    // Aim for a bar around 80px wide, then snap the represented distance to a
    // nice value and back-compute the exact pixel width.
    const targetPx = 80.0;
    final niceMeters = _niceMeters(targetPx * metersPerPixel);
    if (niceMeters <= 0) return const SizedBox.shrink();
    final barPx = (niceMeters / metersPerPixel).clamp(20.0, 200.0);

    return Positioned(
      left: 8,
      bottom: 34,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _fmt(niceMeters, distancePrecision),
              style: TextStyle(
                fontSize: 9,
                height: 1.0,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            // The ruler itself: a horizontal bar with end ticks.
            CustomPaint(
              size: Size(barPx.toDouble(), 6),
              painter: _ScaleBarPainter(color: color),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScaleBarPainter extends CustomPainter {
  _ScaleBarPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final y = size.height - 1;
    // Baseline with end ticks pointing up.
    canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    canvas.drawLine(const Offset(0, 0), Offset(0, y), paint);
    canvas.drawLine(Offset(size.width, 0), Offset(size.width, y), paint);
  }

  @override
  bool shouldRepaint(_ScaleBarPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// A compact wind indicator: an arrow showing the direction the wind blows
/// *towards* plus the speed (km/h) it comes *from*. In track-up mode the arrow
/// is counter-rotated by the map rotation so it keeps pointing at the true
/// wind direction on screen. Low-confidence (estimated) winds render dimmed.
class _WindIndicator extends StatelessWidget {
  const _WindIndicator({
    required this.wind,
    required this.mapRotationDeg,
    required this.color,
    required this.background,
    required this.speedPrecision,
  });

  final WindEstimate wind;
  final double mapRotationDeg;
  final Color color;
  final Color background;
  final DecimalPlaceRange? speedPrecision;

  @override
  Widget build(BuildContext context) {
    // The arrow should point the way the wind blows *to* (from + 180°), then
    // follow the map rotation so it stays true on a rotated (track-up) map. A
    // positive camera rotation turns the map clockwise, which moves a bearing
    // on screen by `+rotation`, hence the addition.
    final blowToDeg = (wind.fromDirectionDeg + 180.0) % 360.0;
    final angleRad = PilotCourse.screenRadians(
      courseDegrees: blowToDeg,
      mapRotationDegrees: mapRotationDeg,
    );
    final dim = wind.confident ? 1.0 : 0.55;
    return Opacity(
      opacity: dim,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Transform.rotate(
              angle: angleRad,
              child: Icon(Icons.navigation, size: 14, color: color),
            ),
            const SizedBox(width: 4),
            Text(
              '${formatDecimalValue(wind.speedKmh, autoDecimals: 0, range: speedPrecision)} km/h',
              style: TextStyle(
                fontSize: 10,
                height: 1.0,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A sun glyph whose ray colour warms as the sun gets lower (a low sun paints
/// the sky orange), used to mark the sun's azimuth on the map.
class _SunMarker extends StatelessWidget {
  const _SunMarker({required this.elevationDeg});

  final double elevationDeg;

  @override
  Widget build(BuildContext context) {
    // Higher sun = brighter yellow; low sun = warmer orange.
    final warm = (1.0 - (elevationDeg / 45.0)).clamp(0.0, 1.0);
    final color = Color.lerp(
      const Color(0xFFFFD54F), // high, bright yellow
      const Color(0xFFFF7043), // low, orange
      warm,
    )!;
    return Icon(
      Icons.wb_sunny,
      size: 26,
      color: color,
      shadows: const [Shadow(color: Colors.black45, blurRadius: 3)],
    );
  }
}
