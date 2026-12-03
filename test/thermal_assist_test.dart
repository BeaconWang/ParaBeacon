import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/controls/thermal_assist.dart';

void main() {
  test('the master switch overrides the stored thermal assist mode', () {
    expect(
      ThermalAssistMode.fromSetting(enabled: false, mode: 'bubbles'),
      ThermalAssistMode.off,
    );
    expect(
      ThermalAssistMode.fromSetting(enabled: true, mode: 'bubbles'),
      ThermalAssistMode.bubbles,
    );
    expect(
      ThermalAssistMode.fromSetting(enabled: true, mode: 'zoom'),
      ThermalAssistMode.zoom,
    );
    expect(
      ThermalAssistMode.fromSetting(enabled: true, mode: 'off'),
      ThermalAssistMode.off,
    );
    // Older layouts have no mode stored yet.
    expect(
      ThermalAssistMode.fromSetting(enabled: true, mode: null),
      ThermalAssistMode.zoom,
    );
  });

  test('the colour ramp runs grey, green, yellow, red as the vario rises', () {
    const sink = Color.fromARGB(255, 128, 128, 128);
    expect(thermalColorFor(-2.0, 0), sink);
    expect(thermalColorFor(0.0, 0), sink);
    expect(thermalColorFor(1.0, 0), const Color.fromARGB(255, 0, 255, 0));
    expect(thermalColorFor(2.0, 0), const Color.fromARGB(255, 255, 255, 0));
    // 2.5 m/s sits between yellow and red.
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

  test('bubbles grow with the climb and shrink as they age', () {
    expect(
      thermalBubbleRadiusM(3.0, 0),
      greaterThan(thermalBubbleRadiusM(0.5, 0)),
    );
    expect(
      thermalBubbleRadiusM(2.0, 0),
      greaterThan(thermalBubbleRadiusM(2.0, 0.7)),
    );
    expect(thermalBubbleRadiusM(-1.0, 1.0), greaterThan(0));
  });

  test('drift distance follows the wind and stays off without it', () {
    expect(
      thermalDriftMeters(
        windSpeedMps: 8,
        ageSeconds: 20,
        windAlgorithm: 'none',
      ),
      0,
    );
    expect(
      thermalDriftMeters(
        windSpeedMps: 0.2,
        ageSeconds: 20,
        windAlgorithm: 'classic',
      ),
      0,
    );
    final classic = thermalDriftMeters(
      windSpeedMps: 8,
      ageSeconds: 20,
      windAlgorithm: 'classic',
    );
    final particle = thermalDriftMeters(
      windSpeedMps: 8,
      ageSeconds: 20,
      windAlgorithm: 'particle',
    );
    expect(classic, 80);
    expect(particle, 120);
    expect(
      thermalDriftMeters(
        windSpeedMps: 8,
        ageSeconds: 40,
        windAlgorithm: 'classic',
      ),
      greaterThan(classic),
    );
  });
}
