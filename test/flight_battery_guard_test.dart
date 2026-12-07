import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/data/flight_battery_guard.dart';

/// The low-battery policy decides whether a flight survives a dying device, so
/// the thresholds and their edge cases are pinned down here.
void main() {
  FlightBatteryAlert? evaluate({
    int? level,
    bool isCharging = false,
    bool recording = true,
    bool protectionEnabled = true,
    bool alreadyWarned = false,
    bool alreadyCritical = false,
  }) => flightBatteryAlertFor(
    level: level,
    isCharging: isCharging,
    recording: recording,
    protectionEnabled: protectionEnabled,
    alreadyWarned: alreadyWarned,
    alreadyCritical: alreadyCritical,
  );

  test('stays quiet with a healthy battery', () {
    expect(evaluate(level: 80), isNull);
    expect(evaluate(level: 16), isNull);
  });

  test('warns at the warning threshold', () {
    expect(evaluate(level: 15), FlightBatteryAlert.warning);
    expect(evaluate(level: 12), FlightBatteryAlert.warning);
  });

  test('escalates to an emergency save at the critical threshold', () {
    expect(evaluate(level: 5), FlightBatteryAlert.critical);
    expect(evaluate(level: 1), FlightBatteryAlert.critical);
  });

  test('never repeats a threshold for the same flight', () {
    expect(evaluate(level: 10, alreadyWarned: true), isNull);
    expect(evaluate(level: 3, alreadyCritical: true), isNull);
  });

  test('stays quiet when charging, idle or disabled', () {
    expect(evaluate(level: 3, isCharging: true), isNull);
    expect(evaluate(level: 3, recording: false), isNull);
    expect(evaluate(level: 3, protectionEnabled: false), isNull);
  });

  test('ignores devices that report no level', () {
    expect(evaluate(level: null), isNull);
  });
}
