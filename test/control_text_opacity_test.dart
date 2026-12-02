import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/controls/control_catalog.dart';
import 'package:parabeacon/controls/control_settings.dart';
import 'package:parabeacon/controls/control_widget.dart';
import 'package:parabeacon/controls/data_value_control.dart';
import 'package:parabeacon/controls/placed_control.dart';
import 'package:parabeacon/data/debug_settings.dart';
import 'package:parabeacon/data/flight_data.dart';
import 'package:parabeacon/data/flight_data_provider.dart';
import 'package:parabeacon/data/flight_data_transformer.dart';
import 'package:parabeacon/data/raw_flight_data_source.dart';
import 'package:parabeacon/l10n/app_localizations.dart';

/// Builds a placed data control (a text readout) with the given opacity
/// settings overlaid on the type defaults.
PlacedControl _placedControl(
  String typeId, {
  required double backgroundOpacity,
  required double textOpacity,
}) {
  return PlacedControl(
    instanceId: 'ctrl_test',
    type: ControlCatalog.byId(typeId)!,
    col: 0,
    row: 0,
    cols: 3,
    rows: 2,
    settings: {
      ...defaultSettingsFor(typeId),
      'backgroundOpacity': backgroundOpacity,
      'textOpacity': textOpacity,
    },
  );
}

void main() {
  late BluetoothSensorFlightDataSource source;
  late FlightDataTransformer transformer;

  setUp(() {
    source = BluetoothSensorFlightDataSource(
      debugSettings: DebugSettings.instance,
    );
    transformer = FlightDataTransformer(rawSource: source);
  });

  tearDown(() {
    transformer.dispose();
    source.dispose();
  });

  Future<void> pumpControl(WidgetTester tester, PlacedControl control) async {
    source.ingestSnapshot(const FlightData(groundSpeed: 30, hasFix: true));
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: FlightDataProvider(
          transformer: transformer,
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: 120,
                height: 80,
                child: ControlWidget(
                  control: control,
                  isEditMode: false,
                  isSelected: false,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  /// Opacity layer wrapped around the control's face (the readout). The
  /// nearest ancestor is the text-opacity layer; the whole-control opacity
  /// sits further out.
  Opacity faceOpacity(WidgetTester tester) {
    final finder = find.ancestor(
      of: find.byType(DataValueControl),
      matching: find.byType(Opacity),
    );
    return tester.widgetList<Opacity>(finder).first;
  }

  /// Surface color painted behind the face (the nearest Material ancestor is
  /// the control's own background).
  Color surfaceColor(WidgetTester tester) {
    final material = tester.widgetList<Material>(
      find.ancestor(
        of: find.byType(DataValueControl),
        matching: find.byType(Material),
      ),
    );
    return material.first.color!;
  }

  test('data controls fade text and background, not the whole control', () {
    for (final typeId in const [
      'ground_speed',
      'vertical_speed',
      'altitude',
      'glide_ratio',
    ]) {
      final keys = settingsSchemaFor(typeId).map((s) => s.key);
      expect(keys, contains('textOpacity'), reason: '$typeId fades its text');
      expect(keys, contains('backgroundOpacity'));
      expect(
        keys,
        isNot(contains('controlOpacity')),
        reason: '$typeId no longer offers whole-control opacity',
      );
    }
  });

  test('graphics controls keep the whole-control opacity slider', () {
    for (final typeId in const ['map', 'vario', 'data_monitor']) {
      final keys = settingsSchemaFor(typeId).map((s) => s.key);
      expect(keys, contains('controlOpacity'));
      expect(keys, isNot(contains('textOpacity')));
    }
  });

  testWidgets('text opacity fades the readout but not the background', (
    tester,
  ) async {
    await pumpControl(
      tester,
      _placedControl('ground_speed', backgroundOpacity: 100, textOpacity: 35),
    );

    expect(faceOpacity(tester).opacity, closeTo(0.35, 0.001));
    expect(surfaceColor(tester).a, closeTo(1.0, 0.001));
  });

  testWidgets('background opacity leaves the readout fully opaque', (
    tester,
  ) async {
    await pumpControl(
      tester,
      _placedControl('ground_speed', backgroundOpacity: 40, textOpacity: 100),
    );

    expect(faceOpacity(tester).opacity, 1.0);
    expect(surfaceColor(tester).a, closeTo(0.4, 0.001));
  });

  testWidgets('a stored whole-control opacity is ignored for data controls', (
    tester,
  ) async {
    final control = _placedControl(
      'ground_speed',
      backgroundOpacity: 100,
      textOpacity: 100,
    );
    // Layouts saved before the slider was removed may still carry a value.
    control.settings['controlOpacity'] = 30.0;

    await pumpControl(tester, control);

    final opacities = tester
        .widgetList<Opacity>(
          find.ancestor(
            of: find.byType(DataValueControl),
            matching: find.byType(Opacity),
          ),
        )
        .toList();
    expect(opacities.last.opacity, 1.0);
  });
}
