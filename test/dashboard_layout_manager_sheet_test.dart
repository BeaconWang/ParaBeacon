import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/controls/app_notice.dart';
import 'package:parabeacon/controls/control_catalog.dart';
import 'package:parabeacon/controls/dash_page.dart';
import 'package:parabeacon/controls/dashboard_layout_manager_sheet.dart';
import 'package:parabeacon/controls/placed_control.dart';
import 'package:parabeacon/data/dashboard_layout_library.dart';
import 'package:parabeacon/data/layout_store.dart';
import 'package:parabeacon/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

SavedLayout _sampleLayout() {
  final altitude = ControlCatalog.byId('altitude')!;
  return SavedLayout(
    pages: [
      DashPage(
        id: 'page_0',
        title: 'Flight',
        controls: [
          PlacedControl(
            instanceId: 'ctrl_0',
            type: altitude,
            col: 0,
            row: 0,
            cols: 4,
            rows: 3,
          ),
        ],
      ),
    ],
    gridSize: 32,
    currentPage: 0,
  );
}

/// Advances animations without requiring the tree to become idle: the sheet
/// shows indeterminate progress indicators while it fetches server layouts,
/// which never "settle".
Future<void> _advance(WidgetTester tester) async {
  for (var index = 0; index < 12; index++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Widget _host({required Future<void> Function(SavedLayout) onApplyLayout}) {
  return MaterialApp(
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    home: Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => showDashboardLayoutManagerSheet(
            context,
            currentLayout: _sampleLayout,
            onApplyLayout: onApplyLayout,
          ),
          child: const Text('open'),
        ),
      ),
    ),
  );
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppNotice.clear();
    final library = DashboardLayoutLibrary.instance;
    await library.ensureLoaded();
    for (final entry in library.layouts.toList()) {
      await library.delete(entry.id);
    }
  });

  tearDown(AppNotice.clear);

  testWidgets('lists the current dashboard and local layouts', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await DashboardLayoutLibrary.instance.add(
      name: 'Stored layout',
      layout: _sampleLayout(),
    );

    await tester.pumpWidget(_host(onApplyLayout: (_) async {}));
    await tester.tap(find.text('open'));
    await _advance(tester);

    expect(find.text('Dashboard layouts'), findsOneWidget);
    expect(find.text('Current dashboard'), findsOneWidget);
    expect(find.text('Saved on this device'), findsOneWidget);
    expect(find.text('ParaBeacon Server'), findsOneWidget);
    // The current dashboard lists its pages; the stored layout summarises them.
    expect(find.text('Flight'), findsOneWidget);
    expect(find.text('Stored layout'), findsOneWidget);
    expect(find.text('1 page'), findsOneWidget);
    expect(find.textContaining('Updated'), findsOneWidget);
    AppNotice.clear();
  });

  testWidgets('saves the current dashboard and applies a local layout', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    SavedLayout? applied;
    await tester.pumpWidget(_host(onApplyLayout: (layout) async => applied = layout));
    await tester.tap(find.text('open'));
    await _advance(tester);

    await tester.tap(find.text('Save current layout'));
    await _advance(tester);
    await tester.enterText(find.byType(TextField), 'Widget layout');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await _advance(tester);

    expect(DashboardLayoutLibrary.instance.layouts, hasLength(1));
    expect(DashboardLayoutLibrary.instance.layouts.single.name, 'Widget layout');
    expect(find.text('Widget layout'), findsOneWidget);

    // Expand the stored layout, then apply it.
    await tester.ensureVisible(find.text('Widget layout'));
    await tester.tap(find.text('Widget layout'));
    await _advance(tester);
    expect(find.text('Apply to dashboard'), findsOneWidget);

    await tester.tap(find.text('Apply to dashboard'));
    await _advance(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Apply to dashboard'));
    await _advance(tester);

    expect(applied, isNotNull);
    expect(applied!.pages.single.title, 'Flight');
    expect(find.text('Dashboard layouts'), findsNothing);
    AppNotice.clear();
  });

  testWidgets('renames a stored layout', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await DashboardLayoutLibrary.instance.add(
      name: 'Old name',
      layout: _sampleLayout(),
    );

    await tester.pumpWidget(_host(onApplyLayout: (_) async {}));
    await tester.tap(find.text('open'));
    await _advance(tester);

    await tester.ensureVisible(find.text('Old name'));
    await tester.tap(find.text('Old name'));
    await _advance(tester);
    await tester.tap(find.text('Rename'));
    await _advance(tester);
    await tester.enterText(find.byType(TextField), 'New name');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await _advance(tester);

    expect(find.text('New name'), findsOneWidget);
    expect(DashboardLayoutLibrary.instance.layouts.single.name, 'New name');
    AppNotice.clear();
  });
}
