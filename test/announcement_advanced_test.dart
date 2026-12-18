import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/audio/altitude_announcement_bridge.dart';
import 'package:parabeacon/audio/altitude_announcement_settings.dart';
import 'package:parabeacon/audio/altitude_announcement_speaker.dart';
import 'package:parabeacon/audio/announcement_template.dart';
import 'package:parabeacon/data/competition/competition_task.dart';
import 'package:parabeacon/data/competition/competition_task_store.dart';
import 'package:parabeacon/data/flight_data.dart';
import 'package:parabeacon/data/flight_state.dart';
import 'package:parabeacon/data/landing_point_store.dart';
import 'package:parabeacon/data/sun_times.dart';
import 'package:parabeacon/data/takeoff_reference.dart';
import 'package:parabeacon/data/thermal_detector.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestSource extends ChangeNotifier implements FlightDataView {
  _TestSource(this._data);

  FlightData _data;

  @override
  FlightData get data => _data;

  void update(FlightData data) {
    _data = data;
    notifyListeners();
  }
}

class _RecordingSpeaker extends AltitudeAnnouncementSpeaker {
  final List<String> phrases = <String>[];

  @override
  SpeechAvailability get availability => SpeechAvailability.available;

  @override
  Future<void> warmUp(AnnouncementLanguage preferred) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<bool> speak({
    required AnnouncementLanguage preferred,
    required String Function(AnnouncementLanguage language) phraseFor,
    bool waitIfBusy = false,
    Duration busyTimeout = const Duration(seconds: 45),
    double rate = 1.0,
    double volume = 1.0,
    Future<void> Function()? prelude,
    bool Function()? canSpeak,
  }) async {
    if (canSpeak != null && !canSpeak()) return false;
    if (prelude != null) await prelude();
    phrases.add(phraseFor(preferred));
    return true;
  }
}

Future<void> _pump() => Future<void>.delayed(const Duration(milliseconds: 10));

Future<AltitudeAnnouncementSettings> _resetSettings() async {
  final settings = AltitudeAnnouncementSettings.instance;
  await settings.load();
  settings.setAnnouncementsEnabled(true);
  settings.setBleSensorAnnouncementsEnabled(false);
  settings.setTakeoffLandingEnabled(false);
  settings.setGlideEnabled(false);
  settings.setRecordEnabled(false);
  settings.setPhoneBatteryAnnouncementsEnabled(false);
  settings.setSensorBatteryAnnouncementsEnabled(false);
  settings.setGpsAnnouncementsEnabled(false);
  settings.setLowAglEnabled(false);
  settings.setStrongSinkEnabled(false);
  settings.setLandingPointAnnouncementsEnabled(false);
  settings.setTaskAnnouncementsEnabled(false);
  settings.setTakeoffDistanceEnabled(false);
  settings.setPeriodicSummaryEnabled(false);
  settings.setMilestoneAnnouncementsEnabled(false);
  settings.setSunsetReminderEnabled(false);
  settings.setChatAnnouncementsEnabled(false);
  settings.setThermalAnnouncementsEnabled(false);
  settings.setLowAglThresholdMeters(
    AltitudeAnnouncementSettings.defaultLowAglThreshold,
  );
  settings.setStrongSinkThresholdMps(
    AltitudeAnnouncementSettings.defaultStrongSinkThreshold,
  );
  settings.setSensorBatteryThresholdPercent(
    AltitudeAnnouncementSettings.defaultSensorBatteryThreshold,
  );
  settings.setLandingPointDistanceMeters(
    AltitudeAnnouncementSettings.defaultLandingPointDistance,
  );
  settings.setTakeoffDistanceThresholdMeters(
    AltitudeAnnouncementSettings.defaultTakeoffDistanceThreshold,
  );
  settings.setPeriodicSummaryMinutes(
    AltitudeAnnouncementSettings.defaultPeriodicMinutes,
  );
  for (final event in AnnouncementEvent.values) {
    settings.setTemplateFor(event, null);
  }
  return settings;
}

const _position = FlightData(
  latitude: 46,
  longitude: 7,
  hasFix: true,
  altitude: 1000,
  baroAltitude: 1000,
  groundSpeed: 36,
  hasGroundSpeed: true,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlightState.instance.stop();
    TakeoffReference.instance.unbind();
  });

  tearDown(() {
    FlightState.instance.stop();
    TakeoffReference.instance.unbind();
  });

  test('speaks GPS loss and recovery after their dwell times', () async {
    final settings = await _resetSettings();
    settings.setGpsAnnouncementsEnabled(true);
    settings.setTemplateFor(AnnouncementEvent.gpsLost, 'GPS lost');
    settings.setTemplateFor(AnnouncementEvent.gpsRestored, 'GPS restored');
    var now = DateTime(2026, 6, 1, 12);
    final source = _TestSource(
      const FlightData(latitude: 46, longitude: 7, hasFix: false, altitude: 1000),
    );
    final speaker = _RecordingSpeaker();
    final flightState = FlightState.instance;
    flightState.start();
    final bridge = AltitudeAnnouncementBridge(
      source: source,
      speaker: speaker,
      settings: settings,
      flightState: flightState,
      chime: () async {},
      now: () => now,
    )..attach();
    addTearDown(bridge.dispose);
    await _pump();

    now = now.add(const Duration(seconds: 3));
    source.update(
      const FlightData(latitude: 46, longitude: 7, hasFix: false, altitude: 1000),
    );
    await _pump();
    expect(speaker.phrases, ['GPS lost']);

    now = now.add(const Duration(seconds: 1));
    source.update(_position);
    await _pump();
    expect(speaker.phrases, ['GPS lost']);

    now = now.add(const Duration(seconds: 1));
    source.update(_position);
    await _pump();
    expect(speaker.phrases, ['GPS lost', 'GPS restored']);
  });

  test('speaks sensor battery, low AGL and strong sink', () async {
    final settings = await _resetSettings();
    settings.setSensorBatteryAnnouncementsEnabled(true);
    settings.setLowAglEnabled(true);
    settings.setStrongSinkEnabled(true);
    settings.setTemplateFor(AnnouncementEvent.sensorBatteryLow, 'Sensor {battery}');
    settings.setTemplateFor(AnnouncementEvent.lowAgl, 'Low {agl}');
    settings.setTemplateFor(AnnouncementEvent.strongSink, 'Sink {climb}');
    var now = DateTime(2026, 6, 1, 12);
    const data = FlightData(
      latitude: 46,
      longitude: 7,
      hasFix: true,
      altitude: 115,
      baroAltitude: 115,
      terrainElevationM: 20,
      battery: 10,
      verticalSpeed: -5,
    );
    final source = _TestSource(data);
    final speaker = _RecordingSpeaker();
    final flightState = FlightState.instance;
    flightState.start();
    final bridge = AltitudeAnnouncementBridge(
      source: source,
      speaker: speaker,
      settings: settings,
      flightState: flightState,
      chime: () async {},
      now: () => now,
    )..attach();
    addTearDown(bridge.dispose);
    await _pump();
    expect(speaker.phrases, isEmpty);

    now = now.add(const Duration(seconds: 2));
    source.update(data);
    await _pump();
    expect(speaker.phrases, ['Sensor 10', 'Low 95', 'Sink minus 5.0']);
  });

  test('announces landing point approach and arrival', () async {
    final settings = await _resetSettings();
    settings.setLandingPointAnnouncementsEnabled(true);
    settings.setTemplateFor(
      AnnouncementEvent.landingPointApproach,
      'Approach {landingName}',
    );
    settings.setTemplateFor(
      AnnouncementEvent.landingPointReached,
      'Landed {landingName}',
    );
    final point = LandingPoint.create(
      name: 'Home',
      latitude: 46,
      longitude: 7,
      altitudeM: 500,
    )!;
    final store = LandingPointStore.instance;
    await store.add(point);
    addTearDown(() => store.remove(point.id));

    final now = DateTime(2026, 6, 1, 12);
    final source = _TestSource(
      const FlightData(
        latitude: 46,
        longitude: 7.005,
        hasFix: true,
        altitude: 1000,
        baroAltitude: 1000,
      ),
    );
    final speaker = _RecordingSpeaker();
    final flightState = FlightState.instance;
    flightState.start();
    final bridge = AltitudeAnnouncementBridge(
      source: source,
      speaker: speaker,
      settings: settings,
      flightState: flightState,
      chime: () async {},
      now: () => now,
    )..attach();
    addTearDown(bridge.dispose);
    await _pump();
    expect(speaker.phrases, ['Approach Home']);

    source.update(
      const FlightData(
        latitude: 46,
        longitude: 7.0005,
        hasFix: true,
        altitude: 1000,
        baroAltitude: 1000,
      ),
    );
    await _pump();
    expect(speaker.phrases, ['Approach Home', 'Landed Home']);
  });

  test('announces task turnpoints and completion', () async {
    final settings = await _resetSettings();
    settings.setTaskAnnouncementsEnabled(true);
    settings.setTemplateFor(
      AnnouncementEvent.taskNextTurnpoint,
      'Next {nextTurnpointName}',
    );
    settings.setTemplateFor(
      AnnouncementEvent.taskTurnpointReached,
      'Reached {turnpointName}',
    );
    settings.setTemplateFor(AnnouncementEvent.taskFinished, 'Finished');
    final taskStore = CompetitionTaskStore.instance;
    await taskStore.load();
    await taskStore.setTask(
      const CompetitionTask(
        name: 'TestTask',
        turnpoints: [
          Turnpoint(
            waypoint: TaskWaypoint(
              name: 'TP1',
              latitude: 46.001,
              longitude: 7,
              altitudeM: 1000,
            ),
            radiusMeters: 400,
          ),
          Turnpoint(
            waypoint: TaskWaypoint(
              name: 'TP2',
              latitude: 46.002,
              longitude: 7,
              altitudeM: 1000,
            ),
            radiusMeters: 400,
          ),
        ],
      ),
    );
    taskStore.resetProgress();
    addTearDown(() => taskStore.setTask(null));

    final now = DateTime(2026, 6, 1, 12);
    final source = _TestSource(_position);
    final speaker = _RecordingSpeaker();
    final flightState = FlightState.instance;
    flightState.start();
    final bridge = AltitudeAnnouncementBridge(
      source: source,
      speaker: speaker,
      settings: settings,
      flightState: flightState,
      chime: () async {},
      now: () => now,
    )..attach();
    addTearDown(bridge.dispose);
    await _pump();
    expect(speaker.phrases, ['Next TP1']);

    source.update(
      const FlightData(
        latitude: 46.001,
        longitude: 7,
        hasFix: true,
        altitude: 1000,
        baroAltitude: 1000,
      ),
    );
    taskStore.updatePosition(46.001, 7);
    await _pump();
    expect(speaker.phrases, contains('Reached TP1'));
    expect(speaker.phrases, contains('Next TP2'));

    source.update(
      const FlightData(
        latitude: 46.002,
        longitude: 7,
        hasFix: true,
        altitude: 1000,
        baroAltitude: 1000,
      ),
    );
    taskStore.updatePosition(46.002, 7);
    await _pump();
    expect(speaker.phrases, contains('Reached TP2'));
    expect(speaker.phrases.last, 'Finished');
  });

  test('announces distance from takeoff', () async {
    final settings = await _resetSettings();
    settings.setTakeoffDistanceEnabled(true);
    settings.setTemplateFor(
      AnnouncementEvent.takeoffPointFar,
      'Far {takeoffDistance}',
    );
    var now = DateTime(2026, 6, 1, 12);
    final source = _TestSource(_position);
    final speaker = _RecordingSpeaker();
    final flightState = FlightState.instance;
    TakeoffReference.instance.bind(source, flightState: flightState);
    flightState.start();
    final bridge = AltitudeAnnouncementBridge(
      source: source,
      speaker: speaker,
      settings: settings,
      flightState: flightState,
      chime: () async {},
      now: () => now,
    )..attach();
    addTearDown(bridge.dispose);
    await _pump();

    const far = FlightData(
      latitude: 46.05,
      longitude: 7,
      hasFix: true,
      altitude: 1000,
      baroAltitude: 1000,
    );
    source.update(far);
    await _pump();
    expect(speaker.phrases, isEmpty);

    now = now.add(const Duration(seconds: 2));
    source.update(far);
    await _pump();
    expect(speaker.phrases, hasLength(1));
    expect(speaker.phrases.single, startsWith('Far '));
    expect(speaker.phrases.single, contains('kilometers'));
  });

  test('periodic summary and flight time milestone use the clock', () async {
    final settings = await _resetSettings();
    settings.setPeriodicSummaryEnabled(true);
    settings.setMilestoneAnnouncementsEnabled(true);
    settings.setTemplateFor(
      AnnouncementEvent.periodicSummary,
      'Summary {flightTime}',
    );
    settings.setTemplateFor(
      AnnouncementEvent.flightTimeMilestone,
      'Milestone {flightTime}',
    );
    var now = DateTime(2026, 6, 1, 12);
    final source = _TestSource(_position);
    final speaker = _RecordingSpeaker();
    final flightState = FlightState.instance;
    flightState.start(at: DateTime.now().subtract(const Duration(minutes: 31)));
    final bridge = AltitudeAnnouncementBridge(
      source: source,
      speaker: speaker,
      settings: settings,
      flightState: flightState,
      chime: () async {},
      now: () => now,
    )..attach();
    addTearDown(bridge.dispose);
    await _pump();
    expect(speaker.phrases, hasLength(1));
    expect(speaker.phrases.single, startsWith('Milestone 31'));

    now = now.add(const Duration(minutes: 6));
    source.update(_position);
    await _pump();
    expect(speaker.phrases, hasLength(2));
    expect(speaker.phrases.last, startsWith('Summary '));

    source.update(_position);
    await _pump();
    expect(speaker.phrases, hasLength(2));
  });

  test('reminds 30 and 15 minutes before sunset', () async {
    final settings = await _resetSettings();
    settings.setSunsetReminderEnabled(true);
    settings.setTemplateFor(
      AnnouncementEvent.sunsetReminder,
      'Sunset {sunsetMinutes}',
    );
    final day = DateTime(2026, 6, 1, 12);
    final sunset = SunTimes.forDate(day, 46, 7).sunset!;
    var now = sunset.subtract(const Duration(minutes: 20));
    final source = _TestSource(_position);
    final speaker = _RecordingSpeaker();
    final flightState = FlightState.instance;
    flightState.start();
    final bridge = AltitudeAnnouncementBridge(
      source: source,
      speaker: speaker,
      settings: settings,
      flightState: flightState,
      chime: () async {},
      now: () => now,
    )..attach();
    addTearDown(bridge.dispose);
    await _pump();
    expect(speaker.phrases, ['Sunset 20']);

    now = sunset.subtract(const Duration(minutes: 10));
    source.update(_position);
    await _pump();
    expect(speaker.phrases, ['Sunset 20', 'Sunset 10']);
  });

  test('announces a detected thermal', () async {
    final settings = await _resetSettings();
    settings.setThermalAnnouncementsEnabled(true);
    settings.setTemplateFor(
      AnnouncementEvent.thermalDetected,
      'Thermal {climb}',
    );
    final now = DateTime(2026, 6, 1, 12);
    final source = _TestSource(
      const FlightData(
        latitude: 46,
        longitude: 7,
        hasFix: true,
        altitude: 1000,
        baroAltitude: 1000,
        verticalSpeed: 2.5,
      ),
    );
    final speaker = _RecordingSpeaker();
    final flightState = FlightState.instance;
    flightState.start();
    final bridge = AltitudeAnnouncementBridge(
      source: source,
      speaker: speaker,
      settings: settings,
      flightState: flightState,
      thermalDetector: ThermalDetector(minSamples: 1),
      chime: () async {},
      now: () => now,
    )..attach();
    addTearDown(bridge.dispose);
    await _pump();
    expect(speaker.phrases, ['Thermal 2.5']);
  });

  test('speaks phone battery alerts through the shared settings', () async {
    final settings = await _resetSettings();
    settings.setPhoneBatteryAnnouncementsEnabled(true);
    settings.setTemplateFor(
      AnnouncementEvent.phoneBatteryLow,
      'Battery {battery}',
    );
    settings.setTemplateFor(
      AnnouncementEvent.phoneBatteryCritical,
      'Critical {battery}',
    );
    final speaker = _RecordingSpeaker();
    expect(
      await speakPhoneBatteryAnnouncement(
        critical: false,
        level: 15,
        speaker: speaker,
        settings: settings,
      ),
      isTrue,
    );
    expect(speaker.phrases, ['Battery 15']);

    settings.setPhoneBatteryAnnouncementsEnabled(false);
    expect(
      await speakPhoneBatteryAnnouncement(
        critical: false,
        level: 10,
        speaker: speaker,
        settings: settings,
      ),
      isFalse,
    );
    expect(speaker.phrases, ['Battery 15']);

    settings.setPhoneBatteryAnnouncementsEnabled(true);
    expect(
      await speakPhoneBatteryAnnouncement(
        critical: true,
        level: 5,
        speaker: speaker,
        settings: settings,
      ),
      isTrue,
    );
    expect(speaker.phrases, ['Battery 15', 'Critical 5']);
  });
}
