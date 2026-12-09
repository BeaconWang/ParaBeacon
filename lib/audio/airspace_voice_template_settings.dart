import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'airspace_voice_phrase.dart';
import 'altitude_announcement_speaker.dart';

/// Persisted, per-language templates for the spoken airspace warnings.
///
/// One template per [AirspaceVoiceKind] *per language* (`approaching`, `imminent`,
/// `inside` × Chinese/English). Storing them per language — instead of one shared
/// string — is what lets an announcement always follow the current language
/// setting: the announcer asks for the phrase in the language the TTS engine will
/// actually speak, and gets the template written for that language, falling back
/// to the built-in default when the pilot has not customised it.
///
/// Kept separate from [AirspaceAlertSettings] (which is a pure value object in
/// the data layer) so the alert geometry stays free of audio/UI concerns, and so
/// the settings sheet can listen for template edits on their own.
class AirspaceVoiceTemplateSettings extends ChangeNotifier {
  AirspaceVoiceTemplateSettings._();

  static final AirspaceVoiceTemplateSettings instance =
      AirspaceVoiceTemplateSettings._();

  @visibleForTesting
  AirspaceVoiceTemplateSettings.forTesting();

  static const String _prefix = 'pb.airspaceAlert.voice';

  static String _key(AirspaceVoiceKind kind, AnnouncementLanguage language) =>
      '$_prefix.template.${kind.name}.${language.name}';

  final Map<String, String> _templates = {};
  Future<void>? _loadFuture;

  /// Loads the saved templates once (safe to call repeatedly).
  Future<void> load() => _loadFuture ??= _load();

  Future<void> _load() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      for (final kind in AirspaceVoiceKind.values) {
        for (final language in AnnouncementLanguage.values) {
          final key = _key(kind, language);
          final value = AirspaceVoiceTemplate.sanitize(
            preferences.getString(key),
          );
          if (value != null) _templates[key] = value;
        }
      }
    } catch (_) {
      // Keep the built-in defaults when storage is unavailable.
    }
    notifyListeners();
  }

  /// Customised template, or `null` when the built-in default is in use.
  String? templateFor(
    AirspaceVoiceKind kind,
    AnnouncementLanguage language,
  ) => _templates[_key(kind, language)];

  /// Whether [kind] has a customised template in [language].
  bool isCustom(AirspaceVoiceKind kind, AnnouncementLanguage language) =>
      _templates.containsKey(_key(kind, language));

  /// Template that will be spoken: the customised one, else the default.
  String textFor(AirspaceVoiceKind kind, AnnouncementLanguage language) =>
      templateFor(kind, language) ??
      AirspaceVoiceTemplate.defaultFor(kind, language);

  /// Saves (or, with `null`/blank, resets) the template of [kind] in [language].
  void setTemplate(
    AirspaceVoiceKind kind,
    AnnouncementLanguage language,
    String? template,
  ) {
    final key = _key(kind, language);
    final next = AirspaceVoiceTemplate.sanitize(template);
    if (next == null) {
      if (!_templates.containsKey(key)) return;
      _templates.remove(key);
    } else {
      if (_templates[key] == next) return;
      _templates[key] = next;
    }
    _persist(key, next);
    notifyListeners();
  }

  /// Restores the built-in phrase.
  void reset(AirspaceVoiceKind kind, AnnouncementLanguage language) =>
      setTemplate(kind, language, null);

  /// Restores every built-in phrase.
  void resetAll() {
    if (_templates.isEmpty) return;
    final keys = _templates.keys.toList();
    _templates.clear();
    for (final key in keys) {
      _persist(key, null);
    }
    notifyListeners();
  }

  /// Phrase for [values] in [language], with the stored template applied.
  String phraseFor(AirspaceVoiceValues values, AnnouncementLanguage language) {
    final kind = values.kind ?? AirspaceVoiceKind.approaching;
    return AirspaceVoiceTemplate.render(
      textFor(kind, language),
      language,
      values,
    );
  }

  Future<void> _persist(String key, String? value) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (value == null) {
        await preferences.remove(key);
      } else {
        await preferences.setString(key, value);
      }
    } catch (_) {
      // In-memory value stays active for this session.
    }
  }
}
