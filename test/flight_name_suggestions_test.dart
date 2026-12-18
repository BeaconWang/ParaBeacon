import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/data/flight_data.dart';
import 'package:parabeacon/data/flight_name_suggestions.dart';
import 'package:parabeacon/data/flight_recorder.dart';
import 'package:parabeacon/data/landing_point_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('prefers the ParaBeacon account, then XContest, then ASFC', () {
    expect(
      FlightNameSuggestions.pilotNameFromAccounts(
        paraBeacon: 'Beacon Pilot',
        xContest: 'XC Pilot',
        asfc: 'ASFC Pilot',
      ),
      'Beacon Pilot',
    );
    expect(
      FlightNameSuggestions.pilotNameFromAccounts(
        paraBeacon: '   ',
        xContest: 'XC Pilot',
        asfc: 'ASFC Pilot',
      ),
      'XC Pilot',
    );
    expect(
      FlightNameSuggestions.pilotNameFromAccounts(
        xContest: '',
        asfc: ' ASFC Pilot ',
      ),
      'ASFC Pilot',
    );
    expect(FlightNameSuggestions.pilotNameFromAccounts(), isNull);
  });

  test('matches a site name only when a landing point is close enough', () {
    final takeoffPoint = LandingPoint.create(
      name: 'North Field',
      latitude: 46.5,
      longitude: 6.6,
    )!;
    final points = [takeoffPoint];

    expect(
      FlightNameSuggestions.siteNameNear(
        points,
        latitude: 46.5005,
        longitude: 6.6005,
      ),
      'North Field',
    );
    expect(
      FlightNameSuggestions.siteNameNear(
        points,
        latitude: 46.6,
        longitude: 6.7,
      ),
      isNull,
      reason: 'roughly 8 km away is outside the match radius',
    );
    expect(
      FlightNameSuggestions.siteNameNear(
        points,
        latitude: null,
        longitude: null,
      ),
      isNull,
    );
  });

  test(
    'picks the nearest saved landing point for each end of the flight',
    () async {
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

      final suggestions = await FlightNameSuggestions.resolve(
        _track(46.5, 6.6, 46.52, 6.62),
      );

      expect(suggestions.takeoffSite, 'Takeoff Field');
      expect(suggestions.landingSite, 'Landing Field');
      expect(suggestions.pilotName, isNull);
      expect(suggestions.isEmpty, isFalse);
    },
  );

  test('reports an empty result when nothing matches', () async {
    final suggestions = await FlightNameSuggestions.resolve(
      _track(10.0, 20.0, 10.01, 20.01),
    );

    expect(suggestions.isEmpty, isTrue);
  });
}

FlightTrack _track(
  double startLatitude,
  double startLongitude,
  double endLatitude,
  double endLongitude,
) {
  final start = DateTime.utc(2026, 12, 1, 9);
  final track = FlightTrack(startTime: start)
    ..endTime = start.add(const Duration(minutes: 40));
  track.add(
    FlightSample(
      time: start,
      data: FlightData(
        altitude: 500,
        latitude: startLatitude,
        longitude: startLongitude,
        hasFix: true,
      ),
    ),
  );
  track.add(
    FlightSample(
      time: start.add(const Duration(minutes: 40)),
      data: FlightData(
        altitude: 500,
        latitude: endLatitude,
        longitude: endLongitude,
        hasFix: true,
      ),
    ),
  );
  return track;
}
