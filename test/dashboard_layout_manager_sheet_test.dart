import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:parabeacon/controls/app_notice.dart';
import 'package:parabeacon/controls/control_catalog.dart';
import 'package:parabeacon/controls/dash_page.dart';
import 'package:parabeacon/controls/dashboard_layout_manager_sheet.dart';
import 'package:parabeacon/controls/placed_control.dart';
import 'package:parabeacon/data/dashboard_layout_library.dart';
import 'package:parabeacon/data/dashboard_layout_remote_service.dart';
import 'package:parabeacon/data/dashboard_layout_template_source.dart';
import 'package:parabeacon/data/layout_config_io.dart';
import 'package:parabeacon/data/layout_store.dart';
import 'package:parabeacon/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

PlacedControl _altitudeControl() => PlacedControl(
  instanceId: 'ctrl_0',
  type: ControlCatalog.byId('altitude')!,
  col: 0,
  row: 0,
  cols: 4,
  rows: 3,
);

SavedLayout _sampleLayout() => SavedLayout(
  pages: [
    DashPage(id: 'page_0', title: 'Flight', controls: [_altitudeControl()]),
  ],
  gridSize: 32,
  currentPage: 0,
);

SavedLayout _twoPageLayout() => SavedLayout(
  pages: [
    DashPage(id: 'page_0', title: 'Flight', controls: [_altitudeControl()]),
    DashPage(id: 'page_1', title: 'Second'),
  ],
  gridSize: 32,
  currentPage: 0,
);

/// A filled action button inside the top-most dialog (the sheet itself also has
/// buttons with the same labels).
Finder _dialogButton(String label) => find.descendant(
  of: find.byType(AlertDialog),
  matching: find.widgetWithText(FilledButton, label),
);

/// The dialog's text field (the sheet has a search field of its own).
Finder _dialogField() => find.descendant(
  of: find.byType(AlertDialog),
  matching: find.byType(TextField),
);

/// Advances animations without requiring the tree to become idle: the sheet
/// shows indeterminate progress indicators while it fetches server layouts,
/// which never "settle".
Future<void> _advance(WidgetTester tester) async {
  for (var index = 0; index < 12; index++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Widget _host({
  required Future<void> Function(SavedLayout) onApplyLayout,
  Future<void> Function(SavedLayout layout, int pageIndex)? onApplyPage,
  Future<void> Function(int pageIndex, String? title)? onRenameCurrentPage,
  SavedLayout Function()? currentLayout,
  DashboardLayoutRemoteService? remoteService,
  DashboardLayoutTemplateSource? templateSource,
}) {
  return MaterialApp(
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    home: Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => showDashboardLayoutManagerSheet(
            context,
            currentLayout: currentLayout ?? _sampleLayout,
            onApplyLayout: onApplyLayout,
            onApplyPage: onApplyPage ?? (_, _) async {},
            onRenameCurrentPage: onRenameCurrentPage ?? (_, _) async {},
            remoteService: remoteService,
            templateSource: templateSource,
          ),
          child: const Text('open'),
        ),
      ),
    ),
  );
}

Map<String, dynamic> _summary(String id, {String name = 'Saved'}) => {
  'id': id,
  'name': name,
  'grid_size': 32,
  'page_count': 1,
  'page_titles': ['Flight'],
  'created_at': '2026-01-01T00:00:00Z',
  'updated_at': '2026-01-02T03:04:05Z',
};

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
    // Page files (import/export) moved here from Preferences.
    expect(find.text('Import dashboard layout'), findsOneWidget);
    expect(find.text('Export dashboard layout'), findsOneWidget);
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
    await tester.pumpWidget(
      _host(onApplyLayout: (layout) async => applied = layout),
    );
    await tester.tap(find.text('open'));
    await _advance(tester);

    await tester.tap(find.text('Save current layout'));
    await _advance(tester);
    await tester.enterText(_dialogField(), 'Widget layout');
    await tester.tap(_dialogButton('Save'));
    await _advance(tester);

    expect(DashboardLayoutLibrary.instance.layouts, hasLength(1));
    expect(
      DashboardLayoutLibrary.instance.layouts.single.name,
      'Widget layout',
    );
    expect(find.text('Widget layout'), findsOneWidget);

    // Expand the stored layout, then apply it.
    await tester.ensureVisible(find.text('Widget layout'));
    await tester.tap(find.text('Widget layout'));
    await _advance(tester);
    expect(find.text('Apply to dashboard'), findsOneWidget);

    await tester.tap(find.text('Apply to dashboard'));
    await _advance(tester);
    await tester.tap(_dialogButton('Apply to dashboard'));
    await _advance(tester);

    expect(applied, isNotNull);
    expect(applied!.pages.single.title, 'Flight');
    expect(find.text('Dashboard layouts'), findsNothing);
    AppNotice.clear();
  });

  testWidgets('applies a single page to the page being viewed', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await DashboardLayoutLibrary.instance.add(
      name: 'Two pages',
      layout: _twoPageLayout(),
    );

    SavedLayout? wholeLayout;
    (SavedLayout, int)? appliedPage;
    await tester.pumpWidget(
      _host(
        onApplyLayout: (layout) async => wholeLayout = layout,
        onApplyPage: (layout, pageIndex) async =>
            appliedPage = (layout, pageIndex),
      ),
    );
    await tester.tap(find.text('open'));
    await _advance(tester);

    await tester.ensureVisible(find.text('Two pages'));
    await tester.tap(find.text('Two pages'));
    await _advance(tester);
    await tester.tap(find.text('Apply to dashboard'));
    await _advance(tester);

    expect(find.text('Apply layout'), findsOneWidget);
    await tester.tap(find.text('This page only'));
    await _advance(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Second'),
      ),
    );
    await _advance(tester);
    await tester.tap(_dialogButton('Apply to dashboard'));
    await _advance(tester);

    expect(wholeLayout, isNull);
    expect(appliedPage, isNotNull);
    expect(appliedPage!.$2, 1);
    expect(appliedPage!.$1.pages, hasLength(2));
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
    await tester.enterText(_dialogField(), 'New name');
    await tester.tap(_dialogButton('Save'));
    await _advance(tester);

    expect(find.text('New name'), findsOneWidget);
    expect(DashboardLayoutLibrary.instance.layouts.single.name, 'New name');
    AppNotice.clear();
  });

  testWidgets('renames a page of the current dashboard', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    (int, String?)? renamed;
    await tester.pumpWidget(
      _host(
        onApplyLayout: (_) async {},
        onRenameCurrentPage: (index, title) async => renamed = (index, title),
      ),
    );
    await tester.tap(find.text('open'));
    await _advance(tester);

    await tester.tap(find.byIcon(Icons.edit_outlined).first);
    await _advance(tester);
    await tester.enterText(_dialogField(), 'Climb');
    await tester.tap(_dialogButton('Save'));
    await _advance(tester);

    expect(renamed, isNotNull);
    expect(renamed!.$1, 0);
    expect(renamed!.$2, 'Climb');
    AppNotice.clear();
  });

  testWidgets('renames a page inside a stored layout', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await DashboardLayoutLibrary.instance.add(
      name: 'Stored',
      layout: _sampleLayout(),
    );

    await tester.pumpWidget(_host(onApplyLayout: (_) async {}));
    await tester.tap(find.text('open'));
    await _advance(tester);

    await tester.ensureVisible(find.text('Stored'));
    await tester.tap(find.text('Stored'));
    await _advance(tester);
    await tester.tap(find.byIcon(Icons.edit_outlined).last);
    await _advance(tester);
    await tester.enterText(_dialogField(), 'Thermals');
    await tester.tap(_dialogButton('Save'));
    await _advance(tester);

    final stored = DashboardLayoutLibrary.instance.layouts.single;
    expect(stored.layout.pages.single.title, 'Thermals');
    AppNotice.clear();
  });

  testWidgets('uploads only the selected pages', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    Map<String, dynamic>? posted;
    final remote = DashboardLayoutRemoteService(
      client: MockClient((request) async {
        posted = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'layout': _summary(
              posted!['id'] as String,
              name: posted!['name'] as String,
            ),
          }),
          201,
        );
      }),
      endpoint: Uri.parse('https://example.com/api/v1/dashboard-layouts'),
      authorizationHeadersOverride: () async => {'Authorization': 'Bearer t'},
    );

    await tester.pumpWidget(
      _host(
        currentLayout: _twoPageLayout,
        onApplyLayout: (_) async {},
        remoteService: remote,
      ),
    );
    await tester.tap(find.text('open'));
    await _advance(tester);

    await tester.tap(find.text('Upload'));
    await _advance(tester);
    expect(find.text('Pages to upload'), findsOneWidget);

    // Drop the second page from the upload.
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Second'));
    await _advance(tester);
    await tester.tap(_dialogButton('Upload'));
    await _advance(tester);
    // Confirmation dialog.
    await tester.tap(_dialogButton('Upload'));
    await _advance(tester);

    expect(posted, isNotNull);
    final bundle = posted!['bundle'] as Map<String, dynamic>;
    final pages = bundle['pages'] as List;
    expect(pages, hasLength(1));
    expect((pages.single as Map<String, dynamic>)['title'], 'Flight');
    AppNotice.clear();
  });

  testWidgets('selects the most liked server layout as the template source', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final remote = DashboardLayoutRemoteService(
      client: MockClient((request) async {
        return http.Response(
          jsonEncode({
            'layouts': [
              {
                ..._summary('layout_1', name: 'Few likes'),
                'owner': 'cloud_nine',
                'like_count': 2,
              },
              {
                ..._summary('layout_2', name: 'Most liked'),
                'owner': 'sky_rider',
                'like_count': 9,
              },
            ],
          }),
          200,
        );
      }),
      endpoint: Uri.parse('https://example.com/api/v1/dashboard-layouts'),
      authorizationHeadersOverride: () async => {'Authorization': 'Bearer t'},
    );
    final templateSource = DashboardLayoutTemplateSource.createForTest();

    await tester.pumpWidget(
      _host(
        onApplyLayout: (_) async {},
        remoteService: remote,
        templateSource: templateSource,
      ),
    );
    await tester.tap(find.text('open'));
    await _advance(tester);
    await tester.dragUntilVisible(
      find.text('Most liked'),
      find.byType(ListView),
      const Offset(0, -200),
    );
    await _advance(tester);

    // The most liked layout is preselected.
    expect(templateSource.selection?.id, 'layout_2');
    expect(templateSource.selection?.owner, 'sky_rider');
    expect(find.byIcon(Icons.check_circle), findsOneWidget);

    // Picking another layout makes it the template source.
    await tester.tap(find.byIcon(Icons.radio_button_unchecked).first);
    await _advance(tester);
    expect(templateSource.selection?.id, 'layout_1');
    expect(templateSource.selection?.owner, 'cloud_nine');
    AppNotice.clear();
  });

  testWidgets('shows apply counts and lets owners edit server layouts', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    Map<String, dynamic>? posted;
    final remote = DashboardLayoutRemoteService(
      client: MockClient((request) async {
        if (request.method == 'POST') {
          posted = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'layout': {
                ..._summary(
                  posted!['id'] as String,
                  name: posted!['name'] as String,
                ),
                'owner': 'sky_rider',
                'is_mine': true,
                'like_count': 5,
                'apply_count': 7,
              },
            }),
            201,
          );
        }
        return http.Response(
          jsonEncode({
            'layouts': [
              {
                ..._summary('layout_mine', name: 'Mine'),
                'owner': 'sky_rider',
                'is_mine': true,
                'like_count': 5,
                'apply_count': 7,
              },
              {
                ..._summary('layout_other', name: 'Other'),
                'owner': 'cloud_nine',
                'is_mine': false,
                'like_count': 1,
                'apply_count': 2,
              },
            ],
          }),
          200,
        );
      }),
      endpoint: Uri.parse('https://example.com/api/v1/dashboard-layouts'),
      authorizationHeadersOverride: () async => {'Authorization': 'Bearer t'},
    );

    await tester.pumpWidget(
      _host(
        currentLayout: _twoPageLayout,
        onApplyLayout: (_) async {},
        remoteService: remote,
      ),
    );
    await tester.tap(find.text('open'));
    await _advance(tester);
    await tester.dragUntilVisible(
      find.text('Other'),
      find.byType(ListView),
      const Offset(0, -200),
    );
    await _advance(tester);

    expect(find.byTooltip('Applied 7 times'), findsOneWidget);
    expect(find.byTooltip('Applied 2 times'), findsOneWidget);

    // Non-owners only get the Apply action.
    await tester.tap(find.text('Other'));
    await _advance(tester);
    expect(find.text('Rename'), findsNothing);
    expect(find.text('Delete'), findsNothing);
    expect(find.text('Update with current dashboard'), findsNothing);
    await tester.tap(find.text('Other'));
    await _advance(tester);

    // Owners can update the stored layout with the current dashboard.
    await tester.tap(find.text('Mine'));
    await _advance(tester);
    expect(find.text('Rename'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
    final updateAction = find.text('Update with current dashboard');
    expect(updateAction, findsOneWidget);
    await tester.ensureVisible(updateAction);
    await _advance(tester);
    await tester.tap(updateAction);
    await _advance(tester);
    await tester.tap(_dialogButton('Update with current dashboard'));
    await _advance(tester);

    expect(posted, isNotNull);
    expect(posted!['id'], 'layout_mine');
    expect(posted!['name'], 'Mine');
    final pages = (posted!['bundle'] as Map<String, dynamic>)['pages'] as List;
    expect(pages, hasLength(2));
    AppNotice.clear();
  });

  testWidgets('records an apply when applying a server layout', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final bundle = LayoutConfigIO.instance.buildBundleMap(_twoPageLayout());
    final appliedRequests = <Uri>[];
    final remote = DashboardLayoutRemoteService(
      client: MockClient((request) async {
        if (request.method == 'POST' && request.url.path.endsWith('/apply')) {
          appliedRequests.add(request.url);
          return http.Response(
            jsonEncode({
              'layout': {
                ..._summary('layout_other', name: 'Other'),
                'owner': 'cloud_nine',
                'apply_count': 3,
              },
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/dashboard-layouts/layout_other')) {
          return http.Response(
            jsonEncode({
              'layout': {
                ..._summary('layout_other', name: 'Other'),
                'owner': 'cloud_nine',
                'bundle': bundle,
              },
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'layouts': [
              {
                ..._summary('layout_other', name: 'Other'),
                'owner': 'cloud_nine',
                'is_mine': false,
                'apply_count': 2,
              },
            ],
          }),
          200,
        );
      }),
      endpoint: Uri.parse('https://example.com/api/v1/dashboard-layouts'),
      authorizationHeadersOverride: () async => {'Authorization': 'Bearer t'},
    );

    SavedLayout? applied;
    await tester.pumpWidget(
      _host(
        onApplyLayout: (layout) async => applied = layout,
        remoteService: remote,
      ),
    );
    await tester.tap(find.text('open'));
    await _advance(tester);
    await tester.dragUntilVisible(
      find.text('Other'),
      find.byType(ListView),
      const Offset(0, -200),
    );
    await _advance(tester);

    await tester.tap(find.text('Other'));
    await _advance(tester);
    final applyAction = find.text('Apply to dashboard');
    await tester.ensureVisible(applyAction);
    await _advance(tester);
    await tester.tap(applyAction);
    await _advance(tester);
    await tester.tap(_dialogButton('Apply to dashboard'));
    await _advance(tester);

    expect(applied, isNotNull);
    expect(appliedRequests, hasLength(1));
    expect(
      appliedRequests.single.path,
      '/api/v1/dashboard-layouts/layout_other/apply',
    );
    expect(appliedRequests.single.queryParameters['owner'], 'cloud_nine');
    AppNotice.clear();
  });
}
