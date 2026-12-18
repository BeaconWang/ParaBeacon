import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/data/flight_data.dart';
import 'package:parabeacon/data/flight_derived_stats.dart';
import 'package:parabeacon/data/flight_recorder.dart';

void main() {
  test('reuses the computed stats for an unchanged track', () {
    final track = _track(300);

    final first = FlightDerivedStats.compute(track);
    final second = FlightDerivedStats.compute(track);

    expect(identical(first, second), isTrue);
    expect(second.trackDistanceM, greaterThan(0));
  });

  test('recomputes after a sample is appended', () {
    final track = _track(300);
    final first = FlightDerivedStats.compute(track);

    track.add(
      FlightSample(
        time: track.samples.last.time.add(const Duration(seconds: 10)),
        data: FlightData(
          altitude: 1400,
          latitude: 46.51,
          longitude: 6.61,
          hasFix: true,
        ),
      ),
    );
    final second = FlightDerivedStats.compute(track);

    expect(identical(first, second), isFalse);
    expect(second.trackDistanceM, greaterThan(first.trackDistanceM));
  });

  test('recomputes when the outlier options change', () {
    final track = _track(300);

    final unfiltered = FlightDerivedStats.compute(track);
    final filtered = FlightDerivedStats.compute(
      track,
      filterVarioOutliers: true,
      madMultiplier: 6,
    );

    expect(identical(unfiltered, filtered), isFalse);
  });

  test('caches each track object separately', () {
    final a = _track(250);
    final b = _track(250);

    expect(
      identical(FlightDerivedStats.compute(a), FlightDerivedStats.compute(b)),
      isFalse,
    );
  });

  test('derives the altitude metrics from GPS when asked to', () {
    final track = _driftedBaroTrack();

    final baro = FlightDerivedStats.compute(track);
    final gps = FlightDerivedStats.compute(track, useGpsAltitude: true);

    // The GPS fixes drift away from the pressure sensor, so the altitude
    // metrics must differ between the two sources.
    expect(gps.elevationDropM, isNot(baro.elevationDropM));
    expect(gps.maxAltGainM, isNot(baro.maxAltGainM));
  });

  test('never serves the other altitude source from the cache', () {
    final track = _driftedBaroTrack();

    final baro = FlightDerivedStats.compute(track);
    final gps = FlightDerivedStats.compute(track, useGpsAltitude: true);
    expect(identical(baro, gps), isFalse);

    // Switching back must not hand out the GPS numbers still in the cache.
    final baroAgain = FlightDerivedStats.compute(track);
    expect(baroAgain.elevationDropM, baro.elevationDropM);
    expect(baroAgain.elevationDropM, isNot(gps.elevationDropM));
  });
}

/// Pressure altitude repeats a five-sample ramp while the GPS altitude drifts
/// 0.5 m per sample, so every altitude metric depends on the chosen source.
FlightTrack _driftedBaroTrack() {
  final start = DateTime.utc(2026, 6, 1, 9);
  final track = FlightTrack(startTime: start);
  for (var i = 0; i < 40; i++) {
    final baro = 1000.0 + 10 * (i % 5);
    track.add(
      FlightSample(
        time: start.add(Duration(seconds: i * 10)),
        data: FlightData(
          altitude: baro,
          baroAltitude: baro,
          gpsAltitude: 1200 + 10 * (i % 5) + i * 0.5,
          latitude: 46.5 + i * 0.0002,
          longitude: 6.6,
          hasFix: true,
        ),
      ),
    );
  }
  track.endTime = track.samples.last.time;
  return track;
}

FlightTrack _track(int samples) {
  final start = DateTime.utc(2026, 6, 1, 9);
  final track = FlightTrack(startTime: start);
  for (var i = 0; i < samples; i++) {
    track.add(
      FlightSample(
        time: start.add(Duration(seconds: i * 10)),
        data: FlightData(
          altitude: 1200 + 40 * (i % 30),
          verticalSpeed: (i % 10 - 5) / 2,
          groundSpeed: 32,
          latitude: 46.5 + i * 0.0002,
          longitude: 6.6 + i * 0.0001,
          hasFix: true,
        ),
      ),
    );
  }
  track.endTime = track.samples.last.time;
  return track;
}
