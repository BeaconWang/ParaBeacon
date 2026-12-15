import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/audio/altitude_announcement_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('new announcement settings load, clamp and persist', () async {
    final settings = AltitudeAnnouncementSettings.instance;
    expect(settings.phoneBatteryAnnouncementsEnabled, isTrue);
    expect(settings.sensorBatteryAnnouncementsEnabled, isTrue);
    expect(settings.sensorBatteryThresholdPercent, 15);
    expect(settings.gpsAnnouncementsEnabled, isTrue);
    expect(settings.lowAglEnabled, isTrue);
    expect(settings.lowAglThresholdMeters, 100);
    expect(settings.strongSinkEnabled, isTrue);
    expect(settings.strongSinkThresholdMps, -4);
    expect(settings.landingPointAnnouncementsEnabled, isTrue);
    expect(settings.landingPointDistanceMeters, 2000);
    expect(settings.taskAnnouncementsEnabled, isTrue);
    expect(settings.takeoffDistanceEnabled, isTrue);
    expect(settings.takeoffDistanceThresholdMeters, 3000);
    expect(settings.periodicSummaryEnabled, isFalse);
    expect(settings.periodicSummaryMinutes, 5);
    expect(settings.milestoneAnnouncementsEnabled, isTrue);
    expect(settings.sunsetReminderEnabled, isTrue);
    expect(settings.chatAnnouncementsEnabled, isFalse);
    expect(settings.chatDirectOnly, isFalse);
    expect(settings.thermalAnnouncementsEnabled, isFalse);

    SharedPreferences.setMockInitialValues({
      'pb.altitudeAnnouncements.phoneBattery.enabled': false,
      'pb.altitudeAnnouncements.sensorBattery.enabled': false,
      'pb.altitudeAnnouncements.sensorBattery.threshold': 22.0,
      'pb.altitudeAnnouncements.gps.enabled': false,
      'pb.altitudeAnnouncements.lowAgl.enabled': false,
      'pb.altitudeAnnouncements.lowAgl.thresholdMeters': 150.0,
      'pb.altitudeAnnouncements.strongSink.enabled': false,
      'pb.altitudeAnnouncements.strongSink.thresholdMps': -5.5,
      'pb.altitudeAnnouncements.landingPoint.enabled': false,
      'pb.altitudeAnnouncements.landingPoint.distanceMeters': 4000.0,
      'pb.altitudeAnnouncements.task.enabled': false,
      'pb.altitudeAnnouncements.takeoffDistance.enabled': false,
      'pb.altitudeAnnouncements.takeoffDistance.thresholdMeters': 8000.0,
      'pb.altitudeAnnouncements.periodic.enabled': true,
      'pb.altitudeAnnouncements.periodic.minutes': 12.0,
      'pb.altitudeAnnouncements.milestone.enabled': false,
      'pb.altitudeAnnouncements.sunset.enabled': false,
      'pb.altitudeAnnouncements.chat.enabled': true,
      'pb.altitudeAnnouncements.chat.directOnly': true,
      'pb.altitudeAnnouncements.thermal.enabled': true,
    });
    await settings.load();
    expect(settings.phoneBatteryAnnouncementsEnabled, isFalse);
    expect(settings.sensorBatteryAnnouncementsEnabled, isFalse);
    expect(settings.sensorBatteryThresholdPercent, 22);
    expect(settings.gpsAnnouncementsEnabled, isFalse);
    expect(settings.lowAglEnabled, isFalse);
    expect(settings.lowAglThresholdMeters, 150);
    expect(settings.strongSinkEnabled, isFalse);
    expect(settings.strongSinkThresholdMps, -5.5);
    expect(settings.landingPointAnnouncementsEnabled, isFalse);
    expect(settings.landingPointDistanceMeters, 4000);
    expect(settings.taskAnnouncementsEnabled, isFalse);
    expect(settings.takeoffDistanceEnabled, isFalse);
    expect(settings.takeoffDistanceThresholdMeters, 8000);
    expect(settings.periodicSummaryEnabled, isTrue);
    expect(settings.periodicSummaryMinutes, 12);
    expect(settings.milestoneAnnouncementsEnabled, isFalse);
    expect(settings.sunsetReminderEnabled, isFalse);
    expect(settings.chatAnnouncementsEnabled, isTrue);
    expect(settings.chatDirectOnly, isTrue);
    expect(settings.thermalAnnouncementsEnabled, isTrue);

    settings.setSensorBatteryThresholdPercent(1);
    expect(settings.sensorBatteryThresholdPercent, 5);
    settings.setSensorBatteryThresholdPercent(99);
    expect(settings.sensorBatteryThresholdPercent, 50);
    settings.setSensorBatteryThresholdPercent(22);

    settings.setLowAglThresholdMeters(5);
    expect(settings.lowAglThresholdMeters, 20);
    settings.setLowAglThresholdMeters(999);
    expect(settings.lowAglThresholdMeters, 500);
    settings.setLowAglThresholdMeters(150);

    settings.setStrongSinkThresholdMps(-20);
    expect(settings.strongSinkThresholdMps, -10);
    settings.setStrongSinkThresholdMps(0);
    expect(settings.strongSinkThresholdMps, -1);
    settings.setStrongSinkThresholdMps(-5.5);

    settings.setLandingPointDistanceMeters(10);
    expect(settings.landingPointDistanceMeters, 300);
    settings.setLandingPointDistanceMeters(50000);
    expect(settings.landingPointDistanceMeters, 10000);
    settings.setLandingPointDistanceMeters(4000);

    settings.setTakeoffDistanceThresholdMeters(10);
    expect(settings.takeoffDistanceThresholdMeters, 500);
    settings.setTakeoffDistanceThresholdMeters(50000);
    expect(settings.takeoffDistanceThresholdMeters, 20000);
    settings.setTakeoffDistanceThresholdMeters(8000);

    settings.setPeriodicSummaryMinutes(0);
    expect(settings.periodicSummaryMinutes, 1);
    settings.setPeriodicSummaryMinutes(99);
    expect(settings.periodicSummaryMinutes, 30);
    settings.setPeriodicSummaryMinutes(12);

    await Future<void>.delayed(Duration.zero);
    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getDouble('pb.altitudeAnnouncements.sensorBattery.threshold'),
      22.0,
    );
    expect(
      preferences.getDouble(
        'pb.altitudeAnnouncements.lowAgl.thresholdMeters',
      ),
      150.0,
    );
    expect(
      preferences.getDouble(
        'pb.altitudeAnnouncements.strongSink.thresholdMps',
      ),
      -5.5,
    );
    expect(
      preferences.getDouble(
        'pb.altitudeAnnouncements.landingPoint.distanceMeters',
      ),
      4000.0,
    );
    expect(
      preferences.getDouble(
        'pb.altitudeAnnouncements.takeoffDistance.thresholdMeters',
      ),
      8000.0,
    );
    expect(
      preferences.getDouble('pb.altitudeAnnouncements.periodic.minutes'),
      12.0,
    );

    settings.setPhoneBatteryAnnouncementsEnabled(true);
    settings.setSensorBatteryAnnouncementsEnabled(true);
    settings.setGpsAnnouncementsEnabled(true);
    settings.setLowAglEnabled(true);
    settings.setStrongSinkEnabled(true);
    settings.setLandingPointAnnouncementsEnabled(true);
    settings.setTaskAnnouncementsEnabled(true);
    settings.setTakeoffDistanceEnabled(true);
    settings.setPeriodicSummaryEnabled(false);
    settings.setMilestoneAnnouncementsEnabled(true);
    settings.setSunsetReminderEnabled(true);
    settings.setChatAnnouncementsEnabled(false);
    settings.setChatDirectOnly(false);
    settings.setThermalAnnouncementsEnabled(false);
    await Future<void>.delayed(Duration.zero);
    expect(
      preferences.getBool('pb.altitudeAnnouncements.phoneBattery.enabled'),
      isTrue,
    );
    expect(preferences.getBool('pb.altitudeAnnouncements.chat.enabled'), isFalse);
    expect(
      preferences.getBool('pb.altitudeAnnouncements.chat.directOnly'),
      isFalse,
    );
    expect(
      preferences.getBool('pb.altitudeAnnouncements.thermal.enabled'),
      isFalse,
    );
  });
}
