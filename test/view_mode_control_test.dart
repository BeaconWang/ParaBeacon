import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/controls/control_catalog.dart';
import 'package:parabeacon/controls/placed_control.dart';
import 'package:parabeacon/controls/view_mode_control.dart';

PlacedControl _control(String typeId) =>
    PlacedControl.fromType(ControlCatalog.byId(typeId)!, instanceId: 'ctrl');

/// Tap/long-press counters for the control stacked *underneath* the readout.
class _Counters {
  int taps = 0;
  int longPresses = 0;
}

const Offset _target = Offset(70, 50);

Future<_Counters> _pump(WidgetTester tester, String typeId) async {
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
                control: _control(typeId),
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
  testWidgets('data readouts pass taps through to the control beneath', (
    tester,
  ) async {
    final counters = await _pump(tester, 'ground_speed');

    await tester.tapAt(_target);

    expect(counters.taps, 1);
    expect(counters.longPresses, 0);
  });

  testWidgets('data readouts cannot be long-pressed to select', (tester) async {
    final counters = await _pump(tester, 'ground_speed');

    await tester.longPressAt(_target);
    // The long-press reaches the control underneath instead of unlocking the
    // readout (unlocking would have added 100).
    expect(counters.longPresses, 1);

    await tester.tapAt(_target);
    expect(counters.taps, 1);
  });

  testWidgets('widget controls still unlock on a long-press', (tester) async {
    final counters = await _pump(tester, 'map');

    await tester.longPressAt(_target);

    expect(counters.longPresses, 100);
    expect(counters.taps, 0);
  });
}
