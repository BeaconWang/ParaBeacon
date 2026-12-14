import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/controls/flights_sheet.dart';
import 'package:parabeacon/data/flight_data.dart';
import 'package:parabeacon/data/flight_recorder.dart';
import 'package:parabeacon/data/flight_store.dart';
import 'package:parabeacon/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/flight_store_dir.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TempFlightStoreDirectory store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = await TempFlightStoreDirectory.install();
    FlightRecorder.instance.clearTracks();
  });

  tearDown(() => store.dispose());

  testWidgets('the list says it is loading until the log is restored', (
    tester,
  ) async {
    // A cold start: the sheet can open before the stored log has been read.
    expect(FlightRecorder.instance.tracksLoaded, isFalse);
    await _openFlights(tester);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Loading flights…'), findsOneWidget);
    // The old empty state claimed there were no flights at all.
    expect(find.text('No flights recorded yet'), findsNothing);
  });

  testWidgets('restored flights are listed without opening their samples', (
    tester,
  ) async {
    final track = _track(DateTime.utc(2026, 10, 1, 9));
    await tester.runAsync(() async {
      await FlightStore.instance.flush([track]);
      await FlightRecorder.instance.loadPersisted();
    });
    final restored = FlightRecorder.instance.tracks.single;
    expect(restored.pointCount, track.pointCount);

    await _openFlights(tester);

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('No flights recorded yet'), findsNothing);
    expect(find.textContaining('pts'), findsOneWidget);
    // The replay controls stay available from the summary's point count.
    final replay = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.play_circle_outline),
    );
    expect(replay.onPressed, isNotNull);
  });

  test('a restored flight reads its stored samples on demand', () async {
    final older = _track(DateTime.utc(2026, 10, 1, 9));
    final newer = _track(DateTime.utc(2026, 10, 2, 9));
    await FlightStore.instance.flush([newer, older]);

    await FlightRecorder.instance.loadPersisted();
    final tracks = FlightRecorder.instance.tracks;
    expect(tracks.map((t) => t.localId), [newer.localId, older.localId]);
    expect(FlightRecorder.instance.tracksLoaded, isTrue);

    // Only the newest flight (the vario graph on the dashboard) is loaded up
    // front; the others stay summary-only until something needs them.
    final pending = tracks.last;
    expect(pending.hasSamples, isFalse);
    expect(pending.samplesPendingRestore, isTrue);

    expect(await FlightRecorder.instance.ensureSamples(pending), isTrue);
    expect(pending.samples, hasLength(older.pointCount));
    expect(pending.distanceM, older.distanceM);
    expect(pending.samplesPendingRestore, isFalse);
  });
}

Future<void> _openFlights(WidgetTester tester) async {
  tester.view.physicalSize = const Size(420, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => showFlightsSheet(context),
              child: const Text('Open flights'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open flights'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

FlightTrack _track(DateTime start) {
  final track = FlightTrack(startTime: start)
    ..endTime = start.add(const Duration(minutes: 20));
  for (var i = 0; i < 40; i++) {
    track.add(
      FlightSample(
        time: start.add(Duration(seconds: i * 30)),
        data: FlightData(
          altitude: 1200 + i.toDouble(),
          latitude: 46.5 + i * 0.0001,
          longitude: 6.6 + i * 0.0001,
          hasFix: true,
        ),
      ),
    );
  }
  return track;
}
