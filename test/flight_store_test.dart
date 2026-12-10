import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/data/flight_data.dart';
import 'package:parabeacon/data/flight_recorder.dart';
import 'package:parabeacon/data/flight_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('stores each flight under its own key and restores the order', () async {
    final older = _track(DateTime.utc(2026, 5, 1, 9), minutes: 20);
    final newer = _track(DateTime.utc(2026, 5, 2, 9), minutes: 30);

    await FlightStore.instance.flush([newer, older]);

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('pb.tracks.v1'), isNull);
    expect(jsonDecode(preferences.getString('pb.tracks.index.v1')!), {
      'version': 1,
      'ids': [newer.localId, older.localId],
    });
    final newerJson =
        jsonDecode(preferences.getString(FlightStore.trackKey(newer.localId))!)
            as Map<String, dynamic>;
    expect((newerJson['samples'] as List), hasLength(newer.pointCount));

    final loaded = await FlightStore.instance.load();
    expect(loaded.map((t) => t.localId), [newer.localId, older.localId]);
    expect(loaded.first.pointCount, newer.pointCount);
    expect(loaded.last.startTime, older.startTime);
  });

  test('drops the key of a flight that left the library', () async {
    final kept = _track(DateTime.utc(2026, 5, 1, 9), minutes: 20);
    final removed = _track(DateTime.utc(2026, 5, 2, 9), minutes: 30);
    await FlightStore.instance.flush([removed, kept]);

    await FlightStore.instance.flush([kept]);

    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getString(FlightStore.trackKey(removed.localId)),
      isNull,
    );
    expect(
      preferences.getString(FlightStore.trackKey(kept.localId)),
      isNotNull,
    );
    expect((await FlightStore.instance.load()).single.localId, kept.localId);
  });

  test('migrates the legacy single-blob library', () async {
    final older = _track(DateTime.utc(2026, 4, 1, 9), minutes: 10);
    final newer = _track(DateTime.utc(2026, 4, 2, 9), minutes: 12);
    SharedPreferences.setMockInitialValues({
      'pb.tracks.v1': jsonEncode({
        'version': 4,
        'tracks': [newer.toJson(), older.toJson()],
      }),
    });

    final loaded = await FlightStore.instance.load();

    final preferences = await SharedPreferences.getInstance();
    expect(loaded.map((t) => t.localId), [newer.localId, older.localId]);
    expect(loaded.first.samples, hasLength(newer.pointCount));
    expect(preferences.getString('pb.tracks.v1'), isNull);
    expect(
      preferences.getString(FlightStore.trackKey(newer.localId)),
      isNotNull,
    );
    expect(
      preferences.getString(FlightStore.trackKey(older.localId)),
      isNotNull,
    );
    // A second load reads the new layout, not the removed blob.
    expect((await FlightStore.instance.load()), hasLength(2));
  });

  test('reports the summed size of the index and flight payloads', () async {
    final track = _track(DateTime.utc(2026, 5, 1, 9), minutes: 15);
    await FlightStore.instance.flush([track]);

    final preferences = await SharedPreferences.getInstance();
    final expected =
        utf8.encode(preferences.getString('pb.tracks.index.v1')!).length +
        utf8
            .encode(preferences.getString(FlightStore.trackKey(track.localId))!)
            .length;

    expect(await FlightStore.instance.storageSizeBytes(), expected);
  });

  test('ignores a corrupt flight payload but keeps the rest', () async {
    final track = _track(DateTime.utc(2026, 5, 1, 9), minutes: 10);
    await FlightStore.instance.flush([track]);

    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      'pb.tracks.index.v1',
      jsonEncode({
        'version': 1,
        'ids': ['missing', track.localId],
      }),
    );

    final loaded = await FlightStore.instance.load();
    expect(loaded.single.localId, track.localId);
  });
}

FlightTrack _track(DateTime start, {required int minutes}) {
  final track = FlightTrack(startTime: start)
    ..endTime = start.add(Duration(minutes: minutes));
  for (var i = 0; i < minutes * 2; i++) {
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
