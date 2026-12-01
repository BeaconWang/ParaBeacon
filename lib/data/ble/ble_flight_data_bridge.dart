import 'dart:async';

import '../raw_flight_data_source.dart';
import '../sensors/internal_sensor_service.dart';
import 'ble_sensor_service.dart';
import 'sensor_readings.dart';

/// Bridges the real BLE sensor ([BleSensorService]) into the app-wide
/// [BluetoothSensorFlightDataSource].
///
/// When a physical BLE vario/baro sensor is connected, its decoded readings
/// (vertical speed, altitude, temperature) are forwarded into the flight-data
/// source's *bluetooth-sensor* tier. This makes the connected sensor the source
/// of truth for vertical speed — which in turn drives every control and the
/// vario audio — instead of the built-in development simulator.
///
/// Priority is unchanged: a debug override still wins over the sensor
/// (Debug > Bluetooth sensor). The bridge only fills the bluetooth-sensor tier.
///
/// Platform behavior: on platforms without a real BLE implementation
/// (Windows/desktop/web) the service reports `supported == false` and never
/// emits connection/readings events, so this bridge is effectively a no-op and
/// the simulator keeps running.
class BleFlightDataBridge {
  final BleSensorService service;
  final BluetoothSensorFlightDataSource source;

  StreamSubscription<SensorReadings>? _readingsSub;

  /// Tracks the last connection state so we can react to connect/disconnect
  /// transitions (the service notifies via [ChangeNotifier], not a stream).
  bool _wasConnected = false;

  /// Last reference pressure (QNH) the forwarded altitude was derived with.
  double _lastQnhHpa = 0;

  BleFlightDataBridge({required this.source, BleSensorService? service})
    : service = service ?? BleSensorService.instance;

  bool _attached = false;

  /// Starts listening to the BLE service and forwarding readings.
  ///
  /// Safe to call on unsupported platforms; it simply never receives data.
  void attach() {
    if (_attached) return;
    _attached = true;

    _wasConnected = service.isConnected;
    _lastQnhHpa = InternalSensorService.instance.referencePressureHpa;

    // React to connect/disconnect transitions.
    service.addListener(_onServiceChanged);

    // Re-derive the altitude as soon as the QNH reference is calibrated.
    InternalSensorService.instance.addListener(_onAltimeterChanged);

    // Forward every decoded readings snapshot.
    _readingsSub = service.readingsStream.listen(_onReadings);

    // If a sensor is already connected with data, forward it immediately.
    if (service.isConnected) {
      _onReadings(service.readings);
    }
  }

  /// The sensor altitude is QNH-referenced, so a calibration changes it without
  /// a new sensor packet — push the current snapshot again right away.
  void _onAltimeterChanged() {
    final qnhHpa = InternalSensorService.instance.referencePressureHpa;
    if (qnhHpa == _lastQnhHpa) return;
    _lastQnhHpa = qnhHpa;
    if (!service.isConnected) return;
    _onReadings(service.readings);
  }

  void _onServiceChanged() {
    final connected = service.isConnected;
    if (connected == _wasConnected) return;
    _wasConnected = connected;

    if (connected) {
      // A real sensor took over: suppress the simulator right away, even before
      // the first readings arrive.
      source.beginRealSensor();
    } else {
      // Sensor dropped: fall back to the simulator so the app keeps running.
      source.endRealSensor(resumeSimulator: true);
    }
  }

  void _onReadings(SensorReadings r) {
    // Only meaningful while a device is connected.
    if (!service.isConnected) return;

    // When the device's internal barometer is the preferred, active feed it
    // owns the vario / altitude / pressure fields (Internal > Bluetooth). In
    // that case the BLE sensor only contributes the fields the barometer does
    // not provide (temperature, battery, heart rate) — passing null for the
    // barometer-owned fields leaves the internal sensor's values intact.
    final internalOwns = source.isInternalSensorActive;

    // Vertical speed is the primary field the vario audio consumes.
    final vario = internalOwns ? null : r.varioMs;

    // The sensor's altitude is barometric and always reduced with the current
    // QNH (see [BleSensorService.altitudeM]), so the external vario and the
    // device barometer report the same height for the same pressure. It feeds
    // both the barometric-specific field and the effective [altitude] value.
    final baroAlt = internalOwns ? null : service.altitudeM;

    // Build a snapshot preserving previously-known fields, updating only the
    // ones this sensor reports (all maintenance fields are forwarded so the
    // data layer exposes GPS/baro/temperature/battery/HR uniformly).
    final base = source.rawData;
    final next = base.copyWith(
      verticalSpeed: vario,
      altitude: baroAlt,
      baroAltitude: baroAlt,
      pressure: internalOwns ? null : r.pressureHpa,
      temperature: r.temperatureC,
      battery: r.batteryPct,
      heartRate: r.heartRate,
      hasFix: base.hasFix,
      timestamp: r.updatedAt,
    );

    // ingestSnapshot marks the real sensor active (suppressing the simulator)
    // and pushes the value into the bluetooth-sensor tier.
    source.ingestSnapshot(next);
  }

  void dispose() {
    if (!_attached) return;
    _attached = false;
    service.removeListener(_onServiceChanged);
    InternalSensorService.instance.removeListener(_onAltimeterChanged);
    _readingsSub?.cancel();
    _readingsSub = null;
  }
}
