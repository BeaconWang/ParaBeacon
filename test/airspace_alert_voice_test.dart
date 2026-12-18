import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/audio/airspace_alert_voice.dart';
import 'package:parabeacon/audio/airspace_voice_phrase.dart';
import 'package:parabeacon/audio/altitude_announcement_speaker.dart';
import 'package:parabeacon/data/airspace_alert/airspace_alert_engine.dart';
import 'package:parabeacon/data/airspace_alert/airspace_alert_zone.dart';

// Spoken airspace warnings: phrase wording and the "speak once / repeat until
// exit / never overlap" state machine, both without a real TTS engine.

const AirspaceAlertSettings _settings = AirspaceAlertSettings();

AirspaceZone _zone({String id = 'zone-1', String name = 'CTR Zone A'}) =>
    AirspaceZone(
      id: id,
      name: name,
      category: AirspaceZoneCategory.ctr,
      shape: AirspaceZoneShape.circle,
      source: AirspaceZoneSource.library,
      centerLat: 46,
      centerLon: 7,
      radiusM: 1000,
      floorM: 600,
      ceilingM: 2000,
    );

AirspaceAlertState _state({
  required AirspaceAlertTier tier,
  AirspaceZone? zone,
  double horizontalM = 1500,
  double verticalM = 300,
  AirspaceVerticalRelation relation = AirspaceVerticalRelation.belowFloor,
  double? secondsToEntry = 30,
}) => AirspaceAlertState(
  tier: tier,
  zone: zone,
  horizontalM: tier == AirspaceAlertTier.inside ? 0 : horizontalM,
  verticalM: tier == AirspaceAlertTier.inside ? 0 : verticalM,
  verticalRelation: tier == AirspaceAlertTier.inside
      ? AirspaceVerticalRelation.within
      : relation,
  secondsToEntry: secondsToEntry,
  altitude: const AltitudeResolution(
    altitudeMslM: 900,
    source: AirspaceAltitudeSource.automatic,
    label: 'baro',
  ),
);

/// Records what would have been spoken instead of calling the platform TTS.
class _Recorder {
  final List<String> phrases = <String>[];
  final List<AnnouncementLanguage> languages = <AnnouncementLanguage>[];

  Future<bool> speak({
    required AnnouncementLanguage preferred,
    required String Function(AnnouncementLanguage language) phraseFor,
    required bool Function() canSpeak,
  }) async {
    if (!canSpeak()) return false;
    languages.add(preferred);
    phrases.add(phraseFor(preferred));
    return true;
  }
}

AirspaceAlertVoiceAnnouncer _announcer(
  _Recorder recorder, {
  bool muted = false,
  AnnouncementLanguage language = AnnouncementLanguage.english,
}) => AirspaceAlertVoiceAnnouncer(
  speak: recorder.speak,
  isSpeaking: () => false,
  muted: () => muted,
  availability: () => SpeechAvailability.available,
  language: () => language,
  leadIn: Duration.zero,
);

/// Lets the (unawaited) utterance reach its first await so `_inProgress`
/// clears before the next assertion.
Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  group('phrase rendering', () {
    test('approaching reads distance and vertical clearance', () {
      final phrase = AirspaceVoiceTemplate.renderDefault(
        AirspaceVoiceValues(
          tier: AirspaceAlertTier.approaching,
          zoneName: 'CTR Zone A',
          horizontalM: 1500,
          verticalM: 300,
          verticalRelation: AirspaceVerticalRelation.belowFloor,
        ),
        AnnouncementLanguage.english,
      );

      expect(phrase, contains('Approaching CTR Zone A'));
      expect(phrase, contains('1.5 kilometers ahead'));
      expect(phrase, contains('300 meters below floor'));
    });

    test('imminent reads the seconds and the clearance', () {
      final phrase = AirspaceVoiceTemplate.renderDefault(
        AirspaceVoiceValues(
          tier: AirspaceAlertTier.imminent,
          zoneName: 'CTR Zone A',
          horizontalM: 800,
          verticalM: 120,
          verticalRelation: AirspaceVerticalRelation.aboveCeiling,
          secondsToEntry: 29.6,
        ),
        AnnouncementLanguage.english,
      );

      expect(phrase, contains('Airspace warning'));
      expect(phrase, contains('in 30 seconds'));
      expect(phrase, contains('120 meters above ceiling'));
    });

    test('intrusion is short, imperative and has no distance', () {
      final phrase = AirspaceVoiceTemplate.renderDefault(
        AirspaceVoiceValues(
          tier: AirspaceAlertTier.inside,
          zoneName: 'CTR Zone A',
          horizontalM: 0,
          verticalM: 0,
          verticalRelation: AirspaceVerticalRelation.within,
        ),
        AnnouncementLanguage.english,
      );

      expect(phrase, 'Alert. Inside CTR Zone A. Exit immediately.');
    });

    test('chinese phrases use spoken units instead of abbreviations', () {
      final phrase = AirspaceVoiceTemplate.renderDefault(
        AirspaceVoiceValues(
          tier: AirspaceAlertTier.imminent,
          zoneName: '张家界禁区',
          horizontalM: 800,
          verticalM: 300,
          verticalRelation: AirspaceVerticalRelation.belowFloor,
          secondsToEntry: 30,
        ),
        AnnouncementLanguage.chinese,
      );

      expect(phrase, contains('30秒后进入'));
      expect(phrase, contains('低于下限300米'));
      expect(phrase, isNot(contains('km')));
    });

    test('a missing zone name still produces a speakable phrase', () {
      final phrase = AirspaceVoiceTemplate.renderDefault(
        AirspaceVoiceValues.fromState(
          _state(tier: AirspaceAlertTier.imminent),
        ),
        AnnouncementLanguage.english,
      );

      expect(phrase, contains('airspace'));
      expect(phrase, isNotEmpty);
    });

    test('exiting a volume uses the dedicated exit phrase', () {
      expect(
        AirspaceVoiceTemplate.renderDefault(
          AirspaceVoiceTemplate.sampleFor(AirspaceVoiceKind.exited),
          AnnouncementLanguage.english,
        ),
        'Exited CTR Zone A.',
      );
      expect(
        AirspaceVoiceTemplate.renderDefault(
          AirspaceVoiceTemplate.sampleFor(AirspaceVoiceKind.exited),
          AnnouncementLanguage.chinese,
        ),
        '已离开空域，CTR Zone A。',
      );
    });
  });

  group('AirspaceAlertVoiceAnnouncer', () {
    test('approaching stays silent unless the pilot opted in', () async {
      final recorder = _Recorder();
      final announcer = _announcer(recorder);
      final state = _state(tier: AirspaceAlertTier.approaching, zone: _zone());

      announcer.handle(state, _settings);
      await _settle();
      expect(recorder.phrases, isEmpty);

      announcer.handle(
        state,
        _settings.copyWith(voiceApproaching: true),
      );
      await _settle();
      expect(recorder.phrases, hasLength(1));
      expect(recorder.phrases.single, contains('Approaching CTR Zone A'));
    });

    test('approaching is spoken once per volume entry', () async {
      final recorder = _Recorder();
      final announcer = _announcer(recorder);
      const settings = AirspaceAlertSettings(voiceApproaching: true);
      final zone = _zone();
      final approaching = _state(
        tier: AirspaceAlertTier.approaching,
        zone: zone,
      );

      announcer.handle(approaching, settings);
      await _settle();
      announcer.handle(approaching, settings);
      await _settle();
      expect(recorder.phrases, hasLength(1));

      // Leaving and coming back speaks again.
      announcer.handle(
        _state(tier: AirspaceAlertTier.clear, zone: null),
        settings,
      );
      await _settle();
      announcer.handle(approaching, settings);
      await _settle();
      expect(recorder.phrases, hasLength(2));
    });

    test('imminent is spoken once per volume and per entry', () async {
      final recorder = _Recorder();
      final announcer = _announcer(recorder);
      final first = _state(tier: AirspaceAlertTier.imminent, zone: _zone());

      announcer.handle(first, _settings);
      await _settle();
      announcer.handle(first, _settings);
      await _settle();
      expect(recorder.phrases, hasLength(1));

      // A different volume re-arms the callout even without a clear phase.
      announcer.handle(
        _state(
          tier: AirspaceAlertTier.imminent,
          zone: _zone(id: 'zone-2', name: 'TMA North'),
        ),
        _settings,
      );
      await _settle();
      expect(recorder.phrases, hasLength(2));
      expect(recorder.phrases.last, contains('TMA North'));
    });

    test('intrusion repeats until the volume is exited', () async {
      final recorder = _Recorder();
      final announcer = _announcer(recorder);
      final zone = _zone();
      final inside = _state(tier: AirspaceAlertTier.inside, zone: zone);

      announcer.handle(inside, _settings);
      await _settle();
      expect(recorder.phrases, hasLength(1));
      expect(recorder.phrases.single, contains('Exit immediately'));
      expect(announcer.repeatInterval, const Duration(seconds: 12));

      announcer.repeatTick();
      await _settle();
      expect(recorder.phrases, hasLength(2));

      // Exiting stops the reminder and speaks the exit phrase once.
      announcer.handle(
        _state(tier: AirspaceAlertTier.clear, zone: null),
        _settings,
      );
      await _settle();
      expect(announcer.repeatInterval, isNull);
      expect(recorder.phrases, hasLength(3));
      expect(recorder.phrases.last, 'Exited CTR Zone A.');
      announcer.repeatTick();
      await _settle();
      expect(recorder.phrases, hasLength(3));
    });

    test('exit phrase can be disabled without affecting intrusion alerts', () async {
      final recorder = _Recorder();
      final announcer = _announcer(recorder);
      const settings = AirspaceAlertSettings(voiceExited: false);

      announcer.handle(
        _state(tier: AirspaceAlertTier.inside, zone: _zone()),
        settings,
      );
      await _settle();
      expect(recorder.phrases, hasLength(1));

      announcer.handle(
        _state(tier: AirspaceAlertTier.clear, zone: null),
        settings,
      );
      await _settle();
      expect(recorder.phrases, hasLength(1));
    });

    test('a snoozed/dismissed volume is never spoken', () async {
      final recorder = _Recorder();
      final announcer = _announcer(recorder);

      // The store publishes "clear" once a volume is suppressed.
      announcer.handle(
        _state(tier: AirspaceAlertTier.inside, zone: _zone()),
        _settings,
      );
      await _settle();
      expect(recorder.phrases, hasLength(1));

      announcer.handle(
        AirspaceAlertState(
          tier: AirspaceAlertTier.clear,
          suppressedCount: 1,
          altitude: const AltitudeResolution(
            altitudeMslM: 900,
            source: AirspaceAltitudeSource.automatic,
            label: 'baro',
          ),
        ),
        _settings,
      );
      await _settle();
      announcer.repeatTick();
      await _settle();
      expect(recorder.phrases, hasLength(1));
    });

    test('muting silences the voice and re-enabling speaks again', () async {
      final recorder = _Recorder();
      final announcer = _announcer(recorder, muted: true);
      final inside = _state(tier: AirspaceAlertTier.inside, zone: _zone());

      announcer.handle(inside, _settings);
      await _settle();
      expect(recorder.phrases, isEmpty);
      expect(announcer.repeatInterval, isNull);

      // Unmuting with the same state re-arms the callout.
      final unmuted = AirspaceAlertVoiceAnnouncer(
        speak: recorder.speak,
        isSpeaking: () => false,
        muted: () => false,
        availability: () => SpeechAvailability.available,
        language: () => AnnouncementLanguage.english,
        leadIn: Duration.zero,
      );
      unmuted.handle(inside, _settings);
      await _settle();
      expect(recorder.phrases, hasLength(1));
    });

    test('voiceEnabled=false keeps the voice off', () async {
      final recorder = _Recorder();
      final announcer = _announcer(recorder);
      const settings = AirspaceAlertSettings(voiceEnabled: false);

      announcer.handle(
        _state(tier: AirspaceAlertTier.inside, zone: _zone()),
        settings,
      );
      await _settle();
      expect(recorder.phrases, isEmpty);
    });

    test('a phrase in flight is never overlapped', () async {
      final recorder = _Recorder();
      final announcer = _announcer(recorder);

      announcer.handle(
        _state(tier: AirspaceAlertTier.imminent, zone: _zone()),
        _settings,
      );
      // Still awaiting the (fake) utterance: the next request is dropped rather
      // than queued behind it.
      announcer.handle(
        _state(
          tier: AirspaceAlertTier.imminent,
          zone: _zone(id: 'zone-2', name: 'TMA North'),
        ),
        _settings,
      );
      await _settle();
      expect(recorder.phrases, hasLength(1));
      expect(recorder.phrases.single, contains('CTR Zone A'));
    });

    test('the phrase follows the voice language', () async {
      final recorder = _Recorder();
      final announcer = _announcer(
        recorder,
        language: AnnouncementLanguage.chinese,
      );

      announcer.handle(
        _state(tier: AirspaceAlertTier.inside, zone: _zone(name: '禁区 A')),
        _settings,
      );
      await _settle();
      expect(recorder.languages.single, AnnouncementLanguage.chinese);
      expect(recorder.phrases.single, contains('请立即离开'));
    });
  });
}
