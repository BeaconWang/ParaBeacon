import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/controls/vario_spectrum_gauges.dart';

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

/// Renders the gauge at its reference 320 x 340 size so pixel coordinates match
/// the design card's coordinate space.
Future<void> _pumpGauge(
  WidgetTester tester,
  Key boundaryKey,
  double value,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: RepaintBoundary(
            key: boundaryKey,
            child: VarioLinearGauge(verticalSpeed: value, width: 320),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('the digital window rides along with the scale cursor', (
    tester,
  ) async {
    const boundaryKey = ValueKey<String>('linear-follow');

    // At rest the window is centred on the zero line (y = 170), so its top-left
    // corner area sits around y = 132.
    await _pumpGauge(tester, boundaryKey, 0);
    expect((await _pixelAt(tester, boundaryKey, 30, 132)).a, greaterThan(0.5));

    // +4 m/s moves the window to the top of the scale, clamped to y 56.
    await _pumpGauge(tester, boundaryKey, 4);
    expect((await _pixelAt(tester, boundaryKey, 30, 18)).a, greaterThan(0.5));
    expect((await _pixelAt(tester, boundaryKey, 30, 132)).a, lessThan(0.5));

    // -4 m/s moves it to the bottom, clamped to y 284.
    await _pumpGauge(tester, boundaryKey, -4);
    expect((await _pixelAt(tester, boundaryKey, 30, 246)).a, greaterThan(0.5));
    expect((await _pixelAt(tester, boundaryKey, 30, 18)).a, lessThan(0.5));
  });

  testWidgets('the window stays inside the canvas at both scale ends', (
    tester,
  ) async {
    const boundaryKey = ValueKey<String>('linear-clamp');

    await _pumpGauge(tester, boundaryKey, 4);
    // Nothing is drawn above the clamped window top (y = 12).
    expect((await _pixelAt(tester, boundaryKey, 30, 6)).a, lessThan(0.5));

    await _pumpGauge(tester, boundaryKey, -4);
    // Nothing is drawn below the clamped window bottom (y = 328).
    expect((await _pixelAt(tester, boundaryKey, 30, 334)).a, lessThan(0.5));
  });
}
