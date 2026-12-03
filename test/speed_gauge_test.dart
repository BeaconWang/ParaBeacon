import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/controls/speed_gauge.dart';

Future<Color> _pixelAt(
  WidgetTester tester,
  Key boundaryKey,
  int x,
  int y,
) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(boundaryKey),
  );
  final color = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    final pixel = (y * image.width + x) * 4;
    final color = Color.fromARGB(
      bytes.getUint8(pixel + 3),
      bytes.getUint8(pixel),
      bytes.getUint8(pixel + 1),
      bytes.getUint8(pixel + 2),
    );
    image.dispose();
    return color;
  });
  return color!;
}

/// Renders the dial at its reference 280 x 280 size so pixel coordinates match
/// the design card's coordinate space.
Future<void> _pumpGauge(
  WidgetTester tester,
  Key boundaryKey, {
  required double speed,
  bool hasData = true,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: RepaintBoundary(
            key: boundaryKey,
            child: SpeedGauge(groundSpeed: speed, hasData: hasData, size: 280),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('the hub takes the zone colour of the reading', (tester) async {
    const boundaryKey = ValueKey<String>('speed-hub');

    await _pumpGauge(tester, boundaryKey, speed: 10);
    final cyan = await _pixelAt(tester, boundaryKey, 140, 140);
    expect(cyan.b, greaterThan(0.7));
    expect(cyan.r, lessThan(0.4));

    await _pumpGauge(tester, boundaryKey, speed: 42);
    final green = await _pixelAt(tester, boundaryKey, 140, 140);
    expect(green.g, greaterThan(0.6));
    expect(green.r, lessThan(0.3));

    await _pumpGauge(tester, boundaryKey, speed: 70);
    final amber = await _pixelAt(tester, boundaryKey, 140, 140);
    expect(amber.r, greaterThan(0.85));
    expect(amber.b, lessThan(0.2));

    await _pumpGauge(tester, boundaryKey, speed: 100);
    final red = await _pixelAt(tester, boundaryKey, 140, 140);
    expect(red.r, greaterThan(0.85));
    expect(red.g, lessThan(0.35));
  });

  testWidgets('the progress arc only covers the travelled part of the scale', (
    tester,
  ) async {
    const boundaryKey = ValueKey<String>('speed-arc');

    // The left end of the 270° track sits at (40, 140); at rest it is the faint
    // translucent track, at full speed the saturated cyan end of the spectrum.
    await _pumpGauge(tester, boundaryKey, speed: 0);
    final atRest = await _pixelAt(tester, boundaryKey, 40, 140);
    expect(atRest.r, greaterThan(0.6));

    await _pumpGauge(tester, boundaryKey, speed: 100);
    final atFull = await _pixelAt(tester, boundaryKey, 40, 140);
    expect(atFull.b, greaterThan(0.6));
    expect(atFull.r, lessThan(0.35));
  });

  testWidgets('the LCD frame follows the reading colour', (tester) async {
    const boundaryKey = ValueKey<String>('speed-lcd');

    await _pumpGauge(tester, boundaryKey, speed: 42);
    // Left border of the readout window, x = 86.
    final frame = await _pixelAt(tester, boundaryKey, 86, 220);
    expect(frame.g, greaterThan(frame.r + 0.15));
  });

  testWidgets('without a fix the dial rests at zero', (tester) async {
    const boundaryKey = ValueKey<String>('speed-nofix');

    await _pumpGauge(tester, boundaryKey, speed: 96, hasData: false);
    final hub = await _pixelAt(tester, boundaryKey, 140, 140);
    expect(hub.b, greaterThan(0.7));
    expect(hub.r, lessThan(0.4));

    final track = await _pixelAt(tester, boundaryKey, 40, 140);
    expect(track.r, greaterThan(0.6));
  });
}
