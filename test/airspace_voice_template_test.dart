import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/audio/airspace_alert_voice.dart';
import 'package:parabeacon/audio/airspace_voice_phrase.dart';
import 'package:parabeacon/audio/airspace_voice_template_settings.dart';
import 'package:parabeacon/audio/altitude_announcement_bridge.dart'
    show preferredAnnouncementLanguage;
import 'package:parabeacon/audio/altitude_announcement_speaker.dart';
import 'package:parabeacon/controls/airspace_alert_settings_sheet.dart';
import 'package:parabeacon/l10n/app_localizations.dart';
import 'package:parabeacon/data/airspace_alert/airspace_alert_engine.dart';
import 'package:parabeacon/data/airspace_alert/airspace_alert_zone.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Editable airspace voice phrases: built-in defaults per language, token
// rendering, sanitising, persistence of the custom text and the announcer
// actually speaking the customised phrase.

AirspaceVoiceValues _values(AirspaceAlertTier tier) => AirspaceVoiceValues(
  tier: tier,
  zoneName: 'CTR Zone A',
  horizontalM: 1500,
  verticalM: 300,
  verticalRelation: AirspaceVerticalRelation.belowFloor,
  secondsToEntry: 30,
  classCode: 'CTR',
  floorM: 1200,
  ceilingM: 2400,
);

class _Recorder {
  final List<String> phrases = <String>[];

  Future<bool> speak({
    required AnnouncementLanguage preferred,
    required String Function(AnnouncementLanguage language) phraseFor,
    required bool Function() canSpeak,
  }) async {
    if (!canSpeak()) return false;
    phrases.add(phraseFor(preferred));
    return true;
  }
}

AirspaceAlertState _imminentState(DateTime at) => AirspaceAlertState(
  tier: AirspaceAlertTier.imminent,
  zone: AirspaceZone(
    id: 'zone-1',
    name: 'CTR Zone A',
    category: AirspaceZoneCategory.ctr,
    shape: AirspaceZoneShape.circle,
    source: AirspaceZoneSource.library,
    centerLat: 46,
    centerLon: 7,
    radiusM: 1000,
    floorM: 600,
    ceilingM: 2000,
  ),
  horizontalM: 800,
  verticalM: 300,
  verticalRelation: AirspaceVerticalRelation.belowFloor,
  secondsToEntry: 30,
  evaluatedAt: at,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('default templates', () {
    test('follow the language they are rendered in', () {
      final english = AirspaceVoiceTemplate.renderDefault(
        _values(AirspaceAlertTier.approaching),
        AnnouncementLanguage.english,
      );
      final chinese = AirspaceVoiceTemplate.renderDefault(
        _values(AirspaceAlertTier.approaching),
        AnnouncementLanguage.chinese,
      );

      expect(english, contains('Approaching CTR Zone A'));
      expect(english, contains('1.5 kilometers ahead'));
      expect(chinese, contains('接近空域'));
      expect(chinese, contains('CTR Zone A'));
      expect(chinese, isNot(contains('km')));
    });

    test('every kind has a default that fills in', () {
      for (final kind in AirspaceVoiceKind.values) {
        for (final language in AnnouncementLanguage.values) {
          final template = AirspaceVoiceTemplate.defaultFor(kind, language);
          final rendered = AirspaceVoiceTemplate.render(
            template,
            language,
            AirspaceVoiceTemplate.sampleFor(kind),
          );
          expect(
            rendered,
            isNot(contains('{')),
            reason: '${kind.name}/${language.name} left a token behind',
          );
          expect(rendered.trim(), isNotEmpty);
        }
      }
    });
  });

  group('custom templates', () {
    test('render every placeholder', () {
      final rendered = AirspaceVoiceTemplate.render(
        '{class} {name} d={distance} dv={distanceValue} du={distanceUnit} '
        'v={vertical} vv={verticalValue} vu={verticalUnit} '
        'b={band} s={seconds}',
        AnnouncementLanguage.english,
        _values(AirspaceAlertTier.imminent),
      );

      expect(rendered, contains('CTR CTR Zone A'));
      expect(rendered, contains('d=1.5 kilometers'));
      expect(rendered, contains('dv=1.5'));
      expect(rendered, contains('du=kilometers'));
      expect(rendered, contains('v=300 meters below floor'));
      expect(rendered, contains('vv=300'));
      expect(rendered, contains('vu=meters'));
      expect(rendered, contains('b=1200 meters to 2400 meters'));
      expect(rendered, contains('s=30'));
    });

    test('leave unknown tokens visible instead of dropping them', () {
      final rendered = AirspaceVoiceTemplate.render(
        '{name} {nope}',
        AnnouncementLanguage.english,
        _values(AirspaceAlertTier.inside),
      );

      expect(rendered, 'CTR Zone A {nope}');
    });

    test('sanitize trims, strips control characters and caps length', () {
      expect(AirspaceVoiceTemplate.sanitize(null), isNull);
      expect(AirspaceVoiceTemplate.sanitize('   '), isNull);
      expect(AirspaceVoiceTemplate.sanitize('  hey\nthere  '), 'hey there');
      final long = 'a' * (AirspaceVoiceTemplate.maxLength + 40);
      expect(
        AirspaceVoiceTemplate.sanitize(long)!.length,
        AirspaceVoiceTemplate.maxLength,
      );
    });
  });

  group('AirspaceVoiceTemplateSettings', () {
    test('stores a template per kind and language', () {
      final settings = AirspaceVoiceTemplateSettings.forTesting();
      expect(
        settings.isCustom(AirspaceVoiceKind.inside, AnnouncementLanguage.english),
        isFalse,
      );
      expect(
        settings.textFor(AirspaceVoiceKind.inside, AnnouncementLanguage.english),
        AirspaceVoiceTemplate.defaultFor(
          AirspaceVoiceKind.inside,
          AnnouncementLanguage.english,
        ),
      );

      settings.setTemplate(
        AirspaceVoiceKind.inside,
        AnnouncementLanguage.english,
        'Get out of {name}',
      );
      expect(
        settings.isCustom(AirspaceVoiceKind.inside, AnnouncementLanguage.english),
        isTrue,
      );
      // The other language keeps its own default.
      expect(
        settings.isCustom(AirspaceVoiceKind.inside, AnnouncementLanguage.chinese),
        isFalse,
      );
      expect(
        settings.phraseFor(
          _values(AirspaceAlertTier.inside),
          AnnouncementLanguage.english,
        ),
        'Get out of CTR Zone A',
      );

      settings.reset(AirspaceVoiceKind.inside, AnnouncementLanguage.english);
      expect(
        settings.isCustom(AirspaceVoiceKind.inside, AnnouncementLanguage.english),
        isFalse,
      );
    });

    test('a blank template falls back to the default', () {
      final settings = AirspaceVoiceTemplateSettings.forTesting();
      settings.setTemplate(
        AirspaceVoiceKind.imminent,
        AnnouncementLanguage.english,
        'Short warning',
      );
      settings.setTemplate(
        AirspaceVoiceKind.imminent,
        AnnouncementLanguage.english,
        '   ',
      );

      expect(
        settings.textFor(AirspaceVoiceKind.imminent, AnnouncementLanguage.english),
        AirspaceVoiceTemplate.defaultFor(
          AirspaceVoiceKind.imminent,
          AnnouncementLanguage.english,
        ),
      );
    });

    test('resetAll restores every default', () {
      final settings = AirspaceVoiceTemplateSettings.forTesting();
      for (final kind in AirspaceVoiceKind.values) {
        settings.setTemplate(kind, AnnouncementLanguage.english, 'x {name}');
      }
      expect(settings.isCustom(AirspaceVoiceKind.approaching, AnnouncementLanguage.english), isTrue);

      settings.resetAll();

      for (final kind in AirspaceVoiceKind.values) {
        expect(
          settings.isCustom(kind, AnnouncementLanguage.english),
          isFalse,
        );
      }
    });
  });

  group('announcer', () {
    test('speaks the customised template and the app language', () async {
      final templates = AirspaceVoiceTemplateSettings.forTesting();
      templates.setTemplate(
        AirspaceVoiceKind.imminent,
        AnnouncementLanguage.english,
        'Danger, {name} in {seconds} seconds',
      );
      final recorder = _Recorder();
      final announcer = AirspaceAlertVoiceAnnouncer(
        speak: recorder.speak,
        isSpeaking: () => false,
        muted: () => false,
        availability: () => SpeechAvailability.available,
        language: () => AnnouncementLanguage.english,
        templates: templates,
        leadIn: Duration.zero,
      );

      announcer.handle(
        _imminentState(DateTime(2026, 6, 1, 12)),
        const AirspaceAlertSettings(),
      );
      await Future<void>.delayed(Duration.zero);

      expect(recorder.phrases, hasLength(1));
      expect(recorder.phrases.single, 'Danger, CTR Zone A in 30 seconds');
    });

    test('falls back to the built-in phrase without customisation', () async {
      final templates = AirspaceVoiceTemplateSettings.forTesting();
      final recorder = _Recorder();
      final announcer = AirspaceAlertVoiceAnnouncer(
        speak: recorder.speak,
        isSpeaking: () => false,
        muted: () => false,
        availability: () => SpeechAvailability.available,
        language: () => AnnouncementLanguage.chinese,
        templates: templates,
        leadIn: Duration.zero,
      );

      announcer.handle(
        _imminentState(DateTime(2026, 6, 1, 12)),
        const AirspaceAlertSettings(),
      );
      await Future<void>.delayed(Duration.zero);

      expect(recorder.phrases.single, contains('空域警告'));
      expect(recorder.phrases.single, contains('30秒后进入'));
    });
  });

  group('settings sheet', () {
    testWidgets('editing a phrase updates the stored template and preview', (
      tester,
    ) async {
      final templates = AirspaceVoiceTemplateSettings.forTesting();
      final language = preferredAnnouncementLanguage();

      await tester.pumpWidget(
        MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: SingleChildScrollView(
              child: AirspaceVoicePhrasesSection(templates: templates),
            ),
          ),
        ),
      );

      // Collapsed by default: only the three previews are shown.
      expect(find.byType(TextFormField), findsNothing);

      await tester.tap(find.byIcon(Icons.edit_outlined).first);
      await tester.pumpAndSettle();
      expect(find.byType(TextFormField), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), 'Careful {name}');
      await tester.pumpAndSettle();

      expect(
        templates.textFor(AirspaceVoiceKind.approaching, language),
        'Careful {name}',
      );
      // The preview is rendered with the sample airspace name.
      expect(find.textContaining('Careful CTR Zone A'), findsOneWidget);

      // Reset restores the built-in wording.
      await tester.tap(find.byIcon(Icons.restart_alt));
      await tester.pumpAndSettle();
      expect(
        templates.isCustom(AirspaceVoiceKind.approaching, language),
        isFalse,
      );
    });
  });
}
