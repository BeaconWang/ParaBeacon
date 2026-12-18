import 'dart:math' as math;

import '../data/unit_settings.dart';
import 'altitude_announcement_speaker.dart';

/// Flight situations that can trigger a voice announcement. Each one has its
/// own (customizable) announcement text.
enum AnnouncementEvent {
  /// A new flight started.
  takeoff,

  /// Automatic detection resumed the previous flight record (quick relaunch).
  continueFlight,

  /// The flight ended.
  landing,

  /// Vertical speed stayed in the silent glide dead zone.
  glide,

  /// The altitude exceeded the highest altitude recorded so far.
  altitudeRecord,

  /// Device battery is getting low while recording.
  phoneBatteryLow,

  /// Device battery is critical and the flight was saved automatically.
  phoneBatteryCritical,

  /// A paired BLE sensor reports a low battery.
  sensorBatteryLow,

  /// GPS fix was lost during the flight.
  gpsLost,

  /// GPS fix returned after being lost.
  gpsRestored,

  /// Height above ground fell below the configured threshold.
  lowAgl,

  /// Sink rate exceeded the configured threshold.
  strongSink,

  /// The default/nearest landing point is within the configured distance.
  landingPointApproach,

  /// The aircraft arrived at the landing point.
  landingPointReached,

  /// The next competition turnpoint changed or a flight started with a task.
  taskNextTurnpoint,

  /// The aircraft entered the current turnpoint cylinder.
  taskTurnpointReached,

  /// The competition task is complete.
  taskFinished,

  /// The aircraft moved beyond the configured distance from takeoff.
  takeoffPointFar,

  /// Periodic flight summary while flying.
  periodicSummary,

  /// A flight-time milestone was reached.
  flightTimeMilestone,

  /// A flight-distance milestone was reached.
  distanceMilestone,

  /// The sun is about to set.
  sunsetReminder,

  /// An incoming chat message.
  chatMessage,

  /// A thermal was detected.
  thermalDetected;

  /// Takeoff / landing events are preceded by a notification ding.
  bool get isFlightTransition =>
      this == takeoff || this == continueFlight || this == landing;
}

/// Values that can be inserted into a voice announcement template.
///
/// Every optional value defaults to "unavailable" (NaN / null / empty), which
/// is spoken as zero where applicable.
class AnnouncementValues {
  const AnnouncementValues({
    required this.altitudeMeters,
    required this.climbMetersPerSecond,
    required this.groundSpeedKmh,
    this.heightAboveGroundMeters = double.nan,
    this.heightAboveTakeoffMeters = double.nan,
    this.maxAltitudeMeters = double.nan,
    this.distanceMeters = double.nan,
    this.windSpeedKmh = double.nan,
    this.flightDuration,
    this.clockTime,
    this.batteryPercent = double.nan,
    this.satellites = double.nan,
    this.gpsAccuracyMeters = double.nan,
    this.headingDegrees = double.nan,
    this.windDirectionDegrees = double.nan,
    this.distanceFromTakeoffMeters = double.nan,
    this.landingName = '',
    this.distanceToLandingMeters = double.nan,
    this.arrivalHeightMeters = double.nan,
    this.requiredGlideRatio = double.nan,
    this.landingEta,
    this.turnpointName = '',
    this.nextTurnpointName = '',
    this.nextTurnpointDistanceMeters = double.nan,
    this.taskRemainingMeters = double.nan,
    this.taskEta,
    this.minutesToSunset = double.nan,
    this.chatSender = '',
    this.chatMessage = '',
  });

  /// Representative values used for the preview and the test announcement.
  static final sample = AnnouncementValues(
    altitudeMeters: 1250,
    climbMetersPerSecond: 1.5,
    groundSpeedKmh: 32,
    heightAboveGroundMeters: 830,
    heightAboveTakeoffMeters: 420,
    maxAltitudeMeters: 1310,
    distanceMeters: 12400,
    windSpeedKmh: 12,
    flightDuration: const Duration(hours: 1, minutes: 5),
    clockTime: DateTime(2026, 1, 1, 14, 30),
    batteryPercent: 15,
    satellites: 9,
    gpsAccuracyMeters: 12,
    headingDegrees: 90,
    windDirectionDegrees: 270,
    distanceFromTakeoffMeters: 3200,
    landingName: 'Home Field',
    distanceToLandingMeters: 2000,
    arrivalHeightMeters: 300,
    requiredGlideRatio: 6.7,
    landingEta: const Duration(minutes: 3),
    turnpointName: 'TP1',
    nextTurnpointName: 'TP2',
    nextTurnpointDistanceMeters: 2500,
    taskRemainingMeters: 12000,
    taskEta: const Duration(minutes: 21),
    minutesToSunset: 30,
    chatSender: 'Alex',
    chatMessage: 'Hello',
  );

  /// Sample values that match the situation of [event], so the preview reads
  /// like the real announcement (e.g. a small sink rate in the dead zone).
  static AnnouncementValues sampleFor(AnnouncementEvent event) =>
      switch (event) {
        AnnouncementEvent.takeoff => sample.copyWith(
          altitudeMeters: 830,
          climbMetersPerSecond: 0.3,
          heightAboveGroundMeters: 5,
          heightAboveTakeoffMeters: 0,
          maxAltitudeMeters: 830,
          distanceMeters: 0,
          flightDuration: Duration.zero,
          distanceFromTakeoffMeters: 0,
          distanceToLandingMeters: double.nan,
          requiredGlideRatio: double.nan,
          clearLandingEta: true,
          clearTaskEta: true,
          taskRemainingMeters: double.nan,
          nextTurnpointDistanceMeters: double.nan,
        ),
        AnnouncementEvent.landing => sample.copyWith(
          altitudeMeters: 420,
          climbMetersPerSecond: 0,
          groundSpeedKmh: 0,
          heightAboveGroundMeters: 0,
          heightAboveTakeoffMeters: -410,
          distanceToLandingMeters: 0,
        ),
        AnnouncementEvent.glide => sample.copyWith(climbMetersPerSecond: -0.1),
        AnnouncementEvent.altitudeRecord => sample.copyWith(
          altitudeMeters: 1310,
          climbMetersPerSecond: 1.2,
        ),
        AnnouncementEvent.continueFlight => sample,
        AnnouncementEvent.phoneBatteryLow => sample.copyWith(
          batteryPercent: 15,
        ),
        AnnouncementEvent.phoneBatteryCritical => sample.copyWith(
          batteryPercent: 5,
        ),
        AnnouncementEvent.sensorBatteryLow => sample.copyWith(
          batteryPercent: 12,
        ),
        AnnouncementEvent.gpsLost => sample.copyWith(
          satellites: 3,
          gpsAccuracyMeters: 45,
        ),
        AnnouncementEvent.gpsRestored => sample.copyWith(
          satellites: 9,
          gpsAccuracyMeters: 8,
        ),
        AnnouncementEvent.lowAgl => sample.copyWith(
          altitudeMeters: 915,
          heightAboveGroundMeters: 85,
        ),
        AnnouncementEvent.strongSink => sample.copyWith(
          climbMetersPerSecond: -4.5,
        ),
        AnnouncementEvent.landingPointApproach => sample,
        AnnouncementEvent.landingPointReached => sample.copyWith(
          distanceToLandingMeters: 80,
        ),
        AnnouncementEvent.taskNextTurnpoint => sample,
        AnnouncementEvent.taskTurnpointReached => sample,
        AnnouncementEvent.taskFinished => sample,
        AnnouncementEvent.takeoffPointFar => sample,
        AnnouncementEvent.periodicSummary => sample,
        AnnouncementEvent.flightTimeMilestone => sample.copyWith(
          flightDuration: const Duration(minutes: 30),
        ),
        AnnouncementEvent.distanceMilestone => sample.copyWith(
          distanceMeters: 10000,
          distanceFromTakeoffMeters: 10000,
        ),
        AnnouncementEvent.sunsetReminder => sample.copyWith(
          minutesToSunset: 30,
        ),
        AnnouncementEvent.chatMessage => sample,
        AnnouncementEvent.thermalDetected => sample.copyWith(
          climbMetersPerSecond: 2.5,
        ),
      };

  final double altitudeMeters;
  final double climbMetersPerSecond;
  final double groundSpeedKmh;

  /// Height above the terrain below (AGL).
  final double heightAboveGroundMeters;

  /// Height relative to the takeoff altitude of the current flight.
  final double heightAboveTakeoffMeters;

  /// Highest altitude of the current flight.
  final double maxAltitudeMeters;

  /// Distance flown in the current flight.
  final double distanceMeters;

  final double windSpeedKmh;

  /// Duration of the current flight, or null when unknown.
  final Duration? flightDuration;

  /// Local clock time of the announcement, or null when unknown.
  final DateTime? clockTime;

  /// Battery percentage relevant to the event (phone or sensor).
  final double batteryPercent;

  /// Number of satellites in the current fix.
  final double satellites;

  /// Horizontal GPS accuracy in metres.
  final double gpsAccuracyMeters;

  /// Compass heading in degrees.
  final double headingDegrees;

  /// Wind direction in degrees.
  final double windDirectionDegrees;

  /// Distance from the takeoff point of the current flight.
  final double distanceFromTakeoffMeters;

  /// Name of the landing point target.
  final String landingName;

  /// Distance to the landing point.
  final double distanceToLandingMeters;

  /// Height above (positive) or below (negative) the landing point.
  final double arrivalHeightMeters;

  /// Required glide ratio to reach the landing point.
  final double requiredGlideRatio;

  /// Estimated time to reach the landing point.
  final Duration? landingEta;

  /// Name of the turnpoint that was reached.
  final String turnpointName;

  /// Name of the next turnpoint.
  final String nextTurnpointName;

  /// Distance to the next turnpoint.
  final double nextTurnpointDistanceMeters;

  /// Remaining optimized task distance to goal.
  final double taskRemainingMeters;

  /// Estimated time to complete the task.
  final Duration? taskEta;

  /// Minutes remaining until sunset.
  final double minutesToSunset;

  /// Sender name of an incoming chat message.
  final String chatSender;

  /// Text of an incoming chat message.
  final String chatMessage;

  AnnouncementValues copyWith({
    double? altitudeMeters,
    double? climbMetersPerSecond,
    double? groundSpeedKmh,
    double? heightAboveGroundMeters,
    double? heightAboveTakeoffMeters,
    double? maxAltitudeMeters,
    double? distanceMeters,
    double? windSpeedKmh,
    Duration? flightDuration,
    bool clearFlightDuration = false,
    DateTime? clockTime,
    double? batteryPercent,
    double? satellites,
    double? gpsAccuracyMeters,
    double? headingDegrees,
    double? windDirectionDegrees,
    double? distanceFromTakeoffMeters,
    String? landingName,
    double? distanceToLandingMeters,
    double? arrivalHeightMeters,
    double? requiredGlideRatio,
    Duration? landingEta,
    bool clearLandingEta = false,
    String? turnpointName,
    String? nextTurnpointName,
    double? nextTurnpointDistanceMeters,
    double? taskRemainingMeters,
    Duration? taskEta,
    bool clearTaskEta = false,
    double? minutesToSunset,
    String? chatSender,
    String? chatMessage,
  }) {
    return AnnouncementValues(
      altitudeMeters: altitudeMeters ?? this.altitudeMeters,
      climbMetersPerSecond: climbMetersPerSecond ?? this.climbMetersPerSecond,
      groundSpeedKmh: groundSpeedKmh ?? this.groundSpeedKmh,
      heightAboveGroundMeters:
          heightAboveGroundMeters ?? this.heightAboveGroundMeters,
      heightAboveTakeoffMeters:
          heightAboveTakeoffMeters ?? this.heightAboveTakeoffMeters,
      maxAltitudeMeters: maxAltitudeMeters ?? this.maxAltitudeMeters,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      windSpeedKmh: windSpeedKmh ?? this.windSpeedKmh,
      flightDuration: clearFlightDuration
          ? null
          : (flightDuration ?? this.flightDuration),
      clockTime: clockTime ?? this.clockTime,
      batteryPercent: batteryPercent ?? this.batteryPercent,
      satellites: satellites ?? this.satellites,
      gpsAccuracyMeters: gpsAccuracyMeters ?? this.gpsAccuracyMeters,
      headingDegrees: headingDegrees ?? this.headingDegrees,
      windDirectionDegrees: windDirectionDegrees ?? this.windDirectionDegrees,
      distanceFromTakeoffMeters:
          distanceFromTakeoffMeters ?? this.distanceFromTakeoffMeters,
      landingName: landingName ?? this.landingName,
      distanceToLandingMeters:
          distanceToLandingMeters ?? this.distanceToLandingMeters,
      arrivalHeightMeters: arrivalHeightMeters ?? this.arrivalHeightMeters,
      requiredGlideRatio: requiredGlideRatio ?? this.requiredGlideRatio,
      landingEta: clearLandingEta ? null : (landingEta ?? this.landingEta),
      turnpointName: turnpointName ?? this.turnpointName,
      nextTurnpointName: nextTurnpointName ?? this.nextTurnpointName,
      nextTurnpointDistanceMeters:
          nextTurnpointDistanceMeters ?? this.nextTurnpointDistanceMeters,
      taskRemainingMeters: taskRemainingMeters ?? this.taskRemainingMeters,
      taskEta: clearTaskEta ? null : (taskEta ?? this.taskEta),
      minutesToSunset: minutesToSunset ?? this.minutesToSunset,
      chatSender: chatSender ?? this.chatSender,
      chatMessage: chatMessage ?? this.chatMessage,
    );
  }
}

/// A placeholder that can be used in a template, e.g. `{altitude}`.
enum AnnouncementPlaceholder {
  altitude('altitude'),
  altitudeUnit('altitudeUnit'),
  climb('climb'),
  climbUnit('climbUnit'),
  groundSpeed('groundSpeed'),
  speedUnit('speedUnit'),
  heightAboveGround('agl'),
  heightAboveTakeoff('takeoffHeight'),
  maxAltitude('maxAltitude'),
  glideRatio('glideRatio'),
  windSpeed('windSpeed'),
  flightTime('flightTime'),
  distance('distance'),
  distanceUnit('distanceUnit'),
  time('time'),
  battery('battery'),
  satellites('satellites'),
  gpsAccuracy('gpsAccuracy'),
  heading('heading'),
  windDirection('windDirection'),
  takeoffDistance('takeoffDistance'),
  landingName('landingName'),
  landingDistance('landingDistance'),
  arrivalHeight('arrivalHeight'),
  requiredGlideRatio('requiredGlideRatio'),
  landingEta('landingEta'),
  turnpointName('turnpointName'),
  nextTurnpointName('nextTurnpointName'),
  nextTurnpointDistance('nextTurnpointDistance'),
  taskRemaining('taskRemaining'),
  taskEta('taskEta'),
  sunsetMinutes('sunsetMinutes'),
  sender('sender'),
  message('message');

  const AnnouncementPlaceholder(this.key);

  final String key;

  String get token => '{$key}';
}

/// Renders user-customizable voice announcement templates.
///
/// Templates are plain text with `{placeholder}` tokens (see
/// [AnnouncementPlaceholder]). Unknown tokens are left as-is so typos are
/// audible/visible rather than silently dropped. Units are rendered as spoken
/// words in the announcement language and follow the app's unit settings.
class AnnouncementTemplate {
  AnnouncementTemplate._();

  static const maxLength = 200;

  static final _tokenPattern = RegExp(r'\{(\w+)\}');
  static final _cjkPattern = RegExp(r'[\u3400-\u9fff\uf900-\ufaff]');

  /// Built-in announcement text for [event] in [language].
  static String defaultFor(
    AnnouncementLanguage language,
    AnnouncementEvent event,
  ) {
    final zh = language == AnnouncementLanguage.chinese;
    return switch (event) {
      AnnouncementEvent.takeoff => zh ? '起飞' : 'Takeoff',
      AnnouncementEvent.continueFlight => zh ? '继续飞行' : 'Continue flight',
      AnnouncementEvent.landing => zh ? '降落' : 'Landing',
      AnnouncementEvent.glide =>
        zh
            ? '高度：{altitude}，速度：{groundSpeed}'
            : 'Altitude: {altitude}, Speed: {groundSpeed}',
      AnnouncementEvent.altitudeRecord =>
        zh ? '刷新高度：{maxAltitude}' : 'Refresh altitude: {maxAltitude}',
      AnnouncementEvent.phoneBatteryLow =>
        zh
            ? '设备电量低，剩余百分之{battery}'
            : 'Device battery low, {battery} percent',
      AnnouncementEvent.phoneBatteryCritical =>
        zh
            ? '设备电量严重不足，已自动保存飞行记录'
            : 'Device battery critical. Flight record saved.',
      AnnouncementEvent.sensorBatteryLow =>
        zh
            ? '传感器电量低，剩余百分之{battery}'
            : 'Sensor battery low, {battery} percent',
      AnnouncementEvent.gpsLost => zh ? 'GPS信号丢失' : 'GPS signal lost',
      AnnouncementEvent.gpsRestored =>
        zh ? 'GPS信号已恢复' : 'GPS signal restored',
      AnnouncementEvent.lowAgl =>
        zh
            ? '低高度警告，离地{agl}{altitudeUnit}'
            : 'Low altitude, {agl} {altitudeUnit} above ground',
      AnnouncementEvent.strongSink =>
        zh
            ? '强下沉，{climb}{climbUnit}'
            : 'Strong sink, {climb} {climbUnit}',
      AnnouncementEvent.landingPointApproach =>
        zh
            ? '接近降落点{landingName}，距离{landingDistance}，高度差{arrivalHeight}，所需滑翔比{requiredGlideRatio}'
            : 'Approaching {landingName}, {landingDistance} away, height difference {arrivalHeight}, required glide ratio {requiredGlideRatio}',
      AnnouncementEvent.landingPointReached =>
        zh ? '已到达降落点{landingName}' : 'Reached {landingName}',
      AnnouncementEvent.taskNextTurnpoint =>
        zh
            ? '下一转弯点{nextTurnpointName}，距离{nextTurnpointDistance}'
            : 'Next turnpoint {nextTurnpointName}, {nextTurnpointDistance} away',
      AnnouncementEvent.taskTurnpointReached =>
        zh ? '到达转弯点{turnpointName}' : 'Reached turnpoint {turnpointName}',
      AnnouncementEvent.taskFinished => zh ? '航线完成' : 'Task complete',
      AnnouncementEvent.takeoffPointFar =>
        zh
            ? '已偏离起飞点{takeoffDistance}'
            : 'You are {takeoffDistance} from takeoff',
      AnnouncementEvent.periodicSummary =>
        zh
            ? '飞行时间{flightTime}，高度{altitude}{altitudeUnit}，离地{agl}{altitudeUnit}，速度{groundSpeed}{speedUnit}'
            : 'Flight time {flightTime}, altitude {altitude} {altitudeUnit}, {agl} {altitudeUnit} above ground, speed {groundSpeed} {speedUnit}',
      AnnouncementEvent.flightTimeMilestone =>
        zh ? '已飞行{flightTime}' : 'Flight time {flightTime}',
      AnnouncementEvent.distanceMilestone =>
        zh ? '已飞行{distance}{distanceUnit}' : 'Distance flown {distance} {distanceUnit}',
      AnnouncementEvent.sunsetReminder =>
        zh
            ? '距离日落还有{sunsetMinutes}分钟'
            : '{sunsetMinutes} minutes until sunset',
      AnnouncementEvent.chatMessage =>
        zh ? '{sender}：{message}' : '{sender}: {message}',
      AnnouncementEvent.thermalDetected =>
        zh
            ? '检测到热气流，平均上升{climb}{climbUnit}'
            : 'Thermal detected, averaging {climb} {climbUnit}',
    };
  }

  /// Normalizes user input; returns `null` for a blank template (use default).
  static String? sanitize(String? template) {
    if (template == null) return null;
    final singleLine = template
        .replaceAll(RegExp(r'[\u0000-\u001f\u007f]'), ' ')
        .trim();
    if (singleLine.isEmpty) return null;
    return singleLine.length > maxLength
        ? singleLine.substring(0, maxLength)
        : singleLine;
  }

  /// Language implied by the template text: Chinese characters select a
  /// Chinese voice, otherwise [fallback] is kept.
  static AnnouncementLanguage languageOf(
    String template,
    AnnouncementLanguage fallback,
  ) {
    if (_cjkPattern.hasMatch(template)) return AnnouncementLanguage.chinese;
    final withoutTokens = template.replaceAll(_tokenPattern, '');
    if (RegExp(r'[A-Za-z]').hasMatch(withoutTokens)) {
      return AnnouncementLanguage.english;
    }
    return fallback;
  }

  static String render(
    String template,
    AnnouncementLanguage language,
    AnnouncementValues values,
  ) {
    final units = UnitSettings.instance;
    final altitudeUnit = units.defaultUnit(UnitDimension.altitude);
    final climbUnit = units.defaultUnit(UnitDimension.verticalSpeed);
    final speedUnit = units.defaultUnit(UnitDimension.speed);
    final distanceUnit = units.defaultUnit(UnitDimension.distance);
    final zh = language == AnnouncementLanguage.chinese;
    // Unavailable values are voiced as zero rather than as "unknown".
    const unknown = '0';

    // Spell the sign out as a word. TTS engines often drop a leading ASCII
    // hyphen-minus, which made negative values (e.g. height below takeoff) be
    // voiced as if they were positive.
    String spokenSign(String text) {
      if (!text.startsWith('-')) return text;
      final magnitude = text.substring(1);
      return zh ? '负$magnitude' : 'minus $magnitude';
    }

    String number(double value, {int decimals = 0}) {
      if (!value.isFinite) return unknown;
      if (decimals == 0) return spokenSign(value.round().toString());
      final text = value.toStringAsFixed(decimals);
      return spokenSign(text == '-0.0' ? '0.0' : text);
    }

    String altitudeValue(double meters) => number(
      UnitValues.convert(meters, UnitDimension.altitude, altitudeUnit),
    );

    String speedValue(double kmh) =>
        number(UnitValues.convert(kmh, UnitDimension.speed, speedUnit));

    final distance = _distance(values.distanceMeters, distanceUnit, zh);

    String joinValue(String value, String unit) =>
        zh ? '$value$unit' : '$value $unit';

    String distancePhrase(double meters) {
      if (!meters.isFinite || meters < 0) {
        return joinValue(unknown, _distanceWord('m', zh));
      }
      final formatted = _distance(meters, distanceUnit, zh);
      if (formatted == null) return joinValue(unknown, _distanceWord('m', zh));
      return joinValue(formatted.$1, formatted.$2);
    }

    String altitudePhrase(double meters) {
      final unit = _altitudeWord(altitudeUnit, zh);
      if (!meters.isFinite) return joinValue(unknown, unit);
      final text = number(
        UnitValues.convert(meters, UnitDimension.altitude, altitudeUnit),
      );
      return joinValue(text, unit);
    }

    String ratioValue(double value) {
      if (!value.isFinite || value < 0) return unknown;
      if (value <= 0) return unknown;
      final ratio = math.min(99.0, value);
      return ratio < 10 ? ratio.toStringAsFixed(1) : ratio.round().toString();
    }

    final replacements = <String, String>{
      AnnouncementPlaceholder.altitude.key: altitudeValue(
        values.altitudeMeters,
      ),
      AnnouncementPlaceholder.altitudeUnit.key: _altitudeWord(altitudeUnit, zh),
      AnnouncementPlaceholder.climb.key: number(
        UnitValues.convert(
          values.climbMetersPerSecond,
          UnitDimension.verticalSpeed,
          climbUnit,
        ),
        decimals: climbUnit == 'fpm' ? 0 : 1,
      ),
      AnnouncementPlaceholder.climbUnit.key: _climbWord(climbUnit, zh),
      AnnouncementPlaceholder.groundSpeed.key: speedValue(
        values.groundSpeedKmh,
      ),
      AnnouncementPlaceholder.speedUnit.key: _speedWord(speedUnit, zh),
      AnnouncementPlaceholder.heightAboveGround.key: altitudeValue(
        values.heightAboveGroundMeters,
      ),
      AnnouncementPlaceholder.heightAboveTakeoff.key: altitudeValue(
        values.heightAboveTakeoffMeters,
      ),
      AnnouncementPlaceholder.maxAltitude.key: altitudeValue(
        values.maxAltitudeMeters,
      ),
      AnnouncementPlaceholder.glideRatio.key: _glideRatio(
        values.groundSpeedKmh,
        values.climbMetersPerSecond,
        unknown,
      ),
      AnnouncementPlaceholder.windSpeed.key: speedValue(values.windSpeedKmh),
      AnnouncementPlaceholder.flightTime.key: _duration(
        values.flightDuration,
        zh,
      ),
      AnnouncementPlaceholder.distance.key: distance?.$1 ?? unknown,
      AnnouncementPlaceholder.distanceUnit.key:
          distance?.$2 ??
          _distanceWord(distanceUnit == 'auto' ? 'km' : distanceUnit, zh),
      AnnouncementPlaceholder.time.key: _clock(values.clockTime, zh, unknown),
      AnnouncementPlaceholder.battery.key: number(values.batteryPercent),
      AnnouncementPlaceholder.satellites.key: number(values.satellites),
      AnnouncementPlaceholder.gpsAccuracy.key: number(values.gpsAccuracyMeters),
      AnnouncementPlaceholder.heading.key: number(
        values.headingDegrees.isFinite
            ? ((values.headingDegrees % 360) + 360) % 360
            : double.nan,
      ),
      AnnouncementPlaceholder.windDirection.key: number(
        values.windDirectionDegrees.isFinite
            ? ((values.windDirectionDegrees % 360) + 360) % 360
            : double.nan,
      ),
      AnnouncementPlaceholder.takeoffDistance.key: distancePhrase(
        values.distanceFromTakeoffMeters,
      ),
      AnnouncementPlaceholder.landingName.key:
          values.landingName.trim().isEmpty ? unknown : values.landingName,
      AnnouncementPlaceholder.landingDistance.key: distancePhrase(
        values.distanceToLandingMeters,
      ),
      AnnouncementPlaceholder.arrivalHeight.key: altitudePhrase(
        values.arrivalHeightMeters,
      ),
      AnnouncementPlaceholder.requiredGlideRatio.key: ratioValue(
        values.requiredGlideRatio,
      ),
      AnnouncementPlaceholder.landingEta.key: _duration(values.landingEta, zh),
      AnnouncementPlaceholder.turnpointName.key:
          values.turnpointName.trim().isEmpty ? unknown : values.turnpointName,
      AnnouncementPlaceholder.nextTurnpointName.key:
          values.nextTurnpointName.trim().isEmpty
          ? unknown
          : values.nextTurnpointName,
      AnnouncementPlaceholder.nextTurnpointDistance.key: distancePhrase(
        values.nextTurnpointDistanceMeters,
      ),
      AnnouncementPlaceholder.taskRemaining.key: distancePhrase(
        values.taskRemainingMeters,
      ),
      AnnouncementPlaceholder.taskEta.key: _duration(values.taskEta, zh),
      AnnouncementPlaceholder.sunsetMinutes.key: number(
        values.minutesToSunset,
      ),
      AnnouncementPlaceholder.sender.key:
          values.chatSender.trim().isEmpty ? unknown : values.chatSender,
      AnnouncementPlaceholder.message.key:
          values.chatMessage.trim().isEmpty ? unknown : values.chatMessage,
    };

    return template.replaceAllMapped(
      _tokenPattern,
      (match) => replacements[match.group(1)] ?? match.group(0)!,
    );
  }

  /// Ground distance per height lost; zero while (almost) not sinking.
  static String _glideRatio(
    double groundSpeedKmh,
    double climb,
    String unknown,
  ) {
    if (!groundSpeedKmh.isFinite || !climb.isFinite || climb > -0.05) {
      return unknown;
    }
    final ratio = math.min(99.0, (groundSpeedKmh / 3.6) / -climb);
    return ratio < 10 ? ratio.toStringAsFixed(1) : ratio.round().toString();
  }

  /// Spoken distance value and unit word; "auto" switches from meters to
  /// kilometers at 1 km like the dashboard does.
  static (String, String)? _distance(double meters, String unit, bool zh) {
    if (!meters.isFinite) return null;
    final effective = unit == 'auto' ? (meters < 1000 ? 'm' : 'km') : unit;
    final value = UnitValues.convert(meters, UnitDimension.distance, effective);
    final precise = (effective == 'km' || effective == 'mi') && value < 100;
    final text = precise ? value.toStringAsFixed(1) : value.round().toString();
    return (text, _distanceWord(effective, zh));
  }

  static String _duration(Duration? value, bool zh) {
    final duration = value == null || value.isNegative ? Duration.zero : value;
    final hours = duration.inHours;
    final minutes = duration.inMinutes % 60;
    final seconds = duration.inSeconds % 60;
    String en(int value, String word) => '$value $word${value == 1 ? '' : 's'}';
    if (hours > 0) {
      if (zh) return minutes == 0 ? '$hours小时' : '$hours小时$minutes分钟';
      return minutes == 0
          ? en(hours, 'hour')
          : '${en(hours, 'hour')} ${en(minutes, 'minute')}';
    }
    if (minutes > 0) return zh ? '$minutes分钟' : en(minutes, 'minute');
    return zh ? '$seconds秒' : en(seconds, 'second');
  }

  static String _clock(DateTime? time, bool zh, String unknown) {
    if (time == null) return unknown;
    final minutes = time.minute.toString().padLeft(2, '0');
    return zh ? '${time.hour}点$minutes分' : '${time.hour}:$minutes';
  }

  static String _altitudeWord(String unit, bool zh) =>
      unit == 'ft' ? (zh ? '英尺' : 'feet') : (zh ? '米' : 'meters');

  static String _climbWord(String unit, bool zh) => unit == 'fpm'
      ? (zh ? '英尺每分钟' : 'feet per minute')
      : (zh ? '米每秒' : 'meters per second');

  static String _speedWord(String unit, bool zh) => switch (unit) {
    'ms' => zh ? '米每秒' : 'meters per second',
    'mph' => zh ? '英里每小时' : 'miles per hour',
    'kn' => zh ? '节' : 'knots',
    _ => zh ? '公里每小时' : 'kilometers per hour',
  };

  static String _distanceWord(String unit, bool zh) => switch (unit) {
    'm' => zh ? '米' : 'meters',
    'ft' => zh ? '英尺' : 'feet',
    'mi' => zh ? '英里' : 'miles',
    _ => zh ? '公里' : 'kilometers',
  };
}
