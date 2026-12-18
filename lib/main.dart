import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'audio/airspace_alert_audio.dart';
import 'audio/airspace_alert_voice.dart';
import 'audio/altitude_announcement_bridge.dart';
import 'audio/ble_sensor_announcement_bridge.dart';
import 'audio/chat_announcement_bridge.dart';
import 'audio/vario_audio_example.dart';
import 'audio/vario_audio_service.dart';
import 'audio/vario_sound_settings.dart';
import 'controls/app_notice.dart';
import 'controls/app_top_overlay.dart';
import 'controls/app_update_progress_overlay.dart';
import 'controls/chat_incoming_message_overlay.dart';
import 'controls/flight_recovery_dialog.dart';
import 'controls/map_picker_sheet.dart' show MapPickerDefaults;
import 'controls/position_sharing_dialog.dart';
import 'dash_grid_page.dart';
import 'data/aircraft_settings.dart';
import 'data/airspace_alert_bridge.dart';
import 'data/airspace_alert_store.dart';
import 'data/airspace_editor_store.dart';
import 'data/airspace_store.dart';
import 'data/app_update_service.dart';
import 'data/asfc_auth_service.dart';
import 'data/ble/ble_flight_data_bridge.dart';
import 'data/ble/ble_sensor_service.dart';
import 'data/color_palette_settings.dart';
import 'data/debug_settings.dart';
import 'data/device_battery_service.dart';
import 'data/display_settings.dart';
import 'data/flight_battery_guard.dart';
import 'data/flight_data_provider.dart';
import 'data/flight_data_transformer.dart';
import 'data/flight_details_settings.dart';
import 'data/flight_log_sync_service.dart';
import 'data/flight_recorder.dart';
import 'data/flight_state.dart';
import 'data/parabeacon_account_service.dart';
import 'data/session_metrics_service.dart';
import 'data/chat_service.dart';
import 'data/chat_notification_service.dart';
import 'data/chat_notification_settings.dart';
import 'data/weather_alert_service.dart';
import 'data/parabeacon_server_config.dart';
import 'data/parabeacon_server_settings.dart';
import 'data/live_tracking_config.dart';
import 'data/live_tracking_service.dart' show LiveTrackingService;
import 'data/gps_flight_data_bridge.dart';
import 'data/landing_point_store.dart';
import 'data/competition/competition_task_store.dart';
import 'data/xcontest_live_tracking_service.dart';
import 'data/xcontest_flight_upload_service.dart';
import 'data/live_tracking_settings.dart';
import 'data/offline_tiles_service.dart';
import 'data/raw_flight_data_source.dart';
import 'data/recording_settings.dart';
import 'data/sensors/internal_sensor_bridge.dart';
import 'data/sensors/internal_sensor_service.dart';
import 'data/sensors/qnh_auto_calibration_service.dart';
import 'data/share_card_settings.dart';
import 'data/track_3d_settings.dart';
import 'data/user_agent_settings.dart';
import 'data/vertical_speed_settings.dart';
import 'data/vario_color_settings.dart';
import 'data/takeoff_reference.dart';
import 'data/unit_settings.dart';
import 'data/xcontest_auth_service.dart';
import 'l10n/app_localizations.dart';
import 'theme/app_themes.dart';
import 'theme/locale_controller.dart';
import 'theme/theme_controller.dart';

export 'dash_grid_page.dart' show DashGridPage, DashGridPainter;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocaleController.instance.load();
  await UserAgentSettings.instance.load();
  await ChatNotificationSettings.instance.load();
  await ParaBeaconServerSettings.instance.load();
  XContestLiveTrackingService.instance.configure();
  try {
    LiveTrackingService.instance.configure(
      await LiveTrackingConfigLoader(
        apiBaseUri: ParaBeaconServerSettings.instance.baseUri,
      ).load(),
    );
  } on Object {
    LiveTrackingService.instance.configure(null);
  }
  AppUpdateService.instance.configure(ParaBeaconServerConfig.apiBaseUri);
  // Restore offline maps after the first frame so opening the app is not held
  // up by preferences I/O or opening the MBTiles database.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(OfflineTilesService.instance.warmup());
  });
  // Keep the display awake: a flight instrument must stay visible and its
  // audio/GPS/sensor loops running rather than being suspended when the user
  // isn't touching the screen. Best-effort — unsupported platforms are no-ops.
  WakelockPlus.enable().catchError((_) {});
  // Run fullscreen: hide the system status bar (and Android navigation bar)
  // so the dashboard uses every pixel. `immersiveSticky` restores the bars
  // briefly when the user swipes from the edge, then auto-hides them again
  // — appropriate for an instrument panel that must stay unobstructed.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const ParaBeaconApp());
}

class ParaBeaconApp extends StatefulWidget {
  const ParaBeaconApp({super.key});

  @override
  State<ParaBeaconApp> createState() => _ParaBeaconAppState();
}

class _ParaBeaconAppState extends State<ParaBeaconApp>
    with WidgetsBindingObserver {
  // The single, unified raw flight-data source for the whole app (raw data
  // layer: resolves each field by priority Debug > Bluetooth > Other).
  late final BluetoothSensorFlightDataSource _dataSource;

  // Data-transform layer: wraps [_dataSource] and derives display-ready values
  // (e.g. the configured trailing-window average vertical speed). Controls, the
  // vario audio and the recorder all read from this shared transform.
  //   [control] <- [_transformer] <- [_dataSource] <- [raw data]
  late final FlightDataTransformer _transformer;
  late final XContestLiveTrackingService _liveTracking;
  late final LiveTrackingService _serverLiveTracking;

  // Drives the Vario audio directly from the vertical speed of [_dataSource].
  // Every FlightData update forwards `verticalSpeed` into the audio engine, so
  // the sound is always a function of the current vertical speed.
  late final VarioAudioBridge _varioAudio;
  late final AltitudeAnnouncementBridge _altitudeAnnouncements;
  late final ChatAnnouncementBridge _chatAnnouncements;

  // Evaluates the shared telemetry feed against the loaded airspace volumes and
  // publishes the tiered proximity/intrusion state consumed by the top warning
  // banner, the map highlight and the alarm audio. Driven by ticks, so it works
  // with device GPS, a BLE instrument, the simulator or replay.
  late final AirspaceAlertBridge _airspaceAlerts;

  // Forwards a connected BLE sensor's readings into [_dataSource] so that,
  // whenever a real sensor is connected, its vertical speed drives the app
  // (and the vario audio) instead of the development simulator.
  late final BleFlightDataBridge _bleBridge;
  late final BleSensorAnnouncementBridge _bleAnnouncements;

  // Forwards continuous device-GPS readings into [_dataSource] so every
  // consumer (map, recorder, data-value controls, ...) sees the real
  // latitude/longitude/heading/groundSpeed/gpsAltitude/hasFix without having
  // to open its own geolocator stream. Sits at the "other" raw tier so BLE
  // sensor readings always win on fields the BLE device owns (vertical speed,
  // baro altitude, ...).
  late final GpsFlightDataBridge _gpsBridge;

  // Forwards the device's own built-in barometer (when present and preferred)
  // into [_dataSource] at a tier above the BLE sensor, so an internal sensor
  // drives vario/altitude/pressure ahead of an external BLE device.
  late final InternalSensorBridge _internalBridge;

  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final FlightRecorder _flightRecorder = FlightRecorder.instance;

  /// The airspace warning banner and the spoken-announcement caption, hosted
  /// together as an entry in the root navigator's [Overlay].
  ///
  /// They must *not* live in the `MaterialApp.builder` stack: that sits above
  /// the Navigator, so the banner would have no `Overlay` ancestor (its tooltips
  /// throw "No Overlay widget found") and no `Navigator` ancestor (tapping it
  /// could not open the details sheet). Hosting both in one overlay entry also
  /// keeps the two from painting over each other — as a single entry they are
  /// laid out in one top-aligned column (see `AppTopOverlay`). As an overlay
  /// entry they still paint above every route, and transient toasts in
  /// `AppNoticeOverlay` stay above them.
  OverlayEntry? _appTopOverlayEntry;

  /// On takeoff, if a competition task is loaded, makes the turnpoint nearest
  /// the launch position the current target.
  StreamSubscription<FlightTransition>? _takeoffTaskSub;
  bool _landingPromptVisible = false;
  bool _androidPermissionRationaleVisible = false;
  StateSetter? _androidPermissionDialogSetState;
  AndroidFlightPermissionStatus? _androidPermissionDialogStatus;
  bool _startupPositionSharingPromptScheduled = false;
  bool _appUpdatePromptVisible = false;
  bool _appUpdateMonitorBusy = false;
  Timer? _appUpdateMonitor;
  String? _lastAppUpdatePromptKey;
  bool _deferredAppUpdatePromptUntilLaunch = false;
  int? _updateReadyNotifiedVersionCode;
  bool _appUpdateNeedsLandingNotice = false;

  @override
  void initState() {
    super.initState();
    // Watch app lifecycle so we can restore fullscreen after the OS
    // temporarily shows the system bars (e.g. after a permission dialog or
    // when the user returns from another app).
    WidgetsBinding.instance.addObserver(this);
    unawaited(
      SessionMetricsService.instance.start(
        userIdProvider: () => ParaBeaconAccountService.instance.user?.id,
        accessTokenProvider: () =>
            ParaBeaconAccountService.instance.metricsAccessTokenFor(
              ParaBeaconServerSettings.instance.selectedBaseUri,
            ),
      ),
    );
    ParaBeaconAccountService.instance.addListener(_maintainChatPresence);
    unawaited(ChatService.instance.maintainPresence());
    // Restore accounts and tracking preferences, then offer an explicit
    // position-sharing choice when either live-tracking account is signed in.
    AsfcAuthService.instance.load();
    final positionSharingStartup = _loadAndPromptPositionSharing();
    unawaited(positionSharingStartup);
    unawaited(_checkForAppUpdateAfter(positionSharingStartup));
    // Restore the aircraft preferences before the Preferences sheet opens.
    AircraftSettings.instance.load();
    // Load persisted debug preferences (e.g. the simulated-source toggle,
    // default off). Loading notifies listeners, so if the simulator was
    // previously enabled the data source resumes it automatically.
    DebugSettings.instance.load();
    // Load the persisted recording preferences (e.g. track-point interval
    // mode, default = smart/current logic) so the recorder uses the user's
    // choice from the first fix.
    RecordingSettings.instance.load();
    final flightSettingsLoad = FlightState.instance.loadSettings();
    LandingPointStore.instance.load();
    CompetitionTaskStore.instance.load();
    // Restore the last-used map picker basemap and location so the turnpoint
    // picker opens where the user left off.
    MapPickerDefaults.load();
    ColorPaletteSettings.instance.load();
    VarioColorSettings.instance.load();
    // Load persisted units and display precision before dashboard controls render.
    UnitSettings.instance.load();
    DisplaySettings.instance.load();
    ShareCardSettings.instance.load();
    FlightDetailsSettings.instance.load();
    Track3DSettings.instance.load();
    // Load the persisted theme preset before the first frame paints. The
    // MaterialApp below listens to ThemeController so setTheme(...) at any
    // later time rebuilds the whole tree with the new palette.
    ThemeController.instance.load();

    // Bluetooth-sensor tier is the raw feed; a debug override (installed via the
    // Debug Sensor control) always wins over it (Debug > Bluetooth sensor).
    // Falls back to the built-in simulator only when the debug simulator toggle
    // is enabled; otherwise no data is fabricated until a real BLE device pairs.
    _dataSource = BluetoothSensorFlightDataSource()..start();

    // Wrap the raw source in the data-transform layer. Everything downstream
    // (controls, recorder, vario audio) reads the transformed feed so they all
    // see the same derived values (e.g. the averaged vertical speed).
    _transformer = FlightDataTransformer(rawSource: _dataSource);
    VerticalSpeedSettings.instance.addListener(_onVerticalSpeedSettingsChanged);
    unawaited(VerticalSpeedSettings.instance.load());
    TakeoffReference.instance.bind(_transformer);

    // Bring up the BLE sensor service (best-effort; no-op on desktop/web) and
    // bridge its readings into the unified data source. When a sensor connects,
    // its vertical speed takes over from the simulator.
    BleSensorService.instance.init();
    _bleBridge = BleFlightDataBridge(source: _dataSource)..attach();
    _bleAnnouncements = BleSensorAnnouncementBridge()..attach();

    // Bring up the device's internal barometer (best-effort; no-op where there
    // is no barometer or on desktop/web). When present and preferred, its
    // readings take over the vario/altitude/pressure tier ahead of any BLE
    // sensor — "use the internal sensor first".
    InternalSensorService.instance.init();
    _internalBridge = InternalSensorBridge(source: _dataSource)..attach();

    // Automatic QNH from the nearest METAR station (XCTrack's "QNH from
    // network"): restores the saved Auto-calibrate preference, fetches a QNH
    // as soon as a position is available and then refreshes it hourly, retrying
    // every couple of minutes while offline. Turning Auto-calibrate off in the
    // Altimeter/QNH settings stops the updater and leaves the active reference
    // untouched. Failures never change the active QNH.
    unawaited(QnhAutoCalibrationService.instance.start());
    unawaited(WeatherAlertService.instance.start());

    // Bring up the device battery monitor (best-effort). Powers the charging /
    // level indicator on the Status Line widget.
    DeviceBatteryService.instance.init();

    // Protect a recording from a device that is about to power off: warn below
    // 15%, and stop + save the flight below 5% (see FlightBatteryGuard).
    unawaited(
      FlightBatteryGuard.instance.init(onAlert: _onFlightBatteryAlert),
    );

    // Start streaming the real device GPS into the unified data source. On
    // mobile this requests the location permission on first launch and then
    // continuously feeds position updates into the "other" raw tier — so the
    // map, recorder and every other control read a live GPS position through
    // the same FlightDataProvider they already use.
    _gpsBridge = GpsFlightDataBridge(
      source: _dataSource,
      onAndroidPermissionRationale: _showAndroidPermissionRationale,
    );
    // Fire-and-forget: permission + service checks are async but must not
    // block startup, and any failure silently falls back to whatever other
    // source (BLE sensor / simulator) is providing.
    final gpsAttach = _gpsBridge.attach();
    unawaited(_checkAndroidPermissionsOnLaunch(flightSettingsLoad, gpsAttach));

    // Route the shared, transformed GPS feed through Cshare's native XContest
    // LiveTrack protocol only while the user has enabled sharing and a flight
    // is active.
    _liveTracking = XContestLiveTrackingService.instance;
    _liveTracking.bind(
      data: _transformer,
      flightState: FlightState.instance,
      // The flight lifecycle depends only on sharing being enabled + signed
      // in. "Temporarily stop sharing" does NOT end the flight; it pauses
      // point uploads via LiveClient.tempDontShare (see the service), so the
      // socket/flight stays alive and the pilot can resume seamlessly.
      isEnabled: () =>
          LiveTrackingSettings.instance.xcontestEnabled &&
          XContestAuthService.instance.isSignedIn,
      pilotId: () => XContestAuthService.instance.uid,
      eligibilitySource: Listenable.merge([
        LiveTrackingSettings.instance,
        XContestAuthService.instance,
      ]),
    );

    _serverLiveTracking = LiveTrackingService.instance;
    _serverLiveTracking.bind(
      data: _transformer,
      flightState: FlightState.instance,
      isEnabled: () =>
          !LiveTrackingSettings.instance.temporaryDontShare &&
          LiveTrackingSettings.instance.parabeaconEnabled &&
          ParaBeaconAccountService.instance.isSignedIn,
      pilotId: () => ParaBeaconAccountService.instance.user?.username,
      pilotDisplayName: () =>
          ParaBeaconAccountService.instance.user?.displayName,
      isPubliclyShared: () =>
          LiveTrackingSettings.instance.shareLocationPublicly,
      eligibilitySource: Listenable.merge([
        LiveTrackingSettings.instance,
        ParaBeaconAccountService.instance,
      ]),
      flightSampleSource: FlightRecorder.instance,
    );

    // Continuously record the full flight-data feed while a flight is in
    // progress (driven by the shared FlightState; supports auto take-off /
    // landing detection when enabled). Records the transformed feed.
    _flightRecorder.bind(_transformer);
    _flightRecorder.addListener(_onFlightRecorderChanged);
    // On takeoff, snap the competition task to the nearest turnpoint so
    // navigation starts from the relevant part of the course.
    _takeoffTaskSub = _flightRecorder.transitions.listen(_onFlightTransition);
    // Restore previously-saved flight summaries so the Flights sheet
    // shows past flights across app restarts (best-effort; failures are
    // silent so a corrupt on-disk log doesn't block startup). Once the log is
    // in memory, look for recordings left behind by an app or device shutdown
    // during a flight (dead battery, crash, OS kill) and offer to restore them.
    unawaited(_restoreFlightLogAndCheckRecovery());

    // Load airspace data if the pilot has dropped an OpenAir file; failure is
    // best-effort and leaves the map without airspace overlays.
    AirspaceStore.instance.warmup();

    // Restore the pilot's own airspaces drawn in the Preferences editor so the
    // library list and counts are correct before the sheet is opened.
    AirspaceEditorStore.instance.load();

    // Bring up the airspace proximity/intrusion alerts. The bridge converts the
    // loaded volumes (OpenAir file + editor library) once per revision and
    // evaluates the shared telemetry feed on every sample; the store throttles
    // and deduplicates what reaches the UI and the alarm audio.
    _airspaceAlerts = AirspaceAlertBridge(source: _transformer)..attach();
    AirspaceAlertAudioController.instance.attach(AirspaceAlertStore.instance);
    // Spoken warnings on top of the alarm: same state, on-device (offline) TTS
    // so the pilot can stay heads-up. Repeated intrusion reminders stop as soon
    // as the volume is exited, snoozed or the audio is muted.
    AirspaceAlertVoiceAnnouncer.instance.attach(AirspaceAlertStore.instance);

    // Load the user's persisted Vario sound profile and apply it to the audio
    // engine (no-op beyond defaults on first launch).
    VarioSoundSettings.instance.load();

    // Use the shared VarioAudioService singleton so the Vario Sound Settings
    // sheet can control the same engine (sound/volume/profile) without
    // threading it through the widget tree. Driven by the transformed vertical
    // speed.
    _varioAudio = VarioAudioBridge(
      source: _transformer,
      audio: VarioAudioService.instance,
      // Only let the vario make sound while a Bluetooth-sensor feed is
      // connected (real BLE device, or the debug simulator standing in for
      // one). With nothing connected the beeper stays silent regardless of any
      // vertical-speed values flowing through.
      sensorConnected: () => _dataSource.isConnected,
    );
    // Initialize the audio stream and start forwarding vertical speed. Safe to
    // fire-and-forget; forwarding begins as soon as init() completes.
    _varioAudio.attach();

    // Speak the current altitude when the smoothed climb rate enters the
    // configured lift band. Speech is opt-in and follows the selected UI locale.
    _altitudeAnnouncements = AltitudeAnnouncementBridge(source: _transformer)
      ..attach();
    _chatAnnouncements = ChatAnnouncementBridge()..attach();

    // Mount the airspace warning and the voice-announcement caption once the
    // first frame has produced the root navigator (and therefore its Overlay).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _installAppTopOverlay();
    });
  }

  /// Puts the top status stack into the root navigator's [Overlay].
  ///
  /// Being a real overlay entry, its children have both an `Overlay` and a
  /// `Navigator` ancestor — required by the banner's `Tooltip` (the quick-action
  /// buttons) and by the modal sheets they open — while still floating above
  /// every route. Keeping the banner and the announcement caption in the same
  /// entry is what stops the spoken warnings from covering the banner.
  void _installAppTopOverlay() {
    if (!mounted || _appTopOverlayEntry != null) return;
    final overlay = _navigatorKey.currentState?.overlay;
    if (overlay == null) return;
    final entry = OverlayEntry(builder: (context) => const AppTopOverlay());
    _appTopOverlayEntry = entry;
    overlay.insert(entry);
  }

  void _uninstallAppTopOverlay() {
    final entry = _appTopOverlayEntry;
    _appTopOverlayEntry = null;
    if (entry != null && entry.mounted) {
      entry.remove();
    }
  }

  @override
  void dispose() {
    _uninstallAppTopOverlay();
    _appUpdateMonitor?.cancel();
    unawaited(SessionMetricsService.instance.stop());
    ParaBeaconAccountService.instance.removeListener(_maintainChatPresence);
    unawaited(ChatService.instance.disconnect());
    WidgetsBinding.instance.removeObserver(this);
    _flightRecorder.removeListener(_onFlightRecorderChanged);
    _takeoffTaskSub?.cancel();
    _liveTracking.unbind();
    _serverLiveTracking.unbind();
    _gpsBridge.dispose();
    _internalBridge.dispose();
    _bleBridge.dispose();
    _bleAnnouncements.dispose();
    _varioAudio.dispose();
    _altitudeAnnouncements.dispose();
    _chatAnnouncements.dispose();
    _airspaceAlerts.dispose();
    AirspaceAlertAudioController.instance.dispose();
    AirspaceAlertVoiceAnnouncer.instance.dispose();
    VerticalSpeedSettings.instance.removeListener(
      _onVerticalSpeedSettingsChanged,
    );
    TakeoffReference.instance.unbind();
    _transformer.dispose();
    _dataSource.dispose();
    super.dispose();
  }

  Future<void> _loadAndPromptPositionSharing() async {
    final auth = XContestAuthService.instance;
    final serverAccount = ParaBeaconAccountService.instance;
    try {
      await Future.wait([
        auth.load(),
        serverAccount.load(),
        LiveTrackingSettings.instance.load(),
      ]);
    } catch (_) {
      return;
    }
    if (!mounted ||
        (!auth.isSignedIn && !serverAccount.isSignedIn) ||
        _startupPositionSharingPromptScheduled) {
      return;
    }
    _startupPositionSharingPromptScheduled = true;
    await LiveTrackingSettings.instance.setTemporaryDontShare(true);
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _navigatorKey.currentContext;
      if (!mounted || context == null) return;
      unawaited(_showPositionSharingPrompt(context));
    });
  }

  Future<void> _showPositionSharingPrompt(BuildContext context) async {
    final settings = LiveTrackingSettings.instance;
    final auth = XContestAuthService.instance;
    final serverAccount = ParaBeaconAccountService.instance;
    final hasExplicitSelection = settings.hasExplicitDestinationSelection;
    final result = await showPositionSharingDialog(
      context,
      xcontestSignedIn: auth.isSignedIn,
      paraBeaconSignedIn: serverAccount.isSignedIn,
      initialXContestSync: hasExplicitSelection
          ? settings.xcontestEnabled
          : auth.isSignedIn,
      initialParaBeaconSync: hasExplicitSelection
          ? settings.parabeaconEnabled
          : serverAccount.isSignedIn,
    );
    if (!mounted || result == null) return;

    switch (result.choice) {
      case PositionSharingChoice.share:
        if (auth.isSignedIn) {
          await settings.setXContestEnabled(result.syncToXContest);
        }
        if (serverAccount.isSignedIn) {
          if (result.syncToParaBeacon) {
            await settings.setParaBeaconEnabled(true);
          } else {
            await LiveTrackingService.instance
                .disableParaBeaconAndDeleteLocationData(
                  disableSetting: () => settings.setParaBeaconEnabled(false),
                );
          }
        }
        await settings.setTemporaryDontShare(false);
      case PositionSharingChoice.disable:
        if (serverAccount.isSignedIn) {
          await LiveTrackingService.instance
              .disableParaBeaconAndDeleteLocationData(
                disableSetting: () async {
                  await settings.setParaBeaconEnabled(false);
                  await settings.setTemporaryDontShare(true);
                },
              );
        } else {
          await settings.setTemporaryDontShare(true);
        }
      case PositionSharingChoice.timedOut:
        break;
    }
  }

  Future<void> _checkAndroidPermissionsOnLaunch(
    Future<void> flightSettingsLoad,
    Future<void> gpsAttach,
  ) async {
    await flightSettingsLoad;
    await WidgetsBinding.instance.endOfFrame;
    await gpsAttach;
    if (!mounted) return;
    await _gpsBridge.checkAndroidFlightPermissions();
  }

  Future<void> _openAndroidPermissionSettings({required bool location}) async {
    try {
      if (location) {
        await _gpsBridge.requestBackgroundLocationPermission();
        await _refreshAndroidPermissionDialogStatus(battery: false);
      } else {
        // Battery use is only auto-detected when the app is opened; the user
        // re-checks it manually with the battery row's "re-check" action.
        await _gpsBridge.openBatteryOptimizationSettings();
      }
    } catch (_) {
      // The status dialog remains available if the device cannot open Settings.
    }
  }

  /// Refreshes the Android permission dialog. [location] and [battery] gate
  /// which signals are updated: the battery state is never auto-detected on a
  /// settings return or app resume, so callers pass `battery: false` there and
  /// only the explicit re-check button passes `location: false`.
  Future<void> _refreshAndroidPermissionDialogStatus({
    bool location = true,
    bool battery = true,
  }) async {
    if (!_androidPermissionRationaleVisible) return;
    try {
      final latest = await _gpsBridge.getAndroidFlightPermissionStatus();
      final previous = _androidPermissionDialogStatus;
      _androidPermissionDialogStatus = AndroidFlightPermissionStatus(
        backgroundLocationGranted: location
            ? latest.backgroundLocationGranted
            : (previous?.backgroundLocationGranted ??
                  latest.backgroundLocationGranted),
        batteryUnrestricted: battery
            ? latest.batteryUnrestricted
            : (previous?.batteryUnrestricted ?? latest.batteryUnrestricted),
      );
      _androidPermissionDialogSetState?.call(() {});
    } catch (_) {
      // Keep the last known status if Settings cannot be queried.
    }
  }

  Widget _androidPermissionStatusRow({
    required String title,
    required bool granted,
    required String grantedLabel,
    required String missingLabel,
    required String openLabel,
    required VoidCallback onOpen,
    required AppLocalizations l10n,
    String? recheckLabel,
    VoidCallback? onRecheck,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                granted ? Icons.check_circle : Icons.warning_amber_rounded,
                color: granted
                    ? Colors.green
                    : Theme.of(context).colorScheme.error,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(title)),
              Text(
                granted ? grantedLabel : missingLabel,
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ],
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (onRecheck != null && recheckLabel != null) ...[
                  TextButton.icon(
                    onPressed: onRecheck,
                    icon: const Icon(Icons.refresh, size: 16),
                    label: Text(recheckLabel),
                  ),
                  const SizedBox(width: 8),
                ],
                TextButton.icon(
                  onPressed: onOpen,
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: Text(openLabel),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<AndroidPermissionPromptChoice> _showAndroidPermissionRationale(
    AndroidFlightPermissionStatus initialStatus,
  ) async {
    if (!mounted || _androidPermissionRationaleVisible) {
      return AndroidPermissionPromptChoice.dismiss;
    }
    final context = _navigatorKey.currentContext;
    if (context == null) return AndroidPermissionPromptChoice.dismiss;

    _androidPermissionRationaleVisible = true;
    _androidPermissionDialogStatus = initialStatus;
    var dontAskAgain = false;
    try {
      final l10n = AppLocalizations.of(context);
      return await showDialog<AndroidPermissionPromptChoice>(
            context: context,
            builder: (dialogContext) => StatefulBuilder(
              builder: (context, setDialogState) {
                _androidPermissionDialogSetState = setDialogState;
                final status = _androidPermissionDialogStatus ?? initialStatus;
                return AlertDialog(
                  title: Text(l10n.androidFlightPermissionsTitle),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.androidFlightPermissionsBatteryWarning),
                        const SizedBox(height: 8),
                        _androidPermissionStatusRow(
                          title: l10n.androidFlightPermissionBatteryTitle,
                          granted: status.batteryUnrestricted,
                          grantedLabel:
                              l10n.androidFlightPermissionBatteryUnrestricted,
                          missingLabel: l10n
                              .androidFlightPermissionBatteryNotUnrestricted,
                          openLabel: l10n.androidFlightPermissionOpenBattery,
                          onOpen: () => unawaited(
                            _openAndroidPermissionSettings(location: false),
                          ),
                          recheckLabel: l10n.androidFlightPermissionRecheck,
                          onRecheck: () => unawaited(
                            _refreshAndroidPermissionDialogStatus(
                              location: false,
                            ),
                          ),
                          l10n: l10n,
                        ),
                        const Divider(),
                        Text(l10n.androidFlightPermissionsLocationWarning),
                        const SizedBox(height: 8),
                        _androidPermissionStatusRow(
                          title: l10n.androidFlightPermissionLocationTitle,
                          granted: status.backgroundLocationGranted,
                          grantedLabel: l10n.androidFlightPermissionGranted,
                          missingLabel: l10n.androidFlightPermissionMissing,
                          openLabel: l10n.androidFlightPermissionOpenLocation,
                          onOpen: () => unawaited(
                            _openAndroidPermissionSettings(location: true),
                          ),
                          l10n: l10n,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.androidFlightPermissionsOemNote,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 8),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: dontAskAgain,
                          title: Text(
                            l10n.androidFlightPermissionsDisablePrompt,
                          ),
                          onChanged: (value) => setDialogState(
                            () => dontAskAgain = value ?? false,
                          ),
                        ),
                      ],
                    ),
                  ),
                  actions: [
                    FilledButton(
                      onPressed: () => Navigator.of(dialogContext).pop(
                        dontAskAgain
                            ? AndroidPermissionPromptChoice
                                  .dismissAndDontAskAgain
                            : AndroidPermissionPromptChoice.dismiss,
                      ),
                      child: Text(l10n.done),
                    ),
                  ],
                );
              },
            ),
          ) ??
          AndroidPermissionPromptChoice.dismiss;
    } finally {
      _androidPermissionRationaleVisible = false;
      _androidPermissionDialogSetState = null;
      _androidPermissionDialogStatus = null;
      if (mounted) unawaited(_showAppUpdatePrompt());
    }
  }

  void _onVerticalSpeedSettingsChanged() {
    _transformer.setVerticalSpeedWindow(
      VerticalSpeedSettings.instance.verticalSpeedWindow,
    );
  }

  /// Checks the current objective at the takeoff transition without replacing
  /// the pilot's manually selected objective with a nearest turnpoint.
  void _onFlightTransition(FlightTransition transition) {
    if (transition.kind != FlightTransitionKind.takeoff) return;
    final store = CompetitionTaskStore.instance;
    if (!store.hasTask) return;
    final point = TakeoffReference.instance.point;
    final lat = point?.latitude ?? transition.track?.takeoffLatitude;
    final lon = point?.longitude ?? transition.track?.takeoffLongitude;
    if (lat == null || lon == null) return;
    store.updatePosition(lat, lon);
  }

  void _onFlightRecorderChanged() {
    if (!_flightRecorder.hasPendingLandingConfirmation ||
        _landingPromptVisible) {
      return;
    }
    _landingPromptVisible = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final context = _navigatorKey.currentContext;
      if (!mounted || context == null) {
        _landingPromptVisible = false;
        return;
      }
      final l10n = AppLocalizations.of(context);
      final landed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: Text(l10n.flightLandingDetectedTitle),
          content: Text(l10n.flightLandingDetectedBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.flightLandingStillFlying),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.flightLandingConfirm),
            ),
          ],
        ),
      );
      _landingPromptVisible = false;
      _flightRecorder.resolveLandingConfirmation(landed == true);
      if (mounted && landed == true) {
        unawaited(_showAppUpdatePrompt(landingNotification: true));
      }
    });
  }

  /// Restores the persisted flight log, then offers any recording that the
  /// crash-safe journal salvaged from an interrupted flight.
  Future<void> _restoreFlightLogAndCheckRecovery() async {
    await _flightRecorder.loadPersisted();
    if (!mounted) return;
    final interrupted = await _flightRecorder.recoverInterrupted();
    if (!mounted || interrupted.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _navigatorKey.currentContext;
      if (!mounted || context == null) return;
      unawaited(_showFlightRecoveryPrompt(context, interrupted));
    });
  }

  Future<void> _showFlightRecoveryPrompt(
    BuildContext context,
    List<InterruptedFlight> interrupted,
  ) async {
    final l10n = AppLocalizations.of(context);
    final choice = await showFlightRecoveryDialog(
      context,
      flights: interrupted,
      // Pulling the missing records needs the account that owns them.
      serverSyncAvailable: ParaBeaconAccountService.instance.isSignedIn,
    );
    if (!mounted || choice == null) return;

    if (choice == FlightRecoveryChoice.discard) {
      await _flightRecorder.discardInterrupted(interrupted);
      AppNotice.show(l10n.flightRecoveryDiscarded);
      return;
    }

    final restored = _flightRecorder.restoreInterrupted(interrupted);
    if (restored > 0) {
      AppNotice.show(l10n.flightRecoveryRestored(restored));
    }

    if (choice == FlightRecoveryChoice.restoreAndSyncServer) {
      // The local recording is already safe at this point; anything the server
      // holds but this device never wrote (an older, previously synced flight)
      // is pulled in as a best-effort second step.
      AppNotice.show(l10n.flightsImportingParaBeaconServer);
      try {
        final result = await FlightLogSyncService.instance.importTracks();
        if (!mounted) return;
        AppNotice.show(
          l10n.flightsImportParaBeaconServerResult(
            result.added,
            result.skipped,
            result.failed,
          ),
        );
      } catch (error) {
        if (!mounted) return;
        AppNotice.show(l10n.flightsParaBeaconServerFailed('$error'));
      }
    }
  }

  void _onFlightBatteryAlert(
    FlightBatteryAlert alert,
    FlightTrack? savedTrack,
  ) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _navigatorKey.currentContext;
      if (!mounted || context == null) return;
      final l10n = AppLocalizations.of(context);
      final level = DeviceBatteryService.instance.level ?? 0;
      switch (alert) {
        case FlightBatteryAlert.warning:
          AppNotice.show(
            l10n.flightBatteryWarning(level),
            duration: const Duration(seconds: 10),
          );
          unawaited(
            VarioAudioService.instance.playChime().catchError((Object _) {}),
          );
          unawaited(
            speakPhoneBatteryAnnouncement(
              critical: false,
              level: level,
            ).catchError((Object _) => false),
          );
        case FlightBatteryAlert.critical:
          unawaited(_showBatteryCriticalPrompt(context, l10n, level));
          unawaited(
            speakPhoneBatteryAnnouncement(
              critical: true,
              level: level,
            ).catchError((Object _) => false),
          );
      }
    });
  }

  Future<void> _showBatteryCriticalPrompt(
    BuildContext context,
    AppLocalizations l10n,
    int level,
  ) {
    final backupPath = FlightBatteryGuard.instance.lastSafetyExportPath;
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.battery_alert_outlined),
        title: Text(l10n.flightBatteryCriticalTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.flightBatteryCriticalBody(level)),
            if (backupPath != null) ...[
              const SizedBox(height: 12),
              SelectableText(
                l10n.flightBatteryCriticalBackup(backupPath),
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
            ],
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.done),
          ),
        ],
      ),
    );
  }

  Future<void> _checkForAppUpdateAfter(Future<void> startupPrompt) async {
    await startupPrompt;
    final updater = AppUpdateService.instance;
    await updater.restorePendingUpdate();
    await _checkForAppUpdate();
  }

  Future<void> _checkForAppUpdate() async {
    final updater = AppUpdateService.instance;
    await updater.checkForUpdate();
    _updateAppUpdateMonitor();
    await _showAppUpdatePrompt();
    _updateAppUpdateMonitor();
  }

  void _updateAppUpdateMonitor() {
    final updater = AppUpdateService.instance;
    final needsMonitoring = updater.status == AppUpdateStatus.waitingForWifi;
    if (!mounted ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
        !needsMonitoring) {
      _appUpdateMonitor?.cancel();
      _appUpdateMonitor = null;
      return;
    }
    _appUpdateMonitor ??= Timer.periodic(
      const Duration(seconds: 30),
      (_) => unawaited(_pollAppUpdate()),
    );
  }

  Future<void> _pollAppUpdate() async {
    if (_appUpdateMonitorBusy || !mounted) return;
    _appUpdateMonitorBusy = true;
    try {
      final updater = AppUpdateService.instance;
      if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }
      if (updater.status == AppUpdateStatus.waitingForWifi) {
        await updater.downloadAvailableUpdate();
        if (updater.status == AppUpdateStatus.waitingForWifi) {
          await _showAppUpdatePrompt();
        }
      }
      if (updater.hasPendingInstall) await _showAppUpdatePrompt();
    } finally {
      _appUpdateMonitorBusy = false;
      _updateAppUpdateMonitor();
    }
  }

  Future<void> _notifyAppUpdateReady(
    AppUpdateRelease release, {
    bool force = false,
  }) async {
    if (!force && _updateReadyNotifiedVersionCode == release.versionCode) {
      return;
    }
    final context = _navigatorKey.currentContext;
    if (context == null || !context.mounted) return;
    _updateReadyNotifiedVersionCode = release.versionCode;
    final l10n = AppLocalizations.of(context);
    final body = l10n.appUpdateDownloadedBody(release.versionName);
    var shown = await AppUpdateService.instance.showUpdateReadyNotification(
      title: l10n.appUpdateAvailableTitle,
      body: body,
    );
    if (!shown && await ChatNotificationService.instance.requestPermission()) {
      shown = await AppUpdateService.instance.showUpdateReadyNotification(
        title: l10n.appUpdateAvailableTitle,
        body: body,
      );
    }
    if (!shown) AppNotice.show(body, duration: const Duration(seconds: 8));
  }

  Future<void> _showAppUpdatePrompt({bool landingNotification = false}) async {
    if (!mounted ||
        _appUpdatePromptVisible ||
        _landingPromptVisible ||
        _androidPermissionRationaleVisible ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    final updater = AppUpdateService.instance;
    final release = updater.availableRelease;
    final status = updater.status;
    if (release == null || _deferredAppUpdatePromptUntilLaunch) {
      return;
    }
    if (status == AppUpdateStatus.waitingForWifi) {
      if (!await updater.isMobileDataConnected() || !mounted) return;
      final promptKey = '${release.versionCode}:mobile-data';
      if (_lastAppUpdatePromptKey == promptKey) return;
      final context = _navigatorKey.currentContext;
      if (!mounted || context == null || !context.mounted) return;
      final l10n = AppLocalizations.of(context);
      _appUpdatePromptVisible = true;
      _lastAppUpdatePromptKey = promptKey;
      String? action;
      try {
        action = await showDialog<String>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(l10n.appUpdateAvailableTitle),
            content: Text(l10n.appUpdateMobileDataPrompt(release.versionName)),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop('later'),
                child: Text(l10n.appUpdateLater),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop('mobile'),
                child: Text(l10n.appUpdateDownloadOverMobileData),
              ),
            ],
          ),
        );
      } finally {
        _appUpdatePromptVisible = false;
      }
      if (action == 'later') {
        _deferredAppUpdatePromptUntilLaunch = true;
      }
      if (mounted && action == 'mobile') {
        await updater.downloadAvailableUpdate(allowMobileData: true);
        if (updater.status == AppUpdateStatus.waitingForWifi) {
          _lastAppUpdatePromptKey = null;
        }
        _updateAppUpdateMonitor();
      }
      return;
    }
    if (!updater.hasPendingInstall ||
        (status != AppUpdateStatus.downloaded &&
            status != AppUpdateStatus.installPermissionRequired)) {
      return;
    }
    final airplaneMode = await updater.isAirplaneModeEnabled();
    if (!mounted) return;
    if (landingNotification) {
      _appUpdateNeedsLandingNotice = false;
      await _notifyAppUpdateReady(release, force: true);
      return;
    }
    if (airplaneMode) {
      _appUpdateNeedsLandingNotice = true;
      await _notifyAppUpdateReady(release);
      return;
    }
    if (_appUpdateNeedsLandingNotice) {
      _appUpdateNeedsLandingNotice = false;
      await _notifyAppUpdateReady(release, force: true);
      return;
    }
    final promptKey = '${release.versionCode}:${status.name}';
    if (_lastAppUpdatePromptKey == promptKey) return;
    final context = _navigatorKey.currentContext;
    if (!mounted || context == null || !context.mounted) return;
    final l10n = AppLocalizations.of(context);
    _appUpdatePromptVisible = true;
    _lastAppUpdatePromptKey = promptKey;
    String? action;
    try {
      action = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l10n.appUpdateAvailableTitle),
          content: Text(
            status == AppUpdateStatus.installPermissionRequired
                ? l10n.appUpdateInstallPermissionBody
                : l10n.appUpdateDownloadedBody(release.versionName),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('later'),
              child: Text(l10n.appUpdateLater),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop('install'),
              child: Text(l10n.appUpdateInstall),
            ),
          ],
        ),
      );
    } finally {
      _appUpdatePromptVisible = false;
    }
    if (action == 'later') {
      _deferredAppUpdatePromptUntilLaunch = true;
    }
    if (mounted && action == 'install') {
      await updater.installPendingApk();
      if (updater.hasPendingInstall) _lastAppUpdatePromptKey = null;
    }
  }

  void _maintainChatPresence() {
    final lifecycleState = WidgetsBinding.instance.lifecycleState;
    if (lifecycleState != null && lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    if (ParaBeaconAccountService.instance.isSignedIn) {
      unawaited(ChatService.instance.maintainPresence());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    SessionMetricsService.instance.onLifecycleStateChanged(state);
    _gpsBridge.onAppLifecycleStateChanged(state);
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      // Leaving the foreground is the last chance to persist the in-progress
      // recording: an orderly shutdown ("battery empty") gives the app this
      // callback and then kills the process without resuming it.
      unawaited(_flightRecorder.flushToDisk());
    }
    if (state == AppLifecycleState.resumed) {
      XContestFlightUploadService.instance.onAppResumed();
      _maintainChatPresence();
      if (_androidPermissionRationaleVisible) {
        // Battery use is not auto-detected on resume; only location refreshes.
        unawaited(_refreshAndroidPermissionDialogStatus(battery: false));
      }
      // Re-assert fullscreen: some system events (permission prompts, task
      // switcher, etc.) can bring the status/nav bars back.
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      final updater = AppUpdateService.instance;
      if (updater.hasPendingInstall) {
        unawaited(_showAppUpdatePrompt());
      }
      _updateAppUpdateMonitor();
      if (updater.status == AppUpdateStatus.waitingForWifi) {
        unawaited(_pollAppUpdate());
      }
    } else {
      _appUpdateMonitor?.cancel();
      _appUpdateMonitor = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FlightDataProvider(
      transformer: _transformer,
      // Rebuild the whole app when the user picks a different theme preset or
      // language. Both are ChangeNotifiers; Listenable.merge lets a single
      // AnimatedBuilder subscribe to both and rebuild this subtree on either.
      child: AnimatedBuilder(
        animation: Listenable.merge([
          ThemeController.instance,
          LocaleController.instance,
        ]),
        builder: (context, _) {
          return MaterialApp(
            navigatorKey: _navigatorKey,
            title: 'ParaBeacon',
            debugShowCheckedModeBanner: false,
            theme: themeDataFor(ThemeController.instance.current),
            // Chosen language (null = follow the device language, resolved
            // against supportedLocales by the framework).
            locale: LocaleController.instance.current.locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            // App notices and pilot-chat alerts stay visible above every route,
            // including sheets and dialogs. The airspace banner and the
            // voice-announcement caption are not here: they live together in the
            // root navigator's overlay (`_installAppTopOverlay`), so stacking
            // order cannot put one on top of the other.
            builder: (context, child) => AppUpdateProgressOverlay(
              child: AppNoticeOverlay(
                child: ChatIncomingMessageOverlay(
                  messages: ChatService.instance.incomingChatMessages,
                  onAlert: () => unawaited(
                    VarioAudioService.instance.playChime().catchError(
                      (Object _) {},
                    ),
                  ),
                  onBackgroundMessage: (message) {
                    if (!ChatNotificationSettings.instance.allows(message)) {
                      return;
                    }
                    final l10n = AppLocalizations.of(context);
                    final sourceLabel = switch (message.scope) {
                      'public' => l10n.chatNotificationWorldwide,
                      'channel' => l10n.chatNotificationChannel,
                      'direct' => l10n.chatNotificationDirect,
                      _ => '',
                    };
                    unawaited(
                      ChatNotificationService.instance.showIncomingMessage(
                        message: message,
                        title: l10n.chatNewMessageFrom(message.senderName),
                        sourceLabel: sourceLabel,
                        body: message.text.trim().isNotEmpty
                            ? message.text
                            : switch (message.kind) {
                                'image' => l10n.chatImageMessage,
                                'voice' => l10n.chatVoiceMessage,
                                'location' => l10n.chatLocationMessage,
                                _ => '',
                              },
                        channelName: l10n.chatNotificationChannelName,
                        channelDescription:
                            l10n.chatNotificationChannelDescription,
                      ),
                    );
                  },
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
            ),
            home: const DashGridPage(),
          );
        },
      ),
    );
  }
}
