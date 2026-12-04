import 'dart:convert';

import 'package:flutter/material.dart';

import '../controls/dash_page.dart';
import '../controls/placed_control.dart';
import '../l10n/app_localizations.dart';
import 'imported_page_template_data.dart';
import 'layout_store.dart';
import 'map_source.dart' show defaultMapSourceIdForLocale;

enum DashboardPageTemplate { defaultLayout, land, competitionSpectator }

extension DashboardPageTemplateDetails on DashboardPageTemplate {
  IconData get icon => switch (this) {
    DashboardPageTemplate.defaultLayout => Icons.dashboard_outlined,
    DashboardPageTemplate.land => Icons.flight_land,
    DashboardPageTemplate.competitionSpectator => Icons.flag_outlined,
  };

  String titleOf(AppLocalizations _) => switch (this) {
    DashboardPageTemplate.defaultLayout => 'Default',
    DashboardPageTemplate.land => 'Land',
    DashboardPageTemplate.competitionSpectator => 'Competition spectator',
  };

  String descriptionOf(AppLocalizations l10n) => switch (this) {
    DashboardPageTemplate.defaultLayout =>
      l10n.dashboardTemplateFlightDescription,
    DashboardPageTemplate.land => l10n.dashboardTemplateLandingDescription,
    DashboardPageTemplate.competitionSpectator =>
      'Competition map and task view',
  };
}

/// One ready-to-apply page layout offered by the "Page layout template" chooser.
///
/// Built-in templates come from [DashboardPageTemplate]; when a dashboard
/// layout is selected on the ParaBeacon Server its pages are offered instead.
@immutable
class PageLayoutTemplate {
  const PageLayoutTemplate({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.sourceControls,
  });

  final String id;
  final String title;
  final String description;
  final IconData icon;

  /// Controls in the template's own grid coordinates; they are rescaled to the
  /// device grid when the template is applied.
  final List<PlacedControl> sourceControls;
}

class DashboardPageTemplates {
  const DashboardPageTemplates._();

  static const List<DashboardPageTemplate> all = DashboardPageTemplate.values;

  static final Map<DashboardPageTemplate, List<PlacedControl>> _sourceControls =
      {
        for (final template in all)
          template: _loadSourceControls(
            pageTemplatesJson,
            _templatePageIndex(template),
          ),
      };

  static int _templatePageIndex(DashboardPageTemplate template) =>
      switch (template) {
        DashboardPageTemplate.defaultLayout => 0,
        DashboardPageTemplate.land => 1,
        DashboardPageTemplate.competitionSpectator => 2,
      };

  static List<PlacedControl> _loadSourceControls(String json, int pageIndex) {
    final bundle = jsonDecode(json) as Map<String, dynamic>;
    final pages = bundle['pages'] as List<dynamic>;
    final page = pages[pageIndex] as Map<String, dynamic>;
    final controls = page['controls'] as List<dynamic>;
    return controls
        .map((control) {
          final json = Map<String, dynamic>.from(control as Map);
          if (json['typeId'] == 'map' && json['settings'] is Map) {
            final settings = Map<String, dynamic>.from(json['settings'] as Map);
            settings['tileSource'] = defaultMapSourceIdForLocale();
            json['settings'] = settings;
          }
          return PlacedControl.fromJson(json);
        })
        .whereType<PlacedControl>()
        .toList(growable: false);
  }

  /// The built-in templates, shown when no server layout is selected.
  static List<PageLayoutTemplate> builtIn(AppLocalizations l10n) => all
      .map(
        (template) => PageLayoutTemplate(
          id: 'builtin.${template.name}',
          title: template.titleOf(l10n),
          description: template.descriptionOf(l10n),
          icon: template.icon,
          sourceControls: _sourceControls[template]!,
        ),
      )
      .toList(growable: false);

  /// One template per page of [layout], so the chooser offers exactly the pages
  /// of the dashboard layout selected on the ParaBeacon Server.
  static List<PageLayoutTemplate> fromLayout({
    required SavedLayout layout,
    required String layoutName,
    required AppLocalizations l10n,
  }) => [
    for (var index = 0; index < layout.pages.length; index++)
      PageLayoutTemplate(
        id: 'server.$index',
        title: _pageTemplateTitle(layout.pages[index], index, l10n),
        description: l10n.pageTemplateControlCount(
          layout.pages[index].controls.length,
        ),
        icon: layout.pages[index].icon,
        sourceControls: layout.pages[index].controls,
      ),
  ];

  static String _pageTemplateTitle(
    DashPage page,
    int index,
    AppLocalizations l10n,
  ) {
    final title = page.title?.trim();
    if (title != null && title.isNotEmpty) return title;
    return l10n.dashboardLayoutUntitledPage(index + 1);
  }

  /// Rescales [PageLayoutTemplate.sourceControls] onto the device grid.
  static List<PlacedControl> createControlsFor({
    required PageLayoutTemplate template,
    required Size viewport,
    required double gridSize,
    required String Function() nextInstanceId,
  }) => _createControls(
    sourceControls: template.sourceControls,
    compactPriority: _compactPriorityFor(template.sourceControls),
    viewport: viewport,
    gridSize: gridSize,
    nextInstanceId: nextInstanceId,
  );

  static List<PlacedControl> createControls({
    required DashboardPageTemplate template,
    required Size viewport,
    required double gridSize,
    required String Function() nextInstanceId,
  }) => _createControls(
    sourceControls: _sourceControls[template]!,
    compactPriority: _compactPriorityOf(template),
    viewport: viewport,
    gridSize: gridSize,
    nextInstanceId: nextInstanceId,
  );

  static List<PlacedControl> _createControls({
    required List<PlacedControl> sourceControls,
    required List<String> compactPriority,
    required Size viewport,
    required double gridSize,
    required String Function() nextInstanceId,
  }) {
    final cols = (viewport.width / gridSize).round().clamp(1, 1000);
    final rows = (viewport.height / gridSize).round().clamp(1, 1000);
    final columnEdges = _edgesFor(
      sourceControls,
      (control) => [control.col, control.col + control.cols],
    );
    final rowEdges = _edgesFor(
      sourceControls,
      (control) => [control.row, control.row + control.rows],
    );
    final mappedColumns = _mapEdges(columnEdges, cols);
    final mappedRows = _mapEdges(rowEdges, rows);

    if (mappedColumns == null || mappedRows == null) {
      return _createCompactControls(
        priority: compactPriority,
        sourceControls: sourceControls,
        cols: cols,
        rows: rows,
        nextInstanceId: nextInstanceId,
      );
    }

    return sourceControls
        .map(
          (source) => _copyControl(
            source,
            instanceId: nextInstanceId(),
            col: mappedColumns[source.col]!,
            row: mappedRows[source.row]!,
            cols:
                mappedColumns[source.col + source.cols]! -
                mappedColumns[source.col]!,
            rows:
                mappedRows[source.row + source.rows]! - mappedRows[source.row]!,
          ),
        )
        .toList(growable: false);
  }

  /// Compact-layout preference for an arbitrary page: the map keeps its space,
  /// then the remaining controls in page order.
  static List<String> _compactPriorityFor(List<PlacedControl> controls) {
    final priority = <String>[];
    for (final control in controls) {
      if (!priority.contains(control.type.id)) priority.add(control.type.id);
    }
    if (priority.remove('map')) priority.insert(0, 'map');
    return priority;
  }

  static List<String> _compactPriorityOf(DashboardPageTemplate template) =>
      switch (template) {
        DashboardPageTemplate.defaultLayout => const [
          'status_line',
          'map',
          'flight_button',
          'vario',
          'compass_wind',
          'vertical_graph',
        ],
        DashboardPageTemplate.land => const [
          'map',
          'default_landing_waypoint',
          'nearest_landing_waypoint',
        ],
        DashboardPageTemplate.competitionSpectator => const ['map'],
      };

  static List<DashPage> createPages({
    required AppLocalizations l10n,
    required Size viewport,
    required double gridSize,
    required String Function() nextPageId,
    required String Function() nextInstanceId,
  }) => all
      .map(
        (template) => DashPage(
          id: nextPageId(),
          icon: template.icon,
          title: template.titleOf(l10n),
          controls: createControls(
            template: template,
            viewport: viewport,
            gridSize: gridSize,
            nextInstanceId: nextInstanceId,
          ),
        ),
      )
      .toList(growable: false);

  static List<int> _edgesFor(
    List<PlacedControl> controls,
    List<int> Function(PlacedControl) edgesForControl,
  ) {
    final edges = <int>{};
    for (final control in controls) {
      edges.addAll(edgesForControl(control));
    }
    return edges.toList()..sort();
  }

  static Map<int, int>? _mapEdges(List<int> edges, int targetExtent) {
    if (edges.length < 2 || targetExtent < edges.length - 1) return null;
    final sourceExtent = edges.last;
    if (sourceExtent <= 0) return null;

    final mapped = <int, int>{};
    for (var index = 0; index < edges.length; index++) {
      final edge = edges[index];
      final minValue = index == 0 ? 0 : mapped[edges[index - 1]]! + 1;
      final maxValue = targetExtent - (edges.length - index - 1);
      final preferred = (edge * targetExtent / sourceExtent).round();
      mapped[edge] = preferred.clamp(minValue, maxValue);
    }
    return mapped;
  }

  static List<PlacedControl> _createCompactControls({
    required List<String> priority,
    required List<PlacedControl> sourceControls,
    required int cols,
    required int rows,
    required String Function() nextInstanceId,
  }) {
    final controlsByType = {
      for (final control in sourceControls) control.type.id: control,
    };
    final visible = priority
        .map((typeId) => controlsByType[typeId])
        .whereType<PlacedControl>()
        .take(rows)
        .toList(growable: false);
    if (visible.isEmpty) return const [];

    final expandedIndex = visible.indexWhere(
      (control) => control.type.id == 'map',
    );
    final targetIndex = expandedIndex < 0 ? 0 : expandedIndex;
    final extraRows = rows - visible.length;
    var row = 0;
    final result = <PlacedControl>[];
    for (var index = 0; index < visible.length; index++) {
      final height = index == targetIndex ? 1 + extraRows : 1;
      result.add(
        _copyControl(
          visible[index],
          instanceId: nextInstanceId(),
          col: 0,
          row: row,
          cols: cols,
          rows: height,
        ),
      );
      row += height;
    }
    return result;
  }

  static PlacedControl _copyControl(
    PlacedControl source, {
    required String instanceId,
    required int col,
    required int row,
    required int cols,
    required int rows,
  }) {
    final settings = Map<String, dynamic>.from(source.settings);
    if (source.type.id == 'map') {
      settings['tileSource'] = defaultMapSourceIdForLocale();
    }
    return PlacedControl(
      instanceId: instanceId,
      type: source.type,
      col: col,
      row: row,
      cols: cols,
      rows: rows,
      settings: settings,
    );
  }
}
