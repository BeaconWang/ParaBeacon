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

  test(
    'the final radius runs linearly from the minimum to twice the prototype',
    () {
      // Twice the prototype's 8.2 px maximum.
      expect(kBubbleMaxRadiusPx, closeTo(16.4, 1e-9));
      expect(kBubblePrototypeMaxRadiusPx, closeTo(8.2, 1e-9));
      // Minimum at zero (and below), maximum at the 7 m/s peak.
      expect(thermalBubbleRadiusPx(0.0), closeTo(kBubbleMinRadiusPx, 1e-9));
      expect(thermalBubbleRadiusPx(-4.0), closeTo(kBubbleMinRadiusPx, 1e-9));
      expect(
        thermalBubbleRadiusPx(kBubbleGrowPeakVarioMps),
        closeTo(kBubbleMaxRadiusPx, 1e-9),
      );
      expect(thermalBubbleRadiusPx(8.0), closeTo(kBubbleMaxRadiusPx, 1e-9));
      // Straight line in between: half the climb gives half the span.
      expect(
        thermalBubbleRadiusPx(kBubbleGrowPeakVarioMps / 2),
        closeTo((kBubbleMinRadiusPx + kBubbleMaxRadiusPx) / 2, 1e-9),
      );
      expect(
        thermalBubbleRadiusPx(1.4),
        closeTo(kBubbleMinRadiusPx + 0.2 * 13.8, 1e-9),
      );
    },
  );

  test('a growing bubble fades in from 0 to full opacity', () {
    // The grow-in progress multiplies the age fade, so a bubble is fully
    // transparent at birth and fully opaque the moment it is grown.
    expect(thermalBubbleGrowFraction(kBubbleMaxRadiusPx, 0), 0.0);
    expect(
      thermalBubbleGrowFraction(kBubbleMaxRadiusPx, 1.0),
      closeTo(0.5, 1e-9),
    );
    expect(
      thermalBubbleGrowFraction(kBubbleMaxRadiusPx, kDefaultBubbleGrowSeconds),
      1.0,
    );
    // Small bubbles reach full opacity sooner, alongside their own diameter.
    final weak = thermalBubbleRadiusPx(-2.0);
    final weakFullAt = weak / (kBubbleMaxRadiusPx / kDefaultBubbleGrowSeconds);
    expect(thermalBubbleGrowFraction(weak, weakFullAt), 1.0);
    expect(thermalBubbleGrowFraction(weak, weakFullAt / 2), closeTo(0.5, 1e-9));
    // Old, fully grown bubbles keep their plain age fade.
    for (final age in [2.0, 60.0, 7200.0]) {
      expect(thermalBubbleGrowFraction(kBubbleMaxRadiusPx, age), 1.0);
    }
    // The animation being off (or a future timestamp) means fully opaque.
    expect(
      thermalBubbleGrowFraction(kBubbleMaxRadiusPx, 0, durationSeconds: 0),
      1.0,
    );
    expect(thermalBubbleGrowFraction(kBubbleMaxRadiusPx, -0.5), 1.0);
    // Combined with the age fade, a new bubble ramps from nothing to 100 %.
    final ramp = [
      for (final age in [0.0, 0.5, 1.0, 1.5, 2.0])
        thermalBubbleOpacity(age) *
            thermalBubbleGrowFraction(kBubbleMaxRadiusPx, age),
    ];
    expect(ramp.first, 0.0);
    expect(ramp.last, greaterThan(0.95));
    for (var i = 1; i < ramp.length; i++) {
      expect(ramp[i], greaterThan(ramp[i - 1]));
    }
  });

  test('the grow-in duration defaults to two seconds', () {
    expect(kDefaultBubbleGrowSeconds, 2.0);
    expect(kMaxBubbleGrowSeconds, 5.0);
    // The default parameter is what the map uses when the pilot changes
    // nothing.
    expect(
      thermalBubbleGrowthRadiusPx(kBubbleMaxRadiusPx, 1.0),
      closeTo(kBubbleMaxRadiusPx / 2, 1e-9),
    );
  });

  test('a bubble grows from nothing to its own size and then freezes', () {
    final target = thermalBubbleRadiusPx(1.0);
    // Zero at birth, then a straight ramp over the default two seconds.
    expect(thermalBubbleGrowthRadiusPx(target, 0), 0.0);
    expect(thermalBubbleGrowthRadiusPx(target, 0.1), closeTo(0.82, 1e-9));
    // Weaker climbs reach their smaller size sooner than the full duration.
    final weak = thermalBubbleRadiusPx(-2.0);
    final weakFullAt = weak / (kBubbleMaxRadiusPx / kDefaultBubbleGrowSeconds);
    expect(weakFullAt, lessThan(kDefaultBubbleGrowSeconds));
    expect(thermalBubbleGrowthRadiusPx(weak, weakFullAt), closeTo(weak, 1e-9));
    // Past the grow-in window the diameter never changes again.
    for (final age in [2.0, 5.0, 60.0, 7200.0]) {
      expect(thermalBubbleGrowthRadiusPx(target, age), target);
    }
    // A sample timestamped slightly in the future is already at full size.
    expect(thermalBubbleGrowthRadiusPx(target, -0.5), target);
  });

  test(
    'the strongest climb fills the largest diameter within the duration',
    () {
      // 7 m/s is past where the radius ramp saturates, so it is the worst case.
      final strongest = thermalBubbleRadiusPx(kBubbleGrowPeakVarioMps);
      expect(strongest, closeTo(kBubbleMaxRadiusPx, 1e-9));
      expect(
        kBubbleMaxRadiusPx,
        closeTo(2 * kBubblePrototypeMaxRadiusPx, 1e-9),
      );
      for (final duration in [0.5, 1.0, kDefaultBubbleGrowSeconds, 5.0]) {
        // Still short of the maximum just before the window closes...
        expect(
          thermalBubbleGrowthRadiusPx(
            strongest,
            duration - 0.01,
            durationSeconds: duration,
          ),
          lessThan(kBubbleMaxRadiusPx),
        );
        // ...and fully grown exactly at its end, then unchanged for ever.
        expect(
          thermalBubbleGrowthRadiusPx(
            strongest,
            duration,
            durationSeconds: duration,
          ),
          closeTo(kBubbleMaxRadiusPx, 1e-9),
        );
        expect(
          thermalBubbleGrowthRadiusPx(strongest, 30, durationSeconds: duration),
          kBubbleMaxRadiusPx,
        );
      }
      // A zero duration turns the animation off: bubbles are born full size.
      expect(
        thermalBubbleGrowthRadiusPx(strongest, 0, durationSeconds: 0),
        kBubbleMaxRadiusPx,
      );
      expect(
        thermalBubbleGrowthRadiusPx(strongest, 0, durationSeconds: -1),
        kBubbleMaxRadiusPx,
      );
    },
  );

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
