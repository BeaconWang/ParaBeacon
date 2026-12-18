import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/audio/announcement_template.dart';
import 'package:parabeacon/audio/announcement_triggers.dart';
import 'package:parabeacon/audio/custom_announcement_rule.dart';
import 'package:parabeacon/data/flight_data.dart';

void main() {
  group('CustomAnnouncementRule', () {
    const greater = CustomAnnouncementRule(
      id: 1,
      metric: AnnouncementMetric.verticalSpeed,
      condition: AnnouncementCondition.greaterThan,
      threshold: 2,
      upperThreshold: 4,
      repeatSeconds: null,
      enabled: true,
      content: 'Climb detected',
    );

    test('supports strict greater-than and less-than judgments', () {
      expect(greater.matches(const FlightData(verticalSpeed: 2)), isFalse);
      expect(greater.matches(const FlightData(verticalSpeed: 2.1)), isTrue);
      final less = greater.copyWith(
        condition: AnnouncementCondition.lessThan,
        threshold: 2,
      );
      expect(less.matches(const FlightData(verticalSpeed: 2)), isFalse);
      expect(less.matches(const FlightData(verticalSpeed: 1.9)), isTrue);
    });

    test(
      'range endpoints are inclusive and invalid sensor data is ignored',
      () {
        final range = greater.copyWith(
          condition: AnnouncementCondition.withinRange,
          threshold: 2,
          upperThreshold: 4,
        );
        expect(range.matches(const FlightData(verticalSpeed: 2)), isTrue);
        expect(range.matches(const FlightData(verticalSpeed: 4)), isTrue);
        expect(range.matches(const FlightData(verticalSpeed: 4.1)), isFalse);
        expect(
          greater
              .copyWith(metric: AnnouncementMetric.temperature)
              .matches(const FlightData()),
          isFalse,
        );
      },
    );

    test(
      'serializes safely, enforces rule limits, and skips malformed data',
      () {
        final encoded = CustomAnnouncementRule.encodeList([greater]);
        expect(
          CustomAnnouncementRule.encodeList(
            CustomAnnouncementRule.decodeList(encoded),
          ),
          encoded,
        );
        expect(CustomAnnouncementRule.decodeList('{bad'), isEmpty);
        expect(CustomAnnouncementRule.decodeList('[{"id":-1}]'), isEmpty);
        expect(
          CustomAnnouncementRule.decodeList(
            CustomAnnouncementRule.encodeList(
              List.generate(
                CustomAnnouncementRule.maxRules + 2,
                (index) => CustomAnnouncementRule(
                  id: index,
                  metric: greater.metric,
                  condition: greater.condition,
                  threshold: index.toDouble(),
                  upperThreshold: greater.upperThreshold,
                  repeatSeconds: greater.repeatSeconds,
                  enabled: greater.enabled,
                  content: greater.content,
                ),
              ),
            ),
          ).length,
          CustomAnnouncementRule.maxRules,
        );
      },
    );

    test('new metrics read supplied flight values and phone battery', () {
      const data = FlightData(
        latitude: 46,
        longitude: 7,
        hasFix: true,
        verticalSpeed: 1,
        windDirection: 180,
        satellites: 9,
        gpsAccuracy: 8,
      );
      const values = AnnouncementValues(
        altitudeMeters: 1000,
        climbMetersPerSecond: 1,
        groundSpeedKmh: 30,
        heightAboveGroundMeters: 300,
        heightAboveTakeoffMeters: 200,
        flightDuration: Duration(minutes: 10),
        distanceMeters: 5000,
        distanceFromTakeoffMeters: 1000,
        nextTurnpointDistanceMeters: 2000,
        distanceToLandingMeters: 1500,
        minutesToSunset: 20,
      );
      expect(
        AnnouncementMetric.heightAboveGround.valueFor(data, values: values),
        300,
      );
      expect(
        AnnouncementMetric.heightAboveTakeoff.valueFor(data, values: values),
        200,
      );
      expect(
        AnnouncementMetric.flightTime.valueFor(data, values: values),
        600,
      );
      expect(
        AnnouncementMetric.flightDistance.valueFor(data, values: values),
        5000,
      );
      expect(
        AnnouncementMetric.distanceFromTakeoff.valueFor(data, values: values),
        1000,
      );
      expect(
        AnnouncementMetric.distanceToNextTurnpoint.valueFor(
          data,
          values: values,
        ),
        2000,
      );
      expect(
        AnnouncementMetric.distanceToLandingPoint.valueFor(
          data,
          values: values,
        ),
        1500,
      );
      expect(
        AnnouncementMetric.minutesToSunset.valueFor(data, values: values),
        20,
      );
      expect(AnnouncementMetric.satellites.valueFor(data), 9);
      expect(AnnouncementMetric.gpsAccuracy.valueFor(data), 8);
      expect(
        AnnouncementMetric.phoneBattery.valueFor(data, phoneBattery: 15),
        15,
      );
      expect(AnnouncementMetric.windDirection.valueFor(data), 180);

      const rule = CustomAnnouncementRule(
        id: 2,
        metric: AnnouncementMetric.distanceFromTakeoff,
        condition: AnnouncementCondition.greaterThan,
        threshold: 500,
        upperThreshold: 500,
        repeatSeconds: null,
        enabled: true,
        content: 'Far',
      );
      expect(rule.matches(data, values: values), isTrue);
    });
  });

  group('ConditionRepeatTrigger', () {
    final start = DateTime(2026, 1, 1);
    DateTime at(int seconds) => start.add(Duration(seconds: seconds));

    test('fires on entry, repeats after interval, and rearms on exit', () {
      final trigger = ConditionRepeatTrigger();
      const repeat = Duration(seconds: 5);
      expect(
        trigger.update(at(0), condition: true, repeatEvery: repeat),
        isTrue,
      );
      expect(
        trigger.update(at(4), condition: true, repeatEvery: repeat),
        isFalse,
      );
      expect(trigger.pendingFor(at(4), repeat), const Duration(seconds: 1));
      expect(
        trigger.update(at(5), condition: true, repeatEvery: repeat),
        isTrue,
      );
      expect(
        trigger.update(at(6), condition: false, repeatEvery: repeat),
        isFalse,
      );
      expect(
        trigger.update(at(7), condition: true, repeatEvery: repeat),
        isTrue,
      );
    });

    test('retries immediately after a transient playback failure', () {
      final trigger = ConditionRepeatTrigger();
      const repeat = Duration(seconds: 15);
      expect(
        trigger.update(at(0), condition: true, repeatEvery: repeat),
        isTrue,
      );
      trigger.retryNow();
      expect(
        trigger.update(at(1), condition: true, repeatEvery: repeat),
        isTrue,
      );
    });
  });
}
