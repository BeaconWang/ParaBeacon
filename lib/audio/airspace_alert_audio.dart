import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/airspace_alert/airspace_alert_engine.dart';
import '../data/airspace_alert_store.dart';
import 'altitude_announcement_speaker.dart';
import 'vario_audio_service.dart';
import 'vario_sound_settings.dart';

/// Owns every sound the airspace alert feature makes.
///
/// Design constraints, derived from the existing audio stack:
///
///  * The vario engine already synthesises a continuous tone and exposes
///    `playChime()` as an independent one-shot mixed over it, so both the
///    imminent warning and the intrusion alarm reuse that mixer instead of
///    opening a second audio device (which would stutter on Android).
///  * Voice announcements duck the vario through `VarioDuckingController`. Two
///    controllers writing `setDuckLevel` would fight, so this class only ducks
///    when no announcement is speaking and only restores when it is still idle.
///  * Everything is driven by *state transitions* rather than samples, so a
///    20 Hz GPS feed cannot machine-gun the chime.
class AirspaceAlertAudioController {
  AirspaceAlertAudioController({
    Future<void> Function()? chime,
    VarioAudioService? vario,
    bool Function()? varioSpeaking,
    bool Function()? varioMuted,
  }) : _chime = chime ?? _defaultChime,
       _vario = vario ?? VarioAudioService.instance,
       _varioSpeaking = varioSpeaking ?? _defaultVarioSpeaking,
       _varioMuted = varioMuted ?? _defaultVarioMuted;

  /// App-wide controller: [AirspaceAlertStore] is bound to it in `main.dart`, so
  /// the banner can read [isMuted]/[alarmActive] without owning a controller.
  static final AirspaceAlertAudioController instance =
      AirspaceAlertAudioController();

  static Future<void> _defaultChime() => VarioAudioService.instance.playChime();

  static bool _defaultVarioSpeaking() =>
      AltitudeAnnouncementSpeaker.instance.speaking.value;

  static bool _defaultVarioMuted() => VarioSoundSettings.instance.muted;

  final Future<void> Function() _chime;
  final VarioAudioService _vario;
  final bool Function() _varioSpeaking;
  final bool Function() _varioMuted;

  AirspaceAlertStore? _store;
  AirspaceAlertSettings _settings = const AirspaceAlertSettings();
  AirspaceAlertState _state = AirspaceAlertState.empty;

  Timer? _alarmTimer;
  Timer? _duckReleaseTimer;
  bool _chimeBusy = false;
  bool _alarmSounding = false;
  bool _ducked = false;

  /// Zone whose imminent warning has already chimed; cleared when the tier
  /// drops back to approaching/clear so a new approach warns again.
  String? _imminentZoneId;
  DateTime _lastChimeAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// Minimum spacing between two imminent chimes (protects against tier
  /// flapping on a jittery boundary).
  static const Duration _imminentCooldown = Duration(seconds: 6);

  /// Binds to [store] and starts reacting to its published state.
  void attach(AirspaceAlertStore store) {
    if (identical(_store, store)) return;
    _store?.removeListener(_onStoreChanged);
    _store = store;
    store.addListener(_onStoreChanged);
    _onStoreChanged();
  }

  /// Whether audio is currently suppressed by the pilot's settings.
  bool get isMuted =>
      _settings.muteAlarm ||
      (_settings.respectVarioMute && _varioMuted());

  /// Whether the continuous intrusion alarm is running.
  bool get alarmActive => _alarmSounding;

  void _onStoreChanged() {
    final store = _store;
    if (store == null) return;
    handle(store.state, store.settings);
  }

  /// Applies one published state. Public so tests can drive the transitions
  /// without a store or a live device feed.
  void handle(AirspaceAlertState state, AirspaceAlertSettings settings) {
    final previousTier = _state.tier;
    final previousZoneId = _state.zone?.id;
    _state = state;
    _settings = settings;

    final tier = state.tier;
    final zoneId = state.zone?.id;

    // Leaving the intrusion (or losing the fix) must stop the alarm at once —
    // this is the "cleanly reset when exiting" requirement.
    if (tier != AirspaceAlertTier.inside) {
      _stopAlarm();
    }

    if (tier != AirspaceAlertTier.imminent) {
      _imminentZoneId = null;
    }

    final enteringIntrusion =
        tier == AirspaceAlertTier.inside &&
        (previousTier != AirspaceAlertTier.inside || previousZoneId != zoneId);
    if (enteringIntrusion) {
      _duckVario();
      _startAlarm();
    }

    final enteringImminent =
        tier == AirspaceAlertTier.imminent &&
        (previousTier != AirspaceAlertTier.imminent || previousZoneId != zoneId);
    if (enteringImminent) {
      _duckVario();
      _playImminentChime(zoneId);
    }

    if (tier == AirspaceAlertTier.approaching ||
        tier == AirspaceAlertTier.clear) {
      _releaseDuckIfIdle();
    }
  }

  void _playImminentChime(String? zoneId) {
    if (isMuted) return;
    if (zoneId != null && _imminentZoneId == zoneId) return;
    final now = DateTime.now();
    if (now.difference(_lastChimeAt) < _imminentCooldown) return;
    _imminentZoneId = zoneId;
    _lastChimeAt = now;
    unawaited(_playOnce());
  }

  Future<void> _playOnce() async {
    if (_chimeBusy) return;
    _chimeBusy = true;
    try {
      await _chime();
    } catch (_) {
      // Audio failures must never interrupt the alert pipeline.
    } finally {
      _chimeBusy = false;
    }
  }

  void _startAlarm() {
    if (isMuted) {
      // Surface the muted state in the banner instead of silently failing.
      _alarmSounding = false;
      return;
    }
    _alarmSounding = true;
    unawaited(_playOnce());
    _alarmTimer?.cancel();
    final period = _settings.alarmRepeatInterval;
    _alarmTimer = Timer.periodic(period, (_) {
      if (!_alarmSounding) return;
      if (isMuted) {
        _stopAlarm();
        return;
      }
      unawaited(_playOnce());
    });
  }

  void _stopAlarm() {
    _alarmTimer?.cancel();
    _alarmTimer = null;
    if (!_alarmSounding) {
      _releaseDuckIfIdle();
      return;
    }
    _alarmSounding = false;
    _releaseDuckIfIdle();
  }

  /// Lowers the vario so the alarm is intelligible, unless a voice
  /// announcement already owns the ducking.
  void _duckVario() {
    if (!_settings.duckVario) return;
    if (_varioSpeaking()) return;
    _duckReleaseTimer?.cancel();
    _duckReleaseTimer = null;
    _ducked = true;
    _vario.setDuckLevel(_settings.varioDuckLevel.clamp(0.0, 1.0));
  }

  /// Restores the vario once neither the alarm nor an announcement needs it.
  void _releaseDuckIfIdle() {
    if (!_ducked) return;
    if (_alarmSounding) return;
    if (_varioSpeaking()) {
      // The announcement's own controller will restore the level.
      _ducked = false;
      return;
    }
    _duckReleaseTimer?.cancel();
    // Small delay so the tail of the last chime is not stepped on.
    _duckReleaseTimer = Timer(const Duration(milliseconds: 400), () {
      _duckReleaseTimer = null;
      if (_alarmSounding || _varioSpeaking()) return;
      _ducked = false;
      _vario.setDuckLevel(1.0);
    });
  }

  /// Silences everything immediately (app shutdown, flight end, mute toggle).
  void hush() {
    _stopAlarm();
    _alarmTimer?.cancel();
    _alarmTimer = null;
    _imminentZoneId = null;
    if (_ducked && !_varioSpeaking()) {
      _ducked = false;
      _vario.setDuckLevel(1.0);
    }
  }

  void dispose() {
    _store?.removeListener(_onStoreChanged);
    _store = null;
    _alarmTimer?.cancel();
    _alarmTimer = null;
    _duckReleaseTimer?.cancel();
    _duckReleaseTimer = null;
    _alarmSounding = false;
    if (_ducked && !_varioSpeaking()) {
      _vario.setDuckLevel(1.0);
    }
    _ducked = false;
  }

  @visibleForTesting
  bool get ducked => _ducked;
}
