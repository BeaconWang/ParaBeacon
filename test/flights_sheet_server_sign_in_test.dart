import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:parabeacon/controls/flights_sheet.dart';
import 'package:parabeacon/data/flight_data.dart';
import 'package:parabeacon/data/flight_log_sync_service.dart';
import 'package:parabeacon/data/flight_recorder.dart';
import 'package:parabeacon/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _syncToServer = 'Sync to ParaBeacon Server';
const _syncFromServer = 'Sync From ParaBeacon Server';
const _signInRequired =
    'Sign in to a ParaBeacon account to sync flight records.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlightRecorder.instance.clearTracks();
  });

  tearDown(() {
    FlightRecorder.instance.clearTracks();
  });

  // No ParaBeacon account is restored in these tests, so the app is signed out.
  testWidgets('export leaves the server sync disabled while signed out', (
    tester,
  ) async {
    _useSurface(tester);
    FlightRecorder.instance.importTracks([_track()]);

    await _openFlights(tester);
    await tester.tap(find.byIcon(Icons.file_upload_outlined));
    await tester.pumpAndSettle();

    expect(find.text(_syncToServer), findsOneWidget);
    expect(find.text(_signInRequired), findsOneWidget);
    expect(_tileEnabled(tester, _syncToServer), isFalse);

    // The disabled entry cannot start a transfer either.
    await tester.tap(find.text(_syncToServer));
    await tester.pumpAndSettle();
    expect(
      find.text('Synchronizing flight records with ParaBeacon Server…'),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('import leaves the server transfer disabled while signed out', (
    tester,
  ) async {
    _useSurface(tester);
    FlightRecorder.instance.importTracks([_track()]);

    await _openFlights(tester);
    await tester.tap(find.byIcon(Icons.file_download_outlined));
    await tester.pumpAndSettle();

    expect(find.text(_syncFromServer), findsOneWidget);
    expect(_tileEnabled(tester, _syncFromServer), isFalse);
    expect(find.text(_signInRequired), findsOneWidget);

    await tester.tap(find.text(_syncFromServer));
    await tester.pumpAndSettle();
    expect(
      find.text('Importing flights from ParaBeacon Server…'),
      findsNothing,
    );
    // The local import sources stay available.
    expect(_tileEnabled(tester, 'Import XCTrack flights (.igc)'), isTrue);
    expect(tester.takeException(), isNull);
  });
}

bool _tileEnabled(WidgetTester tester, String title) {
  return tester.widget<ListTile>(find.widgetWithText(ListTile, title)).enabled;
}

void _useSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(360 * 3, 780 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
}

Future<void> _openFlights(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showFlightsSheet(context, syncService: _service()),
            child: const Text('Flights'),
          ),
        ),
      ),
    ),
  );

  await tester.tap(find.text('Flights'));
  await tester.pumpAndSettle();
}

/// Answers the entry status check with an empty server library.
FlightLogSyncService _service() {
  return FlightLogSyncService(
    client: MockClient((request) async {
      return http.Response(
        jsonEncode({'flights': <Object>[], 'next_cursor': ''}),
        200,
      );
    }),
    authorizationHeaders: () async => {'Authorization': 'Bearer test-token'},
    endpoint: Uri.https('test.example', '/api/v1/flight-logs'),
  );
}

FlightTrack _track() {
  final start = DateTime.utc(2026, 10, 19, 10);
  final track = FlightTrack(startTime: start);
  for (var index = 0; index < 3; index++) {
    track.add(
      FlightSample(
        time: start.add(Duration(minutes: index)),
        data: FlightData(
          latitude: 45.9 + index * 0.01,
          longitude: 6.1,
          gpsAltitude: 1200.0 + index,
          hasFix: true,
        ),
      ),
    );
  }
  track.endTime = track.samples.last.time;
  return track;
}
