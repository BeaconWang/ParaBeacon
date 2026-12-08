import 'dart:math' as math;

import '../data/airspace_alert/airspace_alert_engine.dart';
import '../data/airspace_alert/airspace_alert_zone.dart';
import '../data/unit_settings.dart';
import 'altitude_announcement_speaker.dart';

/// Everything an airspace voice callout needs, captured from one
/// [AirspaceAlertState].
///
/// Kept as plain values (no state object) so the renderer stays a pure
/// function: the same snapshot can be spoken later by a queued utterance
/// without accidentally reading a newer, unrelated state.
class AirspaceVoiceValues {
  const AirspaceVoiceValues({
    required this.tier,
    required this.zoneName,
    required this.horizontalM,
    required this.verticalM,
    required this.verticalRelation,
    this.secondsToEntry,
  });

  factory AirspaceVoiceValues.fromState(AirspaceAlertState state) {
    return AirspaceVoiceValues(
      tier: state.tier,
      zoneName: state.zone?.name.trim().isNotEmpty == true
          ? state.zone!.name.trim()
          : 'airspace',
      horizontalM: state.horizontalM,
      verticalM: state.verticalM,
      verticalRelation: state.verticalRelation,
      secondsToEntry: state.secondsToEntry,
    );
  }

  final AirspaceAlertTier tier;
  final String zoneName;
  final double horizontalM;
  final double verticalM;
  final AirspaceVerticalRelation verticalRelation;
  final double? secondsToEntry;
}

/// Renders the spoken airspace warning for a tier.
///
/// Deliberately free of `BuildContext`/`AppLocalizations`: on-device TTS only
/// serialises the final string, and announcements must be speakable from a
/// background isolate-free callback without a widget tree. Language selection
/// mirrors the rest of the voice stack (Chinese if the UI/voice language is
/// Chinese, English otherwise), and units follow [UnitSettings] so the spoken
/// value matches the banner.
abstract final class AirspaceVoicePhrase {
  /// Short, actionable phrase for [values]. Never empty.
  static String render(
    AirspaceVoiceValues values,
    AnnouncementLanguage language,
  ) {
    final zh = language == AnnouncementLanguage.chinese;
    final name = values.zoneName;
    final vertical = _vertical(values, zh);
    switch (values.tier) {
      case AirspaceAlertTier.approaching:
        final distance = _distance(values.horizontalM, zh);
        return zh
            ? '接近空域，$name，前方$distance，$vertical。'
            : 'Approaching $name, $distance ahead, $vertical.';
      case AirspaceAlertTier.imminent:
        final seconds = _seconds(values.secondsToEntry);
        return zh
            ? '空域警告，$name，$seconds秒后进入，$vertical。'
            : 'Airspace warning. $name in $seconds seconds, $vertical.';
      case AirspaceAlertTier.inside:
        return zh
            ? '警告，已进入$name，请立即离开。'
            : 'Alert. Inside $name. Exit immediately.';
      case AirspaceAlertTier.clear:
        // Never spoken; kept for completeness so the switch stays exhaustive.
        return zh ? '空域正常' : 'Airspace clear';
    }
  }

  /// Vertical relationship, phrased for the ear rather than for a table.
  static String _vertical(AirspaceVoiceValues values, bool zh) {
    final clearance = _altitude(values.verticalM, zh);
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

  /// Spoken distance; switches from metres to kilometres at 1 km, exactly like
  /// the banner and the announcement templates.
  static String _distance(double metres, bool zh) {
    if (!metres.isFinite || metres.isNegative) {
      return zh ? '0米' : '0 meters';
    }
    final unit = UnitSettings.instance.defaultUnit(UnitDimension.distance);
    final effective = unit == 'auto' ? (metres < 1000 ? 'm' : 'km') : unit;
    final value = UnitValues.convert(metres, UnitDimension.distance, effective);
    final precise = (effective == 'km' || effective == 'mi') && value < 100;
    final text = precise ? value.toStringAsFixed(1) : value.round().toString();
    return '$text${zh ? '' : ' '}${_distanceWord(effective, zh)}';
  }

  /// Spoken vertical clearance in the pilot's altitude unit.
  static String _altitude(double metres, bool zh) {
    final unit = UnitSettings.instance.defaultUnit(UnitDimension.altitude);
    final value = UnitValues.convert(metres, UnitDimension.altitude, unit);
    final text = value.isFinite ? value.abs().round().toString() : '0';
    return '$text${zh ? '' : ' '}${unit == 'ft' ? (zh ? '英尺' : 'feet') : (zh ? '米' : 'meters')}';
  }

  /// ETA seconds, clamped to at least one so the phrase never says "in 0".
  static int _seconds(double? seconds) {
    if (seconds == null || !seconds.isFinite) return 0;
    return math.max(1, seconds.round());
  }

  static String _distanceWord(String unit, bool zh) => switch (unit) {
    'm' => zh ? '米' : 'meters',
    'ft' => zh ? '英尺' : 'feet',
    'mi' => zh ? '英里' : 'miles',
    _ => zh ? '公里' : 'kilometers',
  };
}
