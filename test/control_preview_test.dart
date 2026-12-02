import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/controls/altitude_wheel.dart';
import 'package:parabeacon/controls/control_catalog.dart';
import 'package:parabeacon/controls/control_preview.dart';
import 'package:parabeacon/controls/speed_gauge.dart';
import 'package:parabeacon/controls/vario_gauge.dart';
import 'package:parabeacon/controls/vario_spectrum_gauges.dart';

List<ControlType> get _allControls => [
  for (final directory in ControlCatalog.directories) ...directory.controls,
];

Widget _wrap(Brightness brightness, Widget child) {
  return MaterialApp(
    theme: ThemeData(brightness: brightness),
    home: Scaffold(body: Center(child: child)),
  );
}

Color _previewBackground(WidgetTester tester) {
  final finder = find
      .descendant(
        of: find.byType(ControlPreview).first,
        matching: find.byType(ColoredBox),
      )
      .first;
  return tester.widget<ColoredBox>(finder).color;
}

void main() {
  testWidgets('every control has a preview that builds in both themes', (
    tester,
  ) async {
    for (final brightness in Brightness.values) {
      for (final control in _allControls) {
        await tester.pumpWidget(
          _wrap(
            brightness,
            SizedBox(
              width: 150,
              height: 76,
              child: ControlPreview(control: control),
            ),
          ),
        );
        await tester.pump();
        expect(
          tester.takeException(),
          isNull,
          reason: '${control.id} preview failed in $brightness',
        );
      }
    }
  });

  testWidgets('previews paint inside a strip sized for the tile', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        Brightness.light,
        SizedBox(
          width: 150,
          height: 76,
          child: ControlPreview(control: ControlCatalog.byId('altitude')!),
        ),
      ),
    );

    final rect = tester.getRect(find.byType(ControlPreview));
    expect(rect.width, 150);
    expect(rect.height, 76);
    expect(tester.takeException(), isNull);
  });

  testWidgets('previews follow the light and dark surface colours', (
    tester,
  ) async {
    final control = ControlCatalog.byId('ground_speed')!;

    for (final brightness in Brightness.values) {
      await tester.pumpWidget(
        _wrap(
          brightness,
          SizedBox(
            width: 150,
            height: 76,
            child: ControlPreview(control: control),
          ),
        ),
      );
      // MaterialApp animates theme changes, so settle before sampling.
      await tester.pumpAndSettle();

      final expected = ThemeData(brightness: brightness).colorScheme.surface;
      expect(_previewBackground(tester), expected);
    }
  });

  testWidgets('instrument controls show their own gauge', (tester) async {
    Future<void> pumpPreview(String id) async {
      await tester.pumpWidget(
        _wrap(
          Brightness.light,
          SizedBox(
            width: 150,
            height: 76,
            child: ControlPreview(control: ControlCatalog.byId(id)!),
          ),
        ),
      );
      await tester.pump();
    }

    await pumpPreview('ground_speed_gauge');
    expect(find.byType(SpeedGauge), findsOneWidget);

    await pumpPreview('vertical_speed_gauge');
    expect(find.byType(VarioGauge), findsOneWidget);

    await pumpPreview('altitude_gauge');
    expect(find.byType(AltitudeWheel), findsOneWidget);

    await pumpPreview('vario_arc_gauge');
    expect(find.byType(VarioArcGauge), findsOneWidget);

    await pumpPreview('vario_linear_gauge');
    expect(find.byType(VarioLinearGauge), findsOneWidget);
  });
}
