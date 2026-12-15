import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'altitude_announcement_speaker.dart';
import 'announcement_template.dart';
import 'custom_announcement_rule.dart';

/// Which recorded altitudes a new altitude record is compared against.
enum AltitudeRecordScope {
  /// The highest altitude of the current flight.
  flight,

  /// The highest altitude of every logged flight and the current one.
  allFlights,
}

enum BleSensorAnnouncementEvent { connected, disconnected }

/// Persisted preferences for spoken flight announcements.
///
/// Features (each independently switchable, each with its own text):
///  * takeoff / landing / continue flight (quick relaunch),
///  * glide dead zone,
///  * new altitude record.
class AltitudeAnnouncementSettings extends ChangeNotifier {
  AltitudeAnnouncementSettings._();

  static final AltitudeAnnouncementSettings instance =
      AltitudeAnnouncementSettings._();

  static const _prefix = 'pb.altitudeAnnouncements';
  static const _kTemplate = '$_prefix.template';
  static const _kDuckVario = '$_prefix.duckVario';
  static const _kDuckLevel = '$_prefix.duckLevel';
  static const _kSpeechRate = '$_prefix.speechRate';
  static const _kVolume = '$_prefix.volume';
  static const _kAnnouncementsEnabled = '$_prefix.voiceEnabled';
  static const _kBleSensorAnnouncementsEnabled =
      '$_prefix.bleSensorAnnouncements.enabled';
  static const _kBleSensorAnnouncementTemplate =
      '$_prefix.bleSensorAnnouncements.template';
  static const _kTakeoffLandingEnabled = '$_prefix.takeoffLanding.enabled';
  static const _kGlideEnabled = '$_prefix.glide.enabled';
  static const _kGlideMinimum = '$_prefix.glide.minimum';
  static const _kGlideMaximum = '$_prefix.glide.maximum';
  static const _kGlideDelay = '$_prefix.glide.delaySeconds';
  static const _kGlideRepeat = '$_prefix.glide.repeatSeconds';
  static const _kRecordEnabled = '$_prefix.record.enabled';
  static const _kRecordScope = '$_prefix.record.scope';
  static const _kRecordInterval = '$_prefix.record.intervalSeconds';
  static const _kCustomRules = '$_prefix.customRules';

  // Safety & status.
  static const _kPhoneBatteryEnabled = '$_prefix.phoneBattery.enabled';
  static const _kSensorBatteryEnabled = '$_prefix.sensorBattery.enabled';
  static const _kSensorBatteryThreshold = '$_prefix.sensorBattery.threshold';
  static const _kGpsEnabled = '$_prefix.gps.enabled';
  static const _kLowAglEnabled = '$_prefix.lowAgl.enabled';
  static const _kLowAglThreshold = '$_prefix.lowAgl.thresholdMeters';
  static const _kStrongSinkEnabled = '$_prefix.strongSink.enabled';
  static const _kStrongSinkThreshold = '$_prefix.strongSink.thresholdMps';

  // Navigation & tasks.
  static const _kLandingPointEnabled = '$_prefix.landingPoint.enabled';
  static const _kLandingPointDistance = '$_prefix.landingPoint.distanceMeters';
  static const _kTaskEnabled = '$_prefix.task.enabled';
  static const _kTakeoffDistanceEnabled = '$_prefix.takeoffDistance.enabled';
  static const _kTakeoffDistanceThreshold =
      '$_prefix.takeoffDistance.thresholdMeters';

  // Timed reminders.
  static const _kPeriodicEnabled = '$_prefix.periodic.enabled';
  static const _kPeriodicMinutes = '$_prefix.periodic.minutes';
  static const _kMilestoneEnabled = '$_prefix.milestone.enabled';
  static const _kSunsetEnabled = '$_prefix.sunset.enabled';

  // Communication & thermal.
  static const _kChatEnabled = '$_prefix.chat.enabled';
  static const _kChatDirectOnly = '$_prefix.chat.directOnly';
  static const _kThermalEnabled = '$_prefix.thermal.enabled';

  // Threshold ranges.
  static const minSensorBatteryThreshold = 5.0;
  static const maxSensorBatteryThreshold = 50.0;
  static const defaultSensorBatteryThreshold = 15.0;

  static const minLowAglThreshold = 20.0;
  static const maxLowAglThreshold = 500.0;
  static const defaultLowAglThreshold = 100.0;

  static const minStrongSinkThreshold = -10.0;
  static const maxStrongSinkThreshold = -1.0;
  static const defaultStrongSinkThreshold = -4.0;

  static const minLandingPointDistance = 300.0;
  static const maxLandingPointDistance = 10000.0;
  static const defaultLandingPointDistance = 2000.0;

  static const minTakeoffDistanceThreshold = 500.0;
  static const maxTakeoffDistanceThreshold = 20000.0;
  static const defaultTakeoffDistanceThreshold = 3000.0;

  static const minPeriodicMinutes = 1.0;
  static const maxPeriodicMinutes = 30.0;
  static const defaultPeriodicMinutes = 5.0;
  static const milestoneTimeMinutes = 30;
  static const milestoneDistanceMeters = 10000.0;
  static const sunsetReminderMinutes = 30;
  static const sunsetFinalReminderMinutes = 15;

  /// Keys of the removed climb (lift range) announcement, deleted on load.
  static const _obsoleteKeys = [
    '$_prefix.enabled',
    '$_prefix.minimumLiftSpeed',
    '$_prefix.maximumLiftSpeed',
    _kTemplate,
  ];

  /// Storage key of the custom text for [event].
  static String _templateKey(AnnouncementEvent event) =>
      '$_kTemplate.${event.name}';

  static String _bleSensorTemplateKey(
    BleSensorAnnouncementEvent event,
    AnnouncementLanguage language,
  ) => '$_kBleSensorAnnouncementTemplate.${event.name}.${language.name}';

  static String defaultBleSensorAnnouncement(
    BleSensorAnnouncementEvent event,
    AnnouncementLanguage language,
  ) {
    final chinese = language == AnnouncementLanguage.chinese;
    return switch (event) {
      BleSensorAnnouncementEvent.connected =>
        chinese ? '蓝牙传感器已连接' : 'Bluetooth sensor connected',
      BleSensorAnnouncementEvent.disconnected =>
        chinese ? '蓝牙传感器已断开连接' : 'Bluetooth sensor disconnected',
    };
  }

  /// Allowed range for [speechRate] (multiple of the normal speaking speed).
  static const minSpeechRate = AltitudeAnnouncementSpeaker.minRate;
  static const maxSpeechRate = AltitudeAnnouncementSpeaker.maxRate;
  static const defaultSpeechRate = 1.0;

  /// Allowed range for [volume] (0 = silent, 1 = full volume).
  static const minVolume = 0.0;
  static const maxVolume = 1.0;
  static const defaultVolume = 1.0;

  /// Allowed range for [varioDuckLevel] (fraction of normal vario volume kept
  /// while speaking). 0 silences the vario completely during speech.
  static const minDuckLevel = 0.0;
  static const maxDuckLevel = 0.9;

  /// Limits of the glide dead-zone vertical-speed range (m/s).
  ///
  /// They cover the Vario sound threshold sliders (sink -6.0 .. -0.5 m/s, lift
  /// 0.0 .. 3.0 m/s) so the vario's own silent band can always be adopted as
  /// the dead zone without clamping.
  static const glideRangeMin = -6.0;
  static const glideRangeMax = 3.0;
  static const defaultGlideMinimum = -0.2;
  static const defaultGlideMaximum = 0.0;

  /// Limits of the time spent in the dead zone before announcing (seconds).
  static const minGlideDelay = 0.0;
  static const maxGlideDelay = 2.0;
  static const defaultGlideDelay = 0.1;

  /// Limits of the repeat interval while staying in the dead zone (seconds).
  /// The interval is a hard rate limit: at most one announcement per interval,
  /// even when the dead zone is entered several times.
  static const minGlideRepeat = 1.0;
  static const maxGlideRepeat = 20.0;
  static const defaultGlideRepeat = 5.0;

  /// Limits of the minimum time between two altitude record announcements
  /// while records keep being broken (seconds).
  static const minRecordInterval = 1.0;
  static const maxRecordInterval = 60.0;
  static const defaultRecordInterval = 5.0;

  final Map<AnnouncementEvent, String> _templates = {};
  final Map<String, String> _bleSensorTemplates = {};
  bool _duckVario = true;
  double _varioDuckLevel = 0.3;
  double _speechRate = defaultSpeechRate;
  double _volume = defaultVolume;
  bool _announcementsEnabled = true;
  bool _bleSensorAnnouncementsEnabled = true;
  bool _takeoffLandingEnabled = true;
  bool _glideEnabled = true;
  double _glideMinimum = defaultGlideMinimum;
  double _glideMaximum = defaultGlideMaximum;
  double _glideDelaySeconds = defaultGlideDelay;
  double _glideRepeatSeconds = defaultGlideRepeat;
  bool _recordEnabled = true;
  AltitudeRecordScope _recordScope = AltitudeRecordScope.flight;
  double _recordIntervalSeconds = defaultRecordInterval;
  final List<CustomAnnouncementRule> _customRules = [];
  bool _phoneBatteryEnabled = true;
  bool _sensorBatteryEnabled = true;
  double _sensorBatteryThreshold = defaultSensorBatteryThreshold;
  bool _gpsEnabled = true;
  bool _lowAglEnabled = true;
  double _lowAglThreshold = defaultLowAglThreshold;
  bool _strongSinkEnabled = true;
  double _strongSinkThreshold = defaultStrongSinkThreshold;
  bool _landingPointEnabled = true;
  double _landingPointDistance = defaultLandingPointDistance;
  bool _taskEnabled = true;
  bool _takeoffDistanceEnabled = true;
  double _takeoffDistanceThreshold = defaultTakeoffDistanceThreshold;
  bool _periodicEnabled = false;
  double _periodicMinutes = defaultPeriodicMinutes;
  bool _milestoneEnabled = true;
  bool _sunsetEnabled = true;
  bool _chatEnabled = false;
  bool _chatDirectOnly = false;
  bool _thermalEnabled = false;
  Future<void>? _loadFuture;

  /// Speaking speed as a multiple of the normal speed (1.0 = normal).
  double get speechRate => _speechRate;

  /// Voice volume (0..1), independent of vario tones and announcement chimes.
  double get volume => _volume;

  /// Master switch for all automatic voice announcements.
  bool get announcementsEnabled => _announcementsEnabled;

  /// Whether Bluetooth sensor connect/disconnect events are spoken.
  bool get bleSensorAnnouncementsEnabled => _bleSensorAnnouncementsEnabled;

  /// Takeoff / landing / continue-flight announcements.
  bool get takeoffLandingEnabled => _takeoffLandingEnabled;

  /// Glide dead-zone announcement and its vertical-speed range (m/s).
  bool get glideEnabled => _glideEnabled;
  double get glideMinimum => _glideMinimum;
  double get glideMaximum => _glideMaximum;

  /// Time the vertical speed must stay in the dead zone before speaking.
  double get glideDelaySeconds => _glideDelaySeconds;
  Duration get glideDelay =>
      Duration(milliseconds: (_glideDelaySeconds * 1000).round());

  /// Minimum interval between two dead-zone announcements: they repeat at
  /// this rate while the vertical speed stays in the zone, and re-entering
  /// the zone inside the interval does not announce again.
  double get glideRepeatSeconds => _glideRepeatSeconds;
  Duration get glideRepeat =>
      Duration(milliseconds: (_glideRepeatSeconds * 1000).round());

  /// Configurable live-data announcement rules.
  List<CustomAnnouncementRule> get customRules =>
      List.unmodifiable(_customRules);
  int get nextCustomRuleId => _customRules.fold<int>(
    0,
    (next, rule) => rule.id >= next ? rule.id + 1 : next,
  );

  /// New altitude record announcement.
  bool get recordEnabled => _recordEnabled;
  AltitudeRecordScope get recordScope => _recordScope;

  /// Minimum time between two record announcements while records keep
  /// being broken.
  double get recordIntervalSeconds => _recordIntervalSeconds;
  Duration get recordInterval =>
      Duration(milliseconds: (_recordIntervalSeconds * 1000).round());

  // ── Safety & status ─────────────────────────────────────────────────────
  bool get phoneBatteryAnnouncementsEnabled => _phoneBatteryEnabled;
  bool get sensorBatteryAnnouncementsEnabled => _sensorBatteryEnabled;
  double get sensorBatteryThresholdPercent => _sensorBatteryThreshold;
  bool get gpsAnnouncementsEnabled => _gpsEnabled;
  bool get lowAglEnabled => _lowAglEnabled;
  double get lowAglThresholdMeters => _lowAglThreshold;
  bool get strongSinkEnabled => _strongSinkEnabled;
  double get strongSinkThresholdMps => _strongSinkThreshold;

  // ── Navigation & tasks ──────────────────────────────────────────────────
  bool get landingPointAnnouncementsEnabled => _landingPointEnabled;
  double get landingPointDistanceMeters => _landingPointDistance;
  bool get taskAnnouncementsEnabled => _taskEnabled;
  bool get takeoffDistanceEnabled => _takeoffDistanceEnabled;
  double get takeoffDistanceThresholdMeters => _takeoffDistanceThreshold;

  // ── Timed reminders ─────────────────────────────────────────────────────
  bool get periodicSummaryEnabled => _periodicEnabled;
  double get periodicSummaryMinutes => _periodicMinutes;
  Duration get periodicSummaryInterval =>
      Duration(milliseconds: (_periodicMinutes * 60000).round());
  bool get milestoneAnnouncementsEnabled => _milestoneEnabled;
  bool get sunsetReminderEnabled => _sunsetEnabled;

  // ── Communication & thermal ─────────────────────────────────────────────
  bool get chatAnnouncementsEnabled => _chatEnabled;
  bool get chatDirectOnly => _chatDirectOnly;
  bool get thermalAnnouncementsEnabled => _thermalEnabled;

  /// Whether any announcement can currently be triggered.
  bool get anyEnabled =>
      _announcementsEnabled &&
      (_takeoffLandingEnabled ||
          _glideEnabled ||
          _recordEnabled ||
          _customRules.any((rule) => rule.enabled) ||
          _bleSensorAnnouncementsEnabled ||
          _phoneBatteryEnabled ||
          _sensorBatteryEnabled ||
          _gpsEnabled ||
          _lowAglEnabled ||
          _strongSinkEnabled ||
          _landingPointEnabled ||
          _taskEnabled ||
          _takeoffDistanceEnabled ||
          _periodicEnabled ||
          _milestoneEnabled ||
          _sunsetEnabled ||
          _chatEnabled ||
          _thermalEnabled);

  /// Whether the vario tone is lowered while an announcement is spoken.
  bool get duckVario => _duckVario;

  /// Fraction (0..0.9) of the normal vario volume kept while speaking.
  double get varioDuckLevel => _varioDuckLevel;

  /// User-defined template for [event], or `null` to use the built-in
  /// default for the current language.
  String? templateFor(AnnouncementEvent event) => _templates[event];

  String? customBleSensorAnnouncementText(
    BleSensorAnnouncementEvent event,
    AnnouncementLanguage language,
  ) => _bleSensorTemplates[_bleSensorTemplateKey(event, language)];

  String bleSensorAnnouncementText(
    BleSensorAnnouncementEvent event,
    AnnouncementLanguage language,
  ) =>
      customBleSensorAnnouncementText(event, language) ??
      defaultBleSensorAnnouncement(event, language);

  Future<void> load() => _loadFuture ??= _loadPreferences();

  Future<void> _loadPreferences() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      for (final key in _obsoleteKeys) {
        if (preferences.containsKey(key)) await preferences.remove(key);
      }
      for (final event in AnnouncementEvent.values) {
        final value = AnnouncementTemplate.sanitize(
          preferences.getString(_templateKey(event)),
        );
        if (value == null) {
          _templates.remove(event);
        } else {
          _templates[event] = value;
        }
      }
      for (final event in BleSensorAnnouncementEvent.values) {
        for (final language in AnnouncementLanguage.values) {
          final key = _bleSensorTemplateKey(event, language);
          final value = AnnouncementTemplate.sanitize(
            preferences.getString(key),
          );
          if (value == null) {
            _bleSensorTemplates.remove(key);
          } else {
            _bleSensorTemplates[key] = value;
          }
        }
      }
      _duckVario = preferences.getBool(_kDuckVario) ?? _duckVario;
      final duckLevel = preferences.getDouble(_kDuckLevel);
      if (duckLevel != null && duckLevel.isFinite) {
        _varioDuckLevel = duckLevel.clamp(minDuckLevel, maxDuckLevel);
      }
      final rate = preferences.getDouble(_kSpeechRate);
      if (rate != null && rate.isFinite) {
        _speechRate = rate.clamp(minSpeechRate, maxSpeechRate);
      }
      final volume = preferences.getDouble(_kVolume);
      if (volume != null && volume.isFinite) {
        _volume = volume.clamp(minVolume, maxVolume);
      }
      _announcementsEnabled =
          preferences.getBool(_kAnnouncementsEnabled) ?? _announcementsEnabled;
      _bleSensorAnnouncementsEnabled =
          preferences.getBool(_kBleSensorAnnouncementsEnabled) ??
          _bleSensorAnnouncementsEnabled;
      _takeoffLandingEnabled =
          preferences.getBool(_kTakeoffLandingEnabled) ??
          _takeoffLandingEnabled;
      _glideEnabled = preferences.getBool(_kGlideEnabled) ?? _glideEnabled;
      final glideMinimum = preferences.getDouble(_kGlideMinimum);
      final glideMaximum = preferences.getDouble(_kGlideMaximum);
      if (glideMinimum != null && glideMinimum.isFinite) {
        _glideMinimum = glideMinimum.clamp(glideRangeMin, glideRangeMax - 0.1);
      }
      if (glideMaximum != null && glideMaximum.isFinite) {
        _glideMaximum = glideMaximum.clamp(_glideMinimum + 0.1, glideRangeMax);
      } else if (_glideMaximum < _glideMinimum + 0.1) {
        _glideMaximum = _glideMinimum + 0.1;
      }
      final glideDelay = preferences.getDouble(_kGlideDelay);
      if (glideDelay != null && glideDelay.isFinite) {
        _glideDelaySeconds = glideDelay.clamp(minGlideDelay, maxGlideDelay);
      }
      final glideRepeat = preferences.getDouble(_kGlideRepeat);
      if (glideRepeat != null && glideRepeat.isFinite) {
        _glideRepeatSeconds = glideRepeat.clamp(minGlideRepeat, maxGlideRepeat);
      }
      _recordEnabled = preferences.getBool(_kRecordEnabled) ?? _recordEnabled;
      final scope = preferences.getString(_kRecordScope);
      _recordScope = AltitudeRecordScope.values.firstWhere(
        (value) => value.name == scope,
        orElse: () => AltitudeRecordScope.flight,
      );
      final recordInterval = preferences.getDouble(_kRecordInterval);
      if (recordInterval != null && recordInterval.isFinite) {
        _recordIntervalSeconds = recordInterval.clamp(
          minRecordInterval,
          maxRecordInterval,
        );
      }
      _customRules
        ..clear()
        ..addAll(
          CustomAnnouncementRule.decodeList(
            preferences.getString(_kCustomRules),
          ),
        );
      _phoneBatteryEnabled =
          preferences.getBool(_kPhoneBatteryEnabled) ?? _phoneBatteryEnabled;
      _sensorBatteryEnabled =
          preferences.getBool(_kSensorBatteryEnabled) ?? _sensorBatteryEnabled;
      final sensorBattery = preferences.getDouble(_kSensorBatteryThreshold);
      if (sensorBattery != null && sensorBattery.isFinite) {
        _sensorBatteryThreshold = sensorBattery.clamp(
          minSensorBatteryThreshold,
          maxSensorBatteryThreshold,
        );
      }
      _gpsEnabled = preferences.getBool(_kGpsEnabled) ?? _gpsEnabled;
      _lowAglEnabled =
          preferences.getBool(_kLowAglEnabled) ?? _lowAglEnabled;
      final lowAgl = preferences.getDouble(_kLowAglThreshold);
      if (lowAgl != null && lowAgl.isFinite) {
        _lowAglThreshold = lowAgl.clamp(
          minLowAglThreshold,
          maxLowAglThreshold,
        );
      }
      _strongSinkEnabled =
          preferences.getBool(_kStrongSinkEnabled) ?? _strongSinkEnabled;
      final strongSink = preferences.getDouble(_kStrongSinkThreshold);
      if (strongSink != null && strongSink.isFinite) {
        _strongSinkThreshold = strongSink.clamp(
          minStrongSinkThreshold,
          maxStrongSinkThreshold,
        );
      }
      _landingPointEnabled =
          preferences.getBool(_kLandingPointEnabled) ?? _landingPointEnabled;
      final landingDistance = preferences.getDouble(_kLandingPointDistance);
      if (landingDistance != null && landingDistance.isFinite) {
        _landingPointDistance = landingDistance.clamp(
          minLandingPointDistance,
          maxLandingPointDistance,
        );
      }
      _taskEnabled = preferences.getBool(_kTaskEnabled) ?? _taskEnabled;
      _takeoffDistanceEnabled =
          preferences.getBool(_kTakeoffDistanceEnabled) ??
          _takeoffDistanceEnabled;
      final takeoffDistance = preferences.getDouble(
        _kTakeoffDistanceThreshold,
      );
      if (takeoffDistance != null && takeoffDistance.isFinite) {
        _takeoffDistanceThreshold = takeoffDistance.clamp(
          minTakeoffDistanceThreshold,
          maxTakeoffDistanceThreshold,
        );
      }
      _periodicEnabled =
          preferences.getBool(_kPeriodicEnabled) ?? _periodicEnabled;
      final periodicMinutes = preferences.getDouble(_kPeriodicMinutes);
      if (periodicMinutes != null && periodicMinutes.isFinite) {
        _periodicMinutes = periodicMinutes.clamp(
          minPeriodicMinutes,
          maxPeriodicMinutes,
        );
      }
      _milestoneEnabled =
          preferences.getBool(_kMilestoneEnabled) ?? _milestoneEnabled;
      _sunsetEnabled = preferences.getBool(_kSunsetEnabled) ?? _sunsetEnabled;
      _chatEnabled = preferences.getBool(_kChatEnabled) ?? _chatEnabled;
      _chatDirectOnly =
          preferences.getBool(_kChatDirectOnly) ?? _chatDirectOnly;
      _thermalEnabled =
          preferences.getBool(_kThermalEnabled) ?? _thermalEnabled;
    } catch (_) {
      // Keep defaults if local storage is unavailable.
    }
    notifyListeners();
  }

  void setAnnouncementsEnabled(bool enabled) {
    if (_announcementsEnabled == enabled) return;
    _announcementsEnabled = enabled;
    _persistBool(_kAnnouncementsEnabled, enabled);
    notifyListeners();
  }

  void setBleSensorAnnouncementsEnabled(bool enabled) {
    if (_bleSensorAnnouncementsEnabled == enabled) return;
    _bleSensorAnnouncementsEnabled = enabled;
    _persistBool(_kBleSensorAnnouncementsEnabled, enabled);
    notifyListeners();
  }

  void setBleSensorAnnouncementText(
    BleSensorAnnouncementEvent event,
    AnnouncementLanguage language,
    String? text,
  ) {
    final key = _bleSensorTemplateKey(event, language);
    final next = AnnouncementTemplate.sanitize(text);
    if (_bleSensorTemplates[key] == next) return;
    if (next == null) {
      _bleSensorTemplates.remove(key);
    } else {
      _bleSensorTemplates[key] = next;
    }
    _persistTemplate(key, next);
    notifyListeners();
  }

  void setTakeoffLandingEnabled(bool enabled) {
    if (_takeoffLandingEnabled == enabled) return;
    _takeoffLandingEnabled = enabled;
    _persistBool(_kTakeoffLandingEnabled, enabled);
    notifyListeners();
  }

  void setGlideEnabled(bool enabled) {
    if (_glideEnabled == enabled) return;
    _glideEnabled = enabled;
    _persistBool(_kGlideEnabled, enabled);
    notifyListeners();
  }

  void setRecordEnabled(bool enabled) {
    if (_recordEnabled == enabled) return;
    _recordEnabled = enabled;
    _persistBool(_kRecordEnabled, enabled);
    notifyListeners();
  }

  void setRecordScope(AltitudeRecordScope scope) {
    if (_recordScope == scope) return;
    _recordScope = scope;
    _persistString(_kRecordScope, scope.name);
    notifyListeners();
  }

  void setRecordIntervalSeconds(double seconds) {
    if (!seconds.isFinite) return;
    final next = _snap(seconds.clamp(minRecordInterval, maxRecordInterval), 1);
    if (_recordIntervalSeconds == next) return;
    _recordIntervalSeconds = next;
    _persistDouble(_kRecordInterval, next);
    notifyListeners();
  }

  void setGlideRange(double minimum, double maximum) {
    if (!minimum.isFinite || !maximum.isFinite) return;
    final nextMinimum = _snap(
      minimum.clamp(glideRangeMin, glideRangeMax - 0.1),
      10,
    );
    final nextMaximum = _snap(
      maximum.clamp(nextMinimum + 0.1, glideRangeMax),
      10,
    );
    if (_glideMinimum == nextMinimum && _glideMaximum == nextMaximum) return;
    _glideMinimum = nextMinimum;
    _glideMaximum = nextMaximum;
    _persistDouble(_kGlideMinimum, nextMinimum);
    _persistDouble(_kGlideMaximum, nextMaximum);
    notifyListeners();
  }

  /// Adopts the Vario sound deadband (its sink and lift thresholds) as the
  /// glide dead-zone range.
  void applyVarioThresholds({
    required double sinkThreshold,
    required double liftThreshold,
  }) {
    setGlideRange(sinkThreshold, liftThreshold);
  }

  void setGlideDelaySeconds(double seconds) {
    if (!seconds.isFinite) return;
    final next = _snap(seconds.clamp(minGlideDelay, maxGlideDelay), 10);
    if (_glideDelaySeconds == next) return;
    _glideDelaySeconds = next;
    _persistDouble(_kGlideDelay, next);
    notifyListeners();
  }

  void setGlideRepeatSeconds(double seconds) {
    if (!seconds.isFinite) return;
    final next = _snap(seconds.clamp(minGlideRepeat, maxGlideRepeat), 1);
    if (_glideRepeatSeconds == next) return;
    _glideRepeatSeconds = next;
    _persistDouble(_kGlideRepeat, next);
    notifyListeners();
  }

  void saveCustomRule(CustomAnnouncementRule rule) {
    if (rule.id < 0 ||
        !rule.threshold.isFinite ||
        !rule.upperThreshold.isFinite ||
        (rule.repeatSeconds != null && !rule.repeatSeconds!.isFinite)) {
      return;
    }
    if (rule.condition == AnnouncementCondition.withinRange &&
        rule.upperThreshold < rule.threshold) {
      return;
    }
    final safeRule = CustomAnnouncementRule(
      id: rule.id,
      metric: rule.metric,
      condition: rule.condition,
      threshold: rule.threshold,
      upperThreshold: rule.upperThreshold,
      repeatSeconds: rule.repeatSeconds
          ?.clamp(
            CustomAnnouncementRule.minRepeatSeconds,
            CustomAnnouncementRule.maxRepeatSeconds,
          )
          .toDouble(),
      enabled: rule.enabled,
      content: AnnouncementTemplate.sanitize(rule.content) ?? '',
    );
    final index = _customRules.indexWhere((item) => item.id == rule.id);
    if (index < 0) {
      if (_customRules.length >= CustomAnnouncementRule.maxRules) return;
      _customRules.add(safeRule);
    } else {
      _customRules[index] = safeRule;
    }
    _persistString(
      _kCustomRules,
      CustomAnnouncementRule.encodeList(_customRules),
    );
    notifyListeners();
  }

  void setCustomRuleEnabled(int id, bool enabled) {
    final index = _customRules.indexWhere((rule) => rule.id == id);
    if (index < 0 || _customRules[index].enabled == enabled) return;
    _customRules[index] = _customRules[index].copyWith(enabled: enabled);
    _persistString(
      _kCustomRules,
      CustomAnnouncementRule.encodeList(_customRules),
    );
    notifyListeners();
  }

  void removeCustomRule(int id) {
    if (!_customRules.any((rule) => rule.id == id)) return;
    _customRules.removeWhere((rule) => rule.id == id);
    _persistString(
      _kCustomRules,
      CustomAnnouncementRule.encodeList(_customRules),
    );
    notifyListeners();
  }

  void setDuckVario(bool value) {
    if (_duckVario == value) return;
    _duckVario = value;
    _persistBool(_kDuckVario, value);
    notifyListeners();
  }

  void setVarioDuckLevel(double level) {
    if (!level.isFinite) return;
    final next = level.clamp(minDuckLevel, maxDuckLevel);
    if (_varioDuckLevel == next) return;
    _varioDuckLevel = next;
    _persistDouble(_kDuckLevel, next);
    notifyListeners();
  }

  void setSpeechRate(double rate) {
    if (!rate.isFinite) return;
    // Snap to 0.05 steps so persisted values stay tidy.
    final next = _snap(rate.clamp(minSpeechRate, maxSpeechRate), 20);
    if (_speechRate == next) return;
    _speechRate = next;
    _persistDouble(_kSpeechRate, next);
    notifyListeners();
  }

  void setVolume(double volume) {
    if (!volume.isFinite) return;
    final next = volume.clamp(minVolume, maxVolume);
    if (_volume == next) return;
    _volume = next;
    _persistDouble(_kVolume, next);
    notifyListeners();
  }

  // ── Safety & status ─────────────────────────────────────────────────────
  void setPhoneBatteryAnnouncementsEnabled(bool enabled) {
    if (_phoneBatteryEnabled == enabled) return;
    _phoneBatteryEnabled = enabled;
    _persistBool(_kPhoneBatteryEnabled, enabled);
    notifyListeners();
  }

  void setSensorBatteryAnnouncementsEnabled(bool enabled) {
    if (_sensorBatteryEnabled == enabled) return;
    _sensorBatteryEnabled = enabled;
    _persistBool(_kSensorBatteryEnabled, enabled);
    notifyListeners();
  }

  void setSensorBatteryThresholdPercent(double percent) {
    if (!percent.isFinite) return;
    final next = _snap(
      percent.clamp(minSensorBatteryThreshold, maxSensorBatteryThreshold),
      1,
    );
    if (_sensorBatteryThreshold == next) return;
    _sensorBatteryThreshold = next;
    _persistDouble(_kSensorBatteryThreshold, next);
    notifyListeners();
  }

  void setGpsAnnouncementsEnabled(bool enabled) {
    if (_gpsEnabled == enabled) return;
    _gpsEnabled = enabled;
    _persistBool(_kGpsEnabled, enabled);
    notifyListeners();
  }

  void setLowAglEnabled(bool enabled) {
    if (_lowAglEnabled == enabled) return;
    _lowAglEnabled = enabled;
    _persistBool(_kLowAglEnabled, enabled);
    notifyListeners();
  }

  void setLowAglThresholdMeters(double meters) {
    if (!meters.isFinite) return;
    final next = _snap(
      meters.clamp(minLowAglThreshold, maxLowAglThreshold),
      1,
    );
    if (_lowAglThreshold == next) return;
    _lowAglThreshold = next;
    _persistDouble(_kLowAglThreshold, next);
    notifyListeners();
  }

  void setStrongSinkEnabled(bool enabled) {
    if (_strongSinkEnabled == enabled) return;
    _strongSinkEnabled = enabled;
    _persistBool(_kStrongSinkEnabled, enabled);
    notifyListeners();
  }

  void setStrongSinkThresholdMps(double threshold) {
    if (!threshold.isFinite) return;
    final next = _snap(
      threshold.clamp(minStrongSinkThreshold, maxStrongSinkThreshold),
      10,
    );
    if (_strongSinkThreshold == next) return;
    _strongSinkThreshold = next;
    _persistDouble(_kStrongSinkThreshold, next);
    notifyListeners();
  }

  // ── Navigation & tasks ──────────────────────────────────────────────────
  void setLandingPointAnnouncementsEnabled(bool enabled) {
    if (_landingPointEnabled == enabled) return;
    _landingPointEnabled = enabled;
    _persistBool(_kLandingPointEnabled, enabled);
    notifyListeners();
  }

  void setLandingPointDistanceMeters(double meters) {
    if (!meters.isFinite) return;
    final next = _snap(
      meters.clamp(minLandingPointDistance, maxLandingPointDistance),
      1,
    );
    if (_landingPointDistance == next) return;
    _landingPointDistance = next;
    _persistDouble(_kLandingPointDistance, next);
    notifyListeners();
  }

  void setTaskAnnouncementsEnabled(bool enabled) {
    if (_taskEnabled == enabled) return;
    _taskEnabled = enabled;
    _persistBool(_kTaskEnabled, enabled);
    notifyListeners();
  }

  void setTakeoffDistanceEnabled(bool enabled) {
    if (_takeoffDistanceEnabled == enabled) return;
    _takeoffDistanceEnabled = enabled;
    _persistBool(_kTakeoffDistanceEnabled, enabled);
    notifyListeners();
  }

  void setTakeoffDistanceThresholdMeters(double meters) {
    if (!meters.isFinite) return;
    final next = _snap(
      meters.clamp(
        minTakeoffDistanceThreshold,
        maxTakeoffDistanceThreshold,
      ),
      1,
    );
    if (_takeoffDistanceThreshold == next) return;
    _takeoffDistanceThreshold = next;
    _persistDouble(_kTakeoffDistanceThreshold, next);
    notifyListeners();
  }

  // ── Timed reminders ─────────────────────────────────────────────────────
  void setPeriodicSummaryEnabled(bool enabled) {
    if (_periodicEnabled == enabled) return;
    _periodicEnabled = enabled;
    _persistBool(_kPeriodicEnabled, enabled);
    notifyListeners();
  }

  void setPeriodicSummaryMinutes(double minutes) {
    if (!minutes.isFinite) return;
    final next = _snap(
      minutes.clamp(minPeriodicMinutes, maxPeriodicMinutes),
      1,
    );
    if (_periodicMinutes == next) return;
    _periodicMinutes = next;
    _persistDouble(_kPeriodicMinutes, next);
    notifyListeners();
  }

  void setMilestoneAnnouncementsEnabled(bool enabled) {
    if (_milestoneEnabled == enabled) return;
    _milestoneEnabled = enabled;
    _persistBool(_kMilestoneEnabled, enabled);
    notifyListeners();
  }

  void setSunsetReminderEnabled(bool enabled) {
    if (_sunsetEnabled == enabled) return;
    _sunsetEnabled = enabled;
    _persistBool(_kSunsetEnabled, enabled);
    notifyListeners();
  }

  // ── Communication & thermal ─────────────────────────────────────────────
  void setChatAnnouncementsEnabled(bool enabled) {
    if (_chatEnabled == enabled) return;
    _chatEnabled = enabled;
    _persistBool(_kChatEnabled, enabled);
    notifyListeners();
  }

  void setChatDirectOnly(bool enabled) {
    if (_chatDirectOnly == enabled) return;
    _chatDirectOnly = enabled;
    _persistBool(_kChatDirectOnly, enabled);
    notifyListeners();
  }

  void setThermalAnnouncementsEnabled(bool enabled) {
    if (_thermalEnabled == enabled) return;
    _thermalEnabled = enabled;
    _persistBool(_kThermalEnabled, enabled);
    notifyListeners();
  }

  /// Sets the custom template of [event]; a blank value restores the default.
  void setTemplateFor(AnnouncementEvent event, String? template) {
    final next = AnnouncementTemplate.sanitize(template);
    if (_templates[event] == next) return;
    if (next == null) {
      _templates.remove(event);
    } else {
      _templates[event] = next;
    }
    _persistTemplate(_templateKey(event), next);
    notifyListeners();
  }

  /// Rounds [value] to steps of `1 / stepsPerUnit`.
  static double _snap(double value, int stepsPerUnit) =>
      ((value * stepsPerUnit).round() / stepsPerUnit).toDouble();

  void _persistTemplate(String key, String? value) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (value == null) {
        await preferences.remove(key);
      } else {
        await preferences.setString(key, value);
      }
    } catch (_) {}
  }

  void _persistBool(String key, bool value) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(key, value);
    } catch (_) {}
  }

  void _persistDouble(String key, double value) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setDouble(key, value);
    } catch (_) {}
  }

  void _persistString(String key, String value) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(key, value);
    } catch (_) {}
  }
}
