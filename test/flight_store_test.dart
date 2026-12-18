import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/data/flight_data.dart';
import 'package:parabeacon/data/flight_recorder.dart';
import 'package:parabeacon/data/flight_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/flight_store_dir.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TempFlightStoreDirectory store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = await TempFlightStoreDirectory.install();
  });

  tearDown(() => store.dispose());

  test('stores each flight in its own file and restores the order', () async {
    final older = _track(DateTime.utc(2026, 5, 1, 9), minutes: 20);
    final newer = _track(DateTime.utc(2026, 5, 2, 9), minutes: 30);

    await FlightStore.instance.flush([newer, older]);

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('pb.tracks.v1'), isNull);
    final index =
        jsonDecode(preferences.getString('pb.tracks.index.v1')!)
            as Map<String, dynamic>;
    expect(index['version'], 2);
    expect(index['ids'], [newer.localId, older.localId]);
    // The index carries the summaries, so the list needs no sample payload.
    expect(index['summaries'], hasLength(2));
    final newerJson =
        jsonDecode(store.payloadFile(newer.localId).readAsStringSync())
            as Map<String, dynamic>;
    expect((newerJson['samples'] as List), hasLength(newer.pointCount));

    final loaded = await FlightStore.instance.load();
    expect(loaded.map((t) => t.localId), [newer.localId, older.localId]);
    expect(loaded.first.pointCount, newer.pointCount);
    expect(loaded.last.startTime, older.startTime);
    // The list is rebuilt from the summaries alone: the samples stay in their
    // files.
    expect(loaded.first.hasSamples, isFalse);
    expect(loaded.first.samplesPendingRestore, isTrue);

    expect(await FlightStore.instance.loadSamples(loaded.first), isTrue);
    expect(loaded.first.samples, hasLength(newer.pointCount));
    expect(loaded.first.distanceM, newer.distanceM);
    expect(loaded.first.maxAltitude, newer.maxAltitude);
  });

  test('debounced production saves write the index and payload file', () async {
    await FlightStore.instance.useSupportDirectoryForTesting(
      () async => store.directory,
      enableDebouncedWrites: true,
    );
    final track = _track(DateTime.utc(2026, 5, 1, 9), minutes: 10);
    final preferences = await SharedPreferences.getInstance();

    FlightStore.instance.save([track], debounce: Duration.zero);
    await _waitUntil(
      () =>
          store.payloadFile(track.localId).existsSync() &&
          preferences.getString('pb.tracks.index.v1') != null,
    );
  });

  test('leaves no flight payload in preferences', () async {
    final track = _track(DateTime.utc(2026, 5, 1, 9), minutes: 40);
    await FlightStore.instance.flush([track]);

    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getKeys().where((key) => key.startsWith('pb.track.v1.')),
      isEmpty,
    );
    // Preferences only keep the small index; the samples are file bytes.
    final indexBytes = utf8
        .encode(preferences.getString('pb.tracks.index.v1')!)
        .length;
    expect(indexBytes, lessThan(4096));
    expect(store.payloadFile(track.localId).lengthSync(), greaterThan(4096));
  });

  test('a save without the samples loaded keeps the stored payload', () async {
    final track = _track(DateTime.utc(2026, 5, 1, 9), minutes: 20);
    await FlightStore.instance.flush([track]);
    final loaded = (await FlightStore.instance.load()).single;
    expect(loaded.hasSamples, isFalse);

    // Post-flight metadata edits must not replace the payload with a
    // samples-less one before the flight is opened.
    loaded.takeoffSite = 'Annecy';
    await FlightStore.instance.flush([loaded]);

    final payload =
        jsonDecode(store.payloadFile(loaded.localId).readAsStringSync())
            as Map<String, dynamic>;
    expect((payload['samples'] as List), hasLength(track.pointCount));

    // The index carries the new metadata, so the list shows it without a read.
    final preferences = await SharedPreferences.getInstance();
    final index =
        jsonDecode(preferences.getString('pb.tracks.index.v1')!)
            as Map<String, dynamic>;
    expect((index['summaries'] as List).single['takeoffSite'], 'Annecy');

    expect(await FlightStore.instance.loadSamples(loaded), isTrue);
    expect(loaded.samples, hasLength(track.pointCount));
  });

  test('a metadata edit does not rewrite the samples file', () async {
    final track = _track(DateTime.utc(2026, 5, 1, 9), minutes: 20);
    await FlightStore.instance.flush([track]);
    final loaded = (await FlightStore.instance.load()).single;
    await FlightStore.instance.loadSamples(loaded);

    // A marker stands in for the samples: it can only survive the save when
    // the store leaves the file alone.
    final file = store.payloadFile(loaded.localId);
    await file.writeAsString('untouched');
    loaded.pilotName = 'Beacon';
    await FlightStore.instance.flush([loaded]);

    expect(file.readAsStringSync(), 'untouched');
    final preferences = await SharedPreferences.getInstance();
    final index =
        jsonDecode(preferences.getString('pb.tracks.index.v1')!)
            as Map<String, dynamic>;
    expect((index['summaries'] as List).single['pilotName'], 'Beacon');
  });

  test('deleting the samples stays deleted across a reload', () async {
    final track = _track(DateTime.utc(2026, 5, 1, 9), minutes: 20);
    await FlightStore.instance.flush([track]);

    final loaded = (await FlightStore.instance.load()).single;
    await FlightStore.instance.loadSamples(loaded);
    loaded.clearSamples();
    await FlightStore.instance.flush([loaded]);

    expect(store.payloadFile(loaded.localId).existsSync(), isFalse);

    final reloaded = (await FlightStore.instance.load()).single;
    expect(reloaded.hasSamples, isFalse);
    expect(reloaded.pointCount, track.pointCount);
    expect(await FlightStore.instance.loadSamples(reloaded), isFalse);
  });

  test('drops the file of a flight that left the library', () async {
    final kept = _track(DateTime.utc(2026, 5, 1, 9), minutes: 20);
    final removed = _track(DateTime.utc(2026, 5, 2, 9), minutes: 30);
    await FlightStore.instance.flush([removed, kept]);

    await FlightStore.instance.flush([kept]);

    expect(store.payloadFile(removed.localId).existsSync(), isFalse);
    expect(store.payloadFile(kept.localId).existsSync(), isTrue);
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
    expect(store.payloadFile(newer.localId).existsSync(), isTrue);
    expect(store.payloadFile(older.localId).existsSync(), isTrue);
    // A second load reads the new layout, not the removed blob, and rebuilds
    // the list from the summaries.
    final reloaded = await FlightStore.instance.load();
    expect(reloaded, hasLength(2));
    expect(reloaded.first.hasSamples, isFalse);
    expect(reloaded.first.pointCount, newer.pointCount);
    expect(await FlightStore.instance.loadSamples(reloaded.first), isTrue);
    expect(reloaded.first.samples, hasLength(newer.pointCount));
  });

  test('moves per-key preference payloads into the files', () async {
    final track = _track(DateTime.utc(2026, 5, 1, 9), minutes: 20);
    SharedPreferences.setMockInitialValues({
      'pb.language': 'en',
      'pb.enabled': true,
      'pb.count': 3,
      'pb.ratio': 1.5,
      'pb.tags': <String>['a', 'b'],
      'pb.tracks.index.v1': jsonEncode({
        'version': 2,
        'ids': [track.localId],
        'summaries': [track.toSummaryJson()],
      }),
      'pb.track.v1.${track.localId}': jsonEncode(track.toJson()),
    });

    final loaded = await FlightStore.instance.load();
    expect(loaded.single.hasSamples, isFalse);

    // The move runs in the background, so the list is not held up by it.
    final preferences = await SharedPreferences.getInstance();
    await _waitUntil(
      () => !preferences.containsKey('pb.track.v1.${track.localId}'),
    );

    expect(store.payloadFile(track.localId).existsSync(), isTrue);
    // Settings and the index survive the rewrite of the preference store.
    expect(preferences.getString('pb.language'), 'en');
    expect(preferences.getBool('pb.enabled'), isTrue);
    expect(preferences.getInt('pb.count'), 3);
    expect(preferences.getDouble('pb.ratio'), 1.5);
    expect(preferences.getStringList('pb.tags'), ['a', 'b']);
    expect(preferences.getString('pb.tracks.index.v1'), isNotNull);
    expect(await FlightStore.instance.loadSamples(loaded.single), isTrue);
    expect(loaded.single.samples, hasLength(track.pointCount));
  });

  test('reports the summed size of the index and flight payloads', () async {
    final track = _track(DateTime.utc(2026, 5, 1, 9), minutes: 15);
    await FlightStore.instance.flush([track]);

    final preferences = await SharedPreferences.getInstance();
    final expected =
        utf8.encode(preferences.getString('pb.tracks.index.v1')!).length +
        store.payloadFile(track.localId).lengthSync();

    expect(await FlightStore.instance.storageSizeBytes(), expected);
  });

  test('a broken sample payload does not hide the flight', () async {
    final track = _track(DateTime.utc(2026, 5, 1, 9), minutes: 10);
    await FlightStore.instance.flush([track]);

    // The list is rebuilt from the index, so a payload that can no longer be
    // parsed only costs that flight's replay - it must not drop it.
    await store.payloadFile(track.localId).writeAsString('[oops');

    final loaded = (await FlightStore.instance.load()).single;
    expect(loaded.localId, track.localId);
    expect(loaded.pointCount, track.pointCount);
    expect(await FlightStore.instance.loadSamples(loaded), isFalse);
    expect(loaded.hasSamples, isFalse);
  });

  test('ignores a corrupt flight payload but keeps the rest', () async {
    final track = _track(DateTime.utc(2026, 5, 1, 9), minutes: 10);
    SharedPreferences.setMockInitialValues({
      'pb.tracks.index.v1': jsonEncode({
        'version': 1,
        'ids': ['missing', track.localId],
      }),
      'pb.track.v1.${track.localId}': jsonEncode(track.toJson()),
    });

    final loaded = await FlightStore.instance.load();
    expect(loaded.single.localId, track.localId);
  });
}

Future<void> _waitUntil(bool Function() condition) async {
  final deadline = DateTime.now().add(const Duration(seconds: 10));
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('Timed out waiting for the flight store');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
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
