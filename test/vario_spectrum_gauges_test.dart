import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/controls/control_catalog.dart';
import 'package:parabeacon/controls/gauge_controls.dart';
import 'package:parabeacon/controls/vario_spectrum_gauges.dart';
import 'package:parabeacon/data/flight_data.dart';
import 'package:parabeacon/l10n/app_localizations.dart';

import 'support/flight_data_harness.dart';

void main() {
  test('readings map onto the spectrum palette', () {
    expect(varioSpectrumStateColor(0.0), const Color(0xFF10B981));
    expect(varioSpectrumStateColor(0.02), const Color(0xFF10B981));
    expect(varioSpectrumStateColor(1.0), const Color(0xFF10B981));
    expect(varioSpectrumStateColor(2.0), const Color(0xFFF59E0B));
    expect(varioSpectrumStateColor(3.5), const Color(0xFFEF4444));
    expect(varioSpectrumStateColor(-1.0), const Color(0xFF06B6D4));
    expect(varioSpectrumStateColor(-2.0), const Color(0xFF3B82F6));
    expect(varioSpectrumStateColor(-3.5), const Color(0xFF8B5CF6));
  });

  test('both gauges are offered as data controls', () async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    final dataDirectory = ControlCatalog.directories.singleWhere(
      (directory) => directory.kind == ControlKind.data,
    );

    for (final id in const ['vario_arc_gauge', 'vario_linear_gauge']) {
      final control = dataDirectory.controls.singleWhere((c) => c.id == id);
      expect(ControlCatalog.byId(id), same(control));
      expect(control.labelOf(l10n), isNotEmpty);
    }

    expect(controlLabelForId(l10n, 'vario_arc_gauge'), 'Arc Average Vario');
    expect(controlLabelForId(l10n, 'vario_linear_gauge'), 'Linear Vario Scale');
  });

  testWidgets('the arc gauge shows the live average vario', (tester) async {
    final harness = FlightDataHarness(
      const FlightData(verticalSpeed: 2.4, hasFix: true),
    );
    addTearDown(harness.dispose);

    await tester.pumpWidget(
      harness.wrap(
        const SizedBox(width: 220, height: 220, child: VarioArcGaugeControl()),
      ),
    );

    final gauge = tester.widget<VarioArcGauge>(find.byType(VarioArcGauge));
    expect(gauge.verticalSpeed, 2.4);
  });

  testWidgets('the linear gauge shows the live average vario', (tester) async {
    final harness = FlightDataHarness(
      const FlightData(verticalSpeed: -1.8, hasFix: true),
    );
    addTearDown(harness.dispose);

    await tester.pumpWidget(
      harness.wrap(
        const SizedBox(
          width: 220,
          height: 240,
          child: VarioLinearGaugeControl(),
        ),
      ),
    );

    final gauge = tester.widget<VarioLinearGauge>(
      find.byType(VarioLinearGauge),
    );
    expect(gauge.verticalSpeed, -1.8);
  });

  testWidgets('both gauges paint at scale extremes in either theme', (
    tester,
  ) async {
    for (final brightness in Brightness.values) {
      for (final value in const [-4.0, -2.5, 0.0, 1.2, 4.0]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: Scaffold(
              body: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 120,
                    height: 120,
                    child: VarioArcGauge(verticalSpeed: value),
                  ),
                  SizedBox(
                    width: 120,
                    height: 128,
                    child: VarioLinearGauge(verticalSpeed: value),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
    }
  });
}
