import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/controls/vario_gauge.dart';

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

/// Renders the gauge with a 310 px readout bar, so the dial below it maps 1:1
/// onto the design card's 310 x 316 coordinate space.
Future<void> _pumpGauge(
  WidgetTester tester,
  Key boundaryKey, {
  required double value,
  bool hasData = true,
  double size = 310,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: RepaintBoundary(
            key: boundaryKey,
            child: VarioGauge(
              verticalSpeed: value,
              label: 'VARIO',
              hasData: hasData,
              size: size,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// Samples a point of the dial given in reference-card coordinates.
Future<Color> _dialPixel(
  WidgetTester tester,
  Key boundaryKey,
  double designX,
  double designY,
) {
  final origin = tester.getTopLeft(find.byType(VarioGauge));
  final dial = tester.getRect(
    find.descendant(
      of: find.byType(VarioGauge),
      matching: find.byType(CustomPaint),
    ),
  );
  final scale = dial.width / 162;
  return _pixelAt(
    tester,
    boundaryKey,
    (dial.left - origin.dx + (designX - 96) * scale).round(),
    (dial.top - origin.dy + (designY - 20) * scale).round(),
  );
}

void main() {
  testWidgets('the readout bar shows the live value and the 10 s average', (
    tester,
  ) async {
    const boundaryKey = ValueKey<String>('vario-hud');
    await _pumpGauge(tester, boundaryKey, value: 2.4);

    expect(find.text('VARIO'), findsOneWidget);
    expect(find.text('+2.4'), findsOneWidget);
    expect(find.textContaining('AVG 10s:'), findsOneWidget);
    expect(find.text('m/s'), findsOneWidget);
  });

  testWidgets('without data the readout bar dashes out', (tester) async {
    const boundaryKey = ValueKey<String>('vario-hud-nodata');
    await _pumpGauge(tester, boundaryKey, value: 2.4, hasData: false);

    expect(find.text('—'), findsOneWidget);
    expect(find.text('+2.4'), findsNothing);
  });

  testWidgets('the LED arc lights up from the zero point', (tester) async {
    const boundaryKey = ValueKey<String>('vario-led');

    // On the arc at 260°, i.e. (214.7, 48.7) on the card.
    await _pumpGauge(tester, boundaryKey, value: 0);
    final idle = await _dialPixel(tester, boundaryKey, 214.7, 48.7);
    expect(idle.r - idle.g, lessThan(0.25));

    await _pumpGauge(tester, boundaryKey, value: 7);
    final lit = await _dialPixel(tester, boundaryKey, 214.7, 48.7);
    expect(lit.r, greaterThan(0.8));
    expect(lit.r - lit.g, greaterThan(0.4));
  });

  testWidgets('each tick keeps the colour of its level', (tester) async {
    const boundaryKey = ValueKey<String>('vario-ticks');
    await _pumpGauge(tester, boundaryKey, value: 0);

    // +5 m/s tick, rose: 244.3° at radius 98 → (191.5, 69.7).
    final climb = await _dialPixel(tester, boundaryKey, 191.5, 69.7);
    expect(climb.r, greaterThan(0.75));
    expect(climb.r - climb.g, greaterThan(0.25));

    // -5 m/s tick, royal violet: 115.7° at radius 98 → (191.5, 246.3).
    final sink = await _dialPixel(tester, boundaryKey, 191.5, 246.3);
    expect(sink.b, greaterThan(0.9));
    expect(sink.r, lessThan(sink.b - 0.1));
  });

  testWidgets('the needle rests left and swings up for lift', (tester) async {
    const boundaryKey = ValueKey<String>('vario-needle');

    // At rest the blade lies along the chord, pointing left of the hub.
    await _pumpGauge(tester, boundaryKey, value: 0);
    final rest = await _dialPixel(tester, boundaryKey, 194, 160.5);
    expect(rest.g, greaterThan(0.6));
    expect(rest.r, lessThan(0.3));

    // +7 m/s swings it a quarter turn clockwise, straight up.
    await _pumpGauge(tester, boundaryKey, value: 7);
    final up = await _dialPixel(tester, boundaryKey, 231.5, 118);
    expect(up.r, greaterThan(0.8));
    expect(up.b, greaterThan(0.4));

    // -7 m/s swings it the other way, straight down.
    await _pumpGauge(tester, boundaryKey, value: -7);
    final down = await _dialPixel(tester, boundaryKey, 231.5, 198);
    expect(down.b, greaterThan(0.7));
    expect(down.r, greaterThan(0.6));
  });

  testWidgets('the hub takes the zone colour of the reading', (tester) async {
    const boundaryKey = ValueKey<String>('vario-hub');

    await _pumpGauge(tester, boundaryKey, value: 1);
    final lift = await _dialPixel(tester, boundaryKey, 234, 158);
    expect(lift.g, greaterThan(lift.r + 0.3));
    expect(lift.g, greaterThan(lift.b + 0.1));

    await _pumpGauge(tester, boundaryKey, value: -6);
    final sink = await _dialPixel(tester, boundaryKey, 234, 158);
    expect(sink.b, greaterThan(0.7));
    expect(sink.b, greaterThan(sink.g + 0.4));
  });
}
