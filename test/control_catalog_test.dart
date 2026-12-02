import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/controls/add_control_sheet.dart';
import 'package:parabeacon/controls/control_catalog.dart';
import 'package:parabeacon/l10n/app_localizations.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));

  test('every section holds controls that belong to it', () {
    for (final directory in ControlCatalog.directories) {
      expect(
        directory.controls,
        isNotEmpty,
        reason: '${directory.group.name} should not be empty',
      );
      for (final control in directory.controls) {
        expect(
          control.group,
          directory.group,
          reason: '${control.id} is filed under the wrong section',
        );
        expect(control.kind, directory.kind);
      }
    }
  });

  test('sections follow the declared order and appear once', () {
    final groups = ControlCatalog.directories
        .map((directory) => directory.group)
        .toList();
    expect(groups.toSet().length, groups.length);
    expect(groups, ControlGroup.values);
  });

  test('control ids are unique across sections', () {
    final ids = <String>[];
    for (final directory in ControlCatalog.directories) {
      ids.addAll(directory.controls.map((control) => control.id));
    }
    expect(ids, isNotEmpty);
    expect(ids.toSet().length, ids.length);
  });

  test('every control has a label and a settings-free default size', () {
    for (final directory in ControlCatalog.directories) {
      for (final control in directory.controls) {
        expect(control.labelOf(l10n), isNotEmpty);
        expect(control.defaultCols, greaterThan(0));
        expect(control.defaultRows, greaterThan(0));
      }
    }
  });

  test('flight readouts are inert data controls, the rest are widgets', () {
    const dataGroups = {
      ControlGroup.altitude,
      ControlGroup.speedAndClimb,
      ControlGroup.navigation,
      ControlGroup.weather,
      ControlGroup.time,
      ControlGroup.sensors,
    };
    for (final directory in ControlCatalog.directories) {
      expect(
        directory.kind,
        dataGroups.contains(directory.group)
            ? ControlKind.data
            : ControlKind.widget,
      );
    }

    // Spot-check the regrouping: instruments live together, and the vario
    // scales stay data readouts so they remain inert in view mode.
    expect(ControlCatalog.byId('map')!.group, ControlGroup.map);
    expect(ControlCatalog.byId('vario_gauge')?.id, isNull);
    expect(ControlCatalog.byId('altitude')!.group, ControlGroup.altitude);
    expect(
      ControlCatalog.byId('distance_to_takeoff')!.group,
      ControlGroup.navigation,
    );
    expect(ControlCatalog.byId('debug_sensor')!.group, ControlGroup.tools);
    expect(
      ControlCatalog.byId('vario_arc_gauge')!.kind,
      ControlKind.data,
      reason: 'vario scales fade text and ignore touches like other readouts',
    );
  });

  testWidgets('the chooser lists sections in order and drops empty ones', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () =>
                    showAddControlSheet(context, controlCounts: const {}),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // First sections sit at the top of the list, in catalog order.
    expect(find.text('ALTITUDE'), findsOneWidget);
    expect(find.text('SPEED AND CLIMB'), findsOneWidget);

    // A query that only matches weather controls leaves a single section.
    await tester.enterText(find.byType(TextField), 'wind');
    await tester.pumpAndSettle();

    expect(find.text('WEATHER'), findsOneWidget);
    expect(find.text('ALTITUDE'), findsNothing);
    expect(find.text('SPEED AND CLIMB'), findsNothing);
  });
}
