import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/controls/control_catalog.dart';
import 'package:parabeacon/controls/dash_page.dart';
import 'package:parabeacon/controls/placed_control.dart';
import 'package:parabeacon/dashboard_menu_content.dart';
import 'package:parabeacon/data/dashboard_page_templates.dart';
import 'package:parabeacon/data/layout_store.dart';
import 'package:parabeacon/l10n/app_localizations.dart';
import 'package:parabeacon/l10n/app_localizations_en.dart';

PageLayoutTemplate _template() {
  PlacedControl control(
    String id,
    String typeId,
    int col,
    int row,
    int cols,
    int rows,
  ) => PlacedControl(
    instanceId: id,
    type: ControlCatalog.byId(typeId)!,
    col: col,
    row: row,
    cols: cols,
    rows: rows,
  );

  return PageLayoutTemplate(
    id: 'server.0',
    title: 'Flight',
    description: '4 controls',
    icon: Icons.dashboard_outlined,
    sourceControls: [
      control('ctrl_0', 'map', 0, 0, 12, 8),
      control('ctrl_1', 'flight_button', 0, 8, 6, 2),
      control('ctrl_2', 'altitude', 6, 8, 6, 2),
      control('ctrl_3', 'vario', 0, 10, 12, 4),
    ],
  );
}

void main() {
  final viewports = [
    const Size(360, 800),
    const Size(390, 844),
    const Size(360, 640),
    const Size(800, 480),
    const Size(844, 390),
  ];
  const gridSizes = [16.0, 24.0, 32.0, 40.0, 48.0, 64.0, 80.0, 96.0, 120.0];

  for (final viewport in viewports) {
    for (final gridSize in gridSizes) {
      test(
        'server page template fits at $viewport with ${gridSize}px grid',
        () {
          final cols = (viewport.width / gridSize).round();
          final rows = (viewport.height / gridSize).round();
          var sequence = 0;
          final controls = DashboardPageTemplates.createControlsFor(
            template: _template(),
            viewport: viewport,
            gridSize: gridSize,
            nextInstanceId: () => 'template_${sequence++}',
          );

          expect(controls, isNotEmpty);
          expect(
            controls.map((control) => control.instanceId).toSet().length,
            controls.length,
          );
          expect(controls.map((control) => control.col).reduce(_min), 0);
          expect(controls.map((control) => control.row).reduce(_min), 0);
          expect(
            controls.map((control) => control.col + control.cols).reduce(_max),
            cols,
          );
          expect(
            controls.map((control) => control.row + control.rows).reduce(_max),
            rows,
          );

          for (var i = 0; i < controls.length; i++) {
            final control = controls[i];
            expect(control.col, greaterThanOrEqualTo(0));
            expect(control.row, greaterThanOrEqualTo(0));
            expect(control.col + control.cols, lessThanOrEqualTo(cols));
            expect(control.row + control.rows, lessThanOrEqualTo(rows));

            for (var j = i + 1; j < controls.length; j++) {
              final other = controls[j];
              final overlapsX =
                  control.col < other.col + other.cols &&
                  control.col + control.cols > other.col;
              final overlapsY =
                  control.row < other.row + other.rows &&
                  control.row + control.rows > other.row;
              expect(
                overlapsX && overlapsY,
                isFalse,
                reason: '${control.type.id} overlaps ${other.type.id}',
              );
            }
          }
        },
      );
    }
  }

  test('rescaleControls stretches an offset layout to fill the page', () {
    PlacedControl control(
      String id,
      String typeId,
      int col,
      int row,
      int cols,
      int rows,
    ) => PlacedControl(
      instanceId: id,
      type: ControlCatalog.byId(typeId)!,
      col: col,
      row: row,
      cols: cols,
      rows: rows,
    );

    var sequence = 0;
    final controls = DashboardPageTemplates.rescaleControls(
      sourceControls: [
        control('ctrl_0', 'vario', 2, 3, 4, 5),
        control('ctrl_1', 'altitude', 6, 3, 4, 5),
      ],
      viewport: const Size(384, 832),
      gridSize: 32,
      nextInstanceId: () => 'rescaled_${sequence++}',
    );

    expect(controls, hasLength(2));
    expect(controls.map((control) => control.col).reduce(_min), 0);
    expect(controls.map((control) => control.row).reduce(_min), 0);
    expect(
      controls.map((control) => control.col + control.cols).reduce(_max),
      12,
    );
    expect(
      controls.map((control) => control.row + control.rows).reduce(_max),
      26,
    );
  });

  testWidgets('edit menu lists the pages of the selected server layout', (
    tester,
  ) async {
    PageLayoutTemplate? selectedTemplate;
    final l10n = AppLocalizationsEn();
    final layout = SavedLayout(
      pages: [
        DashPage(id: 'page_0', title: 'Climb'),
        DashPage(id: 'page_1'),
      ],
      gridSize: 32,
      currentPage: 0,
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: DashboardMenuContent(
            isEditMode: true,
            canLockInterface: false,
            pageIndex: 0,
            pageCount: 1,
            gridSize: 32,
            controlCount: 0,
            onGridSizeChanged: (_) {},
            onToggleEditMode: () {},
            onAddControl: () {},
            onApplyPageTemplate: (template) => selectedTemplate = template,
            pageTemplates: DashboardPageTemplates.fromLayout(
              layout: layout,
              layoutName: 'Shared',
              l10n: l10n,
            ),
            pageTemplateSourceName: 'Shared',
            onAddPage: () {},
            onDeletePage: () {},
            onClearAll: () {},
            onLockInterface: () {},
            onOpenPreferences: () {},
            onOpenLayoutManager: () {},
          ),
        ),
      ),
    );

    expect(find.text('Pages from Shared'), findsOneWidget);
    await tester.tap(find.byType(DropdownButton<PageLayoutTemplate>));
    await tester.pumpAndSettle();
    expect(find.text('Climb'), findsOneWidget);
    expect(find.text('Page 2'), findsOneWidget);

    await tester.tap(find.text('Page 2'));
    await tester.pumpAndSettle();
    expect(selectedTemplate?.title, 'Page 2');
  });

  testWidgets('edit menu explains when no server templates are available', (
    tester,
  ) async {
    final l10n = AppLocalizationsEn();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: DashboardMenuContent(
            isEditMode: true,
            canLockInterface: false,
            pageIndex: 0,
            pageCount: 1,
            gridSize: 32,
            controlCount: 0,
            onGridSizeChanged: (_) {},
            onToggleEditMode: () {},
            onAddControl: () {},
            onApplyPageTemplate: (_) {},
            pageTemplates: const <PageLayoutTemplate>[],
            onAddPage: () {},
            onDeletePage: () {},
            onClearAll: () {},
            onLockInterface: () {},
            onOpenPreferences: () {},
            onOpenLayoutManager: () {},
          ),
        ),
      ),
    );

    expect(find.text(l10n.pageTemplateUnavailable), findsOneWidget);
    expect(find.byType(DropdownButton<PageLayoutTemplate>), findsNothing);
  });
}

int _min(int a, int b) => a < b ? a : b;
int _max(int a, int b) => a > b ? a : b;
