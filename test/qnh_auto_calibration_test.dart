import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:parabeacon/data/flight_state.dart';
import 'package:parabeacon/data/sensors/internal_sensor_service.dart';
import 'package:parabeacon/data/sensors/qnh_auto_calibration_service.dart';
import 'package:parabeacon/data/sensors/qnh_report.dart';
import 'package:parabeacon/data/sensors/qnh_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _payload1028 =
    '{"lat":46.0,"lon":7.0,"pressure":1028.1,'
    '"name":"METAR LSGS 300320Z AUTO VRB01KT 9999 SCT065 OVC085 03/00 Q1028",'
    '"timestamp":"2026-11-30T03:49:03Z"}';

QnhAutoCalibrationService _service({
  required Future<http.Response> Function(http.Request) handler,
}) {
  HomePositionStub.fix = null;
  return QnhAutoCalibrationService(
    qnhService: QnhService(client: MockClient(handler)),
    positionResolver: () async => HomePositionStub.fix,
  );
}

class HomePositionStub {
  static ({double latitude, double longitude})? fix;
}

void main() {
  final sensor = InternalSensorService.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    // A known manual reference so "not applied" is observable.
    await sensor.setReferencePressureHpa(1013.25);
  });

  tearDown(() async {
    if (FlightState.instance.isFlying) FlightState.instance.stop();
    await sensor.setReferencePressureHpa(1013.25);
  });

  test('defaults to auto-calibrate on', () async {
    final service = _service(
      handler: (_) async => http.Response(_payload1028, 200),
    );
    addTearDown(service.dispose);

    expect(service.autoCalibrate, isTrue);
    await service.load();
    expect(service.autoCalibrate, isTrue);
  });

  test('applies the fetched QNH when auto-calibrate is on', () async {
    final service = _service(
      handler: (_) async => http.Response(_payload1028, 200),
    );
    addTearDown(service.dispose);

    final report = await service.fetchNow(latitude: 46, longitude: 7);

    expect(report, isNotNull);
    expect(service.lastFailure, isNull);
    expect(sensor.referencePressureHpa, closeTo(1028.1, 0.01));
    expect(service.qnhHpa, closeTo(1028.1, 0.01));
    expect(service.pendingReport, isNull);
    expect(service.lastSyncTime, isNotNull);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(QnhAutoCalibrationService.spAutoCalibrate), isNull);
    expect(
      prefs.getDouble(QnhAutoCalibrationService.spLastValueHpa),
      closeTo(1028.1, 0.01),
    );
    expect(
      prefs.getString(QnhAutoCalibrationService.spLastStation),
      contains('LSGS'),
    );
    expect(
      prefs.getString(QnhAutoCalibrationService.spLastSource),
      QnhSource.metar.name,
    );
    expect(prefs.getInt(QnhAutoCalibrationService.spLastSyncMs), isNotNull);
  });

  test('keeps the active QNH and parks the value when auto is off', () async {
    final service = _service(
      handler: (_) async => http.Response(_payload1028, 200),
    );
    addTearDown(service.dispose);

    await service.setAutoCalibrate(false);
    final report = await service.fetchNow(latitude: 46, longitude: 7);

    // The lookup still succeeded and is visible to the pilot…
    expect(report, isNotNull);
    expect(service.lastReport, isNotNull);
    expect(service.pendingReport, isNotNull);
    expect(service.pendingReport!.qnhHpa, closeTo(1028.1, 0.01));

    // …but the altimeter reference was not touched.
    expect(sensor.referencePressureHpa, closeTo(1013.25, 0.01));

    // An explicit apply is what changes it.
    expect(await service.applyPending(), isTrue);
    expect(sensor.referencePressureHpa, closeTo(1028.1, 0.01));
    expect(service.pendingReport, isNull);
  });

  test('persists and restores the auto-calibrate preference', () async {
    final service = _service(
      handler: (_) async => http.Response(_payload1028, 200),
    );
    addTearDown(service.dispose);

    await service.setAutoCalibrate(false);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(QnhAutoCalibrationService.spAutoCalibrate), isFalse);

    final restored = _service(
      handler: (_) async => http.Response(_payload1028, 200),
    );
    addTearDown(restored.dispose);
    await restored.load();

    expect(restored.autoCalibrate, isFalse);
  });

  test('restores the last fetched value and station', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      QnhAutoCalibrationService.spAutoCalibrate: false,
      QnhAutoCalibrationService.spLastValueHpa: 1015.5,
      QnhAutoCalibrationService.spLastStation: 'METAR LFSB 300330Z Q1015',
      QnhAutoCalibrationService.spLastSource: QnhSource.place.name,
      QnhAutoCalibrationService.spLastSyncMs: 1700000000000,
    });
    final service = _service(
      handler: (_) async => http.Response(_payload1028, 200),
    );
    addTearDown(service.dispose);

    await service.load();

    expect(service.autoCalibrate, isFalse);
    expect(service.lastReport!.qnhHpa, closeTo(1015.5, 0.01));
    expect(service.lastReport!.source, QnhSource.place);
    expect(service.lastSyncTime!.millisecondsSinceEpoch, 1700000000000);
    expect(sensor.referencePressureHpa, closeTo(1013.25, 0.01));
  });

  test('network failure leaves the active QNH untouched', () async {
    final service = _service(handler: (_) async => throw const _SocketStub());
    addTearDown(service.dispose);

    final report = await service.fetchNow(latitude: 46, longitude: 7);

    expect(report, isNull);
    expect(service.lastFailure, QnhFailure.network);
    expect(sensor.referencePressureHpa, closeTo(1013.25, 0.01));
    expect(service.pendingReport, isNull);
    expect(service.lastSyncTime, isNull);
  });

  test('a failed lookup does not clear the previous station', () async {
    var fail = false;
    final service = _service(
      handler: (_) async =>
          fail ? http.Response('', 500) : http.Response(_payload1028, 200),
    );
    addTearDown(service.dispose);

    await service.fetchNow(latitude: 46, longitude: 7);
    expect(service.lastReport!.stationCode, 'LSGS');

    fail = true;
    final second = await service.fetchNow(latitude: 46, longitude: 7);

    expect(second, isNull);
    expect(service.lastFailure, QnhFailure.badResponse);
    expect(service.lastReport!.stationCode, 'LSGS');
    expect(sensor.referencePressureHpa, closeTo(1028.1, 0.01));
  });

  test('no GPS fix reports noFix instead of throwing', () async {
    final service = _service(
      handler: (_) async => http.Response(_payload1028, 200),
    );
    addTearDown(service.dispose);

    // No coordinates supplied and the resolver returns null.
    final report = await service.fetchNow();

    expect(report, isNull);
    expect(service.lastFailure, QnhFailure.noFix);
    expect(sensor.referencePressureHpa, closeTo(1013.25, 0.01));
  });

  test(
    'parks a large QNH step while airborne, applies it on the ground',
    () async {
      final service = _service(
        handler: (_) async => http.Response(_payload1028, 200),
      );
      addTearDown(service.dispose);
      FlightState.instance.start();

      await service.fetchNow(latitude: 46, longitude: 7);

      expect(service.pendingReport, isNotNull);
      expect(sensor.referencePressureHpa, closeTo(1013.25, 0.01));

      FlightState.instance.stop();
      expect(await service.applyPending(), isTrue);
      expect(sensor.referencePressureHpa, closeTo(1028.1, 0.01));
    },
  );

  test('a small in-flight step is still applied immediately', () async {
    final service = _service(
      handler: (_) async => http.Response(_payload1028, 200),
    );
    addTearDown(service.dispose);
    await sensor.setReferencePressureHpa(1026.0);
    FlightState.instance.start();

    await service.fetchNow(latitude: 46, longitude: 7);

    expect(service.pendingReport, isNull);
    expect(sensor.referencePressureHpa, closeTo(1028.1, 0.01));
  });

  test('nextDelay is zero before the first sync and ~1 h afterwards', () async {
    final service = _service(
      handler: (_) async => http.Response(_payload1028, 200),
    );
    addTearDown(service.dispose);

    expect(service.nextDelay(DateTime.now()), Duration.zero);

    await service.fetchNow(latitude: 46, longitude: 7);
    final delay = service.nextDelay(DateTime.now());

    expect(delay.inMinutes, greaterThanOrEqualTo(59));
    expect(delay.inMinutes, lessThanOrEqualTo(61));
  });
}

class _SocketStub implements Exception {
  const _SocketStub();
  @override
  String toString() => 'SocketException: network is unreachable';
}
