import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/controls/track_3d_painter.dart';
import 'package:parabeacon/data/flight_data.dart';
import 'package:parabeacon/data/flight_recorder.dart';

const Size _size = Size(400, 300);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('caps the track segments submitted for a very long flight', () {
    final lines = _paintedLines(_samples(20000));

    // Uncapped this would be ~20 000 draw calls; the painter thins the
    // polyline to its segment budget (plus grid and drop-lines).
    expect(lines, greaterThan(2000));
    expect(lines, lessThan(3000));
  });

  test('draws every segment of a short flight', () {
    final lines = _paintedLines(_samples(10));

    // 9 track segments, plus the fixed grid and ground drop-lines.
    expect(lines, greaterThanOrEqualTo(9));
    expect(lines, lessThan(100));
  });

  test('keeps the missing-data markers when thinning', () {
    final samples = _samples(20000);
    final painter = _painter(samples, gapAfterIndices: {10000});
    final canvas = TestRecordingCanvas();
    painter.paint(canvas, _size);
    final circles = canvas.invocations
        .where((call) => call.invocation.memberName == #drawCircle)
        .length;

    // Start, end, the two cursor rings and both sides of the gap.
    expect(circles, 6);
  });
}

int _paintedLines(List<FlightSample> samples) {
  final canvas = TestRecordingCanvas();
  _painter(samples).paint(canvas, _size);
  return canvas.invocations
      .where((call) => call.invocation.memberName == #drawLine)
      .length;
}

Track3DPainter _painter(
  List<FlightSample> samples, {
  Set<int> gapAfterIndices = const <int>{},
}) {
  return Track3DPainter(
    samples: samples,
    yaw: 0.4,
    pitch: 0.5,
    zScale: 1.6,
    zoom: 1,
    panOffset: Offset.zero,
    cursorIndex: 0,
    geometryCache: Track3DGeometryCache(samples),
    gridColor: const Color(0x33000000),
    background: Colors.white,
    gapAfterIndices: gapAfterIndices,
  );
}

List<FlightSample> _samples(int count) {
  final start = DateTime.utc(2026, 7, 1, 9);
  return [
    for (var i = 0; i < count; i++)
      FlightSample(
        time: start.add(Duration(seconds: i)),
        data: FlightData(
          altitude: 1200 + 80 * math.sin(i / 60),
          verticalSpeed: math.sin(i / 20),
          latitude: 46.5 + i * 0.00002,
          longitude: 6.6 + i * 0.00003,
          hasFix: true,
        ),
      ),
  ];
}
