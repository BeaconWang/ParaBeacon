import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/controls/flights_sheet.dart';
import 'package:parabeacon/data/flight_data.dart';
import 'package:parabeacon/data/flight_recorder.dart';
import 'package:parabeacon/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final synced = _track(DateTime.utc(2026, 10, 19, 10), 'Annecy')
      ..paraBeaconSyncStatus = ParaBeaconFlightSyncStatus.synced
      ..takeoffSite = 'Annecy'
      ..landingSite = 'Doussard';
    final pending = _track(DateTime.utc(2026, 10, 20, 11), 'Chamonix')
      ..takeoffSite = 'Chamonix'
      ..landingSite = 'Les Saisies'
      ..paraBeaconSyncStatus = ParaBeaconFlightSyncStatus.notSynced;
    FlightRecorder.instance.importTracks([pending, synced]);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showFlightsSheet(context),
              child: const Text('Flights'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Flights'));
    await tester.pumpAndSettle();

    expect(find.text('On ParaBeacon Server'), findsOneWidget);
    expect(find.text('Not on ParaBeacon Server'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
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
