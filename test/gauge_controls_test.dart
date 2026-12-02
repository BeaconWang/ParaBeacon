import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/controls/altitude_wheel.dart';
import 'package:parabeacon/controls/control_catalog.dart';
import 'package:parabeacon/controls/gauge_controls.dart';
import 'package:parabeacon/controls/speed_gauge.dart';
import 'package:parabeacon/controls/vario_gauge.dart';
import 'package:parabeacon/data/debug_settings.dart';
import 'package:parabeacon/data/flight_data.dart';
import 'package:parabeacon/data/flight_data_provider.dart';
import 'package:parabeacon/data/flight_data_transformer.dart';
import 'package:parabeacon/data/raw_flight_data_source.dart';
import 'package:parabeacon/l10n/app_localizations.dart';

/// Wraps [child] in a MaterialApp with localizations plus a live flight-data
/// provider fed by a bluetooth-sensor source the test can push into.
class _Harness {
  _Harness() {
    _source = BluetoothSensorFlightDataSource(
      debugSettings: DebugSettings.instance,
    );
    _transformer = FlightDataTransformer(rawSource: _source);
  }

  late final BluetoothSensorFlightDataSource _source;
  late final FlightDataTransformer _transformer;

  void feed(FlightData data) => _source.ingestSnapshot(data);

  Widget wrap(Widget child) => MaterialApp(
    locale: const Locale('en'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    home: FlightDataProvider(
      transformer: _transformer,
      child: Scaffold(
        body: Center(child: SizedBox(width: 120, height: 120, child: child)),
      ),
    ),
  );

  void dispose() {
    _transformer.dispose();
    _source.dispose();
  }
}

void main() {
  test('the add-control catalog offers the three gauge templates', () async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    final widgetDirectory = ControlCatalog.directories.singleWhere(
      (directory) => directory.kind == ControlKind.widget,
    );

    for (final id in const [
      'ground_speed_gauge',
      'vertical_speed_gauge',
      'altitude_gauge',
    ]) {
      final control = widgetDirectory.controls.singleWhere((c) => c.id == id);
      expect(ControlCatalog.byId(id), same(control));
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
    final harness = _Harness();
    addTearDown(harness.dispose);

    harness.feed(const FlightData(groundSpeed: 42, hasFix: true));
    await tester.pumpWidget(harness.wrap(const GroundSpeedGaugeControl()));
    await tester.pump();

    final gauge = tester.widget<SpeedGauge>(find.byType(SpeedGauge));
    expect(gauge.groundSpeed, 42);
    expect(gauge.hasData, isTrue);
    expect(gauge.label, 'SPD');
  });

  testWidgets('ground speed gauge shows a dash without a GPS fix', (
    tester,
  ) async {
    final harness = _Harness();
    addTearDown(harness.dispose);

    harness.feed(const FlightData(groundSpeed: 42, hasFix: false));
    await tester.pumpWidget(harness.wrap(const GroundSpeedGaugeControl()));
    await tester.pump();

    expect(tester.widget<SpeedGauge>(find.byType(SpeedGauge)).hasData, isFalse);
  });

  testWidgets('vertical speed gauge shows the live vario', (tester) async {
    final harness = _Harness();
    addTearDown(harness.dispose);

    harness.feed(const FlightData(verticalSpeed: 3.5, hasFix: true));
    await tester.pumpWidget(harness.wrap(const VerticalSpeedGaugeControl()));
    await tester.pump(const Duration(seconds: 1));

    final gauge = tester.widget<VarioGauge>(find.byType(VarioGauge));
    expect(gauge.verticalSpeed, closeTo(3.5, 0.1));
    expect(gauge.label, 'VARIO');
  });

  testWidgets('altitude gauge shows the live altitude', (tester) async {
    final harness = _Harness();
    addTearDown(harness.dispose);

    harness.feed(
      const FlightData(altitude: 1234, hasFix: true, baroAltitude: 1240),
    );
    await tester.pumpWidget(harness.wrap(const AltitudeGaugeControl()));
    await tester.pump();

    final gauge = tester.widget<AltitudeWheel>(find.byType(AltitudeWheel));
    expect(gauge.altitude, 1234);
    expect(gauge.hasData, isTrue);
    expect(gauge.label, 'ALT');
  });

  testWidgets('altitude gauge needs a fix or a barometer reading', (
    tester,
  ) async {
    final harness = _Harness();
    addTearDown(harness.dispose);

    harness.feed(const FlightData(altitude: 1234));
    await tester.pumpWidget(harness.wrap(const AltitudeGaugeControl()));
    await tester.pump();

    expect(
      tester.widget<AltitudeWheel>(find.byType(AltitudeWheel)).hasData,
      isFalse,
    );
  });
}
