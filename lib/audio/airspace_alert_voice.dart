import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/airspace_alert/airspace_alert_engine.dart';
import '../data/airspace_alert_store.dart';
import 'airspace_alert_audio.dart';
import 'airspace_voice_phrase.dart';
import 'airspace_voice_template_settings.dart';
import 'altitude_announcement_bridge.dart' show preferredAnnouncementLanguage;
import 'altitude_announcement_settings.dart';
import 'altitude_announcement_speaker.dart';

/// Signature of the TTS call, injectable so the announcer can be unit tested
/// without the platform engine.
typedef AirspaceVoiceSpeak =
    Future<bool> Function({
      required AnnouncementLanguage preferred,
      required String Function(AnnouncementLanguage language) phraseFor,
      required bool Function() canSpeak,
    });

/// Speaks the tiered airspace warnings through the on-device (offline) TTS
/// engine shared with the altitude announcements.
///
/// Behaviour:
///  * **Approaching** — spoken once per volume, only when the pilot opted in
///    (`voiceApproaching`), because it is by far the most frequent tier.
///  * **Imminent** — spoken once per volume as soon as the ~30 s projection
///    appears; the alarm chirp stays the attention getter.
///  * **Inside** — spoken immediately, then repeated every
///    `voiceRepeatInterval` (default 12 s) until the volume is exited,
///    dismissed/snoozed, the GPS fix is lost, or audio is muted.
///
/// Utterances never overlap: the previous one must have finished (`speaking`)
/// and an utterance in flight blocks the next request, so reminders can never
/// stack up behind a long phrase. Latching is per volume *and* per tier, so
/// leaving and re-entering the same volume speaks again.
///
/// Audio is silenced by `muteAlarm` (and the vario mute, when
/// `respectVarioMute` is on) exactly like the alarm chirp. This class never
/// ducks the vario itself — the shared speaker already reports `speaking`,
/// which `VarioDuckingController` uses.
class AirspaceAlertVoiceAnnouncer {
  AirspaceAlertVoiceAnnouncer({
    AirspaceVoiceSpeak? speak,
    bool Function()? isSpeaking,
    bool Function()? muted,
    SpeechAvailability Function()? availability,
    AnnouncementLanguage Function()? language,
    AirspaceVoiceTemplateSettings? templates,
    this.leadIn = const Duration(milliseconds: 420),
  }) : _speakOverride = speak,
       _isSpeaking = isSpeaking ?? _defaultIsSpeaking,
       _muted = muted ?? _defaultMuted,
       _availability = availability ?? _defaultAvailability,
       _language = language ?? preferredAnnouncementLanguage,
       _templates = templates ?? AirspaceVoiceTemplateSettings.instance;

  /// App-wide instance bound to [AirspaceAlertStore] in `main.dart`.
  static final AirspaceAlertVoiceAnnouncer instance =
      AirspaceAlertVoiceAnnouncer();

  static bool _defaultIsSpeaking() =>
      AltitudeAnnouncementSpeaker.instance.speaking.value;

  static bool _defaultMuted() => AirspaceAlertAudioController.instance.isMuted;

  static SpeechAvailability _defaultAvailability() =>
      AltitudeAnnouncementSpeaker.instance.availability;

  /// Delay before the first word so the alarm chirp (≈0.4 s) rings first
  /// instead of being buried under the speech onset. Zero in tests.
  final Duration leadIn;

  final AirspaceVoiceSpeak? _speakOverride;
  final bool Function() _isSpeaking;
  final bool Function() _muted;
  final SpeechAvailability Function() _availability;
  final AnnouncementLanguage Function() _language;

  /// Per-language phrase templates, editable by the pilot.
  final AirspaceVoiceTemplateSettings _templates;

  AirspaceAlertStore? _store;
  AirspaceAlertSettings _settings = const AirspaceAlertSettings();
  AirspaceAlertState _state = AirspaceAlertState.empty;

  /// Latches: the volume already announced for each tier.
  String? _announcedApproaching;
  String? _announcedImminent;
  String? _announcedInside;

  /// Values of the intrusion currently being announced, kept so leaving the
  /// volume can speak the exit phrase with the same zone details.
  AirspaceVoiceValues? _insideValues;

  Timer? _repeatTimer;
  bool _inProgress = false;
  bool _attached = false;
  bool _warmedUp = false;

  /// Whether a phrase is currently being produced.
  @visibleForTesting
  bool get isSpeakingNow => _inProgress;

  /// Repeat period of the intrusion reminder, `null` while no loop is running.
  @visibleForTesting
  Duration? get repeatInterval =>
      _repeatTimer == null ? null : _settings.voiceRepeatInterval;

  /// Binds to [store] so tier changes are announced as they are published.
  void attach(AirspaceAlertStore store) {
    if (identical(_store, store)) return;
    _store?.removeListener(_onStoreChanged);
    _store = store;
    _attached = true;
    store.addListener(_onStoreChanged);
    // Saved templates may live in storage from a previous session.
    unawaited(_templates.load());
    _onStoreChanged();
  }

  /// Binds the platform engine and pins an offline voice before the first
  /// warning is due, so the first callout is not delayed by engine startup.
  /// Skipped entirely while spoken warnings are switched off.
  void _warmUpOnce() {
    if (_warmedUp) return;
    _warmedUp = true;
    unawaited(_warmUp());
  }

  Future<void> _warmUp() async {
    try {
      await AltitudeAnnouncementSpeaker.instance.warmUp(_language());
    } catch (_) {
      // A missing TTS engine must never disturb the alert pipeline.
    }
  }

  void _onStoreChanged() {
    final store = _store;
    if (store == null) return;
    handle(store.state, store.settings);
  }

  /// Applies one published state. Public so tests can drive the transitions
  /// without a store, timers or a live TTS engine.
  void handle(AirspaceAlertState state, AirspaceAlertSettings settings) {
    final previousTier = _state.tier;
    final previousInsideValues = _insideValues;
    _state = state;
    final previousInterval = _settings.voiceRepeatInterval;
    _settings = settings;
    final tier = state.tier;
    final zoneId = state.zone?.id;

    // Leaving the intrusion (or losing it) stops the reminder loop at once.
    if (tier != AirspaceAlertTier.inside) {
      _stopRepeat();
      _announcedInside = null;
    }
    if (tier != AirspaceAlertTier.imminent) _announcedImminent = null;
    if (tier != AirspaceAlertTier.approaching) _announcedApproaching = null;

    if (_isMutedNow) {
      // Clearing the latches means re-enabling audio speaks again instead of
      // resuming silently.
      _stopRepeat();
      _announcedApproaching = null;
      _announcedImminent = null;
      _announcedInside = null;
      _insideValues = null;
      return;
    }

    // The feature was switched on mid-flight: bind the voice now so the next
    // callout is immediate.
    _warmUpOnce();

    switch (tier) {
      case AirspaceAlertTier.approaching:
        if (!settings.voiceApproaching) return;
        if (zoneId == null || _announcedApproaching == zoneId) return;
        _announcedApproaching = zoneId;
        _announce(state);
      case AirspaceAlertTier.imminent:
        if (zoneId == null || _announcedImminent == zoneId) return;
        _announcedImminent = zoneId;
        _announce(state);
      case AirspaceAlertTier.inside:
        if (zoneId == null) {
          _insideValues = null;
          return;
        }
        _insideValues = AirspaceVoiceValues.fromState(state);
        final alreadyAnnounced = _announcedInside == zoneId;
        _announcedInside = zoneId;
        if (!alreadyAnnounced) {
          _announce(state);
          _startRepeat();
        } else if (previousInterval != settings.voiceRepeatInterval) {
          // Keep the running reminder aligned with the new interval.
          _startRepeat();
        }
      case AirspaceAlertTier.clear:
        _insideValues = null;
        if (settings.enabled &&
            settings.voiceExited &&
            previousTier == AirspaceAlertTier.inside &&
            previousInsideValues != null &&
            state.suppressedCount == 0) {
          _announceValues(
            AirspaceVoiceValues(
              tier: AirspaceAlertTier.clear,
              zoneName: previousInsideValues.zoneName,
              horizontalM: 0,
              verticalM: 0,
              verticalRelation: previousInsideValues.verticalRelation,
              classCode: previousInsideValues.classCode,
              floorM: previousInsideValues.floorM,
              ceilingM: previousInsideValues.ceilingM,
              voiceKindOverride: AirspaceVoiceKind.exited,
            ),
          );
        }
    }
  }

  /// One reminder tick, called by the repeat timer. Exposed for tests so the
  /// interval and muting logic can be exercised without a real clock.
  @visibleForTesting
  void repeatTick() {
    if (_state.tier != AirspaceAlertTier.inside) {
      _stopRepeat();
      return;
    }
    if (_isMutedNow || _availability() == SpeechAvailability.unavailable) {
      _stopRepeat();
      return;
    }
    _announce(_state);
  }

  void _startRepeat() {
    _repeatTimer?.cancel();
    _repeatTimer = Timer.periodic(
      _settings.voiceRepeatInterval,
      (_) => repeatTick(),
    );
  }

  void _stopRepeat() {
    _repeatTimer?.cancel();
    _repeatTimer = null;
  }

  bool get _isMutedNow {
    if (!_settings.voiceEnabled) return true;
    return _muted();
  }

  void _announce(AirspaceAlertState state) =>
      _announceValues(AirspaceVoiceValues.fromState(state));

  void _announceValues(AirspaceVoiceValues values) {
    if (_inProgress) return; // never overlap itself
    if (_isSpeaking()) return; // or an unrelated announcement
    if (_isMutedNow) return;
    unawaited(_speakValues(values));
  }

  Future<void> _speakValues(AirspaceVoiceValues values) async {
    _inProgress = true;
    try {
      if (leadIn > Duration.zero) {
        await Future<void>.delayed(leadIn);
        // The situation may have changed during the lead-in (exit, snooze,
        // mute): re-check before making noise.
        if (!_stillRelevant(values.tier)) return;
      }
      if (_availability() == SpeechAvailability.unavailable) return;
      final speak = _speakOverride ?? _platformSpeak;
      // The phrase follows the current language setting *and* the language the
      // engine will actually speak (the speaker reports the voice it resolved,
      // which may differ when the requested voice is not installed). Templates
      // are stored per language, so each case gets text written for that voice.
      await speak(
        preferred: _language(),
        phraseFor: (language) =>
            _templates.phraseFor(values, language),
        canSpeak: () => _stillRelevant(values.tier),
      );
    } catch (_) {
      // Speech failures are never allowed to interrupt the alert pipeline.
    } finally {
      _inProgress = false;
    }
  }

  /// Whether [values] (from [tier]) is still worth saying: same tier, still not
  /// muted, and — for the intrusion reminder — the feature still enabled.
  bool _stillRelevant(AirspaceAlertTier tier) {
    if (_state.tier != tier) return false;
    if (_isMutedNow) return false;
    return true;
  }

  Future<bool> _platformSpeak({
    required AnnouncementLanguage preferred,
    required String Function(AnnouncementLanguage language) phraseFor,
    required bool Function() canSpeak,
  }) {
    final speechSettings = AltitudeAnnouncementSettings.instance;
    return AltitudeAnnouncementSpeaker.instance.speak(
      preferred: preferred,
      phraseFor: phraseFor,
      rate: speechSettings.speechRate,
      volume: speechSettings.volume,
      canSpeak: canSpeak,
    );
  }

  /// Stops the reminder loop and any queued utterance (flight end, dispose).
  void hush() {
    _stopRepeat();
    _announcedApproaching = null;
    _announcedImminent = null;
    _announcedInside = null;
    _insideValues = null;
    unawaited(AltitudeAnnouncementSpeaker.instance.stop());
  }

  void dispose() {
    _store?.removeListener(_onStoreChanged);
    _store = null;
    _attached = false;
    _stopRepeat();
  }

  /// Whether the announcer is bound to a store.
  bool get isAttached => _attached;
}
