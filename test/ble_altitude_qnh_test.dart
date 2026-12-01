import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:parabeacon/data/altitude/isa_altitude.dart';
import 'package:parabeacon/data/ble/ble_sensor_service.dart';
import 'package:parabeacon/data/ble/sensor_readings.dart';
import 'package:parabeacon/data/sensors/internal_sensor_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bluetooth altitude is always reduced with the current QNH', () async {
    SharedPreferences.setMockInitialValues({});
    final altimeter = InternalSensorService.instance;
    await altimeter.init();
    await altimeter.setReferencePressureHpa(IsaAltitude.standardSeaLevelHpa);

    final ble = BleSensorService.instance;

    // A sensor reporting pressure: the altitude is the ISA reduction of that
    // pressure, exactly like the device barometer does.
    ble.readings = SensorReadings(pressurePa: 90500, updatedAt: DateTime.now());
    expect(
      ble.altitudeM,
      closeTo(
        IsaAltitude.altitudeMeters(pressureHpa: 905, qnhHpa: 1013.25)!,
        0.01,
      ),
    );

    // Re-calibrating the QNH re-references the external altitude too.
    await altimeter.setReferencePressureHpa(1000);
    expect(
      ble.altitudeM,
      closeTo(
        IsaAltitude.altitudeMeters(pressureHpa: 905, qnhHpa: 1000)!,
        0.01,
      ),
    );

    // A sensor that only reports an altitude is treated as an ISA altitude at
    // the standard pressure and re-referenced to the current QNH.
    ble.readings = SensorReadings(altitudeM: 1000, updatedAt: DateTime.now());
    final impliedPressure = IsaAltitude.pressureHpaFor(
      altitudeMeters: 1000,
      qnhHpa: IsaAltitude.standardSeaLevelHpa,
    )!;
    expect(
      ble.altitudeM,
      closeTo(
        IsaAltitude.altitudeMeters(pressureHpa: impliedPressure, qnhHpa: 1000)!,
        1e-6,
      ),
    );

    ble.readings = SensorReadings.empty();
  });
}
