import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/controls/replay_gaps.dart';

void main() {
  test('maps a target offset to the closest sample', () {
    final offsets = [for (var i = 0; i < 10; i++) i * 1000.0];

    expect(nearestSampleIndexByOffset(offsets, -5), 0);
    expect(nearestSampleIndexByOffset(offsets, 0), 0);
    expect(nearestSampleIndexByOffset(offsets, 1400), 1);
    expect(nearestSampleIndexByOffset(offsets, 1600), 2);
    // Exactly between two samples: keep the earlier one.
    expect(nearestSampleIndexByOffset(offsets, 4500), 4);
    expect(nearestSampleIndexByOffset(offsets, 9000), 9);
    expect(nearestSampleIndexByOffset(offsets, 99000), 9);
  });

  test('returns the first sample for an empty flight', () {
    expect(nearestSampleIndexByOffset(const [], 500), 0);
  });

  test('finds the closest sample of a long flight', () {
    final offsets = [for (var i = 0; i < 50000; i++) i * 250.0];
    const index = 12345;

    expect(nearestSampleIndexByOffset(offsets, index * 250.0 + 124), index);
    expect(nearestSampleIndexByOffset(offsets, index * 250.0 + 126), index + 1);
  });
}
