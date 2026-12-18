import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../data/competition/competition_task.dart' show TurnpointRole;
import '../data/competition/competition_task_store.dart';
import '../data/device_battery_service.dart';
import '../data/flight_data.dart';
import '../data/flight_recorder.dart';
import '../data/flight_state.dart';
import '../data/geo_math.dart';
import '../data/landing_point_store.dart';
import '../data/sun_times.dart';
import '../data/takeoff_reference.dart';
import '../data/thermal_detector.dart';
import '../theme/locale_controller.dart';
import 'altitude_announcement_settings.dart';
import 'altitude_announcement_speaker.dart';
import 'announcement_template.dart';
import 'announcement_triggers.dart';
import 'custom_announcement_rule.dart';
import 'vario_audio_service.dart';
import 'vario_ducking.dart';

/// Turns flight events into voice announcements:
///
///  * **Takeoff / continue flight / landing** — spoken after a notification
///    ding when the corresponding flight transition occurs. Landing is allowed
///    to speak after the flight state has switched off.
///  * **Glide dead zone** — during a flight, spoken after the vertical speed
///    has stayed in the (silent) dead zone for the configured delay, then
///    repeated at the configured interval while it stays there.
///  * **Altitude record** — during a flight, spoken immediately when the
///    altitude exceeds the highest altitude recorded so far; consecutive
///    records are spaced by at least the configured interval.
///  * **Safety** — sensor battery, GPS loss/recovery, low AGL and strong sink.
///  * **Navigation** — landing point approach/arrival, competition turnpoints,
///    task completion and takeoff distance.
///  * **Timed** — periodic summary, flight time/distance milestones, sunset.
///  * **Thermal** — optional thermal detection.
class AltitudeAnnouncementBridge {
  AltitudeAnnouncementBridge({
    required this.source,
    AltitudeAnnouncementSpeaker? speaker,
    AltitudeAnnouncementSettings? settings,
    VarioDuckingController? ducking,
    FlightState? flightState,
    FlightRecorder? recorder,
    LandingPointStore? landingPoints,
    CompetitionTaskStore? taskStore,
    ThermalDetector? thermalDetector,
    Future<void> Function()? chime,
    DateTime Function()? now,
  }) : _speaker = speaker ?? AltitudeAnnouncementSpeaker.instance,
       _settings = settings ?? AltitudeAnnouncementSettings.instance,
       _ducking = ducking ?? VarioDuckingController(),
       _flightState = flightState ?? FlightState.instance,
       _recorder = recorder ?? FlightRecorder.instance,
       _landingPoints = landingPoints ?? LandingPointStore.instance,
       _taskStore = taskStore ?? CompetitionTaskStore.instance,
       _thermalDetector = thermalDetector ?? ThermalDetector(),
       _chime = chime ?? playAnnouncementChime,
       _now = now ?? DateTime.now;

  final FlightDataView source;
  final AltitudeAnnouncementSpeaker _speaker;
  final AltitudeAnnouncementSettings _settings;
  final VarioDuckingController _ducking;
  final FlightState _flightState;
  final FlightRecorder _recorder;
  final LandingPointStore _landingPoints;
  final CompetitionTaskStore _taskStore;
  final ThermalDetector _thermalDetector;
  final Future<void> Function() _chime;
  final DateTime Function() _now;

  /// How long a takeoff / continue announcement may wait for a running one.
  static const _transitionBusyTimeout = Duration(seconds: 10);

  final DwellTrigger _glide = DwellTrigger();
  final AltitudeRecordTrigger _record = AltitudeRecordTrigger();
  final DwellTrigger _gpsLostTrigger = DwellTrigger(
    rearmDelay: const Duration(seconds: 1),
  );
  final DwellTrigger _gpsRestoredTrigger = DwellTrigger(
    rearmDelay: const Duration(seconds: 1),
  );
  final DwellTrigger _sensorBatteryTrigger = DwellTrigger();
  final DwellTrigger _lowAglTrigger = DwellTrigger();
  final DwellTrigger _strongSinkTrigger = DwellTrigger();
  final DwellTrigger _takeoffFarTrigger = DwellTrigger();
  final Map<AnnouncementEvent, Timer> _timers = {};
  final Set<AnnouncementEvent> _inProgress = {};
  final Map<int, _CustomAnnouncementState> _customStates = {};
  final Map<int, Timer> _customTimers = {};
  final Set<int> _customInProgress = {};
  StreamSubscription<FlightTransition>? _transitionSubscription;

  /// Highest altitude of the current (or just completed) flight.
  double _flightMaxAltitude = double.nan;
  bool _attached = false;
  bool _wasFlying = false;
  bool? _wasEnabled;
  bool? _wasRecordEnabled;
  AltitudeRecordScope? _lastRecordScope;

  bool _gpsLostLatched = false;
  DateTime? _periodicLastAt;
  int _nextTimeMilestoneMinutes =
      AltitudeAnnouncementSettings.milestoneTimeMinutes;
  double _nextDistanceMilestoneMeters =
      AltitudeAnnouncementSettings.milestoneDistanceMeters;
  DateTime? _sunsetDay;
  int _sunsetAnnouncedThreshold = 0;
  String? _landingApproachPointId;
  String? _landingReachedPointId;
  bool _taskTracking = false;
  int? _taskLastReached;
  String? _taskLastNextKey;
  bool _taskLastFinished = false;
  bool _thermalAnnounced = false;
  DateTime? _thermalLastSeenAt;

  void attach() {
    if (_attached) return;
    _attached = true;
    _settings.addListener(_onSettingsChanged);
    _speaker.addListener(_onSpeechAvailabilityChanged);
    unawaited(
      _settings.load().then((_) {
        if (!_attached) return;
        _onSettingsChanged();
      }),
    );
    _wasFlying = _flightState.isFlying;
    _flightState.addListener(_onFlightStateChanged);
    source.addListener(_onData);
    _landingPoints.addListener(_onAuxiliaryChanged);
    _taskStore.addListener(_onAuxiliaryChanged);
    _transitionSubscription = _recorder.transitions.listen(_onTransition);
    // Also covers the test announcements, which go through the same speaker.
    _ducking.attach();
    _wasRecordEnabled = _settings.recordEnabled;
    _lastRecordScope = _settings.recordScope;
    _onData();
  }

  void _onAuxiliaryChanged() {
    if (_attached) _onData();
  }

  void _onFlightStateChanged() {
    final isFlying = _flightState.isFlying;
    if (isFlying == _wasFlying) return;
    _wasFlying = isFlying;
    if (isFlying) return;

    _resetFlightAnnouncementState();
    _resetCustomRules();
    if (_speaker.speaking.value) unawaited(_speaker.stop());
  }

  void _onSettingsChanged() {
    final anyEnabled = _settings.announcementsEnabled;
    final becameEnabled = anyEnabled && _wasEnabled != true;
    _wasEnabled = anyEnabled;

    if (!_settings.announcementsEnabled) {
      _resetFlightAnnouncementState();
      _resetCustomRules();
      if (_speaker.speaking.value) unawaited(_speaker.stop());
    }
    if (!_settings.glideEnabled) {
      _resetDwell(AnnouncementEvent.glide, _glide);
    }
    if (!_settings.recordEnabled) {
      _cancelTimer(AnnouncementEvent.altitudeRecord);
    }
    if (!_settings.gpsAnnouncementsEnabled) {
      _resetDwell(AnnouncementEvent.gpsLost, _gpsLostTrigger);
      _resetDwell(AnnouncementEvent.gpsRestored, _gpsRestoredTrigger);
    }
    if (!_settings.sensorBatteryAnnouncementsEnabled) {
      _resetDwell(AnnouncementEvent.sensorBatteryLow, _sensorBatteryTrigger);
    }
    if (!_settings.lowAglEnabled) {
      _resetDwell(AnnouncementEvent.lowAgl, _lowAglTrigger);
    }
    if (!_settings.strongSinkEnabled) {
      _resetDwell(AnnouncementEvent.strongSink, _strongSinkTrigger);
    }
    if (!_settings.takeoffDistanceEnabled) {
      _resetDwell(AnnouncementEvent.takeoffPointFar, _takeoffFarTrigger);
    }
    if (!_settings.landingPointAnnouncementsEnabled) {
      _landingApproachPointId = null;
      _landingReachedPointId = null;
      _cancelTimer(AnnouncementEvent.landingPointApproach);
      _cancelTimer(AnnouncementEvent.landingPointReached);
    }
    if (!_settings.taskAnnouncementsEnabled) {
      _resetTaskTracking();
      _cancelTimer(AnnouncementEvent.taskNextTurnpoint);
      _cancelTimer(AnnouncementEvent.taskTurnpointReached);
      _cancelTimer(AnnouncementEvent.taskFinished);
    }
    if (!_settings.periodicSummaryEnabled) {
      _periodicLastAt = null;
      _cancelTimer(AnnouncementEvent.periodicSummary);
    }
    if (!_settings.milestoneAnnouncementsEnabled) {
      _nextTimeMilestoneMinutes =
          AltitudeAnnouncementSettings.milestoneTimeMinutes;
      _nextDistanceMilestoneMeters =
          AltitudeAnnouncementSettings.milestoneDistanceMeters;
    }
    if (!_settings.thermalAnnouncementsEnabled) {
      _thermalDetector.reset();
      _thermalAnnounced = false;
      _thermalLastSeenAt = null;
    }

    final recordTurnedOn = _settings.recordEnabled && _wasRecordEnabled != true;
    final scopeChanged = _settings.recordScope != _lastRecordScope;
    _wasRecordEnabled = _settings.recordEnabled;
    _lastRecordScope = _settings.recordScope;
    if ((recordTurnedOn || scopeChanged) && _flightState.isFlying) {
      _resetRecord(includeCurrentFlight: true);
    }

    if (becameEnabled) {
      // Bind the engine and pick a voice before the first announcement is due.
      unawaited(_warmUpSpeaker());
    }
    _onData();
  }

  Future<void> _warmUpSpeaker() async {
    await _speaker.warmUp(announcementLanguageFor(_firstTemplate()));
    if (_attached && _speaker.availability == SpeechAvailability.unavailable) {
      _settings.setAnnouncementsEnabled(false);
    }
  }

  void _onSpeechAvailabilityChanged() {
    if (_attached && _speaker.availability == SpeechAvailability.unavailable) {
      _settings.setAnnouncementsEnabled(false);
    }
  }

  String? _firstTemplate() {
    for (final event in AnnouncementEvent.values) {
      final template = _settings.templateFor(event);
      if (template != null) return template;
    }
    for (final rule in _settings.customRules) {
      if (rule.enabled && rule.content.isNotEmpty) return rule.content;
    }
    return null;
  }

  // ── Takeoff / landing ─────────────────────────────────────────────────────

  void _onTransition(FlightTransition transition) {
    if (!_attached) return;
    final AnnouncementEvent event;
    switch (transition.kind) {
      case FlightTransitionKind.takeoff:
        _flightMaxAltitude = double.nan;
        _resetFlightAnnouncementState();
        _resetRecord(includeCurrentFlight: false);
        event = AnnouncementEvent.takeoff;
      case FlightTransitionKind.resumedTakeoff:
        // Same flight record: keep its maximum altitude and record state.
        event = AnnouncementEvent.continueFlight;
      case FlightTransitionKind.landing:
        _resetFlightAnnouncementState();
        event = AnnouncementEvent.landing;
    }
    if (!_settings.takeoffLandingEnabled) return;
    unawaited(
      _announce(
        event,
        _valuesFor(source.data, track: transition.track),
        waitIfBusy: true,
      ),
    );
  }

  // ── Live data ─────────────────────────────────────────────────────────────

  void _onData() {
    if (!_attached) return;
    final data = source.data;
    final now = _now();
    final flying = _flightState.isFlying;
    final hasAltitude = _hasAltitude(data);
    if (flying && hasAltitude && !(_flightMaxAltitude >= data.altitude)) {
      _flightMaxAltitude = data.altitude;
    }
    final values = _valuesFor(data);
    _evaluateGlide(now, data, flying);
    _evaluateRecord(now, data, flying && hasAltitude);
    _evaluateCustomRules(now, data, flying, values);
    _evaluateSafety(now, data, flying, values);
    _evaluateNavigation(now, data, flying, values);
    _evaluateTimed(now, data, flying, values);
    _evaluateThermal(now, data, flying, values);
  }

  void _evaluateGlide(DateTime now, FlightData data, bool flying) {
    final speed = data.verticalSpeed;
    if (!_settings.announcementsEnabled ||
        !_settings.glideEnabled ||
        !flying ||
        !speed.isFinite) {
      _resetDwell(AnnouncementEvent.glide, _glide);
      return;
    }
    final inside =
        speed >= _settings.glideMinimum && speed <= _settings.glideMaximum;
    final dwell = _settings.glideDelay;
    final repeat = _settings.glideRepeat;
    final due = _glide.update(
      now,
      inside: inside,
      rearming: !inside,
      dwell: dwell,
      repeatEvery: repeat,
    );
    if (due) {
      _cancelTimer(AnnouncementEvent.glide);
      if (_inProgress.contains(AnnouncementEvent.glide)) {
        // Previous one still speaking (long text / short interval): repeat
        // as soon as it has finished.
        _glide.rearm();
        return;
      }
      unawaited(
        _announce(
          AnnouncementEvent.glide,
          _valuesFor(data),
          onDone: (spoken) => _rearmAfterFailure(_glide, spoken),
        ),
      );
      return;
    }
    _scheduleRecheckIn(
      AnnouncementEvent.glide,
      _glide.pendingFor(now, dwell, repeat),
    );
  }

  void _evaluateRecord(DateTime now, FlightData data, bool track) {
    if (!track) return;
    // The peak is tracked even while the announcement is off, so enabling it
    // mid-flight compares against the whole flight so far.
    final enabled = _settings.announcementsEnabled && _settings.recordEnabled;
    final interval = _settings.recordInterval;
    final due = _record.update(
      data.altitude,
      now,
      minInterval: interval,
      announce:
          enabled && !_inProgress.contains(AnnouncementEvent.altitudeRecord),
    );
    if (!enabled) return;
    if (!due) {
      // A record broken during the minimum interval is announced as soon as
      // the interval is over, even if no new sample arrives by then.
      _scheduleRecheckIn(
        AnnouncementEvent.altitudeRecord,
        _record.pendingFor(now, interval),
      );
      return;
    }
    _cancelTimer(AnnouncementEvent.altitudeRecord);
    unawaited(
      _announce(
        AnnouncementEvent.altitudeRecord,
        _valuesFor(data).copyWith(maxAltitudeMeters: _record.peak),
        onDone: (spoken) {
          // Retried on the next sample unless speech is unavailable.
          if (!spoken &&
              _speaker.availability != SpeechAvailability.unavailable) {
            _record.undoLastAnnouncement();
          }
        },
      ),
    );
  }

  void _evaluateCustomRules(
    DateTime now,
    FlightData data,
    bool flying,
    AnnouncementValues values,
  ) {
    final rules = _settings.customRules;
    final activeIds = rules.map((rule) => rule.id).toSet();
    for (final id in _customStates.keys.toList()) {
      if (!activeIds.contains(id)) {
        _customStates.remove(id)?.trigger.reset();
        _cancelCustomTimer(id);
      }
    }
    if (!_settings.announcementsEnabled || !flying) {
      _resetCustomRules();
      return;
    }

    for (final rule in rules) {
      var state = _customStates[rule.id];
      if (state == null || !state.hasSameTriggerConfig(rule)) {
        _cancelCustomTimer(rule.id);
        state = _CustomAnnouncementState(rule);
        _customStates[rule.id] = state;
      } else {
        state.rule = rule;
      }
      if (!rule.enabled) {
        state.trigger.reset();
        _cancelCustomTimer(rule.id);
        continue;
      }

      final due = state.trigger.update(
        now,
        condition: rule.matches(
          data,
          values: values,
          phoneBattery: DeviceBatteryService.instance.level,
        ),
        repeatEvery: rule.repeatEvery,
      );
      if (due) {
        _cancelCustomTimer(rule.id);
        if (_customInProgress.contains(rule.id)) {
          state.trigger.retryNow();
        } else {
          unawaited(_announceCustomRule(rule, values));
        }
        continue;
      }
      _scheduleCustomRecheckIn(
        rule.id,
        state.trigger.pendingFor(now, rule.repeatEvery),
      );
    }
  }

  Future<void> _announceCustomRule(
    CustomAnnouncementRule rule,
    AnnouncementValues values,
  ) async {
    if (!_maySpeakCustomRule(rule.id) || _customInProgress.contains(rule.id)) {
      return;
    }
    _customInProgress.add(rule.id);
    var spoken = false;
    try {
      final template =
          AnnouncementTemplate.sanitize(rule.content) ??
          (preferredAnnouncementLanguage() == AnnouncementLanguage.chinese
              ? '条件已满足'
              : 'Condition met');
      spoken = await _speaker.speak(
        preferred: announcementLanguageFor(template),
        rate: _settings.speechRate,
        volume: _settings.volume,
        canSpeak: () => _maySpeakCustomRule(rule.id),
        phraseFor: (language) =>
            AnnouncementTemplate.render(template, language, values),
      );
    } catch (_) {
      // Voice failures must not interrupt live flight-data processing.
    } finally {
      _customInProgress.remove(rule.id);
    }

    if (!_attached) return;
    final state = _customStates[rule.id];
    if (spoken) {
      _onData();
    } else if (_speaker.availability != SpeechAvailability.unavailable) {
      state?.trigger.retryNow();
      _scheduleCustomRetry(rule.id);
    }
  }

  bool _maySpeakCustomRule(int id) =>
      _attached &&
      _settings.announcementsEnabled &&
      _flightState.isFlying &&
      _settings.customRules.any((rule) => rule.id == id && rule.enabled);

  void _scheduleCustomRecheckIn(int id, Duration? left) {
    if (left == null) {
      _cancelCustomTimer(id);
      return;
    }
    if (_customTimers.containsKey(id)) return;
    final delay = left == Duration.zero
        ? const Duration(milliseconds: 100)
        : left + const Duration(milliseconds: 20);
    _customTimers[id] = Timer(delay, () {
      _customTimers.remove(id);
      _onData();
    });
  }

  void _scheduleCustomRetry(int id) {
    _cancelCustomTimer(id);
    _customTimers[id] = Timer(const Duration(seconds: 1), () {
      _customTimers.remove(id);
      _onData();
    });
  }

  void _cancelCustomTimer(int id) => _customTimers.remove(id)?.cancel();

  void _resetCustomRules() {
    for (final state in _customStates.values) {
      state.trigger.reset();
    }
    for (final timer in _customTimers.values) {
      timer.cancel();
    }
    _customTimers.clear();
  }

  // ── Safety & status ───────────────────────────────────────────────────────

  void _evaluateSafety(
    DateTime now,
    FlightData data,
    bool flying,
    AnnouncementValues values,
  ) {
    final enabled = _settings.announcementsEnabled;

    // GPS fix loss / recovery.
    if (!enabled || !_settings.gpsAnnouncementsEnabled || !flying) {
      _resetDwell(AnnouncementEvent.gpsLost, _gpsLostTrigger);
      _resetDwell(AnnouncementEvent.gpsRestored, _gpsRestoredTrigger);
      if (!flying) _gpsLostLatched = false;
    } else {
      final lostDue = _gpsLostTrigger.update(
        now,
        inside: !data.hasFix,
        rearming: data.hasFix,
        dwell: const Duration(seconds: 3),
      );
      if (lostDue) {
        _gpsLostLatched = true;
        unawaited(
          _announce(
            AnnouncementEvent.gpsLost,
            values,
            onDone: (spoken) => _rearmAfterFailure(_gpsLostTrigger, spoken),
          ),
        );
      }
      final restoredDue = _gpsRestoredTrigger.update(
        now,
        inside: _gpsLostLatched && data.hasFix,
        rearming: !data.hasFix,
        dwell: const Duration(seconds: 1),
      );
      if (restoredDue) {
        _gpsLostLatched = false;
        unawaited(
          _announce(
            AnnouncementEvent.gpsRestored,
            values,
            onDone: (spoken) =>
                _rearmAfterFailure(_gpsRestoredTrigger, spoken),
          ),
        );
      }
    }

    // Paired sensor battery.
    final battery = data.battery;
    if (!enabled ||
        !_settings.sensorBatteryAnnouncementsEnabled ||
        !flying) {
      _resetDwell(AnnouncementEvent.sensorBatteryLow, _sensorBatteryTrigger);
    } else if (battery != null) {
      final threshold = _settings.sensorBatteryThresholdPercent;
      final due = _sensorBatteryTrigger.update(
        now,
        inside: battery <= threshold,
        rearming: battery > threshold + 5,
        dwell: const Duration(seconds: 1),
        repeatEvery: const Duration(seconds: 60),
      );
      if (due) {
        unawaited(
          _announce(
            AnnouncementEvent.sensorBatteryLow,
            values.copyWith(batteryPercent: battery.toDouble()),
            onDone: (spoken) =>
                _rearmAfterFailure(_sensorBatteryTrigger, spoken),
          ),
        );
      }
    }

    // Low height above ground.
    final agl = values.heightAboveGroundMeters;
    if (!flying || !enabled || !_settings.lowAglEnabled) {
      _resetDwell(AnnouncementEvent.lowAgl, _lowAglTrigger);
    } else {
      final threshold = _settings.lowAglThresholdMeters;
      final due = _lowAglTrigger.update(
        now,
        inside: agl.isFinite && agl <= threshold,
        rearming: !agl.isFinite || agl > threshold + 30,
        dwell: const Duration(seconds: 2),
        repeatEvery: const Duration(seconds: 15),
      );
      if (due) {
        unawaited(
          _announce(
            AnnouncementEvent.lowAgl,
            values,
            onDone: (spoken) => _rearmAfterFailure(_lowAglTrigger, spoken),
          ),
        );
      }
    }

    // Strong sink.
    final climb = data.verticalSpeed;
    if (!flying || !enabled || !_settings.strongSinkEnabled) {
      _resetDwell(AnnouncementEvent.strongSink, _strongSinkTrigger);
    } else {
      final threshold = _settings.strongSinkThresholdMps;
      final due = _strongSinkTrigger.update(
        now,
        inside: climb.isFinite && climb <= threshold,
        rearming: !climb.isFinite || climb > threshold + 0.5,
        dwell: const Duration(seconds: 2),
        repeatEvery: const Duration(seconds: 10),
      );
      if (due) {
        unawaited(
          _announce(
            AnnouncementEvent.strongSink,
            values,
            onDone: (spoken) =>
                _rearmAfterFailure(_strongSinkTrigger, spoken),
          ),
        );
      }
    }
  }

  // ── Navigation & tasks ────────────────────────────────────────────────────

  void _evaluateNavigation(
    DateTime now,
    FlightData data,
    bool flying,
    AnnouncementValues values,
  ) {
    final enabled = _settings.announcementsEnabled;

    // Landing point approach / arrival.
    if (!flying ||
        !enabled ||
        !_settings.landingPointAnnouncementsEnabled ||
        !data.hasFix) {
      _landingApproachPointId = null;
      _landingReachedPointId = null;
    } else {
      final target = _landingTargetFor(data);
      if (target == null) {
        _landingApproachPointId = null;
        _landingReachedPointId = null;
      } else {
        final distance = values.distanceToLandingMeters;
        if (distance.isFinite) {
          final threshold = _settings.landingPointDistanceMeters;
          if (_landingApproachPointId == target.id &&
              distance > threshold * 1.3) {
            _landingApproachPointId = null;
          }
          if (_landingReachedPointId == target.id && distance > 500) {
            _landingReachedPointId = null;
          }
          final landingValues = values.copyWith(
            landingName: target.name,
            distanceToLandingMeters: distance,
            arrivalHeightMeters: values.arrivalHeightMeters,
            requiredGlideRatio: values.requiredGlideRatio,
            clearLandingEta: values.landingEta == null,
          );
          if (distance <= 100 && _landingReachedPointId != target.id) {
            _landingReachedPointId = target.id;
            unawaited(
              _announce(
                AnnouncementEvent.landingPointReached,
                landingValues,
                waitIfBusy: true,
              ),
            );
          } else if (distance <= threshold &&
              _landingApproachPointId != target.id) {
            _landingApproachPointId = target.id;
            unawaited(
              _announce(
                AnnouncementEvent.landingPointApproach,
                landingValues,
                waitIfBusy: true,
              ),
            );
          }
        }
      }
    }

    // Competition task progress.
    final taskEnabled =
        enabled && _settings.taskAnnouncementsEnabled;
    if (!flying || !taskEnabled || !_taskStore.hasTask) {
      _resetTaskTracking();
      _cancelTimer(AnnouncementEvent.taskNextTurnpoint);
      _cancelTimer(AnnouncementEvent.taskTurnpointReached);
      _cancelTimer(AnnouncementEvent.taskFinished);
    } else {
      final store = _taskStore;
      final task = store.task;
      final nextIndex = store.nextTurnpointIndex;
      final reached = store.reachedCount;
      final finished = store.isCompetitionFinished;
      final taskKey =
          '${task?.name ?? ''}:${task?.turnpoints.length ?? 0}';
      if (!_taskTracking) {
        _taskTracking = true;
        _taskLastReached = reached;
        _taskLastFinished = finished;
        _taskLastNextKey = nextIndex == null
            ? null
            : '$taskKey|$reached|$nextIndex';
        if (taskEnabled && nextIndex != null) {
          unawaited(
            _announce(
              AnnouncementEvent.taskNextTurnpoint,
              values,
              waitIfBusy: true,
            ),
          );
        }
      } else {
        final oldReached = _taskLastReached ?? reached;
        if (reached > oldReached && task != null && task.turnpoints.isNotEmpty) {
          final index = oldReached.clamp(0, task.turnpoints.length - 1);
          final hit = task.turnpoints[index];
          if (taskEnabled && hit.role != TurnpointRole.takeoff) {
            unawaited(
              _announce(
                AnnouncementEvent.taskTurnpointReached,
                values.copyWith(turnpointName: hit.name),
                waitIfBusy: true,
              ),
            );
          }
        }
        if (finished && !_taskLastFinished && taskEnabled) {
          unawaited(
            _announce(
              AnnouncementEvent.taskFinished,
              values,
              waitIfBusy: true,
            ),
          );
        }
        _taskLastReached = reached;
        _taskLastFinished = finished;
        final nextKey = nextIndex == null
            ? null
            : '$taskKey|$reached|$nextIndex';
        if (nextKey != _taskLastNextKey) {
          _taskLastNextKey = nextKey;
          if (taskEnabled && nextIndex != null) {
            unawaited(
              _announce(
                AnnouncementEvent.taskNextTurnpoint,
                values,
                waitIfBusy: true,
              ),
            );
          }
        }
      }
    }

    // Distance from takeoff.
    if (!flying || !enabled || !_settings.takeoffDistanceEnabled) {
      _resetDwell(AnnouncementEvent.takeoffPointFar, _takeoffFarTrigger);
    } else {
      final distance = values.distanceFromTakeoffMeters;
      if (!distance.isFinite) {
        _resetDwell(AnnouncementEvent.takeoffPointFar, _takeoffFarTrigger);
      } else {
        final threshold = _settings.takeoffDistanceThresholdMeters;
        final due = _takeoffFarTrigger.update(
          now,
          inside: distance >= threshold,
          rearming: distance < threshold * 0.8,
          dwell: const Duration(seconds: 2),
        );
        if (due) {
          unawaited(
            _announce(
              AnnouncementEvent.takeoffPointFar,
              values,
              onDone: (spoken) =>
                  _rearmAfterFailure(_takeoffFarTrigger, spoken),
            ),
          );
        }
      }
    }
  }

  // ── Timed announcements ───────────────────────────────────────────────────

  void _evaluateTimed(
    DateTime now,
    FlightData data,
    bool flying,
    AnnouncementValues values,
  ) {
    final enabled = _settings.announcementsEnabled;

    // Periodic summary.
    if (!flying || !enabled || !_settings.periodicSummaryEnabled) {
      _periodicLastAt = null;
      _cancelTimer(AnnouncementEvent.periodicSummary);
    } else {
      final last = _periodicLastAt;
      if (last == null) {
        _periodicLastAt = now;
      } else {
        final interval = _settings.periodicSummaryInterval;
        final elapsed = now.difference(last);
        if (elapsed >= interval) {
          _periodicLastAt = now;
          _cancelTimer(AnnouncementEvent.periodicSummary);
          unawaited(
            _announce(AnnouncementEvent.periodicSummary, values),
          );
        } else {
          _scheduleRecheckIn(
            AnnouncementEvent.periodicSummary,
            interval - elapsed,
          );
        }
      }
    }

    // Time and distance milestones.
    if (!flying) {
      _nextTimeMilestoneMinutes =
          AltitudeAnnouncementSettings.milestoneTimeMinutes;
      _nextDistanceMilestoneMeters =
          AltitudeAnnouncementSettings.milestoneDistanceMeters;
    } else if (enabled && _settings.milestoneAnnouncementsEnabled) {
      final duration = values.flightDuration;
      if (duration != null) {
        final minutes = duration.inMinutes;
        while (minutes >= _nextTimeMilestoneMinutes) {
          unawaited(
            _announce(AnnouncementEvent.flightTimeMilestone, values),
          );
          _nextTimeMilestoneMinutes +=
              AltitudeAnnouncementSettings.milestoneTimeMinutes;
        }
      }
      final distance = values.distanceMeters;
      if (distance.isFinite) {
        while (distance >= _nextDistanceMilestoneMeters) {
          unawaited(
            _announce(AnnouncementEvent.distanceMilestone, values),
          );
          _nextDistanceMilestoneMeters +=
              AltitudeAnnouncementSettings.milestoneDistanceMeters;
        }
      }
    }

    // Sunset reminder.
    if (!flying || !enabled || !_settings.sunsetReminderEnabled) {
      if (!flying) {
        _sunsetDay = null;
        _sunsetAnnouncedThreshold = 0;
      }
    } else if (_hasUsablePosition(data)) {
      final sunset = SunTimes.forDate(
        now,
        data.latitude,
        data.longitude,
      ).sunset;
      if (sunset != null) {
        final remaining = sunset.difference(now).inSeconds / 60.0;
        if (remaining > 0) {
          final day = DateTime(now.year, now.month, now.day);
          if (_sunsetDay != day) {
            _sunsetDay = day;
            _sunsetAnnouncedThreshold = 0;
          }
          final finalThreshold =
              AltitudeAnnouncementSettings.sunsetFinalReminderMinutes;
          final firstThreshold =
              AltitudeAnnouncementSettings.sunsetReminderMinutes;
          if (remaining <= finalThreshold &&
              _sunsetAnnouncedThreshold != finalThreshold) {
            _sunsetAnnouncedThreshold = finalThreshold;
            final sunsetValues = values.copyWith(
              minutesToSunset: remaining.ceilToDouble(),
            );
            unawaited(
              _announce(AnnouncementEvent.sunsetReminder, sunsetValues),
            );
          } else if (remaining <= firstThreshold &&
              remaining > finalThreshold &&
              _sunsetAnnouncedThreshold == 0) {
            _sunsetAnnouncedThreshold = firstThreshold;
            final sunsetValues = values.copyWith(
              minutesToSunset: remaining.ceilToDouble(),
            );
            unawaited(
              _announce(AnnouncementEvent.sunsetReminder, sunsetValues),
            );
          }
        }
      }
    }
  }

  // ── Thermal ───────────────────────────────────────────────────────────────

  void _evaluateThermal(
    DateTime now,
    FlightData data,
    bool flying,
    AnnouncementValues values,
  ) {
    if (!flying ||
        !_settings.announcementsEnabled ||
        !_settings.thermalAnnouncementsEnabled ||
        !_hasUsablePosition(data)) {
      _thermalDetector.reset();
      _thermalAnnounced = false;
      _thermalLastSeenAt = null;
      return;
    }
    final hint = _thermalDetector.add(
      lat: data.latitude,
      lon: data.longitude,
      climbMps: data.verticalSpeed,
      time: now,
    );
    if (hint != null) {
      _thermalLastSeenAt = now;
      if (!_thermalAnnounced) {
        _thermalAnnounced = true;
        unawaited(
          _announce(
            AnnouncementEvent.thermalDetected,
            values.copyWith(
              climbMetersPerSecond: hint.avgClimbMps,
            ),
          ),
        );
      }
    } else if (_thermalAnnounced &&
        (_thermalLastSeenAt == null ||
            now.difference(_thermalLastSeenAt!) >
                const Duration(seconds: 30))) {
      _thermalAnnounced = false;
    }
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  static bool _hasAltitude(FlightData data) =>
      (data.hasFix || data.baroAltitude != null) && data.altitude.isFinite;

  static bool _validCoordinates(double latitude, double longitude) =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;

  static bool _hasUsablePosition(FlightData data) =>
      data.hasFix &&
      _validCoordinates(data.latitude, data.longitude) &&
      !(data.latitude.abs() < 1e-6 && data.longitude.abs() < 1e-6);

  LandingPoint? _landingTargetFor(FlightData data) {
    if (!data.hasFix || !_validCoordinates(data.latitude, data.longitude)) {
      return null;
    }
    return _landingPoints.defaultPoint ??
        _landingPoints.nearestPointTo(data.latitude, data.longitude);
  }

  Duration? _etaFor(double distanceMeters, FlightData data) {
    if (!distanceMeters.isFinite || distanceMeters < 0) return null;
    if (!data.hasGroundSpeed ||
        !data.groundSpeed.isFinite ||
        data.groundSpeed < 1) {
      return null;
    }
    final seconds = (distanceMeters / (data.groundSpeed / 3.6)).round();
    if (seconds < 0 || seconds > 86400 * 7) return null;
    return Duration(seconds: seconds);
  }

  void _resetTaskTracking() {
    _taskTracking = false;
    _taskLastReached = null;
    _taskLastNextKey = null;
    _taskLastFinished = false;
  }

  void _resetFlightAnnouncementState() {
    _resetDwell(AnnouncementEvent.glide, _glide);
    _resetDwell(AnnouncementEvent.lowAgl, _lowAglTrigger);
    _resetDwell(AnnouncementEvent.strongSink, _strongSinkTrigger);
    _resetDwell(AnnouncementEvent.gpsLost, _gpsLostTrigger);
    _resetDwell(AnnouncementEvent.gpsRestored, _gpsRestoredTrigger);
    _resetDwell(AnnouncementEvent.sensorBatteryLow, _sensorBatteryTrigger);
    _resetDwell(AnnouncementEvent.takeoffPointFar, _takeoffFarTrigger);
    for (final event in const [
      AnnouncementEvent.altitudeRecord,
      AnnouncementEvent.periodicSummary,
      AnnouncementEvent.flightTimeMilestone,
      AnnouncementEvent.distanceMilestone,
      AnnouncementEvent.sunsetReminder,
      AnnouncementEvent.landingPointApproach,
      AnnouncementEvent.landingPointReached,
      AnnouncementEvent.taskNextTurnpoint,
      AnnouncementEvent.taskTurnpointReached,
      AnnouncementEvent.taskFinished,
    ]) {
      _cancelTimer(event);
    }
    _gpsLostLatched = false;
    _periodicLastAt = null;
    _nextTimeMilestoneMinutes =
        AltitudeAnnouncementSettings.milestoneTimeMinutes;
    _nextDistanceMilestoneMeters =
        AltitudeAnnouncementSettings.milestoneDistanceMeters;
    _landingApproachPointId = null;
    _landingReachedPointId = null;
    _sunsetDay = null;
    _sunsetAnnouncedThreshold = 0;
    _resetTaskTracking();
    _thermalDetector.reset();
    _thermalAnnounced = false;
    _thermalLastSeenAt = null;
  }

  void _rearmAfterFailure(DwellTrigger trigger, bool spoken) {
    // A failed attempt (engine still binding, busy, transient error) is
    // retried while the condition persists, unless speech is unavailable.
    if (!spoken && _speaker.availability != SpeechAvailability.unavailable) {
      trigger.rearm();
    }
  }

  /// Re-evaluates after [left] even if no new sample arrives; null cancels.
  /// Nothing is scheduled for a zero delay (the announcement is only blocked
  /// by one in progress), the next sample takes care of it.
  void _scheduleRecheckIn(AnnouncementEvent event, Duration? left) {
    if (left == null) {
      _cancelTimer(event);
      return;
    }
    if (left == Duration.zero || _timers.containsKey(event)) return;
    _timers[event] = Timer(left + const Duration(milliseconds: 20), () {
      _timers.remove(event);
      _onData();
    });
  }

  void _cancelTimer(AnnouncementEvent event) => _timers.remove(event)?.cancel();

  void _resetDwell(AnnouncementEvent event, DwellTrigger trigger) {
    _cancelTimer(event);
    trigger.reset();
  }

  /// Starts a new record comparison: against nothing (flight scope) or the
  /// highest logged altitude (all flights), optionally including the
  /// altitude already reached in the current flight.
  void _resetRecord({required bool includeCurrentFlight}) {
    var baseline = double.negativeInfinity;
    if (_settings.recordScope == AltitudeRecordScope.allFlights) {
      for (final track in _recorder.tracks) {
        if (track.pointCount > 0 && track.maxAltitude > baseline) {
          baseline = track.maxAltitude;
        }
      }
    }
    if (includeCurrentFlight &&
        _flightMaxAltitude.isFinite &&
        _flightMaxAltitude > baseline) {
      baseline = _flightMaxAltitude;
    }
    _record.reset(baseline: baseline);
    _cancelTimer(AnnouncementEvent.altitudeRecord);
  }

  AnnouncementValues _valuesFor(FlightData data, {FlightTrack? track}) {
    final flightTrack = track ?? _recorder.currentTrack;
    final altitude = data.altitude;
    final terrain = data.terrainElevationM;
    final takeoffPoint = TakeoffReference.instance.point;
    final takeoffAltitude =
        takeoffPoint?.altitude ?? flightTrack?.takeoffAltitude;
    var maxAltitude = _flightMaxAltitude;
    if (!maxAltitude.isFinite &&
        flightTrack != null &&
        flightTrack.pointCount > 0) {
      maxAltitude = flightTrack.maxAltitude;
    }

    final hasPosition =
        data.hasFix && _validCoordinates(data.latitude, data.longitude);

    // Distance from takeoff.
    final takeoffLat = takeoffPoint?.latitude ?? flightTrack?.takeoffLatitude;
    final takeoffLon =
        takeoffPoint?.longitude ?? flightTrack?.takeoffLongitude;
    var distanceFromTakeoff = double.nan;
    if (hasPosition && takeoffLat != null && takeoffLon != null) {
      distanceFromTakeoff = GeoMath.distanceMeters(
        data.latitude,
        data.longitude,
        takeoffLat,
        takeoffLon,
      );
    }

    // Landing point target.
    var landingName = '';
    var distanceToLanding = double.nan;
    var arrivalHeight = double.nan;
    var requiredGlideRatio = double.nan;
    Duration? landingEta;
    if (hasPosition) {
      final target = _landingTargetFor(data);
      if (target != null) {
        landingName = target.name;
        distanceToLanding = GeoMath.distanceMeters(
          data.latitude,
          data.longitude,
          target.latitude,
          target.longitude,
        );
        if (target.altitudeM != null &&
            target.altitudeM!.isFinite &&
            altitude.isFinite) {
          arrivalHeight = altitude - target.altitudeM!;
          if (arrivalHeight > 0 && distanceToLanding > 0) {
            requiredGlideRatio = math.min(
              99.0,
              distanceToLanding / arrivalHeight,
            );
          }
        }
        landingEta = _etaFor(distanceToLanding, data);
      }
    }

    // Competition task next turnpoint / remaining route.
    var nextTurnpointName = '';
    var nextTurnpointDistance = double.nan;
    var taskRemaining = double.nan;
    Duration? taskEta;
    if (hasPosition && _taskStore.hasTask) {
      final next = _taskStore.nextTurnpoint;
      if (next != null) {
        nextTurnpointName = next.name;
        nextTurnpointDistance = GeoMath.distanceMeters(
          data.latitude,
          data.longitude,
          next.latitude,
          next.longitude,
        );
        final remaining = _taskStore.remainingDistanceToGoal(
          data.latitude,
          data.longitude,
        );
        taskRemaining = remaining ?? nextTurnpointDistance;
        taskEta = _etaFor(taskRemaining, data);
      }
    }

    // Sunset.
    var minutesToSunset = double.nan;
    if (_hasUsablePosition(data)) {
      final now = _now();
      final sunset = SunTimes.forDate(
        now,
        data.latitude,
        data.longitude,
      ).sunset;
      if (sunset != null) {
        final remaining = sunset.difference(now).inSeconds / 60.0;
        if (remaining > 0) {
          minutesToSunset = remaining.ceilToDouble();
        }
      }
    }

    return AnnouncementValues(
      altitudeMeters: altitude,
      climbMetersPerSecond: data.verticalSpeed,
      groundSpeedKmh:
          data.hasGroundSpeed &&
              data.groundSpeed.isFinite &&
              data.groundSpeed >= 0
          ? data.groundSpeed
          : double.nan,
      heightAboveGroundMeters: terrain != null
          ? altitude - terrain
          : double.nan,
      heightAboveTakeoffMeters: takeoffAltitude != null
          ? altitude - takeoffAltitude
          : double.nan,
      maxAltitudeMeters: maxAltitude,
      distanceMeters: flightTrack?.distanceM ?? double.nan,
      windSpeedKmh: data.windSpeed,
      flightDuration:
          flightTrack?.duration ??
          (_flightState.isFlying ? _flightState.elapsed : null),
      clockTime: _now(),
      batteryPercent: data.battery?.toDouble() ?? double.nan,
      satellites: data.satellites?.toDouble() ?? double.nan,
      gpsAccuracyMeters: data.gpsAccuracy ?? double.nan,
      headingDegrees: data.hasHeading && data.heading.isFinite
          ? data.heading
          : double.nan,
      windDirectionDegrees: data.windSpeed.isFinite && data.windSpeed > 0
          ? data.windDirection
          : double.nan,
      distanceFromTakeoffMeters: distanceFromTakeoff,
      landingName: landingName,
      distanceToLandingMeters: distanceToLanding,
      arrivalHeightMeters: arrivalHeight,
      requiredGlideRatio: requiredGlideRatio,
      landingEta: landingEta,
      nextTurnpointName: nextTurnpointName,
      nextTurnpointDistanceMeters: nextTurnpointDistance,
      taskRemainingMeters: taskRemaining,
      taskEta: taskEta,
      minutesToSunset: minutesToSunset,
    );
  }

  bool _maySpeak(AnnouncementEvent event) {
    if (!_settings.announcementsEnabled) return false;
    final eventEnabled = switch (event) {
      AnnouncementEvent.takeoff ||
      AnnouncementEvent.continueFlight ||
      AnnouncementEvent.landing => _settings.takeoffLandingEnabled,
      AnnouncementEvent.glide => _settings.glideEnabled,
      AnnouncementEvent.altitudeRecord => _settings.recordEnabled,
      AnnouncementEvent.phoneBatteryLow ||
      AnnouncementEvent.phoneBatteryCritical =>
        _settings.phoneBatteryAnnouncementsEnabled,
      AnnouncementEvent.sensorBatteryLow =>
        _settings.sensorBatteryAnnouncementsEnabled,
      AnnouncementEvent.gpsLost ||
      AnnouncementEvent.gpsRestored => _settings.gpsAnnouncementsEnabled,
      AnnouncementEvent.lowAgl => _settings.lowAglEnabled,
      AnnouncementEvent.strongSink => _settings.strongSinkEnabled,
      AnnouncementEvent.landingPointApproach ||
      AnnouncementEvent.landingPointReached =>
        _settings.landingPointAnnouncementsEnabled,
      AnnouncementEvent.taskNextTurnpoint ||
      AnnouncementEvent.taskTurnpointReached ||
      AnnouncementEvent.taskFinished => _settings.taskAnnouncementsEnabled,
      AnnouncementEvent.takeoffPointFar => _settings.takeoffDistanceEnabled,
      AnnouncementEvent.periodicSummary => _settings.periodicSummaryEnabled,
      AnnouncementEvent.flightTimeMilestone ||
      AnnouncementEvent.distanceMilestone =>
        _settings.milestoneAnnouncementsEnabled,
      AnnouncementEvent.sunsetReminder => _settings.sunsetReminderEnabled,
      AnnouncementEvent.chatMessage => _settings.chatAnnouncementsEnabled,
      AnnouncementEvent.thermalDetected =>
        _settings.thermalAnnouncementsEnabled,
    };
    return eventEnabled && (event.isFlightTransition || _flightState.isFlying);
  }

  Future<void> _announce(
    AnnouncementEvent event,
    AnnouncementValues values, {
    bool waitIfBusy = false,
    void Function(bool spoken)? onDone,
  }) async {
    if (!_maySpeak(event) || _inProgress.contains(event)) return;
    _inProgress.add(event);
    var spoken = false;
    try {
      spoken = await speakAnnouncement(
        event,
        values,
        speaker: _speaker,
        settings: _settings,
        waitIfBusy: waitIfBusy,
        busyTimeout: _transitionBusyTimeout,
        chime: event.isFlightTransition ? _chime : null,
        canSpeak: () => _maySpeak(event),
      );
    } catch (_) {
      // Never let speech problems interrupt flight-data processing.
    } finally {
      _inProgress.remove(event);
    }
    if (_attached) onDone?.call(spoken);
  }

  void dispose() {
    if (!_attached) return;
    _attached = false;
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
    for (final timer in _customTimers.values) {
      timer.cancel();
    }
    _customTimers.clear();
    _customStates.clear();
    unawaited(_transitionSubscription?.cancel());
    _transitionSubscription = null;
    _flightState.removeListener(_onFlightStateChanged);
    source.removeListener(_onData);
    _landingPoints.removeListener(_onAuxiliaryChanged);
    _taskStore.removeListener(_onAuxiliaryChanged);
    _settings.removeListener(_onSettingsChanged);
    _speaker.removeListener(_onSpeechAvailabilityChanged);
    _ducking.dispose();
    unawaited(_speaker.stop());
  }
}

class _CustomAnnouncementState {
  _CustomAnnouncementState(this.rule);

  CustomAnnouncementRule rule;
  final ConditionRepeatTrigger trigger = ConditionRepeatTrigger();

  bool hasSameTriggerConfig(CustomAnnouncementRule other) =>
      rule.metric == other.metric &&
      rule.condition == other.condition &&
      rule.threshold == other.threshold &&
      rule.upperThreshold == other.upperThreshold &&
      rule.repeatSeconds == other.repeatSeconds &&
      rule.enabled == other.enabled;
}

/// Speech language matching the selected UI locale (or the system locale).
AnnouncementLanguage preferredAnnouncementLanguage() {
  final selectedLocale = LocaleController.instance.current.locale;
  final locale =
      selectedLocale ?? WidgetsBinding.instance.platformDispatcher.locale;
  return locale.languageCode.toLowerCase() == 'zh'
      ? AnnouncementLanguage.chinese
      : AnnouncementLanguage.english;
}

/// Language a template should be spoken in: a custom template picks its voice
/// from its own text, the built-in default follows the UI language.
AnnouncementLanguage announcementLanguageFor(String? customTemplate) {
  final uiLanguage = preferredAnnouncementLanguage();
  return customTemplate == null
      ? uiLanguage
      : AnnouncementTemplate.languageOf(customTemplate, uiLanguage);
}

/// Renders the announcement text of [event] the way it will be spoken for
/// [template] (`null` = built-in default) and [language].
String renderAnnouncement(
  AnnouncementEvent event,
  String? template,
  AnnouncementLanguage language,
  AnnouncementValues values,
) {
  return AnnouncementTemplate.render(
    template ?? AnnouncementTemplate.defaultFor(language, event),
    language,
    values,
  );
}

/// Plays the notification ding that precedes takeoff / landing
/// announcements.
Future<void> playAnnouncementChime() => VarioAudioService.instance.playChime();

/// Speaks [values] using the configured template of [event]; [chime] is
/// played right before the voice.
Future<bool> speakAnnouncement(
  AnnouncementEvent event,
  AnnouncementValues values, {
  AltitudeAnnouncementSpeaker? speaker,
  AltitudeAnnouncementSettings? settings,
  bool waitIfBusy = false,
  Duration busyTimeout = const Duration(seconds: 45),
  Future<void> Function()? chime,
  bool Function()? canSpeak,
}) {
  final resolved = settings ?? AltitudeAnnouncementSettings.instance;
  final template = resolved.templateFor(event);
  return (speaker ?? AltitudeAnnouncementSpeaker.instance).speak(
    preferred: announcementLanguageFor(template),
    waitIfBusy: waitIfBusy,
    busyTimeout: busyTimeout,
    rate: resolved.speechRate,
    volume: resolved.volume,
    prelude: chime,
    canSpeak: canSpeak,
    phraseFor: (language) =>
        renderAnnouncement(event, template, language, values),
  );
}

/// Speaks the configured text of [event] with sample values (including the
/// ding for takeoff / landing) so the user can hear how it sounds.
Future<bool> speakAnnouncementTest(AnnouncementEvent event) {
  return speakAnnouncement(
    event,
    AnnouncementValues.sampleFor(event),
    waitIfBusy: true,
    chime: event.isFlightTransition ? playAnnouncementChime : null,
  );
}

/// Announces the device battery warning/critical alert through the shared
/// voice settings. Returns true when the alert was actually spoken.
Future<bool> speakPhoneBatteryAnnouncement({
  required bool critical,
  required int level,
  AltitudeAnnouncementSpeaker? speaker,
  AltitudeAnnouncementSettings? settings,
}) async {
  final resolved = settings ?? AltitudeAnnouncementSettings.instance;
  await resolved.load();
  if (!resolved.announcementsEnabled ||
      !resolved.phoneBatteryAnnouncementsEnabled) {
    return false;
  }
  final event = critical
      ? AnnouncementEvent.phoneBatteryCritical
      : AnnouncementEvent.phoneBatteryLow;
  final values = AnnouncementValues.sampleFor(
    event,
  ).copyWith(batteryPercent: level.toDouble());
  return speakAnnouncement(
    event,
    values,
    speaker: speaker,
    settings: resolved,
    waitIfBusy: true,
    canSpeak: () =>
        resolved.announcementsEnabled &&
        resolved.phoneBatteryAnnouncementsEnabled,
  );
}
