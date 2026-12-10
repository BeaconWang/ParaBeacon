import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/controls/vertical_graph_control.dart';
import 'package:parabeacon/data/flight_data.dart';
import 'package:parabeacon/data/flight_recorder.dart';
import 'package:parabeacon/data/flight_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/flight_data_harness.dart';

const Size _graphSize = Size(320, 160);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlightRecorder.instance.clearTracks();
  });

  testWidgets('paints only the visible interval of a long track', (
    tester,
  ) async {
    FlightRecorder.instance.importTracks([
      _track(sampleCount: 1000, spacing: const Duration(seconds: 1)),
    ]);
    await _pumpGraph(tester, intervalSeconds: 60);

    // 60 s at 1 Hz plus one lead-in sample; the other ~940 samples of the
    // flight must not be painted (and not copied into the graph).
    expect(_paintedCircleCenters(tester), hasLength(62));
    await _discardSavedTracks();
  });

  testWidgets('caps very long windows while keeping the newest sample', (
    tester,
  ) async {
    FlightRecorder.instance.importTracks([
      _track(sampleCount: 20000, spacing: const Duration(seconds: 1)),
    ]);
    await _pumpGraph(tester, intervalSeconds: 3600);

    final circles = _paintedCircleCenters(tester);
    // 900 evenly thinned points ending on the newest sample, not all ~3600
    // visible samples and certainly not the whole 20 000-sample track.
    expect(circles, hasLength(900));
    expect(circles.last.dx, moreOrLessEquals(_graphSize.width - 10));
    await _discardSavedTracks();
  });

  testWidgets('does not rebuild on flight-data ticks', (tester) async {
    FlightRecorder.instance.importTracks([
      _track(sampleCount: 120, spacing: const Duration(seconds: 1)),
    ]);
    final harness = await _pumpGraph(tester, intervalSeconds: 60);

    final painter = _customPaint(tester).painter;
    harness.transformer.notifyListeners();
    await tester.pump();

    // The graph listens to the recorder, not to the 10-50 Hz sensor feed.
    expect(identical(_customPaint(tester).painter, painter), isTrue);
    await _discardSavedTracks();
  });
}

/// Pumps a [VerticalGraphControl] sized like a dashboard tile and returns the
/// harness so a test can tick the flight-data transformer.
Future<FlightDataHarness> _pumpGraph(
  WidgetTester tester, {
  required double intervalSeconds,
}) async {
  final harness = FlightDataHarness(
    FlightData(altitude: 1000, timestamp: DateTime.utc(2026, 1, 1, 12)),
  );
  addTearDown(harness.dispose);
  await tester.pumpWidget(
    harness.wrap(
      SizedBox(
        width: _graphSize.width,
        height: _graphSize.height,
        child: VerticalGraphControl(intervalSeconds: intervalSeconds),
      ),
    ),
  );
  return harness;
}

CustomPaint _customPaint(WidgetTester tester) {
  return tester.widget<CustomPaint>(
    find.descendant(
      of: find.byType(VerticalGraphControl),
      matching: find.byType(CustomPaint),
    ),
  );
}

/// Paints the graph into a recording canvas to read back the sample dots.
List<Offset> _paintedCircleCenters(WidgetTester tester) {
  final canvas = TestRecordingCanvas();
  _customPaint(tester).painter!.paint(canvas, _graphSize);
  return [
    for (final call in canvas.invocations)
      if (call.invocation.memberName == #drawCircle)
        call.invocation.positionalArguments.first as Offset,
  ];
}

/// Route saves through the mocked preferences instead of leaving the recorder's
/// debounced write pending at the end of the test.
Future<void> _discardSavedTracks() {
  return FlightStore.instance.flush(const <FlightTrack>[]);
}

FlightTrack _track({required int sampleCount, required Duration spacing}) {
  final start = DateTime.utc(2026, 1, 1, 9);
  final track = FlightTrack(startTime: start);
  for (var i = 0; i < sampleCount; i++) {
    track.add(
      FlightSample(
        time: start.add(spacing * i),
        data: FlightData(altitude: 1000 + (i % 50), verticalSpeed: 1.5),
      ),
    );
  }
  track.endTime = start.add(spacing * (sampleCount - 1));
  return track;
}
