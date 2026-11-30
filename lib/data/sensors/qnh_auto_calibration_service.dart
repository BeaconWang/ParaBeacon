import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../flight_state.dart';
import 'internal_sensor_service.dart';
import 'qnh_report.dart';
import 'qnh_service.dart';

/// Resolves the position used for a QNH lookup.
typedef QnhPositionResolver =
    Future<({double latitude, double longitude})?> Function();

/// Automatic QNH retrieval and application.
///
/// Ports XCTrack Pro's `info.g` / `info.f` QNH updater to the app's existing
/// [InternalSensorService] QNH reference, and adds the persistence and
/// "auto-calibrate" switch the Flutter UI needs.
///
/// ## Behaviour ported from XCTrack
///
/// * **Refresh period** — a fetch happens at most once per hour
///   (`info.g.c = 0x36ee80` ms).
/// * **Fast retry** — after every attempt the loop sleeps 2 minutes
///   (`info.g.e = 0x1d4c0` ms) and re-checks the deadline, so an offline or
///   failed lookup is retried every ~2 min until it succeeds.
/// * **Jitter** — the wait until the next deadline gets a small random offset
///   so a fleet of devices does not poll in lockstep.
/// * **No fetch while disabled** — the loop exits ("QNH thread finished") as
///   soon as the auto-source preference is off.
///
/// ## Deliberate differences
///
/// * XCTrack schedules against the *observation* timestamp; ParaBeacon
///   schedules against the local completion time so a stale station does not
///   stall the refresh indefinitely ([lastSyncTime] is also what the UI shows).
/// * XCTrack applies a fetched QNH unconditionally (`info.g.e()` simply reads
///   the preference). ParaBeacon keeps that behaviour on the ground, but while
///   a flight is in progress a *large* jump (> [maxInFlightDeltaHpa]) is parked
///   as [pendingReport] instead of silently shifting the live altitude curve.
///   Set [protectInFlight] to `false` for strict XCTrack parity.
class QnhAutoCalibrationService extends ChangeNotifier {
  QnhAutoCalibrationService({
    QnhService? qnhService,
    InternalSensorService? sensor,
    FlightState? flightState,
    QnhPositionResolver? positionResolver,
  }) : _qnhService = qnhService ?? QnhService(),
       _sensor = sensor ?? InternalSensorService.instance,
       _flightState = flightState ?? FlightState.instance,
       _positionResolver =
           positionResolver ?? QnhAutoCalibrationService.deviceFixResolver;

  static final QnhAutoCalibrationService instance = QnhAutoCalibrationService();

  // ── Persistence keys ───────────────────────────────────────────────────────
  static const String spAutoCalibrate = 'pb.qnh.auto_calibrate';
  static const String spLastValueHpa = 'pb.qnh.last.value_hpa';
  static const String spLastSyncMs = 'pb.qnh.last.sync_ms';
  static const String spLastStation = 'pb.qnh.last.station';
  static const String spLastSource = 'pb.qnh.last.source';

  /// How often a fresh QNH is pulled while auto-calibration is on (XCTrack: 1 h).
  Duration refreshInterval = const Duration(hours: 1);

  /// Pause inserted after every attempt before the deadline is re-checked.
  /// Doubles as the offline retry interval (XCTrack: 2 min).
  Duration retryInterval = const Duration(minutes: 2);

  /// Grace period before the first lookup after launch, so the GPS bridge can
  /// produce a fix (and own the permission dialog) first.
  Duration startupDelay = const Duration(seconds: 5);

  /// Largest QNH step applied automatically while airborne, in hPa.
  double maxInFlightDeltaHpa = 5.0;

  /// Whether the in-flight guard is enforced (see class docs).
  bool protectInFlight = true;

  final QnhService _qnhService;
  final InternalSensorService _sensor;
  final FlightState _flightState;
  final QnhPositionResolver _positionResolver;
  final Random _random = Random();

  bool _autoCalibrate = true;
  bool _isFetching = false;
  bool _loaded = false;
  bool _started = false;

  QnhReport? _lastReport;
  QnhReport? _pendingReport;
  bool _pendingBlockedInFlight = false;
  QnhFailure? _lastFailure;
  DateTime? _lastSyncTime;
  Timer? _timer;
  int _fetchToken = 0;

  /// Whether a fetched QNH is applied automatically (persisted, default `true`).
  bool get autoCalibrate => _autoCalibrate;

  /// A lookup is currently in flight.
  bool get isFetching => _isFetching;

  /// The QNH the altimeter is actually using right now, in hPa.
  double get qnhHpa => _sensor.referencePressureHpa;

  /// Most recent successful report — applied or not.
  QnhReport? get lastReport => _lastReport;

  /// A report that was fetched but intentionally not applied (auto-calibration
  /// off, or blocked by the in-flight guard). The UI offers an "Apply" action.
  QnhReport? get pendingReport => _pendingReport;

  /// Whether [pendingReport] is being held back only because applying it would
  /// jump the live altitude curve mid-flight. Used by the UI to explain itself.
  bool get pendingBlockedInFlight => _pendingBlockedInFlight;

  /// Why the last lookup failed, or `null` when it succeeded.
  QnhFailure? get lastFailure => _lastFailure;

  /// Local time of the last successful lookup, or `null` before the first one.
  DateTime? get lastSyncTime => _lastSyncTime;

  /// The updater is running (auto-calibration on and [start] was called).
  bool get isRunning => _timer != null || _started;

  /// Restores the persisted preference, last value and station, then starts
  /// the periodic updater when auto-calibration is enabled.
  ///
  /// Safe to call more than once (the app calls it once from `main`, the
  /// settings sheet calls it defensively).
  Future<void> start() async {
    await load();
    _started = true;
    if (!_autoCalibrate) {
      _cancelTimer();
      return;
    }
    // Let the GPS bridge deliver its first fix (and finish its own permission
    // request) before the first lookup, instead of racing it at launch.
    _scheduleAfter(startupDelay);
  }

  /// Stops the periodic updater without changing the stored preference.
  void stop() {
    _started = false;
    _cancelTimer();
  }

  /// Reads the persisted state. Idempotent.
  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final sp = await SharedPreferences.getInstance();
      _autoCalibrate = sp.getBool(spAutoCalibrate) ?? true;

      final syncMs = sp.getInt(spLastSyncMs);
      if (syncMs != null && syncMs > 0) {
        _lastSyncTime = DateTime.fromMillisecondsSinceEpoch(syncMs);
      }

      final value = sp.getDouble(spLastValueHpa);
      final station = sp.getString(spLastStation) ?? '';
      if (value != null && value.isFinite) {
        _lastReport = QnhReport(
          qnhHpa: value,
          station: station,
          source: QnhSource.fromName(sp.getString(spLastSource)),
          observedAt: _lastSyncTime,
        );
      }
    } catch (_) {
      // Fall back to the in-memory defaults (auto-calibrate on).
    }
    notifyListeners();
  }

  /// Turns automatic application of fetched QNH values on or off, persisting
  /// the choice and starting/stopping the updater accordingly.
  ///
  /// Turning it off does not change the active QNH: the altimeter keeps the
  /// reference the pilot last set (manually or by an earlier automatic sync).
  Future<void> setAutoCalibrate(bool value) async {
    if (_autoCalibrate == value) return;
    _autoCalibrate = value;
    if (value) {
      _started = true;
      unawaited(_tick());
    } else {
      _cancelTimer();
      _pendingReport = null;
      _pendingBlockedInFlight = false;
    }
    notifyListeners();
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setBool(spAutoCalibrate, value);
    } catch (_) {
      // The in-memory choice still applies for this session.
    }
  }

  /// Fetches the QNH for the current position right now.
  ///
  /// Pass [latitude]/[longitude] to reuse a live fix (the settings sheet does
  /// this so it never triggers a fresh GPS wake-up); otherwise the injected
  /// position resolver is used.
  ///
  /// Returns the report on success, or `null` on failure — in which case
  /// [lastFailure] explains why and the active QNH is left untouched.
  ///
  /// When [autoCalibrate] is on the value is applied immediately (subject to
  /// the in-flight guard); when it is off the value is only stored as
  /// [pendingReport] for the pilot to inspect and apply.
  Future<QnhReport?> fetchNow({double? latitude, double? longitude}) async {
    if (_isFetching) return null;
    _isFetching = true;
    _lastFailure = null;
    final token = ++_fetchToken;
    notifyListeners();

    try {
      final fix = (latitude != null && longitude != null)
          ? (latitude: latitude, longitude: longitude)
          : await _positionResolver();
      if (fix == null) {
        _lastFailure = QnhFailure.noFix;
        return null;
      }

      final report = await _qnhService.fetchNearest(
        latitude: fix.latitude,
        longitude: fix.longitude,
      );
      if (token != _fetchToken) return report;

      _lastReport = report;
      _lastSyncTime = DateTime.now();
      await _persist(report);

      final outcome = await _applyIfAllowed(report);
      final applied = outcome == _ApplyOutcome.applied;
      _pendingReport = applied ? null : report;
      _pendingBlockedInFlight = outcome == _ApplyOutcome.blockedInFlight;
      return report;
    } on QnhFetchException catch (error) {
      _lastFailure = error.failure;
      // Keep the active QNH and the last known station exactly as they were.
      return null;
    } catch (_) {
      _lastFailure = QnhFailure.badResponse;
      return null;
    } finally {
      if (token == _fetchToken) {
        _isFetching = false;
        notifyListeners();
        // XCTrack sleeps 2 min after any attempt before re-checking the
        // one-hour deadline; this is also the offline retry cadence. A manual
        // fetch from the settings sheet also (re)arms the loop.
        if (_autoCalibrate) {
          _started = true;
          _scheduleAfter(retryInterval);
        }
      }
    }
  }

  /// Applies [pendingReport] to the altimeter, whatever the reason it was held
  /// back. Returns `false` when there is nothing pending or the value is out
  /// of range.
  Future<bool> applyPending() async {
    final report = _pendingReport;
    if (report == null) return false;
    final accepted = await _sensor.setReferencePressureHpa(report.qnhHpa);
    if (accepted) {
      _pendingReport = null;
      _pendingBlockedInFlight = false;
      notifyListeners();
    }
    return accepted;
  }

  /// Applies an explicit report (e.g. a manual "use this station" action).
  Future<bool> applyReport(QnhReport report) async {
    final accepted = await _sensor.setReferencePressureHpa(report.qnhHpa);
    if (accepted && _pendingReport == report) {
      _pendingReport = null;
      _pendingBlockedInFlight = false;
      notifyListeners();
    }
    return accepted;
  }

  /// The wait before the next updater tick, given [now].
  ///
  /// `Duration.zero` means "fetch now"; otherwise the remaining time until
  /// `lastSync + refreshInterval`, plus a small random jitter.
  @visibleForTesting
  Duration nextDelay(DateTime now) {
    final last = _lastSyncTime;
    if (last == null) return Duration.zero;
    final due = last.add(refreshInterval);
    if (!now.isBefore(due)) return Duration.zero;
    return due.difference(now) + Duration(milliseconds: _random.nextInt(120));
  }

  Future<void> _tick() async {
    if (!_autoCalibrate || !_started || _isFetching) return;
    final delay = nextDelay(DateTime.now());
    if (delay == Duration.zero) {
      await fetchNow();
      return;
    }
    _scheduleAfter(delay);
  }

  bool _isDue(DateTime now) =>
      _lastSyncTime == null ||
      !now.isBefore(_lastSyncTime!.add(refreshInterval));

  Future<_ApplyOutcome> _applyIfAllowed(QnhReport report) async {
    if (!_autoCalibrate) return _ApplyOutcome.autoDisabled;
    if (protectInFlight && _flightState.isFlying) {
      final delta = (_sensor.referencePressureHpa - report.qnhHpa).abs();
      if (delta > maxInFlightDeltaHpa) return _ApplyOutcome.blockedInFlight;
    }
    final accepted = await _sensor.setReferencePressureHpa(report.qnhHpa);
    return accepted ? _ApplyOutcome.applied : _ApplyOutcome.autoDisabled;
  }

  Future<void> _persist(QnhReport report) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setDouble(spLastValueHpa, report.qnhHpa);
      await sp.setString(spLastStation, report.station);
      await sp.setString(spLastSource, report.source.name);
      await sp.setInt(
        spLastSyncMs,
        (_lastSyncTime ?? DateTime.now()).millisecondsSinceEpoch,
      );
    } catch (_) {
      // Persistence is best-effort; the in-memory state stays authoritative.
    }
  }

  void _scheduleAfter(Duration delay) {
    _cancelTimer();
    if (!_autoCalibrate || !_started) return;
    _timer = Timer(delay, () {
      _timer = null;
      unawaited(_tick());
    });
  }

  void _cancelTimer() {
    _timer?.cancel();
    _timer = null;
  }

  /// One-shot device fix used by the background updater. Returns `null` when
  /// location is unavailable (desktop, permission denied, services off) so the
  /// caller reports [QnhFailure.noFix] instead of throwing.
  static Future<({double latitude, double longitude})?>
  deviceFixResolver() async {
    if (kIsWeb) return null;
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return null;
    }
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
      final cached = await Geolocator.getLastKnownPosition();
      if (cached != null) {
        return (latitude: cached.latitude, longitude: cached.longitude);
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 12),
        ),
      );
      return (latitude: position.latitude, longitude: position.longitude);
    } catch (_) {
      return null;
    }
  }

  /// Test hook: forget scheduling state between isolated tests.
  @visibleForTesting
  void debugResetScheduling() {
    _cancelTimer();
    _started = false;
    _fetchToken++;
  }

  /// Test hook: whether a lookup would run right now.
  @visibleForTesting
  bool get debugIsDue => _isDue(DateTime.now());

  @override
  void dispose() {
    _cancelTimer();
    super.dispose();
  }
}

/// Result of trying to apply a freshly fetched QNH automatically.
enum _ApplyOutcome {
  /// The reference pressure now uses the fetched value.
  applied,

  /// Auto-calibrate is off (or the value was rejected): the pilot decides.
  autoDisabled,

  /// Applying would jump the active altitude curve mid-flight.
  blockedInFlight,
}
