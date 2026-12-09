import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'airspace_alert/airspace_alert_engine.dart';
import 'airspace_alert/airspace_alert_suppression.dart';
import 'airspace_alert/airspace_alert_zone.dart';
import 'flight_data.dart';

/// A silenced airspace together with the volume it refers to, for the management
/// list ("view / restore dismissed airspaces").
@immutable
class SilencedAirspace {
  const SilencedAirspace({required this.zoneId, required this.entry});

  final String zoneId;
  final AirspaceSuppressionEntry entry;

  /// Whether this silencing is still in effect.
  bool isActiveAt(DateTime now) => entry.isActiveAt(now);
}

/// Application-level holder for the airspace alert feature (singleton).
///
/// Responsibilities, deliberately split from the pure engine:
///  * owns the persisted [AirspaceAlertSettings] and snooze/dismiss bookkeeping;
///  * runs the engine on a throttled telemetry feed and publishes one
///    [AirspaceAlertState], deduplicated by [AirspaceAlertState.signature] so
///    high-frequency fixes cannot flood listeners;
///  * exposes the quick actions used by the banner and the settings sheet.
///
/// The geometry and the tier decision itself live in
/// `lib/data/airspace_alert/airspace_alert_engine.dart` and are pure Dart, so
/// they are exercised by `test/airspace_alert_engine_test.dart` without any
/// widget, timer or storage involved.
class AirspaceAlertStore extends ChangeNotifier {
  AirspaceAlertStore._();

  static final AirspaceAlertStore instance = AirspaceAlertStore._();

  @visibleForTesting
  AirspaceAlertStore.forTesting();

  static const String _settingsKey = 'pb.airspaceAlert.settings.v1';
  static const String _suppressionKey = 'pb.airspaceAlert.suppression.v1';

  /// Minimum spacing between two engine runs.
  ///
  /// GPS/vario feeds can deliver 5–20 updates per second; the alert geometry is
  /// cheap but the banner must not re-layout that often, and audio must be
  /// driven by *state transitions*, not samples.
  static const Duration minimumEvaluationInterval = Duration(milliseconds: 200);

  final AirspaceAlertEngine _engine = const AirspaceAlertEngine();

  AirspaceAlertSettings _settings = const AirspaceAlertSettings();
  AirspaceAlertState _state = AirspaceAlertState.empty;
  AirspaceAlertSuppression _suppression = AirspaceAlertSuppression.none;

  /// Last known volume per id, so a silenced airspace can still be named after
  /// it left the "nearby" set.
  final Map<String, AirspaceZone> _knownZones = {};

  DateTime? _lastEvaluationAt;
  bool _loaded = false;
  Future<void>? _loading;

  AirspaceAlertSettings get settings => _settings;

  AirspaceAlertState get state => _state;

  AirspaceAlertSuppression get suppression => _suppression;

  bool get isLoaded => _loaded;

  /// Bumped whenever the persisted suppression set changes, so management UIs
  /// can cheaply invalidate derived lists.
  int get suppressionRevision => _suppressionRevision;
  int _suppressionRevision = 0;

  /// The volume behind [AirspaceZone.id], when it has been seen.
  AirspaceZone? zoneById(String id) => _knownZones[id];

  /// Volumes currently silenced (snoozed or dismissed for today), soonest
  /// expiry first.
  List<SilencedAirspace> silencedAirspaces({DateTime? now}) {
    final at = (now ?? DateTime.now()).toLocal();
    return [
      for (final entry in _suppression.entriesAt(at))
        SilencedAirspace(zoneId: entry.zoneId, entry: entry),
    ];
  }

  /// Whether the currently triggered volume could not warn because it was
  /// silenced (used by the "alerts silenced" hint).
  bool get hasSilencedZones => _suppression.isNotEmpty;

  Future<void> load() {
    if (_loaded) return Future<void>.value();
    return _loading ??= _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawSettings = prefs.getString(_settingsKey);
      if (rawSettings != null && rawSettings.isNotEmpty) {
        _settings = AirspaceAlertSettings.fromJson(jsonDecode(rawSettings));
      }
      final rawSuppression = prefs.getString(_suppressionKey);
      if (rawSuppression != null && rawSuppression.isNotEmpty) {
        _suppression = AirspaceAlertSuppression.fromJson(
          jsonDecode(rawSuppression),
        ).prune(DateTime.now());
      }
    } catch (_) {
      // Keep the safe in-memory defaults; the feature must never block startup.
    } finally {
      _loaded = true;
      _loading = null;
      notifyListeners();
    }
  }

  /// Replaces the settings and persists them.
  ///
  /// Comparison is by serialized value, so dragging a slider (which only fires
  /// on discrete steps) does not rewrite shared preferences or notify listeners
  /// with an identical configuration.
  Future<void> updateSettings(AirspaceAlertSettings next) async {
    final encoded = jsonEncode(next.toJson());
    if (encoded == jsonEncode(_settings.toJson())) return;
    _settings = next;
    // Switching the feature off must clear an alert that is already showing,
    // even if telemetry has stopped arriving (so no next evaluation clears it).
    if (!next.enabled && _state.tier.isAlert) {
      _state = AirspaceAlertState(
        tier: AirspaceAlertTier.clear,
        blockReason: AirspaceAlertBlockReason.disabled,
        evaluatedAt: DateTime.now(),
      );
    }
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_settingsKey, encoded);
    } catch (_) {
      // The in-memory settings stay active for this session.
    }
  }

  /// Runs the engine for one telemetry sample.
  ///
  /// Returns true when the published state changed (i.e. listeners were
  /// notified). [zones] may be the whole dataset: the engine bounds the work
  /// itself. Pass [force] to bypass the throttle (tests, manual refresh).
  bool evaluate({
    required AirspaceAlertInput input,
    required List<AirspaceZone> zones,
    DateTime? now,
    bool force = false,
  }) {
    final at = (now ?? input.timestamp ?? DateTime.now()).toLocal();
    final last = _lastEvaluationAt;
    if (!force && last != null) {
      final elapsed = at.difference(last);
      // A clock that jumped backwards (time sync) must not freeze the feature.
      if (!elapsed.isNegative && elapsed < minimumEvaluationInterval) {
        return false;
      }
    }
    _lastEvaluationAt = at;

    for (final zone in zones) {
      _knownZones[zone.id] = zone;
    }

    final pruned = _suppression.prune(at);
    if (!identical(pruned, _suppression)) {
      _suppression = pruned;
      _suppressionRevision++;
    }

    final next = _engine.evaluate(
      input: input,
      zones: zones,
      settings: _settings,
      suppression: _suppression,
      now: at,
    );
    if (next == _state) {
      // Still publish the fresh sample time so "last checked" indicators can
      // advance without a rebuild storm.
      _state = _state.copyWith(evaluatedAt: next.evaluatedAt);
      return false;
    }
    _state = next;
    notifyListeners();
    return true;
  }

  /// Clears the current alert without touching snooze/dismiss bookkeeping.
  ///
  /// Used when telemetry stops (flight ended, permissions revoked) so a stale
  /// intrusion banner cannot linger.
  void reset({AirspaceAlertBlockReason reason = AirspaceAlertBlockReason.none}) {
    final next = AirspaceAlertState(
      tier: AirspaceAlertTier.clear,
      blockReason: reason,
      altitude: _state.altitude,
      evaluatedAt: DateTime.now(),
    );
    if (next == _state && _state.tier == AirspaceAlertTier.clear) return;
    _state = next;
    _lastEvaluationAt = null;
    notifyListeners();
  }

  /// Silences the currently triggered volume for [duration] (defaults to the
  /// configured 15 minutes).
  Future<void> snoozeActive({Duration? duration, DateTime? now}) async {
    final zone = _state.zone;
    if (zone == null) return;
    await snoozeZone(zone.id, duration: duration, now: now);
  }

  /// Silences a specific volume.
  Future<void> snoozeZone(
    String zoneId, {
    Duration? duration,
    DateTime? now,
  }) async {
    final at = (now ?? DateTime.now()).toLocal();
    _applySuppression(
      _suppression.snooze(
        zoneId,
        at,
        duration: duration ?? _settings.snoozeDuration,
      ),
    );
    // Suppressed volumes are dropped by the engine, so the banner clears on the
    // next evaluation; do it immediately so the tap feels instant.
    _recheckWithoutZone(zoneId, at);
    await _persistSuppression();
  }

  /// Dismisses the currently triggered volume for the rest of the local day.
  Future<void> dismissActiveForToday({DateTime? now}) async {
    final zone = _state.zone;
    if (zone == null) return;
    await dismissZoneForToday(zone.id, now: now);
  }

  /// Dismisses a specific volume for the rest of the local day.
  Future<void> dismissZoneForToday(String zoneId, {DateTime? now}) async {
    final at = (now ?? DateTime.now()).toLocal();
    _applySuppression(_suppression.dismissForToday(zoneId, at));
    _recheckWithoutZone(zoneId, at);
    await _persistSuppression();
  }

  /// Restores one silenced volume immediately.
  Future<void> restoreZone(String zoneId) async {
    _applySuppression(_suppression.restore(zoneId));
    await _persistSuppression();
  }

  /// Restores everything (snoozes and day dismissals).
  Future<void> restoreAll() async {
    _applySuppression(_suppression.restoreAll());
    await _persistSuppression();
  }

  void _applySuppression(AirspaceAlertSuppression next) {
    if (identical(next, _suppression)) return;
    _suppression = next;
    _suppressionRevision++;
    notifyListeners();
  }

  /// Immediately clears the banner if [zoneId] was the triggered volume, so the
  /// quick action does not wait for the next position sample.
  void _recheckWithoutZone(String zoneId, DateTime at) {
    if (_state.zone?.id != zoneId) return;
    _state = AirspaceAlertState(
      tier: AirspaceAlertTier.clear,
      blockReason: AirspaceAlertBlockReason.none,
      altitude: _state.altitude,
      suppressedCount: 1,
      evaluatedAt: at,
    );
    notifyListeners();
  }

  Future<void> _persistSuppression() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _suppressionKey,
        jsonEncode(_suppression.toJson()),
      );
    } catch (_) {
      // The in-memory suppression stays active for this session.
    }
  }

  /// Builds the engine input from a telemetry snapshot, honouring the alert's
  /// own altitude-reference setting.
  ///
  /// Airspace bands are metres MSL, so barometric altitude is preferred when
  /// the pilot configured it *and* a barometer is contributing; otherwise the
  /// GPS geometric altitude is used and, failing both, the app's effective
  /// altitude (which already prefers baro then GPS).
  static AirspaceAlertInput inputFromFlightData(
    FlightData data, {
    AirspaceAlertSettings settings = const AirspaceAlertSettings(),
    DateTime? now,
  }) {
    final baro = data.baroAltitude;
    final gps = data.gpsAltitude;
    final double altitudeMslM;
    final String label;
    switch (settings.altitudeSource) {
      case AirspaceAltitudeSource.barometric:
        if (baro != null) {
          altitudeMslM = baro;
          label = 'baro';
        } else if (gps != null) {
          altitudeMslM = gps;
          label = 'gps';
        } else {
          altitudeMslM = data.altitude;
          label = 'msl';
        }
      case AirspaceAltitudeSource.gps:
        if (gps != null) {
          altitudeMslM = gps;
          label = 'gps';
        } else if (baro != null) {
          altitudeMslM = baro;
          label = 'baro';
        } else {
          altitudeMslM = data.altitude;
          label = 'msl';
        }
      case AirspaceAltitudeSource.automatic:
        if (baro != null) {
          altitudeMslM = baro;
          label = 'baro';
        } else if (gps != null) {
          altitudeMslM = gps;
          label = 'gps';
        } else {
          altitudeMslM = data.altitude;
          label = 'msl';
        }
    }

    return AirspaceAlertInput(
      latitude: data.latitude,
      longitude: data.longitude,
      altitudeMslM: altitudeMslM,
      altitudeSource: settings.altitudeSource,
      altitudeLabel: label,
      groundSpeedKmh: data.hasGroundSpeed && data.groundSpeed.isFinite
          ? data.groundSpeed
          : 0,
      trackDeg: data.heading.isFinite ? data.heading : 0,
      verticalSpeedMps: data.verticalSpeed.isFinite ? data.verticalSpeed : 0,
      hasFix: data.hasFix,
      hasTrack: data.hasHeading,
      gpsAccuracyM: data.gpsAccuracy,
      timestamp: (now ?? data.gpsTimestamp ?? data.timestamp ?? DateTime.now())
          .toLocal(),
    );
  }
}
