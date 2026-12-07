import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/data/flight_data.dart';
import 'package:parabeacon/data/flight_journal.dart';
import 'package:parabeacon/data/flight_recorder.dart';

/// The journal is what keeps a flight alive when the device powers off
/// mid-recording, so these tests pin down the crash-safety contract:
/// samples survive, torn lines are tolerated, and a finished flight leaves
/// nothing behind for the recovery prompt to pick up.
void main() {
  late Directory support;
  late FlightJournal journal;

  setUp(() async {
    support = await Directory.systemTemp.createTemp('pb-journal-');
    journal = FlightJournal(supportDirectory: () async => support);
  });

  tearDown(() async {
    await journal.finish('anything');
    if (await support.exists()) await support.delete(recursive: true);
  });

  final start = DateTime.utc(2026, 12, 7, 13, 20);

  FlightSample sampleAt(int second) => FlightSample(
    time: start.add(Duration(seconds: second)),
    data: FlightData.empty,
  );

  /// Mirrors what `FlightRecorder` does: the journal is started for a fresh
  /// track, then every sample is added to both the track and the journal.
  Future<FlightTrack> record(int count, {String? localId}) async {
    final track = FlightTrack(startTime: start, localId: localId);
    await journal.begin(track);
    for (var i = 0; i < count; i++) {
      final sample = sampleAt(i);
      track.add(sample);
      journal.append(sample);
    }
    await journal.flush();
    return track;
  }

  test('recovers every flushed sample after an abrupt stop', () async {
    final track = await record(25);

    // Simulate the process dying: no finish(), no in-memory state.
    journal = FlightJournal(supportDirectory: () async => support);
    final recovered = await journal.recoverable();

    expect(recovered, hasLength(1));
    expect(recovered.single.localId, track.localId);
    expect(recovered.single.pointCount, 25);

    final restored = FlightTrack.fromJson(recovered.single.trackJson);
    expect(restored, isNotNull);
    expect(restored!.samples, hasLength(25));
    expect(restored.localId, track.localId);
    expect(restored.startTime, track.startTime);
    expect(restored.endTime, track.samples.last.time);
    expect(restored.distanceM, track.distanceM);
  });

  test('skips a torn final line instead of losing the whole flight', () async {
    await record(4);

    // A power cut in the middle of an append leaves a half-written line.
    final file = (await journal.journalDirectory())
        .listSync()
        .whereType<File>()
        .single;
    await file.writeAsString(
      '{"v":1,"k":"s","d":{"t":17',
      mode: FileMode.append,
      flush: true,
    );

    final recovered = await journal.recoverable();
    expect(recovered, hasLength(1));
    expect(recovered.single.pointCount, 4);
  });

  test('finishing a recording removes its journal', () async {
    final track = await record(3);
    await journal.finish(track.localId);

    expect(await journal.recoverable(), isEmpty);
    expect(await journal.journalDirectory().then((d) => d.list().toList()),
        isEmpty);
  });

  test('a resumed recording rewrites every sample it already had', () async {
    // A touch-and-go finishes the flight and then reopens it; the journal has
    // to be rewritten with the whole track, not just the new points.
    final track = await record(6);
    await journal.finish(track.localId);

    await journal.begin(track);
    final extra = sampleAt(6);
    track.add(extra);
    journal.append(extra);
    await journal.flush();

    final recovered = await journal.recoverable();
    expect(recovered.single.pointCount, 7);
  });

  test('an empty journal file is ignored', () async {
    final dir = await journal.journalDirectory();
    await File('${dir.path}/orphan.journal.jsonl').writeAsString('');

    expect(await journal.recoverable(), isEmpty);
  });

  test('recovered payload keeps the recorded timestamp precision', () async {
    final track = await record(2);

    final recovered = await journal.recoverable();
    final decoded = jsonDecode(jsonEncode(recovered.single.trackJson));
    final restored = FlightTrack.fromJson(decoded as Map<String, dynamic>);
    expect(restored!.samples.first.time, track.samples.first.time);
  });
}
