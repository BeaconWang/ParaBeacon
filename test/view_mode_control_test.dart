import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/controls/control_catalog.dart';
import 'package:parabeacon/controls/control_settings.dart';
import 'package:parabeacon/controls/placed_control.dart';
import 'package:parabeacon/controls/view_mode_control.dart';

/// Builds a placed control, optionally overriding the touch setting.
PlacedControl _control(String typeId, {bool? receivesTouch}) {
  final type = ControlCatalog.byId(typeId)!;
  final settings = defaultSettingsFor(typeId);
  if (receivesTouch != null) settings['receivesTouch'] = receivesTouch;
  return PlacedControl(
    instanceId: 'ctrl',
    type: type,
    col: 0,
    row: 0,
    cols: type.defaultCols,
    rows: type.defaultRows,
    settings: settings,
  );
}

/// Tap/long-press counters for the control stacked *underneath* the readout.
class _Counters {
  int taps = 0;
  int longPresses = 0;
}

const Offset _target = Offset(70, 50);

Future<_Counters> _pump(
  WidgetTester tester,
  String typeId, {
  bool? receivesTouch,
}) async {
  final counters = _Counters();
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Stack(
          children: [
            // A "responsive control" underneath (e.g. the map).
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => counters.taps++,
                onLongPress: () => counters.longPresses++,
                child: const ColoredBox(color: Colors.grey),
              ),
            ),
            Positioned(
              left: 20,
              top: 20,
              width: 100,
              height: 60,
              child: ViewModeControl(
                control: _control(typeId, receivesTouch: receivesTouch),
                onUnlock: () => counters.longPresses += 100,
                child: const ColoredBox(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  return counters;
}

void main() {
  testWidgets('readouts pass taps through to the control beneath', (
    tester,
  ) async {
    final counters = await _pump(tester, 'ground_speed');

    await tester.tapAt(_target);

    expect(counters.taps, 1);
    expect(counters.longPresses, 0);
  });

  testWidgets('readouts cannot be long-pressed to select', (tester) async {
    final counters = await _pump(tester, 'ground_speed');

    await tester.longPressAt(_target);
    // The long-press reaches the control underneath instead of unlocking the
    // readout (unlocking would have added 100).
    expect(counters.longPresses, 1);

    await tester.tapAt(_target);
    expect(counters.taps, 1);
  });

  testWidgets('interactive widgets still unlock on a long-press', (
    tester,
  ) async {
    final counters = await _pump(tester, 'map');

    await tester.longPressAt(_target);

    expect(counters.longPresses, 100);
    expect(counters.taps, 0);
  });

  testWidgets('a readout that opts in becomes touchable', (tester) async {
    final counters = await _pump(tester, 'ground_speed', receivesTouch: true);

    await tester.longPressAt(_target);

    expect(counters.longPresses, 100);
    expect(counters.taps, 0);
  });

  testWidgets('a widget that opts out lets touches fall through', (
    tester,
  ) async {
    final counters = await _pump(tester, 'map', receivesTouch: false);

    await tester.tapAt(_target);
    await tester.longPressAt(_target);

    expect(counters.taps, 1);
    expect(counters.longPresses, 1);
  });

  test('defaults follow what each control can actually do', () {
    // Gesture-driven controls are on...
    for (final id in const [
      'map',
      'vertical_graph',
      'flight_button',
      'competition_task',
      'task_optimal_nav',
      'debug_sensor',
    ]) {
      expect(
        controlReceivesTouchByDefault(id),
        isTrue,
        reason: '$id handles gestures itself',
      );
    }

    // ...readouts and pure displays are off.
    for (final id in const [
      'altitude',
      'ground_speed',
      'vertical_speed',
      'vario',
      'vario_arc_gauge',
      'altitude_gauge',
      'climb_avg',
      'compass_wind',
      'status_line',
      'data_monitor',
      'takeoff_waypoint',
    ]) {
      expect(
        controlReceivesTouchByDefault(id),
        isFalse,
        reason: '$id is a display only',
      );
    }
  });

  test('every control exposes the touch toggle with its own default', () {
    for (final directory in ControlCatalog.directories) {
      for (final control in directory.controls) {
        final setting = settingsSchemaFor(
          control.id,
        ).singleWhere((s) => s.key == 'receivesTouch');
        expect(setting.kind, SettingKind.toggle);
        expect(
          setting.defaultValue,
          controlReceivesTouchByDefault(control.id),
          reason: '${control.id} default does not match its capability',
        );
        expect(
          defaultSettingsFor(control.id)['receivesTouch'],
          setting.defaultValue,
        );
      }
    }
  });
}
