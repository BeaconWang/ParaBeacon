import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/controls/flights_sheet.dart';
import 'package:parabeacon/data/flight_data.dart';
import 'package:parabeacon/data/flight_recorder.dart';
import 'package:parabeacon/data/landing_point_store.dart';
import 'package:parabeacon/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('fills the site names from the saved landing points', (
    tester,
  ) async {
    final store = LandingPointStore.instance;
    await store.add(
      LandingPoint.create(
        name: 'Takeoff Field',
        latitude: 46.5,
        longitude: 6.6,
      )!,
    );
    await store.add(
      LandingPoint.create(
        name: 'Landing Field',
        latitude: 46.52,
        longitude: 6.62,
      )!,
    );
    addTearDown(() async {
      for (final point in store.points) {
        await store.remove(point.id);
      }
    });

    await _openDialog(tester, _track());

    expect(_fieldText(tester, 'Takeoff site'), isEmpty);
    expect(_fieldText(tester, 'Landing site'), isEmpty);

    await tester.tap(find.text('Fill from account and landing points'));
    await tester.pumpAndSettle();

    expect(_fieldText(tester, 'Pilot'), isEmpty);
    expect(_fieldText(tester, 'Takeoff site'), 'Takeoff Field');
    expect(_fieldText(tester, 'Landing site'), 'Landing Field');
  });

  testWidgets('keeps the typed names and explains when nothing matches', (
    tester,
  ) async {
    await _openDialog(tester, _track(initialPilot: 'Typed Pilot'));

    await tester.tap(find.text('Fill from account and landing points'));
    await tester.pumpAndSettle();

    expect(_fieldText(tester, 'Pilot'), 'Typed Pilot');
    expect(
      find.text(
        'No account name or nearby landing point was found for this flight.',
      ),
      findsOneWidget,
    );
  });
}

Future<void> _openDialog(WidgetTester tester, FlightTrack track) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => showDialog<List<String>>(
                context: context,
                builder: (_) => FlightNamesDialog(
                  track: track,
                  initialPilot: track.pilotName ?? '',
                  initialTakeoff: track.takeoffSite ?? '',
                  initialLanding: track.landingSite ?? '',
                ),
              ),
              child: const Text('Open names'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open names'));
  await tester.pumpAndSettle();
}

String _fieldText(WidgetTester tester, String label) {
  final field = tester.widget<TextField>(find.widgetWithText(TextField, label));
  return field.controller?.text ?? '';
}

FlightTrack _track({String? initialPilot}) {
  final start = DateTime.utc(2026, 12, 1, 9);
  final track = FlightTrack(startTime: start)
    ..endTime = start.add(const Duration(minutes: 40))
    ..pilotName = initialPilot;
  track.add(
    FlightSample(
      time: start,
      data: const FlightData(
        altitude: 500,
        latitude: 46.5,
        longitude: 6.6,
        hasFix: true,
      ),
    ),
  );
  track.add(
    FlightSample(
      time: start.add(const Duration(minutes: 40)),
      data: const FlightData(
        altitude: 500,
        latitude: 46.52,
        longitude: 6.62,
        hasFix: true,
      ),
    ),
  );
  return track;
}
