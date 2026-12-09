import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/data/flight_data.dart';
import 'package:parabeacon/data/flight_journal.dart';
import 'package:parabeacon/data/flight_recorder.dart';
import 'package:parabeacon/data/flight_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Minimal live feed: pushing a snapshot notifies the recorder exactly like the
/// GPS/baro transformer does in the app.
class _FakeFeed extends ChangeNotifier implements FlightDataView {
  FlightData _data = FlightData.empty;

  @override
  FlightData get data => _data;

  void push(FlightData data) {
    _data = data;
    notifyListeners();
  }
}

/// End-to-end wiring of the crash-safe journal into the recorder: a flight that
/// was interrupted must show up as a pending recovery, be restorable into the
/// log exactly once, and leave no journal behind.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory support;
  late FlightJournal journal;
  final recorder = FlightRecorder.instance;
  final start = DateTime.utc(2026, 12, 7, 8, 15);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    support = await Directory.systemTemp.createTemp('pb-recovery-');
    journal = FlightJournal(supportDirectory: () async => support);
    recorder.useJournalForTesting(journal);
    recorder.clearTracks();
  });

  tearDown(() async {
    recorder.clearTracks();
    recorder.useJournalForTesting(FlightJournal.instance);
    if (await support.exists()) await support.delete(recursive: true);
  });

  Future<FlightTrack> writeInterruptedFlight(int points) async {
    final track = FlightTrack(startTime: start);
    await journal.begin(track);
    for (var i = 0; i < points; i++) {
      final sample = FlightSample(
        time: start.add(Duration(seconds: i)),
        data: FlightData.empty,
      );
      track.add(sample);
      journal.append(sample);
    }
    await journal.flush();
    return track;
  }

  test('an interrupted flight is offered for recovery after a restart', () async {
    final track = await writeInterruptedFlight(12);

    // Fresh process: nothing in the log, the journal file is all that is left.
    await recorder.loadPersisted();
    final pending = await recorder.recoverInterrupted();

    expect(pending, hasLength(1));
    expect(pending.single.pointCount, 12);
    expect(pending.single.startTime, track.startTime);
    expect(pending.single.duration, const Duration(seconds: 11));
    expect(recorder.interruptedFlights, hasLength(1));
    expect(recorder.tracks, isEmpty);
  });

  test('restoring puts the flight in the log and clears the journal', () async {
    await writeInterruptedFlight(5);
    await recorder.loadPersisted();
    await recorder.recoverInterrupted();

    final restored = recorder.restoreInterrupted();

    expect(restored, 1);
    expect(recorder.tracks, hasLength(1));
    expect(recorder.tracks.single.hasSamples, isTrue);
    expect(recorder.tracks.single.pointCount, 5);
    expect(await journal.recoverable(), isEmpty);
    expect(recorder.interruptedFlights, isEmpty);
  });

  test('discarding drops the journal without touching the log', () async {
    await writeInterruptedFlight(5);
    await recorder.loadPersisted();
    await recorder.recoverInterrupted();

    await recorder.discardInterrupted();

    expect(recorder.tracks, isEmpty);
    expect(recorder.interruptedFlights, isEmpty);
    expect(await journal.recoverable(), isEmpty);
  });

  test('a flight already in the log is not offered twice', () async {
    final track = await writeInterruptedFlight(5);
    // The journal delete can lag behind a completed save; the same flight is
    // then both in the log and on disk.
    recorder.restoreInterrupted([
      InterruptedFlight(track: track, lastSampleTime: track.samples.last.time),
    ]);
    expect(recorder.tracks, hasLength(1));

    final pending = await recorder.recoverInterrupted();

    expect(pending, isEmpty);
    expect(recorder.tracks, hasLength(1));
    expect(await journal.recoverable(), isEmpty);
  });

  test('live recording reaches the journal before the device dies', () async {
    final state = FlightState.instance..setAutoDetect(false);
    final feed = _FakeFeed();
    recorder.bind(feed, flightState: state);
    state.start(at: start);
    addTearDown(() {
      if (state.isFlying) state.stop();
      state.setAutoDetect(true);
    });

    const points = 6;
    for (var i = 0; i < points; i++) {
      feed.push(
        FlightData(
          hasFix: true,
          gpsTimestamp: start.add(Duration(seconds: i)),
          latitude: 46.0 + i * 0.001,
          longitude: 7.0,
          altitude: 1200 + i * 10.0,
        ),
      );
      await Future<void>.delayed(Duration.zero);
    }

    // Let the journal file finish opening (it is created asynchronously right
    // after takeoff).
    await Future<void>.delayed(const Duration(milliseconds: 100));

    // What the app does when it is backgrounded / about to be killed.
    await recorder.flushToDisk();

    // Simulate the power cut: a brand-new journal over the same directory.
    final afterRestart = FlightJournal(supportDirectory: () async => support);
    final recovered = await afterRestart.recoverable();

    expect(recovered, hasLength(1));
    expect(recovered.single.pointCount, points);
  });
}
