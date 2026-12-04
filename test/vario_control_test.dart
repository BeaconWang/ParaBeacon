import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/controls/control_settings.dart';
import 'package:parabeacon/controls/vario_control.dart';

/// Reference-card ink box and gutter, kept in sync with `_VarioBarPainter`.
const double _inkLeft = 40;
const double _inkRight = 236;
const double _inkTop = 14;
const double _inkBottom = 326;
const double _inkLeftNoScale = 62;
const double _inkRightNoReadout = 158;
const double _gutter = 8;

/// Maps a point of the reference card onto the rendered tile.
({int x, int y}) _cardPoint(
  double designX,
  double designY, {
  double width = 260,
  double height = 340,
  bool showReadout = true,
  bool showScale = true,
}) {
  final left = (showScale ? _inkLeft : _inkLeftNoScale) - _gutter;
  final right = (showReadout ? _inkRight : _inkRightNoReadout) + _gutter;
  return (
    x: ((designX - left) * width / (right - left)).round(),
    y: ((designY - (_inkTop - _gutter)) * height /
            ((_inkBottom + _gutter) - (_inkTop - _gutter)))
        .round(),
  );
}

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

Future<Color> _cardPixel(
  WidgetTester tester,
  Key boundaryKey,
  double designX,
  double designY, {
  double width = 260,
  double height = 340,
  bool showReadout = true,
  bool showScale = true,
}) {
  final point = _cardPoint(
    designX,
    designY,
    width: width,
    height: height,
    showReadout: showReadout,
    showScale: showScale,
  );
  return _pixelAt(tester, boundaryKey, point.x, point.y);
}

Future<void> _pumpVario(
  WidgetTester tester,
  Key boundaryKey, {
  required double value,
  bool liquidGlass = false,
  bool showReadout = true,
  bool showScale = true,
  double maxScale = 7,
  double width = 260,
  double height = 340,
  Duration settle = const Duration(milliseconds: 600),
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: RepaintBoundary(
            key: boundaryKey,
            child: SizedBox(
              width: width,
              height: height,
              child: VarioControl(
                verticalSpeed: value,
                maxScale: maxScale,
                liquidGlass: liquidGlass,
                showReadout: showReadout,
                showScale: showScale,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump(settle);
}

void main() {
  test('glass/liquid styling is a default-off Vario toggle', () {
    expect(defaultSettingsFor('vario')['liquidGlass'], isFalse);
    final setting = settingsSchemaFor(
      'vario',
    ).singleWhere((setting) => setting.key == 'liquidGlass');
    expect(setting.kind, SettingKind.toggle);
    expect(setting.defaultValue, isFalse);
  });

  test('the reference scale tops out at 7 m/s', () {
    expect(defaultSettingsFor('vario')['maxScale'], 7.0);
  });

  test('the badge and the scale can be switched off, and default to on', () {
    final settings = defaultSettingsFor('vario');
    expect(settings['showReadout'], isTrue);
    expect(settings['showVarioScale'], isTrue);

    final schema = settingsSchemaFor('vario');
    expect(
      schema.singleWhere((setting) => setting.key == 'showReadout').kind,
      SettingKind.toggle,
    );
    expect(
      schema.singleWhere((setting) => setting.key == 'showVarioScale').kind,
      SettingKind.toggle,
    );
  });

  testWidgets('stretches the ink box across the whole control area', (
    tester,
  ) async {
    const boundaryKey = ValueKey<String>('vario-fill');

    // Twice as wide as the reference card: the badge right edge sits on the
    // tile edge, and the column is centred in the stretched width.
    await _pumpVario(tester, boundaryKey, value: 0, width: 520, height: 340);
    final badgeEdge = await _cardPixel(
      tester,
      boundaryKey,
      230,
      170,
      width: 520,
    );
    expect(badgeEdge.a, greaterThan(0.5));
    final column = await _cardPixel(tester, boundaryKey, 110, 100, width: 520);
    expect(column.a, greaterThan(0.5));

    // A taller tile stretches vertically, so the column reaches far below the
    // reference card.
    await _pumpVario(tester, boundaryKey, value: 0, width: 260, height: 600);
    final lowerColumn = await _cardPixel(
      tester,
      boundaryKey,
      110,
      300,
      height: 600,
    );
    expect(lowerColumn.a, greaterThan(0.5));
  });

  testWidgets('keeps the badge clear of the control edge', (tester) async {
    const boundaryKey = ValueKey<String>('vario-badge-edge');
    await _pumpVario(tester, boundaryKey, value: 0);

    // The badge face stops short of the right edge, so the last column of the
    // tile is empty while the badge interior is painted.
    final insideBadge = await _pixelAt(tester, boundaryKey, 240, 152);
    expect(insideBadge.a, greaterThan(0.5));
    final lastColumn = await _pixelAt(tester, boundaryKey, 259, 152);
    expect(lastColumn.a, lessThan(0.5));
  });

  testWidgets('hides the reading badge on request', (tester) async {
    const boundaryKey = ValueKey<String>('vario-badge');
    // The bottom edge of the badge is stroked in the state colour (green at
    // rest); without the badge that pixel falls on the grey column track.
    await _pumpVario(tester, boundaryKey, value: 0);
    final badgeEdge = await _cardPixel(tester, boundaryKey, 202, 193);
    expect(badgeEdge.r, lessThan(0.3));
    expect(badgeEdge.g, greaterThan(0.5));

    await _pumpVario(tester, boundaryKey, value: 0, showReadout: false);
    final withoutBadge = await _cardPixel(
      tester,
      boundaryKey,
      202,
      193,
      showReadout: false,
    );
    expect(withoutBadge.r, greaterThan(0.5));
  });

  testWidgets('hides the y scale on request', (tester) async {
    const boundaryKey = ValueKey<String>('vario-scale');
    // The +5 m/s tick line crosses the column at y ≈ 65.7 on the card.
    await _pumpVario(tester, boundaryKey, value: 0);
    final withScale = await _cardPixel(tester, boundaryKey, 110, 65);

    await _pumpVario(tester, boundaryKey, value: 0, showScale: false);
    final withoutScale = await _cardPixel(
      tester,
      boundaryKey,
      110,
      65,
      showScale: false,
    );
    expect(withScale.r, greaterThan(withoutScale.r));
  });

  group('varioColorFor', () {
    test('uses the requested colors at each speed key point', () {
      expect(varioColorFor(-10), const Color(0xFF02060D));
      expect(varioColorFor(-7), const Color(0xFF2979FF));
      expect(varioColorFor(-3), const Color(0xFF00B0FF));
      expect(varioColorFor(0), const Color(0xFFFFFFFF));
      expect(varioColorFor(3), const Color(0xFF00E676));
      expect(varioColorFor(7), const Color(0xFFFF3D00));
      expect(varioColorFor(10), const Color(0xFF2B0000));
    });

    test('interpolates between adjacent stops and clamps extremes', () {
      final midpoint = varioColorFor(-8.5);
      expect(midpoint, isNot(const Color(0xFF02060D)));
      expect(midpoint, isNot(const Color(0xFF2979FF)));
      expect(varioColorFor(-100), varioColorFor(-10));
      expect(varioColorFor(100), varioColorFor(10));
    });

    test('falls back to the zero colour for NaN', () {
      expect(varioColorFor(double.nan), const Color(0xFFFFFFFF));
    });
  });

  testWidgets('lift fills the column upward with the climb ramp', (
    tester,
  ) async {
    const boundaryKey = ValueKey<String>('vario-climb');
    await _pumpVario(tester, boundaryKey, value: 7);

    // Near the top of the column the ramp is magenta, near the zero line it is
    // the base green.
    final top = await _cardPixel(tester, boundaryKey, 110, 40);
    final bottom = await _cardPixel(tester, boundaryKey, 110, 160);
    expect(top.r, greaterThan(0.85));
    expect(top.g, lessThan(0.45));
    expect(bottom.g, greaterThan(0.6));
    expect(bottom.r, lessThan(0.4));

    // Nothing is painted above the column top or below the zero line.
    final aboveTop = await _cardPixel(tester, boundaryKey, 110, 16);
    expect(aboveTop, isNot(top));
    final belowZero = await _cardPixel(tester, boundaryKey, 110, 200);
    expect(belowZero.g, greaterThan(0.6));
    expect(belowZero.r, greaterThan(0.5));
  });

  testWidgets('sink fills the column downward with the sink ramp', (
    tester,
  ) async {
    const boundaryKey = ValueKey<String>('vario-sink');
    await _pumpVario(tester, boundaryKey, value: -7);

    final midSink = await _cardPixel(tester, boundaryKey, 110, 243);
    expect(midSink.b, greaterThan(0.8));
    expect(midSink.r, lessThan(0.65));

    // The half above the zero line keeps the inactive track only.
    final aboveZero = await _cardPixel(tester, boundaryKey, 110, 100);
    expect(aboveZero.r, greaterThan(0.6));
    expect(aboveZero.g, greaterThan(0.6));
  });

  testWidgets('draws the golden zero baseline across the column', (
    tester,
  ) async {
    const boundaryKey = ValueKey<String>('vario-zero');
    await _pumpVario(tester, boundaryKey, value: 3);

    final baseline = await _cardPixel(tester, boundaryKey, 110, 170);
    expect(baseline.r, lessThan(0.3));
    expect(baseline.g, lessThan(0.3));
    expect(baseline.b, lessThan(0.4));
  });

  testWidgets('peak hold float stays at the largest reading seen', (
    tester,
  ) async {
    const boundaryKey = ValueKey<String>('vario-peak');
    await _pumpVario(tester, boundaryKey, value: 6);
    final peakFloat = await _cardPixel(tester, boundaryKey, 110, 43);
    expect(peakFloat.r, greaterThan(0.8));
    expect(peakFloat.g, lessThan(0.45));

    // The reading drops back to +1 m/s, the float must not follow it.
    await _pumpVario(tester, boundaryKey, value: 1);
    final stillAtPeak = await _cardPixel(tester, boundaryKey, 110, 43);
    expect(stillAtPeak.r, greaterThan(0.8));
    expect(stillAtPeak.g, lessThan(0.45));
  });

  testWidgets('glass mode paints a translucent bottle housing', (
    tester,
  ) async {
    const boundaryKey = ValueKey<String>('vario-glass-mode');
    await _pumpVario(tester, boundaryKey, value: 4);
    final standardBackground = await _cardPixel(tester, boundaryKey, 70, 100);

    await _pumpVario(tester, boundaryKey, value: 4, liquidGlass: true);
    final glassBackground = await _cardPixel(tester, boundaryKey, 70, 100);
    expect(glassBackground, isNot(standardBackground));
  });

  testWidgets('glass mode keeps the column and adds the bottle sheen', (
    tester,
  ) async {
    const boundaryKey = ValueKey<String>('vario-glass-column');
    await _pumpVario(tester, boundaryKey, value: 4);
    final standardWell = await _cardPixel(tester, boundaryKey, 87, 300);

    await _pumpVario(tester, boundaryKey, value: 4, liquidGlass: true);
    final glassWell = await _cardPixel(tester, boundaryKey, 87, 300);
    expect(glassWell, isNot(standardWell));

    // The climb ramp is still painted in the glass variant: +4 m/s spans
    // y 86.6 … 170, so y = 120 sits inside the amber part of the ramp.
    final glassClimb = await _cardPixel(tester, boundaryKey, 110, 120);
    expect(glassClimb.r, greaterThan(0.85));
    expect(glassClimb.b, lessThan(0.35));
  });
}
