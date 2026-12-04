import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/dashboard_menu_content.dart';
import 'package:parabeacon/data/dashboard_page_templates.dart';
import 'package:parabeacon/data/map_source.dart'
    show defaultMapSourceIdForLocale;
import 'package:parabeacon/controls/dash_page.dart';
import 'package:parabeacon/controls/placed_control.dart';
import 'package:parabeacon/data/layout_store.dart';
import 'package:parabeacon/l10n/app_localizations.dart';
import 'package:parabeacon/l10n/app_localizations_en.dart';

void main() {
  final viewports = [
    const Size(360, 800),
    const Size(390, 844),
    const Size(360, 640),
    const Size(800, 480),
    const Size(844, 390),
  ];
  const gridSizes = [16.0, 24.0, 32.0, 40.0, 48.0, 64.0, 80.0, 96.0, 120.0];

  test('the three imported page templates are available', () {
    expect(DashboardPageTemplates.all, [
      DashboardPageTemplate.defaultLayout,
      DashboardPageTemplate.land,
      DashboardPageTemplate.competitionSpectator,
    ]);
    final l10n = AppLocalizationsEn();
    expect(DashboardPageTemplate.defaultLayout.titleOf(l10n), 'Default');
    expect(DashboardPageTemplate.land.titleOf(l10n), 'Land');
    expect(
      DashboardPageTemplate.competitionSpectator.titleOf(l10n),
      'Competition spectator',
    );
  });

  test('creates all template pages with unique IDs and metadata', () {
    var pageSequence = 1;
    var controlSequence = 0;
    final pages = DashboardPageTemplates.createPages(
      l10n: AppLocalizationsEn(),
      viewport: const Size(384, 832),
      gridSize: 32,
      nextPageId: () => 'page_${pageSequence++}',
      nextInstanceId: () => 'ctrl_${controlSequence++}',
    );

    expect(pages, hasLength(3));
    expect(pages.map((page) => page.id), ['page_1', 'page_2', 'page_3']);
    expect(pages.map((page) => page.title), [
      'Default',
      'Land',
      'Competition spectator',
    ]);
    expect(pages.map((page) => page.icon.codePoint), [
      Icons.dashboard_outlined.codePoint,
      Icons.flight_land.codePoint,
      Icons.flag_outlined.codePoint,
    ]);
    final restoredPages = pages
        .map((page) => DashPage.fromJson(page.toJson()))
        .toList();
    expect(restoredPages.map((page) => page.title), [
      'Default',
      'Land',
      'Competition spectator',
    ]);
    expect(restoredPages.map((page) => page.icon.codePoint), [
      Icons.dashboard_outlined.codePoint,
      Icons.flight_land.codePoint,
      Icons.flag_outlined.codePoint,
    ]);
    expect(pages.map((page) => page.controls.length), [21, 3, 1]);
    final instanceIds = pages
        .expand((page) => page.controls)
        .map((control) => control.instanceId)
        .toList();
    expect(instanceIds.toSet(), hasLength(instanceIds.length));
    expect('page_${pageSequence++}', 'page_4');
    expect('ctrl_${controlSequence++}', 'ctrl_25');
  });

  test('the single-control spectator page has a removable control list', () {
    var pageSequence = 0;
    var controlSequence = 0;
    final spectatorPage = DashboardPageTemplates.createPages(
      l10n: AppLocalizationsEn(),
      viewport: const Size(384, 832),
      gridSize: 32,
      nextPageId: () => 'page_${pageSequence++}',
      nextInstanceId: () => 'ctrl_${controlSequence++}',
    ).last;

    expect(spectatorPage.controls, hasLength(1));
    spectatorPage.controls.removeWhere((control) => control.type.id == 'map');
    expect(spectatorPage.controls, isEmpty);
  });

  for (final template in DashboardPageTemplates.all) {
    for (final viewport in viewports) {
      for (final gridSize in gridSizes) {
        test('$template fits at $viewport with ${gridSize}px grid', () {
          final cols = (viewport.width / gridSize).round();
          final rows = (viewport.height / gridSize).round();
          var sequence = 0;
          final controls = DashboardPageTemplates.createControls(
            template: template,
            viewport: viewport,
            gridSize: gridSize,
            nextInstanceId: () => 'template_${sequence++}',
          );

          expect(controls, isNotEmpty);
          expect(
            controls.map((control) => control.instanceId).toSet().length,
            controls.length,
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
        });
      }
    }
  }

  test('each template keeps its page controls, positions, and settings', () {
    final defaultControls = _createControls(
      DashboardPageTemplate.defaultLayout,
    );
    final landingControls = _createControls(DashboardPageTemplate.land);
    final spectatorControls = _createControls(
      DashboardPageTemplate.competitionSpectator,
    );
    final defaultByType = {
      for (final control in defaultControls) control.type.id: control,
    };
    final landingByType = {
      for (final control in landingControls) control.type.id: control,
    };
    final spectatorByType = {
      for (final control in spectatorControls) control.type.id: control,
    };

    expect(defaultControls, hasLength(21));
    expect(defaultByType['map']!.col, 0);
    expect(defaultByType['map']!.row, 0);
    expect(defaultByType['map']!.cols, 12);
    expect(defaultByType['map']!.rows, 8);
    expect(
      defaultByType['map']!.settings['tileSource'],
      defaultMapSourceIdForLocale(),
    );
    expect(defaultByType['map']!.settings['showAirspace'], isTrue);
    expect(defaultByType['vario']!.settings['liquidGlass'], isTrue);
    expect(
      defaultByType['flight_button']!.settings['showRecordingStats'],
      isTrue,
    );

    expect(landingControls, hasLength(3));
    expect(
      landingByType.keys,
      containsAll([
        'default_landing_waypoint',
        'nearest_landing_waypoint',
        'map',
      ]),
    );
    expect(landingByType['default_landing_waypoint']!.row, 0);
    expect(landingByType['nearest_landing_waypoint']!.row, 8);
    expect(landingByType['map']!.row, 16);
    expect(landingByType['map']!.rows, 10);
    expect(landingByType['map']!.settings['tracklogMinutes'], 30.0);
    expect(landingByType['map']!.settings['showBearing'], isTrue);
    expect(landingByType['map']!.settings['showTakeoffLine'], isTrue);

    expect(spectatorControls, hasLength(1));
    expect(spectatorByType.keys, ['map']);
    expect(spectatorByType['map']!.col, 0);
    expect(spectatorByType['map']!.row, 0);
    expect(spectatorByType['map']!.cols, 12);
    expect(spectatorByType['map']!.rows, 26);
    expect(spectatorByType['map']!.settings['showNorth'], isTrue);
    expect(spectatorByType['map']!.settings['showTask'], isTrue);
    expect(spectatorByType['map']!.settings['showTrack'], isFalse);
    expect(spectatorByType['map']!.settings['mapVarioLiftDecimals'], '0-6');
  });

  testWidgets('edit menu offers and applies each imported page template', (
    tester,
  ) async {
    PageLayoutTemplate? selectedTemplate;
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
            onApplyPageTemplate: (template) => selectedTemplate = template,
            pageTemplates: DashboardPageTemplates.builtIn(l10n),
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

    await tester.tap(find.byType(DropdownButton<PageLayoutTemplate>));
    await tester.pumpAndSettle();
    expect(find.text('Default'), findsOneWidget);
    expect(find.text('Land'), findsOneWidget);
    expect(find.text('Competition spectator'), findsOneWidget);
    expect(find.text(l10n.defaultDashboardNavigation), findsNothing);
    await tester.tap(find.text('Competition spectator'));
    await tester.pumpAndSettle();

    expect(selectedTemplate?.title, 'Competition spectator');
    expect(selectedTemplate?.sourceControls, isNotEmpty);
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
    // The built-in templates are not offered while a server layout is selected.
    expect(find.text('Competition spectator'), findsNothing);

    await tester.tap(find.text('Page 2'));
    await tester.pumpAndSettle();
    expect(selectedTemplate?.title, 'Page 2');
  });
}

List<PlacedControl> _createControls(DashboardPageTemplate template) {
  var sequence = 0;
  return DashboardPageTemplates.createControls(
    template: template,
    viewport: const Size(384, 832),
    gridSize: 32,
    nextInstanceId: () => 'template_${sequence++}',
  );
}
