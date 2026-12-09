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

const identitiesEndpoint = '/api/v1/flight-logs/identities';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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

    await _openFlights(tester, syncService: _indexService([synced]));

    expect(find.text('Synced'), findsOneWidget);
    expect(find.text('Not synced'), findsOneWidget);
    // The two chips are told apart by their service glyph, and neither offers a
    // manual refresh.
    expect(find.byIcon(Icons.emoji_events_outlined), findsNWidgets(2));
    expect(find.byIcon(Icons.dns_outlined), findsNWidgets(2));
    expect(find.byIcon(Icons.refresh), findsNothing);
    expect(find.byTooltip('XContest'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('wrapped status chips share one leading edge', (tester) async {
    _useSurface(tester, 360);
    final track = _track(DateTime.utc(2026, 10, 19, 10), 'Annecy')
      ..paraBeaconSyncStatus = ParaBeaconFlightSyncStatus.synced;
    FlightRecorder.instance.importTracks([track]);

    await _openFlights(tester, syncService: _indexService([track]));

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

    await _openFlights(tester, syncService: _indexService([track]));

    final trophy = tester.getRect(find.byIcon(Icons.emoji_events_outlined));
    final rack = tester.getRect(find.byIcon(Icons.dns_outlined));
    expect(rack.top, moreOrLessEquals(trophy.top));
    expect(rack.center.dy, moreOrLessEquals(trophy.center.dy));
    expect(rack.height, moreOrLessEquals(trophy.height));
    expect(tester.takeException(), isNull);
  });

  testWidgets('entering the list detects what the server holds', (
    tester,
  ) async {
    _useSurface(tester, 360);
    final stored = _track(DateTime.utc(2026, 10, 19, 10), 'Annecy');
    final missing = _track(DateTime.utc(2026, 10, 20, 11), 'Chamonix');
    // A stale local answer is corrected too, not just the unknown ones.
    final stale = _track(DateTime.utc(2026, 10, 21, 12), 'Verbier')
      ..paraBeaconSyncStatus = ParaBeaconFlightSyncStatus.synced;
    FlightRecorder.instance.importTracks([missing, stored, stale]);
    var identityRequests = 0;

    await _openFlights(
      tester,
      syncService: _indexService([stored], onRequest: () => identityRequests++),
    );

    expect(identityRequests, 1);
    expect(stored.paraBeaconSyncStatus, ParaBeaconFlightSyncStatus.synced);
    expect(missing.paraBeaconSyncStatus, ParaBeaconFlightSyncStatus.notSynced);
    expect(stale.paraBeaconSyncStatus, ParaBeaconFlightSyncStatus.notSynced);
    expect(stale.paraBeaconSyncedAt, isNull);
    expect(find.text('Synced'), findsOneWidget);
    expect(find.text('Not synced'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a failed check keeps the stored sync state', (tester) async {
    _useSurface(tester, 360);
    final track = _track(DateTime.utc(2026, 10, 19, 10), 'Annecy')
      ..paraBeaconSyncStatus = ParaBeaconFlightSyncStatus.synced;
    FlightRecorder.instance.importTracks([track]);

    await _openFlights(
      tester,
      syncService: _service((request) async {
        return http.Response('unavailable', 503);
      }),
    );

    expect(track.paraBeaconSyncStatus, ParaBeaconFlightSyncStatus.synced);
    expect(find.text('Synced'), findsOneWidget);
    expect(tester.takeException(), isNull);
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

/// Serves a flight index that contains exactly [serverTracks].
FlightLogSyncService _indexService(
  List<FlightTrack> serverTracks, {
  VoidCallback? onRequest,
}) {
  return _service((request) async {
    expect(request.url.path, identitiesEndpoint);
    onRequest?.call();
    final flights = [
      for (final track in serverTracks)
        {
          'id': '00000000-0000-4000-8000-000000000002',
          'started_at_ms': track.startTime.toUtc().millisecondsSinceEpoch,
          'point_count': track.pointCount,
        },
    ];
    return http.Response(
      jsonEncode({'flights': flights, 'next_cursor': ''}),
      200,
    );
  });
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
