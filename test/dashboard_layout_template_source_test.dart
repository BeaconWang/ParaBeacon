import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:parabeacon/controls/dash_page.dart';
import 'package:parabeacon/data/dashboard_layout_remote_service.dart';
import 'package:parabeacon/data/dashboard_layout_template_source.dart';
import 'package:parabeacon/data/dashboard_page_templates.dart';
import 'package:parabeacon/data/layout_store.dart';
import 'package:parabeacon/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _endpoint = Uri.parse('https://example.com/api/v1/dashboard-layouts');

RemoteDashboardLayout _layout(
  String id, {
  required String owner,
  required String name,
  int likeCount = 0,
}) => RemoteDashboardLayout(
  id: id,
  name: name,
  gridSize: 32,
  pageTitles: const ['Flight'],
  owner: owner,
  likeCount: likeCount,
);

Map<String, dynamic> _bundle() => {
  'format': 'parabeacon.dashboard',
  'version': 1,
  'gridSize': 32,
  'currentPage': 0,
  'pages': [
    {'id': 'page_0', 'title': 'Flight', 'controls': <Object>[]},
  ],
};

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('defaults to the most liked layout and remembers the choice', () async {
    final source = DashboardLayoutTemplateSource.createForTest();
    await source.ensureLoaded();
    expect(source.selection, isNull);

    await source.selectMostLiked([
      _layout('layout_1', owner: 'cloud_nine', name: 'Quiet', likeCount: 2),
      _layout('layout_2', owner: 'sky_rider', name: 'Popular', likeCount: 9),
    ]);
    expect(source.selection?.id, 'layout_2');
    expect(source.selection?.owner, 'sky_rider');
    expect(source.selection?.name, 'Popular');

    // The choice survives a restart.
    final reloaded = DashboardLayoutTemplateSource.createForTest();
    await reloaded.ensureLoaded();
    expect(reloaded.selection?.id, 'layout_2');
    expect(reloaded.selection?.owner, 'sky_rider');
  });

  test('keeps an explicit selection when it is still offered', () async {
    final source = DashboardLayoutTemplateSource.createForTest();
    await source.select(
      const TemplateLayoutRef(
        id: 'layout_1',
        owner: 'cloud_nine',
        name: 'Mine',
      ),
    );

    await source.selectMostLiked([
      _layout('layout_1', owner: 'cloud_nine', name: 'Mine', likeCount: 2),
      _layout('layout_2', owner: 'sky_rider', name: 'Popular', likeCount: 9),
    ]);
    expect(source.selection?.id, 'layout_1');

    await source.select(null);
    expect(source.selection, isNull);
    final reloaded = DashboardLayoutTemplateSource.createForTest();
    await reloaded.ensureLoaded();
    expect(reloaded.selection, isNull);
  });

  test('downloads the selected layout once and caches it', () async {
    var requests = 0;
    final remote = DashboardLayoutRemoteService(
      client: MockClient((request) async {
        requests++;
        return http.Response(
          jsonEncode({
            'layout': {
              'id': 'layout_1',
              'name': 'Shared',
              'owner': 'cloud_nine',
              'grid_size': 32,
              'page_titles': ['Flight'],
              'bundle': _bundle(),
            },
          }),
          200,
        );
      }),
      endpoint: _endpoint,
      authorizationHeadersOverride: () async => const {},
    );
    final source = DashboardLayoutTemplateSource.createForTest(remote: remote);
    await source.select(
      const TemplateLayoutRef(
        id: 'layout_1',
        owner: 'cloud_nine',
        name: 'Shared',
      ),
    );

    final first = await source.loadSelectedLayout();
    expect(first, isNotNull);
    expect(first!.pages.single.title, 'Flight');
    expect(requests, 1);

    final cached = await source.loadSelectedLayout();
    expect(identical(cached, first), isTrue);
    expect(requests, 1);

    await source.loadSelectedLayout(refresh: true);
    expect(requests, 2);
  });

  test('offers one template per page of the selected layout', () async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    final layout = SavedLayout(
      pages: [
        DashPage(id: 'page_0', title: 'Flight'),
        DashPage(id: 'page_1'),
      ],
      gridSize: 32,
      currentPage: 0,
    );

    final templates = DashboardPageTemplates.fromLayout(
      layout: layout,
      layoutName: 'Shared',
      l10n: l10n,
    );

    expect(templates, hasLength(2));
    expect(templates.first.title, 'Flight');
    expect(templates.first.description, '0 controls');
    expect(templates.last.title, l10n.dashboardLayoutUntitledPage(2));
  });
}
