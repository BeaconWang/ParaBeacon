import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:parabeacon/controls/qnh_online_controls.dart';
import 'package:parabeacon/data/sensors/internal_sensor_service.dart';
import 'package:parabeacon/data/sensors/qnh_auto_calibration_service.dart';
import 'package:parabeacon/data/sensors/qnh_service.dart';
import 'package:parabeacon/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _payload =
    '{"lat":46.0,"lon":7.0,"pressure":1028.1,'
    '"name":"METAR LSGS 300320Z AUTO VRB01KT 9999 SCT065 OVC085 03/00 Q1028",'
    '"timestamp":"2026-11-30T03:49:03Z"}';

QnhAutoCalibrationService _newService(
  Future<http.Response> Function(http.Request) handler,
) => QnhAutoCalibrationService(
  qnhService: QnhService(client: MockClient(handler)),
  positionResolver: () async => (latitude: 46.0, longitude: 7.0),
);

Widget _harness(QnhAutoCalibrationService service) => MaterialApp(
  locale: const Locale('en'),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  home: Scaffold(
    body: SingleChildScrollView(
      child: QnhOnlineControls(
        service: service,
        positionResolver: () async => (latitude: 46.0, longitude: 7.0),
      ),
    ),
  ),
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    InternalSensorService.instance.setReferencePressureHpa(1013.25);
  });

  testWidgets('auto-calibrate starts checked and toggles off', (tester) async {
    final service = _newService((_) async => http.Response(_payload, 200));
    addTearDown(service.dispose);

    await tester.pumpWidget(_harness(service));

    final checkbox = tester.widget<CheckboxListTile>(
      find.byType(CheckboxListTile),
    );
    expect(checkbox.value, isTrue);
    expect(find.text('Auto-calibrate'), findsOneWidget);

    await tester.tap(find.text('Auto-calibrate'));
    await tester.pump();

    expect(service.autoCalibrate, isFalse);
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isFalse,
    );

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(QnhAutoCalibrationService.spAutoCalibrate), isFalse);
  });

  testWidgets('fetch button shows a spinner then the station summary', (
    tester,
  ) async {
    final gate = Completer<http.Response>();
    final service = _newService((_) => gate.future);
    addTearDown(service.dispose);

    await tester.pumpWidget(_harness(service));
    expect(find.text('Fetch online QNH'), findsOneWidget);

    await tester.tap(find.text('Fetch online QNH'));
    await tester.pump();
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Fetching QNH…'), findsWidgets);

    gate.complete(http.Response(_payload, 200));
    await tester.pumpAndSettle();
    // Stop the (fake-async) retry timer before the test ends.
    service.stop();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.textContaining('LSGS'), findsWidgets);
    expect(find.text('Fetch online QNH'), findsOneWidget);
  });

  testWidgets('with auto-calibrate off the fetched value is offered, '
      'not applied', (tester) async {
    final service = _newService((_) async => http.Response(_payload, 200));
    addTearDown(service.dispose);
    await service.setAutoCalibrate(false);

    await tester.pumpWidget(_harness(service));

    await tester.tap(find.text('Fetch online QNH'));
    await tester.pumpAndSettle();
    service.stop();

    expect(service.pendingReport, isNotNull);
    expect(
      InternalSensorService.instance.referencePressureHpa,
      closeTo(1013.25, 0.01),
    );
    expect(find.text('Apply'), findsOneWidget);
    expect(find.textContaining('tap Apply'), findsOneWidget);

    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(
      InternalSensorService.instance.referencePressureHpa,
      closeTo(1028.1, 0.01),
    );
    expect(find.text('Apply'), findsNothing);
  });

  testWidgets('a failed lookup surfaces an error and keeps the QNH', (
    tester,
  ) async {
    final service = _newService((_) async => throw _OfflineStub());
    addTearDown(service.dispose);

    await tester.pumpWidget(_harness(service));

    await tester.tap(find.text('Fetch online QNH'));
    await tester.pumpAndSettle();
    service.stop();

    expect(find.textContaining('check your connection'), findsOneWidget);
    expect(
      InternalSensorService.instance.referencePressureHpa,
      closeTo(1013.25, 0.01),
    );
    expect(service.pendingReport, isNull);
  });
}

class _OfflineStub implements Exception {
  const _OfflineStub();
  @override
  String toString() => 'SocketException: offline';
}
