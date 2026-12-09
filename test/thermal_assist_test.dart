import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/controls/thermal_assist.dart';

void main() {
  test('the colour ramp runs grey, green, yellow, red as the vario rises', () {
    const sink = Color.fromARGB(255, 128, 128, 128);
    expect(thermalColorFor(-2.0, 0), sink);
    expect(thermalColorFor(0.0, 0), sink);
    expect(thermalColorFor(1.0, 0), const Color.fromARGB(255, 0, 255, 0));
    expect(thermalColorFor(2.0, 0), const Color.fromARGB(255, 255, 255, 0));
    // 3 m/s sits between yellow and red.
    final strong = thermalColorFor(3.0, 0);
    expect(strong.r * 255, closeTo(255, 0.5));
    expect(strong.b * 255, closeTo(0, 0.5));
  });

  test('aged thermal marks fade instead of disappearing', () {
    final fresh = thermalColorFor(1.5, 0);
    final old = thermalColorFor(1.5, 1.0);
    expect(fresh.a, closeTo(1.0, 0.001));
    expect(old.a * 255, closeTo(55, 1));
  });

  test('path and bubbles use the prototype six-band ramp', () {
    expect(thermalPathColorFor(-1.0), const Color(0xFF1D4ED8));
    expect(thermalPathColorFor(-0.4), const Color(0xFF0EA5E9));
    expect(thermalPathColorFor(0.0), const Color(0xFF0EA5E9));
    expect(thermalPathColorFor(0.3), const Color(0xFF22C55E));
    expect(thermalPathColorFor(1.0), const Color(0xFF22C55E));
    expect(thermalPathColorFor(1.1), const Color(0xFFEAB308));
    expect(thermalPathColorFor(1.9), const Color(0xFFEAB308));
    expect(thermalPathColorFor(2.0), const Color(0xFFF97316));
    expect(thermalPathColorFor(2.99), const Color(0xFFF97316));
    expect(thermalPathColorFor(3.0), const Color(0xFFDC2626));
    expect(thermalPathColorFor(8.0), const Color(0xFFDC2626));
  });

  test('bubble radius follows the prototype curve in pixels', () {
    // radius = 2.6 + normLift * 5.6, normLift = (vario + 0.8) / 4.3.
    expect(thermalBubbleRadiusPx(4.2), closeTo(8.2, 0.001));
    expect(thermalBubbleRadiusPx(-4.0), closeTo(2.6, 0.001));
    expect(thermalBubbleRadiusPx(0.0), closeTo(2.6 + 0.8 / 4.3 * 5.6, 0.001));
    // Age never changes the size - only the opacity does.
    expect(thermalBubbleRadiusPx(1.0), closeTo(2.6 + 1.8 / 4.3 * 5.6, 0.001));
  });

  test('a bubble grows from nothing to its own size and then freezes', () {
    final target = thermalBubbleRadiusPx(1.0);
    // Zero at birth, then a straight ramp.
    expect(thermalBubbleGrowthRadiusPx(target, 0), 0.0);
    expect(thermalBubbleGrowthRadiusPx(target, 0.1), closeTo(0.82, 1e-9));
    // Weaker climbs reach their smaller size sooner than the one-second span.
    final weak = thermalBubbleRadiusPx(-2.0);
    final weakFullAt = weak / kBubbleGrowRadiusPxPerSecond;
    expect(weakFullAt, lessThan(kBubbleGrowSpan.inSeconds));
    expect(thermalBubbleGrowthRadiusPx(weak, weakFullAt), closeTo(weak, 1e-9));
    // Past the grow-in window the diameter never changes again.
    for (final age in [1.0, 2.0, 60.0, 7200.0]) {
      expect(thermalBubbleGrowthRadiusPx(target, age), target);
    }
    // A sample timestamped slightly in the future is already at full size.
    expect(thermalBubbleGrowthRadiusPx(target, -0.5), target);
  });

  test('the strongest climb fills the largest diameter within one second', () {
    // 7 m/s is past where the radius ramp saturates, so it is the worst case.
    final strongest = thermalBubbleRadiusPx(kBubbleGrowPeakVarioMps);
    expect(strongest, closeTo(kBubbleMaxRadiusPx, 1e-9));
    expect(kBubbleMaxRadiusPx, closeTo(8.2, 1e-9));
    // Still short of the maximum just before the window closes...
    expect(
      thermalBubbleGrowthRadiusPx(strongest, 0.99),
      lessThan(kBubbleMaxRadiusPx),
    );
    // ...and fully grown exactly at its end, then unchanged for ever.
    expect(
      thermalBubbleGrowthRadiusPx(
        strongest,
        kBubbleGrowSpan.inSeconds.toDouble(),
      ),
      closeTo(kBubbleMaxRadiusPx, 1e-9),
    );
    expect(thermalBubbleGrowthRadiusPx(strongest, 30), kBubbleMaxRadiusPx);
  });

  test('bubbles fade to a 20% floor and stay there', () {
    // The trail and the path both fade out over the last minute.
    expect(kBubbleFadeSpan, const Duration(seconds: 60));
    expect(thermalBubbleOpacity(-1), 1.0);
    expect(thermalBubbleOpacity(0), 1.0);
    final half = kBubbleFadeSpan.inSeconds / 2;
    expect(thermalBubbleOpacity(half.toDouble()), closeTo(0.6, 0.001));
    expect(thermalBubbleOpacity(30), closeTo(0.6, 0.001));
    expect(
      thermalBubbleOpacity(kBubbleFadeSpan.inSeconds.toDouble()),
      closeTo(kBubbleFloorOpacity, 0.0001),
    );
    // Hours later the oldest bubbles are still visible at the floor.
    expect(thermalBubbleOpacity(7200), kBubbleFloorOpacity);
    expect(kBubbleFloorOpacity, 0.2);
  });
}
