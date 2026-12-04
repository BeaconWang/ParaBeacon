import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/controls/altitude_wheel.dart';
import 'package:parabeacon/controls/control_catalog.dart';
import 'package:parabeacon/controls/gauge_controls.dart';
import 'package:parabeacon/controls/speed_gauge.dart';
import 'package:parabeacon/controls/vario_gauge.dart';
import 'package:parabeacon/data/flight_data.dart';
import 'package:parabeacon/l10n/app_localizations.dart';

import 'support/flight_data_harness.dart';

/// Pumps [child] with a fixed flight-data snapshot inside a 120 px tile.
Future<FlightDataHarness> _pumpControl(
  WidgetTester tester,
  FlightData snapshot,
  Widget child,
) async {
  final harness = FlightDataHarness(snapshot);
  addTearDown(harness.dispose);
  await tester.pumpWidget(
    harness.wrap(SizedBox(width: 120, height: 120, child: child)),
  );
  return harness;
}

void main() {
  test('the add-control catalog offers the three gauge templates', () async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    for (final id in const [
      'ground_speed_gauge',
      'vertical_speed_gauge',
      'altitude_gauge',
    ]) {
      final control = ControlCatalog.byId(id);
      expect(control, isNotNull, reason: '$id is missing from the catalog');
      expect(control!.group, ControlGroup.instruments);
      expect(control.kind, ControlKind.widget);
      // A near-square default so the dial is not squashed on the grid.
      expect(control.defaultCols, control.defaultRows);
      expect(control.labelOf(l10n), isNotEmpty);
    }

    // The chooser resolves labels through the stable ids, so each template
    // must have a translated name of its own.
    expect(controlLabelForId(l10n, 'ground_speed_gauge'), 'Ground Speed Gauge');
    expect(
      controlLabelForId(l10n, 'vertical_speed_gauge'),
      'Vertical Speed Gauge',
    );
    expect(controlLabelForId(l10n, 'altitude_gauge'), 'Altitude Gauge');
  });

  testWidgets('ground speed gauge shows the live speed', (tester) async {
    await _pumpControl(
      tester,
      const FlightData(groundSpeed: 42, hasFix: true),
      const GroundSpeedGaugeControl(),
    );

    final gauge = tester.widget<SpeedGauge>(find.byType(SpeedGauge));
    expect(gauge.groundSpeed, 42);
    expect(gauge.hasData, isTrue);
    expect(gauge.unit, 'km/h');
  });

  testWidgets('ground speed gauge shows a dash without a GPS fix', (
    tester,
  ) async {
    await _pumpControl(
      tester,
      const FlightData(groundSpeed: 42, hasFix: false),
      const GroundSpeedGaugeControl(),
    );

    expect(tester.widget<SpeedGauge>(find.byType(SpeedGauge)).hasData, isFalse);
  });

  testWidgets('vertical speed gauge shows the live vario', (tester) async {
    await _pumpControl(
      tester,
      const FlightData(verticalSpeed: 3.5, hasFix: true),
      const VerticalSpeedGaugeControl(),
    );

    final gauge = tester.widget<VarioGauge>(find.byType(VarioGauge));
    expect(gauge.verticalSpeed, 3.5);
    expect(gauge.label, 'VARIO');
  });

  testWidgets('vertical speed gauge docks to the right of its tile', (
    tester,
  ) async {
    final harness = FlightDataHarness(
      const FlightData(verticalSpeed: 2, hasFix: true),
    );
    addTearDown(harness.dispose);
    await tester.pumpWidget(
      harness.wrap(
        const SizedBox(
          width: 220,
          height: 120,
          child: VerticalSpeedGaugeControl(),
        ),
      ),
    );

    final tile = tester.getRect(find.byType(VerticalSpeedGaugeControl));
    final gauge = tester.getRect(find.byType(VarioGauge));
    expect(gauge.right, moreOrLessEquals(tile.right, epsilon: 0.5));
    // The freed width stays on the left of the instrument.
    expect(gauge.left, greaterThan(tile.left + 10));
  });

  testWidgets('altitude gauge shows the live altitude', (tester) async {
    await _pumpControl(
      tester,
      const FlightData(altitude: 1234, hasFix: true, baroAltitude: 1240),
      const AltitudeGaugeControl(),
    );

    final gauge = tester.widget<AltitudeWheel>(find.byType(AltitudeWheel));
    expect(gauge.altitude, 1234);
    expect(gauge.hasData, isTrue);
    expect(gauge.label, 'ALT');
  });

  testWidgets('altitude gauge needs a fix or a barometer reading', (
    tester,
  ) async {
    await _pumpControl(
      tester,
      const FlightData(altitude: 1234),
      const AltitudeGaugeControl(),
    );

    expect(
      tester.widget<AltitudeWheel>(find.byType(AltitudeWheel)).hasData,
      isFalse,
    );
  });
}
