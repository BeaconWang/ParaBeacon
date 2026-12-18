import 'dart:math' as math;

import '../data/airspace_alert/airspace_alert_engine.dart';
import '../data/airspace_alert/airspace_alert_zone.dart';
import '../data/unit_settings.dart';
import 'altitude_announcement_speaker.dart';
import 'announcement_template.dart' show AnnouncementTemplate;

/// The airspace situations that can be spoken.
///
/// A plain enum (rather than reusing [AirspaceAlertTier]) so templates can be
/// keyed on something that only contains speakable states — see
/// `AirspaceVoiceTemplateSettings`.
enum AirspaceVoiceKind {
  approaching,
  imminent,
  inside,
  exited;

  /// Maps an alert tier onto its spoken situation, or `null` when the tier is
  /// silent.
  static AirspaceVoiceKind? fromTier(AirspaceAlertTier tier) => switch (tier) {
    AirspaceAlertTier.approaching => AirspaceVoiceKind.approaching,
    AirspaceAlertTier.imminent => AirspaceVoiceKind.imminent,
    AirspaceAlertTier.inside => AirspaceVoiceKind.inside,
    AirspaceAlertTier.clear => null,
  };

  AirspaceAlertTier get tier => switch (this) {
    AirspaceVoiceKind.approaching => AirspaceAlertTier.approaching,
    AirspaceVoiceKind.imminent => AirspaceAlertTier.imminent,
    AirspaceVoiceKind.inside => AirspaceAlertTier.inside,
    AirspaceVoiceKind.exited => AirspaceAlertTier.clear,
  };
}

/// Values that can be inserted into an airspace voice template.
///
/// Captured from one [AirspaceAlertState] so a queued utterance speaks the
/// situation it was created for, not a newer one.
class AirspaceVoiceValues {
  const AirspaceVoiceValues({
    required this.tier,
    required this.zoneName,
    required this.horizontalM,
    required this.verticalM,
    required this.verticalRelation,
    this.secondsToEntry,
    this.classCode = '',
    this.floorM,
    this.ceilingM,
    this.voiceKindOverride,
  });

  factory AirspaceVoiceValues.fromState(AirspaceAlertState state) {
    final zone = state.zone;
    return AirspaceVoiceValues(
      tier: state.tier,
      zoneName: zone?.name.trim().isNotEmpty == true
          ? zone!.name.trim()
          : 'airspace',
      horizontalM: state.horizontalM,
      verticalM: state.verticalM,
      verticalRelation: state.verticalRelation,
      secondsToEntry: state.secondsToEntry,
      classCode: zone?.category.code ?? '',
      floorM: zone?.floorM,
      ceilingM: zone?.ceilingM,
    );
  }

  final AirspaceAlertTier tier;
  final String zoneName;
  final double horizontalM;
  final double verticalM;
  final AirspaceVerticalRelation verticalRelation;
  final double? secondsToEntry;

  /// OpenAir class token (`CTR`, `R`, `D`, …), empty when unknown.
  final String classCode;

  /// Airspace band in metres MSL; `null` floor = surface, `null` ceiling =
  /// unlimited.
  final double? floorM;
  final double? ceilingM;

  /// Explicit spoken situation for situations that are not derived from a
  /// [tier] (e.g. leaving an airspace), or null to derive it from [tier].
  final AirspaceVoiceKind? voiceKindOverride;

  /// Speakable situation, or null for [AirspaceAlertTier.clear].
  AirspaceVoiceKind? get kind =>
      voiceKindOverride ?? AirspaceVoiceKind.fromTier(tier);
}

/// Placeholders usable in a customised airspace phrase.
enum AirspaceVoicePlaceholder {
  /// Airspace name, e.g. `CTR Zone A`.
  name('name'),

  /// OpenAir class token, e.g. `CTR`.
  classCode('class'),

  /// Horizontal distance with its spoken unit, e.g. `1.5 kilometers`.
  distance('distance'),

  /// Just the number of [distance].
  distanceValue('distanceValue'),

  /// Just the unit word of [distance].
  distanceUnit('distanceUnit'),

  /// Vertical clearance with its direction, e.g. `300 meters below floor`.
  vertical('vertical'),

  /// Just the number of [vertical].
  verticalValue('verticalValue'),

  /// Just the unit word of [vertical].
  verticalUnit('verticalUnit'),

  /// The airspace band, e.g. `surface to 1800 meters`.
  band('band'),

  /// Seconds to entry, as an integer.
  seconds('seconds');

  const AirspaceVoicePlaceholder(this.key);

  final String key;

  String get token => '{$key}';
}

/// Renders the (customisable) spoken airspace warnings.
///
/// Templates are plain text with `{placeholder}` tokens (see
/// [AirspaceVoicePlaceholder]) and are stored per language, so an announcement
/// always follows the current language setting. Unknown tokens are left as-is,
/// exactly like [AnnouncementTemplate], so a typo is visible instead of being
/// silently dropped. Units follow [UnitSettings] and are spoken as words rather
/// than abbreviations, so offline TTS does not read out `km` letter by letter.
abstract final class AirspaceVoiceTemplate {
  /// Longest accepted template (matches the altitude announcements).
  static const int maxLength = AnnouncementTemplate.maxLength;

  static final RegExp _tokenPattern = RegExp(r'\{(\w+)\}');

  /// Normalises user input; `null` means "use the built-in default".
  static String? sanitize(String? template) =>
      AnnouncementTemplate.sanitize(template);

  /// Built-in phrase for [kind] in [language].
  static String defaultFor(
    AirspaceVoiceKind kind,
    AnnouncementLanguage language,
  ) {
    final zh = language == AnnouncementLanguage.chinese;
    return switch (kind) {
      AirspaceVoiceKind.approaching =>
        zh
            ? '接近空域，{name}，前方{distance}，{vertical}。'
            : 'Approaching {name}, {distance} ahead, {vertical}.',
      AirspaceVoiceKind.imminent =>
        zh
            ? '空域警告，{name}，{seconds}秒后进入，{vertical}。'
            : 'Airspace warning. {name} in {seconds} seconds, {vertical}.',
      AirspaceVoiceKind.inside =>
        zh ? '警告，已进入{name}，请立即离开。' : 'Alert. Inside {name}. Exit immediately.',
      AirspaceVoiceKind.exited =>
        zh ? '已离开空域，{name}。' : 'Exited {name}.',
    };
  }

  /// Representative values so the settings sheet can show what will be spoken.
  static AirspaceVoiceValues sampleFor(
    AirspaceVoiceKind kind, {
    String zoneName = 'CTR Zone A',
    String classCode = 'CTR',
  }) => switch (kind) {
    AirspaceVoiceKind.approaching => AirspaceVoiceValues(
      tier: AirspaceAlertTier.approaching,
      zoneName: zoneName,
      horizontalM: 1500,
      verticalM: 300,
      verticalRelation: AirspaceVerticalRelation.belowFloor,
      classCode: classCode,
      floorM: 1200,
      ceilingM: 2400,
    ),
    AirspaceVoiceKind.imminent => AirspaceVoiceValues(
      tier: AirspaceAlertTier.imminent,
      zoneName: zoneName,
      horizontalM: 800,
      verticalM: 120,
      verticalRelation: AirspaceVerticalRelation.aboveCeiling,
      secondsToEntry: 30,
      classCode: classCode,
      floorM: 600,
      ceilingM: 1200,
    ),
    AirspaceVoiceKind.inside => AirspaceVoiceValues(
      tier: AirspaceAlertTier.inside,
      zoneName: zoneName,
      horizontalM: 0,
      verticalM: 0,
      verticalRelation: AirspaceVerticalRelation.within,
      secondsToEntry: 0,
      classCode: classCode,
      floorM: 600,
      ceilingM: 1200,
    ),
    AirspaceVoiceKind.exited => AirspaceVoiceValues(
      tier: AirspaceAlertTier.clear,
      zoneName: zoneName,
      horizontalM: 0,
      verticalM: 0,
      verticalRelation: AirspaceVerticalRelation.within,
      classCode: classCode,
      floorM: 600,
      ceilingM: 1200,
      voiceKindOverride: AirspaceVoiceKind.exited,
    ),
  };

  /// Fills [template] for [values], rendered in [language].
  static String render(
    String template,
    AnnouncementLanguage language,
    AirspaceVoiceValues values,
  ) {
    final zh = language == AnnouncementLanguage.chinese;
    final distance = _distance(values.horizontalM, zh);
    final vertical = _altitude(values.verticalM, zh);
    final replacements = <String, String>{
      AirspaceVoicePlaceholder.name.key: values.zoneName,
      AirspaceVoicePlaceholder.classCode.key: values.classCode,
      AirspaceVoicePlaceholder.distance.key: _join(distance, zh),
      AirspaceVoicePlaceholder.distanceValue.key: distance.$1,
      AirspaceVoicePlaceholder.distanceUnit.key: distance.$2,
      AirspaceVoicePlaceholder.vertical.key: _verticalPhrase(values, zh),
      AirspaceVoicePlaceholder.verticalValue.key: vertical.$1,
      AirspaceVoicePlaceholder.verticalUnit.key: vertical.$2,
      AirspaceVoicePlaceholder.band.key: _band(values, zh),
      AirspaceVoicePlaceholder.seconds.key: _seconds(values.secondsToEntry),
    };
    return template.replaceAllMapped(
      _tokenPattern,
      (match) => replacements[match.group(1)] ?? match.group(0)!,
    );
  }

  /// Renders the built-in phrase for [values].
  ///
  /// Convenience for callers that have no customised template (tests, previews).
  static String renderDefault(
    AirspaceVoiceValues values,
    AnnouncementLanguage language,
  ) {
    final kind = values.kind ?? AirspaceVoiceKind.approaching;
    return render(defaultFor(kind, language), language, values);
  }

  /// English separates value and unit with a space; Chinese does not.
  static String _join((String, String) value, bool zh) =>
      zh ? '${value.$1}${value.$2}' : '${value.$1} ${value.$2}';

  /// Vertical relationship, phrased for the ear rather than for a table.
  static String _verticalPhrase(AirspaceVoiceValues values, bool zh) {
    final clearance = _join(_altitude(values.verticalM, zh), zh);
    return switch (values.verticalRelation) {
      AirspaceVerticalRelation.belowFloor => zh
          ? '低于下限$clearance'
          : '$clearance below floor',
      AirspaceVerticalRelation.aboveCeiling => zh
          ? '高于上限$clearance'
          : '$clearance above ceiling',
      AirspaceVerticalRelation.within => zh ? '在空域高度范围内' : 'at sector altitude',
    };
  }

  /// Airspace band, e.g. `surface to 1800 meters` / `地面到1800米`.
  static String _band(AirspaceVoiceValues values, bool zh) {
    final floor = values.floorM == null
        ? (zh ? '地面' : 'surface')
        : _join(_altitude(values.floorM!, zh), zh);
    final ceiling = values.ceilingM == null
        ? (zh ? '无限' : 'unlimited')
        : _join(_altitude(values.ceilingM!, zh), zh);
    return zh ? '$floor到$ceiling' : '$floor to $ceiling';
  }

  /// Spoken distance; switches from metres to kilometres at 1 km, like the
  /// banner and the announcement templates.
  static (String, String) _distance(double metres, bool zh) {
    if (!metres.isFinite || metres.isNegative) {
      return ('0', _distanceWord('m', zh));
    }
    final unit = UnitSettings.instance.defaultUnit(UnitDimension.distance);
    final effective = unit == 'auto' ? (metres < 1000 ? 'm' : 'km') : unit;
    final value = UnitValues.convert(metres, UnitDimension.distance, effective);
    final precise = (effective == 'km' || effective == 'mi') && value < 100;
    final text = precise ? value.toStringAsFixed(1) : value.round().toString();
    return (text, _distanceWord(effective, zh));
  }

  /// Spoken vertical value in the pilot's altitude unit.
  static (String, String) _altitude(double metres, bool zh) {
    final unit = UnitSettings.instance.defaultUnit(UnitDimension.altitude);
    final value = UnitValues.convert(metres, UnitDimension.altitude, unit);
    final text = value.isFinite ? value.abs().round().toString() : '0';
    return (text, unit == 'ft' ? (zh ? '英尺' : 'feet') : (zh ? '米' : 'meters'));
  }

  /// ETA seconds, clamped to at least one so the phrase never says "in 0".
  static String _seconds(double? seconds) {
    if (seconds == null || !seconds.isFinite) return '0';
    return math.max(1, seconds.round()).toString();
  }

  static String _distanceWord(String unit, bool zh) => switch (unit) {
    'm' => zh ? '米' : 'meters',
    'ft' => zh ? '英尺' : 'feet',
    'mi' => zh ? '英里' : 'miles',
    _ => zh ? '公里' : 'kilometers',
  };
}
