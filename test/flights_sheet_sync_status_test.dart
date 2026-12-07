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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const endpoint = '/api/v1/flight-logs/identities';

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlightRecorder.instance.clearTracks();
  });

  tearDown(() {
    FlightRecorder.instance.clearTracks();
  });

  testWidgets('flight list shows the ParaBeacon Server sync state', (
    tester,
  ) async {
    _useSurface(tester, 360);
    final synced = _track(DateTime.utc(2026, 10, 19, 10), 'Annecy')
      ..paraBeaconSyncStatus = ParaBeaconFlightSyncStatus.synced;
    final pending = _track(DateTime.utc(2026, 10, 20, 11), 'Chamonix')
      ..paraBeaconSyncStatus = ParaBeaconFlightSyncStatus.notSynced;
    FlightRecorder.instance.importTracks([pending, synced]);

    await _openFlights(
      tester,
      syncService: _service((request) async {
        fail('known statuses must not hit the server');
      }),
    );

    expect(find.text('Synced'), findsOneWidget);
    expect(find.text('Not synced'), findsOneWidget);
    expect(
      find.byTooltip('Refresh ParaBeacon Server status'),
      findsNWidgets(2),
    );
    // The two chips are told apart by their service glyph.
    expect(find.byIcon(Icons.emoji_events_outlined), findsNWidgets(2));
    expect(find.byIcon(Icons.dns_outlined), findsNWidgets(2));
    expect(find.byTooltip('XContest'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('wrapped status chips share one leading edge', (tester) async {
    _useSurface(tester, 360);
    final track = _track(DateTime.utc(2026, 10, 19, 10), 'Annecy')
      ..paraBeaconSyncStatus = ParaBeaconFlightSyncStatus.synced;
    FlightRecorder.instance.importTracks([track]);

    await _openFlights(
      tester,
      syncService: _service((request) async {
        fail('known statuses must not hit the server');
      }),
    );

    final trophy = tester.getRect(find.byIcon(Icons.emoji_events_outlined));
    final rack = tester.getRect(find.byIcon(Icons.dns_outlined));
    expect(rack.left, moreOrLessEquals(trophy.left));
    expect(rack.height, moreOrLessEquals(trophy.height));
    expect(tester.takeException(), isNull);
  });

  testWidgets('chips on one row share a baseline', (tester) async {
    _useSurface(tester, 1200);
    final track = _track(DateTime.utc(2026, 10, 19, 10), 'Annecy')
      ..paraBeaconSyncStatus = ParaBeaconFlightSyncStatus.synced;
    FlightRecorder.instance.importTracks([track]);

    await _openFlights(
      tester,
      syncService: _service((request) async {
        fail('known statuses must not hit the server');
      }),
    );

    final trophy = tester.getRect(find.byIcon(Icons.emoji_events_outlined));
    final rack = tester.getRect(find.byIcon(Icons.dns_outlined));
    expect(rack.top, moreOrLessEquals(trophy.top));
    expect(rack.center.dy, moreOrLessEquals(trophy.center.dy));
    expect(rack.height, moreOrLessEquals(trophy.height));
    expect(tester.takeException(), isNull);
  });

  testWidgets('unknown records are resolved when the list opens', (
    tester,
  ) async {
    _useSurface(tester, 360);
    final stored = _track(DateTime.utc(2026, 10, 19, 10), 'Annecy');
    final missing = _track(DateTime.utc(2026, 10, 20, 11), 'Chamonix');
    FlightRecorder.instance.importTracks([missing, stored]);
    expect(stored.paraBeaconSyncStatus, ParaBeaconFlightSyncStatus.unknown);
    var identityRequests = 0;

    await _openFlights(
      tester,
      syncService: _service((request) async {
        expect(request.url.path, endpoint);
        identityRequests++;
        final server = [
          {
            'id': '00000000-0000-4000-8000-000000000002',
            'started_at_ms': stored.startTime.toUtc().millisecondsSinceEpoch,
            'point_count': stored.pointCount,
          },
        ];
        return http.Response(
          jsonEncode({'flights': server, 'next_cursor': ''}),
          200,
        );
      }),
    );

    expect(identityRequests, 1);
    expect(stored.paraBeaconSyncStatus, ParaBeaconFlightSyncStatus.synced);
    expect(missing.paraBeaconSyncStatus, ParaBeaconFlightSyncStatus.notSynced);
    expect(find.text('Synced'), findsOneWidget);
    expect(find.text('Not synced'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping the server status re-checks that record', (
    tester,
  ) async {
    _useSurface(tester, 360);
    final track = _track(DateTime.utc(2026, 10, 19, 10), 'Annecy')
      ..paraBeaconSyncStatus = ParaBeaconFlightSyncStatus.notSynced;
    FlightRecorder.instance.importTracks([track]);
    var identityRequests = 0;

    await _openFlights(
      tester,
      syncService: _service((request) async {
        identityRequests++;
        final server = [
          {
            'id': '00000000-0000-4000-8000-000000000002',
            'started_at_ms': track.startTime.toUtc().millisecondsSinceEpoch,
            'point_count': track.pointCount,
          },
        ];
        return http.Response(
          jsonEncode({'flights': server, 'next_cursor': ''}),
          200,
        );
      }),
    );

    expect(find.text('Not synced'), findsOneWidget);
    await tester.tap(find.byTooltip('Refresh ParaBeacon Server status'));
    await tester.pumpAndSettle();

    expect(identityRequests, 1);
    expect(track.paraBeaconSyncStatus, ParaBeaconFlightSyncStatus.synced);
    expect(find.text('Synced'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Let the status snackbar and the debounced store write settle.
    await tester.pump(const Duration(seconds: 5));
  });
}

FlightLogSyncService _service(
  Future<http.Response> Function(http.Request request) handler,
) {
  return FlightLogSyncService(
    client: MockClient(handler),
    authorizationHeaders: () async => {'Authorization': 'Bearer test-token'},
    endpoint: Uri.https('test.example', '/api/v1/flight-logs'),
  );
}

void _useSurface(WidgetTester tester, double width) {
  tester.view.physicalSize = Size(width * 3, 780 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
}

Future<void> _openFlights(
  WidgetTester tester, {
  required FlightLogSyncService syncService,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () =>
                showFlightsSheet(context, syncService: syncService),
            child: const Text('Flights'),
          ),
        ),
      ),
    ),
  );

  await tester.tap(find.text('Flights'));
  await tester.pumpAndSettle();
}

FlightTrack _track(DateTime start, String site) {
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
