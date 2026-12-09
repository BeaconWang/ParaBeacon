import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../data/airspace_editor_formats.dart';
import '../data/airspace_editor_store.dart';
import '../data/airspace_server_sync_service.dart';
import '../data/flight_data_provider.dart';
import '../data/gcj02.dart';
import '../data/map_tile_cache.dart';
import '../data/map_view_source_settings.dart';
import '../data/offline_tiles_service.dart';
import '../l10n/app_localizations.dart';
import 'airspace_overlay.dart';
import 'app_notice.dart';
import 'map_control.dart' show MapTileSource, MapTileSources;
import 'sheet_notice_host.dart';

/// Full-screen airspace editor: draw polygons/circles on a tactical grid or an
/// optional raster basemap, nudge vertices in WGS-84, manage the local library,
/// and exchange OpenAir or GeoJSON.
Future<void> showAirspaceEditorSheet(BuildContext context) async {
  await AirspaceEditorStore.instance.load();
  await MapViewSourceSettings.instance.load();
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(),
    constraints: const BoxConstraints.expand(),
    builder: (context) => const SheetNoticeHost(child: AirspaceEditorSheet()),
  );
}

enum _MapTool { select, polygon, circle }

enum _LibraryFilter { all, ctrTma, rpd, gq }

enum _DrawerPane { properties, vertices }

class AirspaceEditorSheet extends StatefulWidget {
  const AirspaceEditorSheet({super.key});

  @override
  State<AirspaceEditorSheet> createState() => _AirspaceEditorSheetState();
}

class _AirspaceEditorSheetState extends State<AirspaceEditorSheet> {
  final GlobalKey<_AirspaceMapViewState> _mapKey =
      GlobalKey<_AirspaceMapViewState>();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _importController = TextEditingController();
  final ValueNotifier<AirspacePoint?> _pointer = ValueNotifier(null);
  final ValueNotifier<double> _metersPerPixel = ValueNotifier(45);

  late List<AirspaceEntry> _entries;
  AirspacePoint _initialCenter = const AirspacePoint(
    latitude: 46.5197,
    longitude: 6.6323,
  );

  int _tabIndex = 0;
  _MapTool _tool = _MapTool.select;
  final List<AirspacePoint> _draft = [];
  String? _selectedId;
  int _selectedVertex = 0;
  String? _editingId;
  bool _drawerOpen = false;
  bool _feet = false;
  bool _batchMode = false;
  final Set<String> _batchSelected = <String>{};
  _LibraryFilter _filter = _LibraryFilter.all;
  bool _geojson = false;
  List<String> _exportIds = const [];
  bool _applyingFromServer = false;
  bool _centerResolved = false;
  late String _sourceId;

  /// Cached per-tab payloads. The three tabs sit in an IndexedStack and are
  /// rebuilt together, so the O(library) parts (filtering, export preview) are
  /// refreshed only while their tab is showing.
  List<AirspaceEntry>? _libraryFilterCache;
  String? _exportPreviewCache;

  @override
  void initState() {
    super.initState();
    _entries = List<AirspaceEntry>.of(AirspaceEditorStore.instance.entries);
    _sourceId = MapViewSourceSettings.instance.airspaceSourceId;
  }

  MapTileSource get _source => MapTileSources.byId(_sourceId);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_centerResolved) return;
    _centerResolved = true;
    try {
      final data = FlightDataProvider.transformerOf(context).data;
      if (data.hasFix) {
        _initialCenter = AirspacePoint(
          latitude: data.latitude,
          longitude: data.longitude,
        );
      }
    } catch (_) {
      // No flight data provider (e.g. standalone tests): keep the fallback.
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _importController.dispose();
    _pointer.dispose();
    _metersPerPixel.dispose();
    super.dispose();
  }

  AirspaceEntry? get _selectedEntry => _entryById(_selectedId);

  AirspaceEntry? get _editingEntry => _entryById(_editingId);

  AirspaceEntry? _entryById(String? id) {
    if (id == null) return null;
    for (final entry in _entries) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  int _indexOf(String id) => _entries.indexWhere((entry) => entry.id == id);

  Future<void> _persist() => AirspaceEditorStore.instance.replaceAll(_entries);

  void _notify(String message) => AppNotice.show(message);

  void _replaceEntry(AirspaceEntry entry, {bool persist = true}) {
    final index = _indexOf(entry.id);
    if (index < 0) return;
    setState(() => _entries[index] = entry);
    if (persist) unawaited(_persist());
  }

  void _setTool(_MapTool tool) {
    setState(() {
      _tool = tool;
      _draft.clear();
      if (tool != _MapTool.select) {
        _selectedId = null;
        _editingId = null;
        _drawerOpen = false;
      }
    });
  }

  void _selectEntry(String id) {
    setState(() {
      _selectedId = id;
      _selectedVertex = 0;
      _tool = _MapTool.select;
    });
  }

  void _clearSelection() {
    if (_selectedId == null) return;
    setState(() {
      _selectedId = null;
      _selectedVertex = 0;
    });
  }

  void _openDrawer(String id) {
    setState(() {
      _editingId = id;
      _drawerOpen = true;
      _selectedId = id;
    });
  }

  void _closeDrawer() {
    setState(() => _drawerOpen = false);
  }

  // ── Basemap ───────────────────────────────────────────────────────────────

  void _selectSource(String id) {
    if (id == _sourceId) return;
    if (!MapTileSources.all.any((source) => source.id == id)) return;
    setState(() => _sourceId = id);
    unawaited(MapViewSourceSettings.instance.setAirspaceSourceId(id));
  }

  /// Localized name for a tile source; falls back to the catalog's own label
  /// for sources that have no translated entry yet.
  String _mapSourceLabel(AppLocalizations l10n, MapTileSource source) =>
      switch (source.id) {
        'none' => l10n.airspaceMapSourceGrid,
        'osm' => l10n.settingMapSourceOsm,
        'osmfr' => l10n.settingMapSourceOsmFr,
        'carto-dark' => l10n.settingMapSourceCartoDark,
        'carto-voyager' => l10n.settingMapSourceCartoVoyager,
        'google' => l10n.settingMapSourceGoogle,
        'google-sat' => l10n.settingMapSourceGoogleSat,
        'amap' => l10n.settingMapSourceAmap,
        'amap-sat' => l10n.settingMapSourceAmapSat,
        _ => source.label,
      };

  Widget _buildSourceSelector() {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final source = _source;
    final label = _mapSourceLabel(l10n, source);
    return PopupMenuButton<String>(
      tooltip: l10n.airspaceMapSource,
      initialValue: _sourceId,
      onSelected: _selectSource,
      position: PopupMenuPosition.under,
      itemBuilder: (context) => [
        for (final item in MapTileSources.all)
          PopupMenuItem<String>(
            value: item.id,
            child: Row(
              children: [
                Icon(
                  item.id == _sourceId
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 16,
                  color: item.id == _sourceId
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    _mapSourceLabel(l10n, item),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHigh.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.colorScheme.outlineVariant),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.layers_outlined,
              size: 16,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 5),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 132),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const Icon(Icons.arrow_drop_down, size: 16),
          ],
        ),
      ),
    );
  }

  // ── Map interactions ──────────────────────────────────────────────────────

  void _onCanvasTap(AirspacePoint point) {
    final l10n = AppLocalizations.of(context);
    if (_tool == _MapTool.polygon) {
      setState(() => _draft.add(point));
      return;
    }
    if (_tool == _MapTool.circle) {
      final entry = AirspaceEntry.create(
        name: l10n.airspaceDefaultCircleName(_entries.length + 1),
        airspaceClass: AirspaceClass.restricted,
        shape: AirspaceShape.circle,
        floorRef: AirspaceAltitudeRef.sfc,
        ceilingRef: AirspaceAltitudeRef.amsl,
        ceilingM: 1600,
        center: point,
        radiusKm: 4,
      );
      if (entry == null) return;
      setState(() {
        _entries.insert(0, entry);
        _selectedId = entry.id;
        _selectedVertex = 0;
        _editingId = entry.id;
        _drawerOpen = true;
        _tool = _MapTool.select;
      });
      unawaited(_persist());
      _notify(l10n.airspaceCircleCreated);
      return;
    }
    _clearSelection();
  }

  void _undoDraftPoint() {
    if (_draft.isEmpty) return;
    setState(() => _draft.removeLast());
  }

  void _finishDrawing() {
    final l10n = AppLocalizations.of(context);
    if (_tool == _MapTool.circle) {
      _setTool(_MapTool.select);
      return;
    }
    if (_draft.length < 3) {
      _notify(l10n.airspaceMinimumVertices);
      return;
    }
    final entry = AirspaceEntry.create(
      name: l10n.airspaceDefaultPolygonName(_entries.length + 1),
      airspaceClass: AirspaceClass.ctr,
      shape: AirspaceShape.polygon,
      floorRef: AirspaceAltitudeRef.sfc,
      ceilingRef: AirspaceAltitudeRef.amsl,
      ceilingM: 2000,
      points: List<AirspacePoint>.of(_draft),
    );
    if (entry == null) return;
    setState(() {
      _entries.insert(0, entry);
      _selectedId = entry.id;
      _selectedVertex = 0;
      _editingId = entry.id;
      _drawerOpen = true;
      _tool = _MapTool.select;
      _draft.clear();
    });
    unawaited(_persist());
    _notify(l10n.airspaceCreated(entry.name));
  }

  void _moveVertex(int index, AirspacePoint point) {
    final entry = _selectedEntry;
    if (entry == null || entry.isCircle) return;
    if (index < 0 || index >= entry.points.length) return;
    final points = List<AirspacePoint>.of(entry.points);
    points[index] = point;
    _replaceEntry(entry.copyWith(points: points), persist: false);
  }

  void _moveCircleCenter(AirspacePoint point) {
    final entry = _selectedEntry;
    if (entry == null || !entry.isCircle) return;
    _replaceEntry(entry.copyWith(center: point), persist: false);
  }

  void _resizeCircle(double radiusKm) {
    final entry = _selectedEntry;
    if (entry == null || !entry.isCircle) return;
    _replaceEntry(
      entry.copyWith(radiusKm: radiusKm.clamp(0.5, 15).toDouble()),
      persist: false,
    );
  }

  void _nudgeVertex(int deltaLat, int deltaLon) {
    final entry = _selectedEntry;
    if (entry == null || entry.isCircle) return;
    if (_selectedVertex >= entry.points.length) return;
    final point = entry.points[_selectedVertex];
    const step = 0.0005;
    final points = List<AirspacePoint>.of(entry.points);
    points[_selectedVertex] = AirspacePoint(
      latitude: (point.latitude + deltaLat * step).clamp(-90.0, 90.0),
      longitude: (point.longitude + deltaLon * step).clamp(-180.0, 180.0),
    );
    _replaceEntry(entry.copyWith(points: points));
  }

  void _insertEdgeMidpoint(int edgeIndex) {
    final l10n = AppLocalizations.of(context);
    final entry = _selectedEntry;
    if (entry == null || entry.isCircle) return;
    final points = entry.points;
    if (points.length < 2) return;
    final next = (edgeIndex + 1) % points.length;
    final mid = AirspacePoint(
      latitude: (points[edgeIndex].latitude + points[next].latitude) / 2,
      longitude: (points[edgeIndex].longitude + points[next].longitude) / 2,
    );
    final updated = List<AirspacePoint>.of(points)..insert(edgeIndex + 1, mid);
    setState(() => _selectedVertex = edgeIndex + 1);
    _replaceEntry(entry.copyWith(points: updated));
    _notify(l10n.airspaceVertexInserted(edgeIndex + 2));
  }

  void _deleteVertex() {
    final l10n = AppLocalizations.of(context);
    final entry = _selectedEntry;
    if (entry == null || entry.isCircle) return;
    if (entry.points.length <= 3) {
      _notify(l10n.airspaceMinimumVertices);
      return;
    }
    final points = List<AirspacePoint>.of(entry.points)
      ..removeAt(_selectedVertex.clamp(0, entry.points.length - 1));
    setState(() {
      _selectedVertex = math.max(0, _selectedVertex - 1);
    });
    _replaceEntry(entry.copyWith(points: points));
    _notify(l10n.airspaceVertexDeleted);
  }

  void _stepCircleRadius(double deltaKm) {
    final entry = _selectedEntry;
    if (entry == null || !entry.isCircle) return;
    _replaceEntry(
      entry.copyWith(
        radiusKm: (entry.radiusKm + deltaKm).clamp(0.5, 15).toDouble(),
      ),
    );
  }

  void _saveDrawerEntry(AirspaceEntry entry) {
    _replaceEntry(entry);
    _closeDrawer();
    _notify(AppLocalizations.of(context).airspaceSaved(entry.name));
  }

  void _deleteEntry(String id) {
    final entry = _entryById(id);
    if (entry == null) return;
    setState(() {
      _entries.removeWhere((item) => item.id == id);
      _batchSelected.remove(id);
      if (_selectedId == id) {
        _selectedId = null;
        _selectedVertex = 0;
      }
      if (_editingId == id) {
        _editingId = null;
        _drawerOpen = false;
      }
    });
    unawaited(_persist());
    _notify(AppLocalizations.of(context).airspaceDeleted(entry.name));
  }

  void _duplicateEntry(AirspaceEntry entry) {
    const latOffset = 0.002;
    const lonOffset = 0.003;
    final copy = AirspaceEntry.create(
      name: '${entry.name} (${AppLocalizations.of(context).airspaceDuplicate})',
      airspaceClass: entry.airspaceClass,
      shape: entry.shape,
      active: entry.active,
      floorRef: entry.floorRef,
      floorM: entry.floorM,
      ceilingRef: entry.ceilingRef,
      ceilingM: entry.ceilingM,
      frequency: entry.frequency,
      note: entry.note,
      points: entry.isCircle
          ? const []
          : [
              for (final point in entry.points)
                AirspacePoint(
                  latitude: (point.latitude + latOffset).clamp(-90.0, 90.0),
                  longitude: (point.longitude + lonOffset).clamp(-180.0, 180.0),
                ),
            ],
      center: entry.isCircle && entry.center != null
          ? AirspacePoint(
              latitude: (entry.center!.latitude + latOffset).clamp(-90.0, 90.0),
              longitude: (entry.center!.longitude + lonOffset).clamp(
                -180.0,
                180.0,
              ),
            )
          : null,
      radiusKm: entry.isCircle ? entry.radiusKm : 0,
    );
    if (copy == null) return;
    setState(() {
      _entries.insert(0, copy);
      _selectedId = copy.id;
      _selectedVertex = 0;
      _editingId = copy.id;
      _drawerOpen = true;
    });
    unawaited(_persist());
    _notify(AppLocalizations.of(context).airspaceDuplicated(copy.name));
  }

  void _updatePoints(String id, List<AirspacePoint> points) {
    final entry = _entryById(id);
    if (entry == null || entry.isCircle) return;
    if (points.length < 3) {
      _notify(AppLocalizations.of(context).airspaceMinimumVertices);
      return;
    }
    _replaceEntry(entry.copyWith(points: points));
  }

  void _toggleActive(AirspaceEntry entry) {
    _replaceEntry(entry.copyWith(active: !entry.active));
  }

  void _toggleBatchMode() {
    setState(() {
      _batchMode = !_batchMode;
      _batchSelected.clear();
    });
  }

  void _batchSetActive(bool active) {
    if (_batchSelected.isEmpty) return;
    setState(() {
      for (var i = 0; i < _entries.length; i++) {
        if (_batchSelected.contains(_entries[i].id)) {
          _entries[i] = _entries[i].copyWith(active: active);
        }
      }
    });
    unawaited(_persist());
  }

  /// Selects every currently visible volume, or clears the selection when all
  /// of them are already selected.
  void _toggleBatchSelection(List<String> visibleIds) {
    if (visibleIds.isEmpty) return;
    final allSelected = visibleIds.every(_batchSelected.contains);
    setState(() {
      if (allSelected) {
        _batchSelected.removeAll(visibleIds);
      } else {
        _batchSelected.addAll(visibleIds);
      }
    });
  }

  /// Deletes every selected volume after an explicit confirmation.
  Future<void> _confirmBatchDelete() async {
    if (_batchSelected.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final count = _batchSelected.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.airspaceBatchDeleteTitle),
        content: Text(l10n.airspaceBatchDeleteMessage(count)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final removedIds = _batchSelected.toSet();
    setState(() {
      _entries.removeWhere((entry) => removedIds.contains(entry.id));
      _batchSelected.clear();
      final selectedId = _selectedId;
      if (selectedId != null && _indexOf(selectedId) < 0) {
        _selectedId = null;
        _selectedVertex = 0;
      }
      final editingId = _editingId;
      if (editingId != null && _indexOf(editingId) < 0) {
        _editingId = null;
        _drawerOpen = false;
      }
    });
    unawaited(_persist());
    _notify(l10n.airspaceBatchDeleted(removedIds.length));
  }

  void _locateEntry(AirspaceEntry entry) {
    final index = _indexOf(entry.id);
    if (index < 0) return;
    setState(() {
      _tabIndex = 0;
      _selectedId = entry.id;
      _selectedVertex = 0;
      _tool = _MapTool.select;
      _entries[index] = entry.copyWith(active: true);
    });
    unawaited(_persist());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _mapKey.currentState?.centerOn(entry.labelAnchor);
    });
  }

  void _startNewFromLibrary() {
    setState(() {
      _tabIndex = 0;
      _selectedId = null;
      _tool = _MapTool.polygon;
      _draft.clear();
    });
  }

  // ── Import / export ───────────────────────────────────────────────────────

  String _exportText() {
    final scope = _exportIds.isEmpty
        ? _entries
        : _entries.where((entry) => _exportIds.contains(entry.id)).toList();
    return _geojson
        ? AirspaceEditorFormats.geoJson(scope)
        : AirspaceEditorFormats.openAir(scope);
  }

  /// Characters of the export document rendered in the IO tab preview. The
  /// full document is still what [_copyExport] puts on the clipboard.
  static const int _exportPreviewMaxChars = 20000;

  static String _exportPreview(String text) =>
      text.length <= _exportPreviewMaxChars
      ? text
      : '${text.substring(0, _exportPreviewMaxChars)}\n…';

  Future<void> _copyExport() async {
    final l10n = AppLocalizations.of(context);
    await Clipboard.setData(ClipboardData(text: _exportText()));
    _notify(l10n.airspaceCopiedCode(_geojson ? 'GeoJSON' : 'OpenAir'));
  }

  void _insertSampleImport() {
    _importController.text = AppLocalizations.of(context).airspaceSampleOpenAir;
  }

  void _importFromText() {
    final l10n = AppLocalizations.of(context);
    final raw = _importController.text.trim();
    if (raw.isEmpty) {
      _notify(l10n.airspaceImportNone);
      return;
    }
    final result = AirspaceEditorFormats.parseOpenAir(raw);
    if (result.isEmpty) {
      _notify(l10n.airspaceImportNone);
      return;
    }
    setState(() {
      _entries.insertAll(0, result.entries);
      _selectedId = result.entries.first.id;
      _selectedVertex = 0;
      _tool = _MapTool.select;
      _tabIndex = 0;
      _draft.clear();
    });
    unawaited(_persist());
    _notify(l10n.airspaceImported(result.entries.length));
    if (result.skipped > 0) {
      _notify(l10n.airspaceImportSkipped(result.skipped));
    }
  }

  /// Downloads the airspace file ParaBeacon Server currently publishes and adds
  /// the volumes the local library does not have yet.
  ///
  /// The endpoint needs no account. Applying never overwrites local edits:
  /// parser ids are regenerated on every download, so volumes are compared by
  /// name, class and geometry instead.
  Future<void> _applyFromServer() async {
    if (_applyingFromServer) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _applyingFromServer = true);
    try {
      _notify(l10n.airspaceServerApplying);
      final remote = await AirspaceServerSyncService.instance
          .fetchCurrentLibrary();
      if (!mounted) return;
      if (remote == null) {
        _notify(l10n.airspaceServerNoFile);
        return;
      }
      if (remote.isEmpty) {
        _notify(l10n.airspaceServerEmpty);
        return;
      }
      // No size cap: a full national dataset is welcome. Volumes are bucketed
      // by class + name first so the geometry comparison only runs against the
      // handful of candidates that can possibly match.
      final known = <String, List<AirspaceEntry>>{};
      void remember(AirspaceEntry entry) =>
          known.putIfAbsent(_volumeKey(entry), () => []).add(entry);
      _entries.forEach(remember);
      final applied = <AirspaceEntry>[];
      for (final entry in remote.entries) {
        final candidates = known[_volumeKey(entry)];
        if (candidates != null &&
            candidates.any((saved) => sameAirspaceVolume(saved, entry))) {
          continue;
        }
        remember(entry);
        applied.add(entry);
      }
      if (applied.isEmpty) {
        _notify(l10n.airspaceServerNothingNew);
        return;
      }
      setState(() {
        _entries.insertAll(0, applied);
        _selectedId = applied.first.id;
        _selectedVertex = 0;
        _tool = _MapTool.select;
        _tabIndex = 0;
        _draft.clear();
      });
      unawaited(_persist());
      _notify(l10n.airspaceServerApplied(applied.length));
    } catch (error) {
      if (!mounted) return;
      _notify(l10n.airspaceServerFailed('$error'));
    } finally {
      if (mounted) setState(() => _applyingFromServer = false);
    }
  }

  /// Cheap bucket key for [sameAirspaceVolume]: only entries sharing a class
  /// and name can describe the same volume.
  static String _volumeKey(AirspaceEntry entry) =>
      '${entry.airspaceClass.code}|${entry.name.trim().toLowerCase()}';

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 8, 8),
                child: Row(
                  children: [
                    Icon(
                      Icons.gpp_maybe_outlined,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.airspaceEditor,
                            style: theme.textTheme.titleLarge,
                          ),
                          Text(
                            _entries.isEmpty
                                ? l10n.airspaceEditorEmptySummary
                                : l10n.airspaceEditorSummary(
                                    _entries.length,
                                    _entries
                                        .where((entry) => entry.active)
                                        .length,
                                  ),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      tooltip: l10n.close,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: IndexedStack(
                  index: _tabIndex,
                  children: [_buildMapTab(), _buildLibraryTab(), _buildIoTab()],
                ),
              ),
              const Divider(height: 1),
              _buildBottomNav(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNav() {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    Widget item(int index, IconData icon, String label, {int? badge}) {
      final active = _tabIndex == index;
      final color = active
          ? theme.colorScheme.primary
          : theme.colorScheme.onSurfaceVariant;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _tabIndex = index),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                badge == null
                    ? Icon(icon, size: 22, color: color)
                    : Badge.count(
                        count: badge,
                        isLabelVisible: badge > 0,
                        child: Icon(icon, size: 22, color: color),
                      ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: color,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        children: [
          item(0, Icons.map_outlined, l10n.airspaceTabMap),
          item(
            1,
            Icons.format_list_bulleted,
            l10n.airspaceTabLibrary,
            badge: _entries.length,
          ),
          item(2, Icons.import_export, l10n.airspaceTabIo),
        ],
      ),
    );
  }

  Widget _buildMapTab() {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final selected = _selectedEntry;
    return Stack(
      children: [
        Column(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 6),
              child: Row(
                children: [
                  Expanded(
                    child: _MapChip(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  l10n.airspaceMapTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  'WGS84',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.onPrimaryContainer,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          ValueListenableBuilder<AirspacePoint?>(
                            valueListenable: _pointer,
                            builder: (context, point, _) => Text(
                              point == null
                                  ? _formatCoordinate(_initialCenter)
                                  : _formatCoordinate(point),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _MapChip(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          l10n.airspaceMapActiveStats(
                            _entries.where((entry) => entry.active).length,
                            _entries.length,
                          ),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        ValueListenableBuilder<double>(
                          valueListenable: _metersPerPixel,
                          builder: (context, mpp, _) {
                            final km = _niceScaleKm(mpp);
                            return Text(
                              l10n.airspaceMapScale(
                                km < 1
                                    ? km.toStringAsFixed(1)
                                    : km.toStringAsFixed(0),
                              ),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_tool != _MapTool.select) _buildDrawBanner(),
            if (selected != null && _tool == _MapTool.select && !_drawerOpen)
              _buildVertexBanner(selected),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: _AirspaceMapView(
                      key: _mapKey,
                      entries: _entries,
                      selectedId: _selectedId,
                      selectedVertex: _selectedVertex,
                      tool: _tool,
                      draft: _draft,
                      initialCenter: _initialCenter,
                      source: _source,
                      metersPerPixel: _metersPerPixel,
                      onCanvasTap: _onCanvasTap,
                      onEntryTap: _selectEntry,
                      onVertexTap: (index) =>
                          setState(() => _selectedVertex = index),
                      onMidpointTap: _insertEdgeMidpoint,
                      onVertexDrag: _moveVertex,
                      onCircleCenterDrag: _moveCircleCenter,
                      onCircleRadiusDrag: _resizeCircle,
                      onDragEnd: () => unawaited(_persist()),
                      onPointerMoved: (point) => _pointer.value = point,
                      onClearSelection: _clearSelection,
                    ),
                  ),
                  PositionedDirectional(
                    top: 12,
                    end: 12,
                    child: _buildZoomControls(),
                  ),
                  PositionedDirectional(
                    top: 12,
                    start: 12,
                    child: _buildSourceSelector(),
                  ),
                  if (!_source.isNone && _source.attribution.isNotEmpty)
                    PositionedDirectional(
                      end: 10,
                      bottom: 64,
                      child: IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0x990A1120),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            _source.attribution,
                            style: const TextStyle(
                              fontSize: 9,
                              color: Color(0xFFCBD5E1),
                            ),
                          ),
                        ),
                      ),
                    ),
                  PositionedDirectional(
                    start: 12,
                    end: 12,
                    bottom: 12,
                    child: _buildToolCapsule(),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (_editingEntry != null)
          Positioned.fill(
            child: IgnorePointer(
              ignoring: !_drawerOpen,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: LayoutBuilder(
                  builder: (context, constraints) => AnimatedSlide(
                    offset: _drawerOpen ? Offset.zero : const Offset(0, 1.02),
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    child: SizedBox(
                      height: constraints.maxHeight * 0.86,
                      child: _AirspaceEditorDrawer(
                        key: ValueKey(_editingEntry!.id),
                        entry: _editingEntry!,
                        feet: _feet,
                        onFeetChanged: (value) => setState(() => _feet = value),
                        onClose: _closeDrawer,
                        onSave: _saveDrawerEntry,
                        onDelete: () => _deleteEntry(_editingEntry!.id),
                        onDuplicate: () => _duplicateEntry(_editingEntry!),
                        onPointsChanged: (points) =>
                            _updatePoints(_editingEntry!.id, points),
                        onCenterCommitted: (point) {
                          final current = _editingEntry;
                          if (current == null || !current.isCircle) return;
                          _replaceEntry(current.copyWith(center: point));
                        },
                        onRadiusPreview: (km) {
                          final current = _editingEntry;
                          if (current == null || !current.isCircle) return;
                          _replaceEntry(
                            current.copyWith(radiusKm: km),
                            persist: false,
                          );
                        },
                        onRadiusCommit: (km) {
                          final current = _editingEntry;
                          if (current == null || !current.isCircle) return;
                          _replaceEntry(current.copyWith(radiusKm: km));
                        },
                        onNotice: _notify,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildDrawBanner() {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final polygon = _tool == _MapTool.polygon;
    final area = AirspaceEntry.polygonAreaKm2(_draft);
    return Container(
      margin: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 6),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  polygon
                      ? l10n.airspaceDrawPolygonTitle
                      : l10n.airspaceDrawCircleTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  polygon
                      ? l10n.airspaceDrawPolygonMeta(
                          _draft.length,
                          area.toStringAsFixed(1),
                        )
                      : l10n.airspaceDrawCircleMeta,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
              ],
            ),
          ),
          if (polygon)
            TextButton(
              onPressed: _draft.isEmpty ? null : _undoDraftPoint,
              child: Text(l10n.airspaceUndo),
            ),
          FilledButton.tonal(
            onPressed: _finishDrawing,
            child: Text(polygon ? l10n.airspaceFinishDrawing : l10n.cancel),
          ),
        ],
      ),
    );
  }

  Widget _buildVertexBanner(AirspaceEntry entry) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isCircle = entry.isCircle;
    final vertexCount = entry.points.length;
    final index = entry.isCircle
        ? 0
        : _selectedVertex.clamp(0, math.max(0, vertexCount - 1)).toInt();
    final point = isCircle
        ? entry.center
        : (index < entry.points.length ? entry.points[index] : null);
    return Container(
      margin: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 6),
      padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 6, 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: theme.colorScheme.tertiaryContainer,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  l10n.airspaceGeometryEdit,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onTertiaryContainer,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  entry.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: () => _openDrawer(entry.id),
                child: Text(l10n.airspacePropertiesAndVertices),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                onPressed: () {
                  _clearSelection();
                  _notify(l10n.airspaceGeometryDone);
                },
                child: Text(l10n.done),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isCircle
                          ? 'R=${entry.radiusKm.toStringAsFixed(1)} km'
                          : 'V${index + 1}/$vertexCount',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.tertiary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      l10n.airspacePolygonMetrics(
                        entry.areaKm2.toStringAsFixed(1),
                        entry.perimeterKm.toStringAsFixed(1),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      point == null ? '' : _formatCoordinate(point),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              if (isCircle)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _MiniButton(
                      label: '-0.5km',
                      onPressed: () => _stepCircleRadius(-0.5),
                    ),
                    const SizedBox(width: 4),
                    _MiniButton(
                      label: '+0.5km',
                      onPressed: () => _stepCircleRadius(0.5),
                    ),
                  ],
                )
              else
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _MiniButton(
                      label: '↑',
                      tooltip: l10n.airspaceNudgeNorth,
                      onPressed: () => _nudgeVertex(1, 0),
                    ),
                    const SizedBox(width: 4),
                    _MiniButton(
                      label: '↓',
                      tooltip: l10n.airspaceNudgeSouth,
                      onPressed: () => _nudgeVertex(-1, 0),
                    ),
                    const SizedBox(width: 4),
                    _MiniButton(
                      label: '←',
                      tooltip: l10n.airspaceNudgeWest,
                      onPressed: () => _nudgeVertex(0, -1),
                    ),
                    const SizedBox(width: 4),
                    _MiniButton(
                      label: '→',
                      tooltip: l10n.airspaceNudgeEast,
                      onPressed: () => _nudgeVertex(0, 1),
                    ),
                    const SizedBox(width: 6),
                    _MiniButton(
                      label: l10n.airspaceDeleteVertex,
                      danger: true,
                      onPressed: _deleteVertex,
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildZoomControls() {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    Widget button(IconData icon, String tooltip, VoidCallback onPressed) {
      return IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        visualDensity: VisualDensity.compact,
        style: IconButton.styleFrom(
          backgroundColor: theme.colorScheme.surfaceContainerHigh,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
        ),
        icon: Icon(icon, size: 18),
      );
    }

    return Column(
      children: [
        button(
          Icons.add,
          l10n.airspaceZoomIn,
          () => _mapKey.currentState?.zoomIn(),
        ),
        const SizedBox(height: 6),
        button(
          Icons.remove,
          l10n.airspaceZoomOut,
          () => _mapKey.currentState?.zoomOut(),
        ),
        const SizedBox(height: 6),
        button(Icons.my_location, l10n.airspaceZoomReset, () {
          _mapKey.currentState?.resetView();
          _notify(l10n.airspaceMapReset);
        }),
      ],
    );
  }

  Widget _buildToolCapsule() {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    Widget toolButton(_MapTool tool, IconData icon, String label) {
      final active = _tool == tool;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _setTool(tool),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              decoration: BoxDecoration(
                color: active
                    ? theme.colorScheme.primary
                    : theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 15,
                    color: active
                        ? theme.colorScheme.onPrimary
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                        color: active
                            ? theme.colorScheme.onPrimary
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          toolButton(
            _MapTool.select,
            Icons.near_me_outlined,
            l10n.airspaceToolSelect,
          ),
          toolButton(
            _MapTool.polygon,
            Icons.pentagon_outlined,
            l10n.airspaceToolPolygon,
          ),
          toolButton(
            _MapTool.circle,
            Icons.circle_outlined,
            l10n.airspaceToolCircle,
          ),
        ],
      ),
    );
  }

  /// Applies the search box and the class filter to the whole library.
  ///
  /// O(library): only called while the library tab is showing (see
  /// [_libraryFilterCache]).
  List<AirspaceEntry> _filterLibrary(String query) => _entries
      .where((entry) {
        if (query.isNotEmpty &&
            !entry.name.toLowerCase().contains(query) &&
            !entry.airspaceClass.code.toLowerCase().contains(query) &&
            !entry.frequency.toLowerCase().contains(query)) {
          return false;
        }
        return switch (_filter) {
          _LibraryFilter.all => true,
          _LibraryFilter.ctrTma =>
            entry.airspaceClass == AirspaceClass.ctr ||
                entry.airspaceClass == AirspaceClass.tma,
          _LibraryFilter.rpd =>
            entry.airspaceClass == AirspaceClass.restricted ||
                entry.airspaceClass == AirspaceClass.prohibited ||
                entry.airspaceClass == AirspaceClass.danger,
          _LibraryFilter.gq =>
            entry.airspaceClass == AirspaceClass.gliding ||
                entry.airspaceClass == AirspaceClass.gunnery,
        };
      })
      .toList(growable: false);

  Widget _buildLibraryTab() {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final showing = _tabIndex == 1;
    // The tabs live in an IndexedStack, so all of them are rebuilt on every
    // sheet rebuild — including pointer moves over the map canvas. Filtering a
    // national dataset on each of those is wasted work; refresh on demand.
    if (showing || _libraryFilterCache == null) {
      _libraryFilterCache = _filterLibrary(
        _searchController.text.trim().toLowerCase(),
      );
    }
    final filtered = _libraryFilterCache!;
    final visibleIds = [for (final entry in filtered) entry.id];
    final allVisibleSelected =
        visibleIds.isNotEmpty && visibleIds.every(_batchSelected.contains);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.airspaceLibraryTitle,
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(
                          l10n.airspaceLibrarySubtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton(
                    onPressed: _toggleBatchMode,
                    child: Text(
                      _batchMode
                          ? l10n.airspaceExitBatch
                          : l10n.airspaceBatchOperations,
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _startNewFromLibrary,
                    child: Text(l10n.airspaceNew),
                  ),
                ],
              ),
              if (_batchMode) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.airspaceSelectedCount(_batchSelected.length),
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            onPressed: visibleIds.isEmpty
                                ? null
                                : () => _toggleBatchSelection(visibleIds),
                            child: Text(
                              allVisibleSelected
                                  ? l10n.airspaceBatchSelectNone
                                  : l10n.airspaceBatchSelectAll,
                            ),
                          ),
                        ],
                      ),
                      Wrap(
                        spacing: 2,
                        runSpacing: 2,
                        children: [
                          TextButton(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            onPressed: _batchSelected.isEmpty
                                ? null
                                : () => _batchSetActive(true),
                            child: Text(l10n.airspaceBatchEnable),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            onPressed: _batchSelected.isEmpty
                                ? null
                                : () => _batchSetActive(false),
                            child: Text(l10n.airspaceBatchDisable),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            onPressed: _batchSelected.isEmpty
                                ? null
                                : () {
                                    setState(() {
                                      _exportIds = _batchSelected.toList();
                                      _tabIndex = 2;
                                    });
                                  },
                            child: Text(l10n.airspaceExportSelected),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              foregroundColor: theme.colorScheme.error,
                            ),
                            onPressed: _batchSelected.isEmpty
                                ? null
                                : _confirmBatchDelete,
                            child: Text(l10n.airspaceBatchDelete),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.search, size: 18),
                  hintText: l10n.airspaceSearchHint,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _filterChip(l10n.airspaceFilterAll, _LibraryFilter.all),
                    _filterChip(
                      l10n.airspaceFilterCtrTma,
                      _LibraryFilter.ctrTma,
                    ),
                    _filterChip(l10n.airspaceFilterRpd, _LibraryFilter.rpd),
                    _filterChip(l10n.airspaceFilterGq, _LibraryFilter.gq),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      _entries.isEmpty
                          ? l10n.airspaceEmptyLibrary
                          : l10n.airspaceNoMatches,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) =>
                      _buildLibraryCard(filtered[index]),
                ),
        ),
      ],
    );
  }

  Widget _filterChip(String label, _LibraryFilter filter) {
    final selected = _filter == filter;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => setState(() => _filter = filter),
        labelStyle: theme.textTheme.labelSmall?.copyWith(
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
        visualDensity: VisualDensity.compact,
      ),
    );
  }

  Widget _buildLibraryCard(AirspaceEntry entry) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final accent = airspaceClassColor(entry.airspaceClass);
    final checked = _batchSelected.contains(entry.id);
    final geoInfo = entry.isCircle
        ? 'R=${entry.radiusKm.toStringAsFixed(1)} km'
        : l10n.airspacePolygonMetrics(
            entry.areaKm2.toStringAsFixed(1),
            entry.perimeterKm.toStringAsFixed(1),
          );
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: checked
              ? theme.colorScheme.primary
              : theme.colorScheme.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (_batchMode) ...[
                Checkbox(
                  value: checked,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onChanged: (value) => setState(() {
                    if (value == true) {
                      _batchSelected.add(entry.id);
                    } else {
                      _batchSelected.remove(entry.id);
                    }
                  }),
                ),
                const SizedBox(width: 4),
              ],
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: accent.withValues(alpha: 0.5)),
                ),
                child: Text(
                  entry.airspaceClass.code,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  entry.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Switch(
                value: entry.active,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onChanged: (_) => _toggleActive(entry),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  entry.altitudeBand(feet: false),
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Text(
                geoInfo,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [
              if (entry.frequency.isNotEmpty) '[${entry.frequency} MHz]',
              if (entry.note.isNotEmpty) entry.note,
            ].join(' '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 2,
            children: [
              TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: () => _locateEntry(entry),
                child: Text(l10n.airspaceLocateVertices),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: () {
                  setState(() {
                    _tabIndex = 0;
                    _selectedId = entry.id;
                    _selectedVertex = 0;
                    _tool = _MapTool.select;
                    if (!entry.active) {
                      _entries[_indexOf(entry.id)] = entry.copyWith(
                        active: true,
                      );
                    }
                  });
                  unawaited(_persist());
                  _openDrawer(entry.id);
                },
                child: Text(l10n.edit),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: () => _duplicateEntry(entry),
                child: Text(l10n.airspaceDuplicate),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildIoTab() {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final showing = _tabIndex == 2;
    // Serialising the whole library on every rebuild is O(library), and the
    // preview is a bounded excerpt anyway: refresh it (and lay it out) only
    // while this tab is showing. "Copy" always exports the full document.
    if (showing || _exportPreviewCache == null) {
      _exportPreviewCache = _exportPreview(_exportText());
    }
    final exportText = _exportPreviewCache!;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      children: [
        Text(l10n.airspaceIoTitle, style: theme.textTheme.titleMedium),
        Text(
          l10n.airspaceIoSubtitle,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: SegmentedButton<bool>(
                        showSelectedIcon: false,
                        expandedInsets: EdgeInsets.zero,
                        style: const ButtonStyle(
                          visualDensity: VisualDensity.compact,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        segments: const [
                          ButtonSegment(value: false, label: Text('OpenAir')),
                          ButtonSegment(value: true, label: Text('GeoJSON')),
                        ],
                        selected: {_geojson},
                        onSelectionChanged: (selection) =>
                            setState(() => _geojson = selection.first),
                      ),
                    ),
                    const SizedBox(width: 6),
                    TextButton.icon(
                      onPressed: _copyExport,
                      icon: const Icon(Icons.copy_all_outlined, size: 16),
                      label: Text(l10n.airspaceCopyCode),
                    ),
                  ],
                ),
              ),
              if (_exportIds.isNotEmpty)
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(10, 0, 10, 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.airspaceSelectedCount(_exportIds.length),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(() => _exportIds = const []),
                        child: Text(l10n.airspaceFilterAll),
                      ),
                    ],
                  ),
                ),
              const Divider(height: 1),
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(
                  minHeight: 160,
                  maxHeight: 260,
                ),
                padding: const EdgeInsets.all(12),
                color: theme.colorScheme.surfaceContainerHighest,
                child: showing
                    ? SingleChildScrollView(
                        child: SelectableText(
                          exportText,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontFamily: 'monospace',
                            height: 1.45,
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.airspaceImportTitle,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _insertSampleImport,
                    child: Text(l10n.airspaceFillSample),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _importController,
                minLines: 5,
                maxLines: 8,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                ),
                decoration: InputDecoration(
                  hintText: l10n.airspaceImportHint,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _importFromText,
                icon: const Icon(Icons.add_location_alt_outlined, size: 18),
                label: Text(l10n.airspaceParseImport),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.cloud_download_outlined,
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.airspaceServerTitle,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                l10n.airspaceServerSubtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              FilledButton.tonalIcon(
                onPressed: _applyingFromServer ? null : _applyFromServer,
                icon: _applyingFromServer
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.download_outlined, size: 18),
                label: Text(l10n.airspaceServerApply),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static double _niceScaleKm(double metersPerPixel) {
    const targetPixels = 90.0;
    final targetMeters = targetPixels * metersPerPixel;
    const candidates = [0.5, 1.0, 2.0, 5.0, 10.0, 20.0, 50.0, 100.0, 200.0];
    for (final candidate in candidates) {
      if (candidate * 1000 >= targetMeters) return candidate;
    }
    return 200;
  }

  static String _formatCoordinate(AirspacePoint point) {
    final lat = point.latitude;
    final lon = point.longitude;
    return '${lat.abs().toStringAsFixed(5)}°${lat >= 0 ? 'N' : 'S'}, '
        '${lon.abs().toStringAsFixed(5)}°${lon >= 0 ? 'E' : 'W'}';
  }
}

// ── Small shared widgets ────────────────────────────────────────────────────

class _MapChip extends StatelessWidget {
  const _MapChip({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: child,
    );
  }
}

class _MiniButton extends StatelessWidget {
  const _MiniButton({
    required this.label,
    required this.onPressed,
    this.tooltip,
    this.danger = false,
  });

  final String label;
  final VoidCallback onPressed;
  final String? tooltip;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final background = danger
        ? theme.colorScheme.errorContainer
        : theme.colorScheme.surfaceContainerHighest;
    final foreground = danger
        ? theme.colorScheme.onErrorContainer
        : theme.colorScheme.onSurfaceVariant;
    final button = InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onPressed,
      child: Container(
        constraints: const BoxConstraints(minWidth: 26, minHeight: 24),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          child: Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: foreground,
            ),
          ),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

String _airspaceClassLabel(
  AirspaceClass airspaceClass,
  AppLocalizations l10n,
) => switch (airspaceClass) {
  AirspaceClass.ctr => l10n.airspaceClassCtr,
  AirspaceClass.tma => l10n.airspaceClassTma,
  AirspaceClass.restricted => l10n.airspaceClassRestricted,
  AirspaceClass.prohibited => l10n.airspaceClassProhibited,
  AirspaceClass.danger => l10n.airspaceClassDanger,
  AirspaceClass.gunnery => l10n.airspaceClassGunnery,
  AirspaceClass.gliding => l10n.airspaceClassGliding,
};

// ── Tactical map canvas ─────────────────────────────────────────────────────

enum _HandleKind { vertex, midpoint, circleCenter, circleRadius }

class _Hit {
  const _Hit(this.kind, [this.index = 0]);

  final _HandleKind kind;
  final int index;
}

class _DragTarget {
  const _DragTarget.vertex(this.index) : kind = _HandleKind.vertex;
  const _DragTarget.circleCenter() : kind = _HandleKind.circleCenter, index = 0;
  const _DragTarget.circleRadius() : kind = _HandleKind.circleRadius, index = 0;

  final _HandleKind kind;
  final int index;
}

class _AirspaceMapView extends StatefulWidget {
  const _AirspaceMapView({
    super.key,
    required this.entries,
    required this.selectedId,
    required this.selectedVertex,
    required this.tool,
    required this.draft,
    required this.initialCenter,
    required this.source,
    required this.metersPerPixel,
    required this.onCanvasTap,
    required this.onEntryTap,
    required this.onVertexTap,
    required this.onMidpointTap,
    required this.onVertexDrag,
    required this.onCircleCenterDrag,
    required this.onCircleRadiusDrag,
    required this.onDragEnd,
    required this.onPointerMoved,
    required this.onClearSelection,
  });

  final List<AirspaceEntry> entries;
  final String? selectedId;
  final int selectedVertex;
  final _MapTool tool;
  final List<AirspacePoint> draft;
  final AirspacePoint initialCenter;

  /// Basemap tiles; `isNone` keeps the tactical grid canvas.
  final MapTileSource source;
  final ValueNotifier<double> metersPerPixel;
  final ValueChanged<AirspacePoint> onCanvasTap;
  final ValueChanged<String> onEntryTap;
  final ValueChanged<int> onVertexTap;
  final ValueChanged<int> onMidpointTap;
  final void Function(int index, AirspacePoint point) onVertexDrag;
  final ValueChanged<AirspacePoint> onCircleCenterDrag;
  final ValueChanged<double> onCircleRadiusDrag;
  final VoidCallback onDragEnd;
  final ValueChanged<AirspacePoint> onPointerMoved;
  final VoidCallback onClearSelection;

  @override
  State<_AirspaceMapView> createState() => _AirspaceMapViewState();
}

class _AirspaceMapViewState extends State<_AirspaceMapView> {
  static const double _metersPerDegLat = 111320.0;

  Size _size = Size.zero;
  late double _centerLat;
  late double _centerLon;
  late double _metersPerPixel;
  double _scaleStartMetersPerPixel = 0;
  _DragTarget? _drag;
  bool _fitted = false;

  final MapController _mapController = MapController();
  MapTileCacheProvider? _onlineTileProvider;
  OfflineFirstTileProvider? _offlineFirstTileProvider;
  bool _mapReady = false;
  double? _lastSyncLat;
  double? _lastSyncLon;
  double? _lastSyncZoom;

  @override
  void initState() {
    super.initState();
    _centerLat = widget.initialCenter.latitude;
    _centerLon = widget.initialCenter.longitude;
    _metersPerPixel = widget.metersPerPixel.value;
    if (_metersPerPixel <= 0) _metersPerPixel = 45;
  }

  @override
  void didUpdateWidget(_AirspaceMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.source.id != widget.source.id) {
      _lastSyncLat = null;
      _lastSyncLon = null;
      _lastSyncZoom = null;
      if (!widget.source.isNone) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _syncMapCamera();
        });
      }
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  double get _metersPerDegLon =>
      _metersPerDegLat * math.cos(_centerLat * math.pi / 180).abs();

  /// Raster tiles from Chinese providers are published in GCJ-02 while the
  /// editor stores WGS-84, so projection shifts them only for display. Offline
  /// MBTiles are assumed WGS-84 (same rule as the Map control).
  bool get _shiftEnabled =>
      widget.source.requiresGcjShift && !OfflineTilesService.instance.isActive;

  AirspacePoint _toDisplay(AirspacePoint point) {
    if (!_shiftEnabled) return point;
    final shifted = Gcj02.wgsToGcj(point.latitude, point.longitude);
    return AirspacePoint(latitude: shifted[0], longitude: shifted[1]);
  }

  AirspacePoint _toWgs(AirspacePoint point) {
    if (!_shiftEnabled) return point;
    final wgs = Gcj02.gcjToWgs(point.latitude, point.longitude);
    return AirspacePoint(latitude: wgs[0], longitude: wgs[1]);
  }

  AirspacePoint get _displayCenter =>
      _toDisplay(AirspacePoint(latitude: _centerLat, longitude: _centerLon));

  AirspaceEntry? get _selectedEntry {
    final id = widget.selectedId;
    if (id == null) return null;
    for (final entry in widget.entries) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  Offset _toScreen(AirspacePoint point) {
    final display = _toDisplay(point);
    final center = _displayCenter;
    return Offset(
      _size.width / 2 +
          (display.longitude - center.longitude) *
              _metersPerDegLon /
              _metersPerPixel,
      _size.height / 2 -
          (display.latitude - center.latitude) *
              _metersPerDegLat /
              _metersPerPixel,
    );
  }

  /// Unshifted projection, used to cull volumes against the viewport without
  /// paying for a GCJ-02 conversion per corner (see the painter's margin).
  Offset _toScreenRaw(double lat, double lon) => Offset(
    _size.width / 2 + (lon - _centerLon) * _metersPerDegLon / _metersPerPixel,
    _size.height / 2 - (lat - _centerLat) * _metersPerDegLat / _metersPerPixel,
  );

  AirspacePoint _toPoint(Offset offset) {
    final center = _displayCenter;
    return _toWgs(
      AirspacePoint(
        latitude:
            center.latitude +
            (_size.height / 2 - offset.dy) * _metersPerPixel / _metersPerDegLat,
        longitude:
            center.longitude +
            (offset.dx - _size.width / 2) * _metersPerPixel / _metersPerDegLon,
      ),
    );
  }

  MapTileCacheProvider get _cachedTileProvider =>
      _onlineTileProvider ??= MapTileCacheProvider();

  OfflineFirstTileProvider get _tileProvider => _offlineFirstTileProvider ??=
      OfflineFirstTileProvider(onlineProvider: _cachedTileProvider);

  /// Web-Mercator zoom whose resolution at the current latitude matches the
  /// editor's metres-per-pixel camera, so tiles line up with the overlay.
  double get _mapZoom {
    const equatorialResolution = 156543.03392;
    final resolution =
        equatorialResolution * math.cos(_centerLat * math.pi / 180).abs();
    final zoom = math.log(resolution / _metersPerPixel) / math.ln2;
    return zoom.clamp(2.0, 22.0).toDouble();
  }

  /// Pushes the editor camera into the non-interactive basemap. Called on every
  /// camera change so tiles never lag behind the drawn geometry.
  void _syncMapCamera() {
    if (!_mapReady || widget.source.isNone || _size.width <= 0) return;
    final center = _displayCenter;
    final zoom = _mapZoom;
    if (_lastSyncLat != null &&
        (center.latitude - _lastSyncLat!).abs() < 1e-7 &&
        (center.longitude - _lastSyncLon!).abs() < 1e-7 &&
        (zoom - _lastSyncZoom!).abs() < 0.005) {
      return;
    }
    _lastSyncLat = center.latitude;
    _lastSyncLon = center.longitude;
    _lastSyncZoom = zoom;
    try {
      _mapController.move(LatLng(center.latitude, center.longitude), zoom);
    } catch (_) {
      // The controller detaches briefly while the layer is rebuilt.
    }
  }

  Widget _buildBasemap() {
    final source = widget.source;
    if (source.isNone) return const SizedBox.shrink();
    final offline = OfflineTilesService.instance;
    final center = _displayCenter;
    return IgnorePointer(
      child: FlutterMap(
        mapController: _mapController,
        options: MapOptions(
          initialCenter: LatLng(center.latitude, center.longitude),
          initialZoom: _mapZoom,
          minZoom: 2,
          maxZoom: source.maxZoom,
          backgroundColor: const Color(0xFF0A1120),
          interactionOptions: const InteractionOptions(
            flags: InteractiveFlag.none,
          ),
          onMapReady: () {
            _mapReady = true;
            _lastSyncLat = null;
            _lastSyncLon = null;
            _lastSyncZoom = null;
            _syncMapCamera();
          },
        ),
        children: [
          TileLayer(
            key: ValueKey(
              'airspace-${source.id}-${offline.activeFileName}-r${offline.revision.value}',
            ),
            urlTemplate: source.urlTemplate,
            tileProvider: _tileProvider,
            maxNativeZoom: source.maxZoom.round(),
            userAgentPackageName: 'com.beacon.parabeacon',
            evictErrorTileStrategy:
                EvictErrorTileStrategy.notVisibleRespectMargin,
            keepBuffer: 3,
            panBuffer: 2,
          ),
        ],
      ),
    );
  }

  void _applySize(Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    if (size == _size) return;
    _size = size;
    if (!_fitted) {
      _fitted = true;
      _fitEntries();
    }
    _publishScale();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncMapCamera();
    });
  }

  void _fitEntries() {
    final entries = widget.entries;
    if (entries.isEmpty || _size.width <= 0 || _size.height <= 0) return;
    var minLat = double.infinity;
    var maxLat = double.negativeInfinity;
    var minLon = double.infinity;
    var maxLon = double.negativeInfinity;
    for (final entry in entries) {
      if (entry.isCircle && entry.center != null) {
        final latSpan = entry.radiusKm * 1000 / _metersPerDegLat;
        final lonSpan = entry.radiusKm * 1000 / _metersPerDegLon;
        minLat = math.min(minLat, entry.center!.latitude - latSpan);
        maxLat = math.max(maxLat, entry.center!.latitude + latSpan);
        minLon = math.min(minLon, entry.center!.longitude - lonSpan);
        maxLon = math.max(maxLon, entry.center!.longitude + lonSpan);
        continue;
      }
      for (final point in entry.points) {
        minLat = math.min(minLat, point.latitude);
        maxLat = math.max(maxLat, point.latitude);
        minLon = math.min(minLon, point.longitude);
        maxLon = math.max(maxLon, point.longitude);
      }
    }
    if (minLat > maxLat) return;
    _centerLat = (minLat + maxLat) / 2;
    _centerLon = (minLon + maxLon) / 2;
    final latSpanM = math.max((maxLat - minLat) * _metersPerDegLat, 1500);
    final lonSpanM = math.max((maxLon - minLon) * _metersPerDegLon, 1500);
    final fit = math.max(latSpanM / _size.height, lonSpanM / _size.width);
    _metersPerPixel = (fit * 1.4).clamp(6.0, 500.0);
  }

  void _publishScale() {
    final value = _metersPerPixel;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.metersPerPixel.value = value;
    });
  }

  void zoomIn() => _setMetersPerPixel(_metersPerPixel / 1.3);

  void zoomOut() => _setMetersPerPixel(_metersPerPixel * 1.3);

  void _setMetersPerPixel(double value) {
    setState(() => _metersPerPixel = value.clamp(6.0, 500.0));
    _publishScale();
    _syncMapCamera();
  }

  void resetView() {
    setState(() {
      _metersPerPixel = 45;
      _centerLat = widget.initialCenter.latitude;
      _centerLon = widget.initialCenter.longitude;
    });
    _publishScale();
    _syncMapCamera();
  }

  void centerOn(AirspacePoint? point) {
    if (point == null) return;
    setState(() {
      _centerLat = point.latitude;
      _centerLon = point.longitude;
    });
    _syncMapCamera();
  }

  _Hit? _hitTest(Offset local) {
    final entry = _selectedEntry;
    if (entry == null) return null;
    if (entry.isCircle) {
      final center = entry.center;
      if (center == null) return null;
      final centerScreen = _toScreen(center);
      final radiusPixels = entry.radiusKm * 1000 / _metersPerPixel;
      final knob = centerScreen + Offset(radiusPixels, 0);
      if ((local - knob).distance <= 18) {
        return const _Hit(_HandleKind.circleRadius);
      }
      if ((local - centerScreen).distance <= 22) {
        return const _Hit(_HandleKind.circleCenter);
      }
      return null;
    }
    final points = entry.points;
    for (var index = 0; index < points.length; index++) {
      if ((local - _toScreen(points[index])).distance <= 20) {
        return _Hit(_HandleKind.vertex, index);
      }
    }
    for (var index = 0; index < points.length; index++) {
      final next = (index + 1) % points.length;
      final mid = (_toScreen(points[index]) + _toScreen(points[next])) / 2;
      if ((local - mid).distance <= 14) {
        return _Hit(_HandleKind.midpoint, index);
      }
    }
    return null;
  }

  AirspaceEntry? _entryAt(AirspacePoint point) {
    for (final entry in widget.entries.reversed) {
      if (!entry.active) continue;
      if (entry.isCircle) {
        final center = entry.center;
        if (center == null) continue;
        final distM = _distanceMeters(point, center);
        if (distM <= entry.radiusKm * 1000) return entry;
      } else if (entry.points.length >= 3) {
        if (_pointInPolygon(point, entry.points)) return entry;
      }
    }
    return null;
  }

  void _handleTapUp(TapUpDetails details) {
    final local = details.localPosition;
    final point = _toPoint(local);
    widget.onPointerMoved(point);
    if (widget.tool != _MapTool.select) {
      widget.onCanvasTap(point);
      return;
    }
    final hit = _hitTest(local);
    if (hit != null) {
      switch (hit.kind) {
        case _HandleKind.vertex:
          widget.onVertexTap(hit.index);
          return;
        case _HandleKind.midpoint:
          widget.onMidpointTap(hit.index);
          return;
        case _HandleKind.circleCenter:
          final entry = _selectedEntry;
          if (entry != null) widget.onEntryTap(entry.id);
          return;
        case _HandleKind.circleRadius:
          return;
      }
    }
    final entry = _entryAt(point);
    if (entry != null) {
      widget.onEntryTap(entry.id);
      return;
    }
    widget.onClearSelection();
  }

  void _handleScaleStart(ScaleStartDetails details) {
    _scaleStartMetersPerPixel = _metersPerPixel;
    _drag = null;
    if (widget.tool != _MapTool.select) return;
    final hit = _hitTest(details.localFocalPoint);
    if (hit == null) return;
    switch (hit.kind) {
      case _HandleKind.vertex:
        _drag = _DragTarget.vertex(hit.index);
      case _HandleKind.circleCenter:
        _drag = const _DragTarget.circleCenter();
      case _HandleKind.circleRadius:
        _drag = const _DragTarget.circleRadius();
      case _HandleKind.midpoint:
        break;
    }
  }

  void _handleScaleUpdate(ScaleUpdateDetails details) {
    final local = details.localFocalPoint;
    final point = _toPoint(local);
    widget.onPointerMoved(point);
    final drag = _drag;
    if (drag != null) {
      if (drag.kind == _HandleKind.vertex) {
        widget.onVertexDrag(drag.index, point);
      } else if (drag.kind == _HandleKind.circleCenter) {
        widget.onCircleCenterDrag(point);
      } else if (drag.kind == _HandleKind.circleRadius) {
        final entry = _selectedEntry;
        final center = entry?.center;
        if (center != null) {
          final centerScreen = _toScreen(center);
          final dxMeters = (local.dx - centerScreen.dx) * _metersPerPixel;
          final dyMeters = (local.dy - centerScreen.dy) * _metersPerPixel;
          widget.onCircleRadiusDrag(
            math.sqrt(dxMeters * dxMeters + dyMeters * dyMeters) / 1000,
          );
        }
      }
      return;
    }
    setState(() {
      if (details.scale > 0 && _scaleStartMetersPerPixel > 0) {
        _metersPerPixel = (_scaleStartMetersPerPixel / details.scale).clamp(
          6.0,
          500.0,
        );
      }
      final delta = details.focalPointDelta;
      _centerLat = (_centerLat + delta.dy * _metersPerPixel / _metersPerDegLat)
          .clamp(-84.0, 84.0);
      _centerLon += -delta.dx * _metersPerPixel / _metersPerDegLon;
    });
    _syncMapCamera();
  }

  void _handleScaleEnd(ScaleEndDetails details) {
    if (_drag != null) {
      _drag = null;
      widget.onDragEnd();
    }
    _publishScale();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        _applySize(size);
        return Stack(
          children: [
            Positioned.fill(child: _buildBasemap()),
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: _handleTapUp,
                onScaleStart: _handleScaleStart,
                onScaleUpdate: _handleScaleUpdate,
                onScaleEnd: _handleScaleEnd,
                child: MouseRegion(
                  onHover: (event) =>
                      widget.onPointerMoved(_toPoint(event.localPosition)),
                  child: ClipRect(
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _AirspaceMapPainter(
                        metersPerPixel: _metersPerPixel,
                        entries: widget.entries,
                        selectedId: widget.selectedId,
                        selectedVertex: widget.selectedVertex,
                        tool: widget.tool,
                        draft: widget.draft,
                        project: _toScreen,
                        projectRaw: _toScreenRaw,
                        showGrid: widget.source.isNone,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  static double _distanceMeters(AirspacePoint a, AirspacePoint b) {
    const earthRadius = 6371008.8;
    final latA = a.latitude * math.pi / 180;
    final latB = b.latitude * math.pi / 180;
    final deltaLat = (b.latitude - a.latitude) * math.pi / 180;
    final deltaLon = (b.longitude - a.longitude) * math.pi / 180;
    final h =
        (math.sin(deltaLat / 2) * math.sin(deltaLat / 2) +
                math.cos(latA) *
                    math.cos(latB) *
                    math.sin(deltaLon / 2) *
                    math.sin(deltaLon / 2))
            .clamp(0.0, 1.0);
    return earthRadius * 2 * math.atan2(math.sqrt(h), math.sqrt(1 - h));
  }

  static bool _pointInPolygon(
    AirspacePoint point,
    List<AirspacePoint> polygon,
  ) {
    var inside = false;
    for (var i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
      final yi = polygon[i].latitude;
      final xi = polygon[i].longitude;
      final yj = polygon[j].latitude;
      final xj = polygon[j].longitude;
      final intersects =
          ((yi > point.latitude) != (yj > point.latitude)) &&
          (point.longitude <
              (xj - xi) * (point.latitude - yi) / ((yj - yi) + 1e-12) + xi);
      if (intersects) inside = !inside;
    }
    return inside;
  }
}

class _AirspaceMapPainter extends CustomPainter {
  _AirspaceMapPainter({
    required this.metersPerPixel,
    required this.entries,
    required this.selectedId,
    required this.selectedVertex,
    required this.tool,
    required this.draft,
    required this.project,
    required this.projectRaw,
    required this.showGrid,
  });

  static const Color _background = Color(0xFF0A1120);
  static const Color _labelBackground = Color(0xE60B1221);
  static const Color _muted = Color(0xFF94A3B8);
  static const Color _selectedColor = Color(0xFFFBBF24);

  /// Volumes smaller than this on screen are not worth a path: a whole national
  /// dataset zoomed out would otherwise build thousands of sub-pixel polygons.
  static const double _minExtentPx = 2.5;

  /// Upper bound on volumes painted per frame. The largest on-screen volumes
  /// win, plus the selection, which is drawn in its own pass.
  static const int _maxDrawnEntries = 400;

  /// Upper bound on labels per frame — each one costs a text layout.
  static const int _maxLabels = 28;

  /// A label needs this much room to stay legible (px).
  static const double _minLabelWidthPx = 44;
  static const double _minLabelHeightPx = 15;

  final double metersPerPixel;
  final List<AirspaceEntry> entries;
  final String? selectedId;
  final int selectedVertex;
  final _MapTool tool;
  final List<AirspacePoint> draft;

  /// WGS-84 point -> canvas offset. Provided by the view so the painter shares
  /// its camera and any GCJ-02 display shift with the hit-testing code.
  final Offset Function(AirspacePoint point) project;

  /// Cheap unshifted projection used for culling only: the GCJ-02 display
  /// shift varies by less than a kilometre across a screen, so a generous
  /// margin covers it without paying for a shift per vertex.
  final Offset Function(double lat, double lon) projectRaw;

  /// When false a raster basemap is underneath, so the tactical grid and its
  /// background are skipped.
  final bool showGrid;

  @override
  void paint(Canvas canvas, Size canvasSize) {
    if (showGrid) {
      canvas.drawRect(Offset.zero & canvasSize, Paint()..color = _background);
      _paintGrid(canvas, canvasSize);
      _paintContours(canvas, canvasSize);
    }
    _paintEntries(canvas, canvasSize);
    _paintDraft(canvas);
    _paintHandles(canvas);
    _paintScaleBar(canvas, canvasSize);
  }

  void _paintGrid(Canvas canvas, Size canvasSize) {
    final minor = Paint()..color = const Color(0x0D94A3B8);
    final major = Paint()..color = const Color(0x1438BDF8);
    var index = 0;
    for (var x = 0.0; x <= canvasSize.width; x += 18, index++) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, canvasSize.height),
        index % 4 == 0 ? major : minor,
      );
    }
    index = 0;
    for (var y = 0.0; y <= canvasSize.height; y += 18, index++) {
      canvas.drawLine(
        Offset(0, y),
        Offset(canvasSize.width, y),
        index % 4 == 0 ? major : minor,
      );
    }
  }

  void _paintContours(Canvas canvas, Size canvasSize) {
    final contour = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0x2610B981);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(canvasSize.width * 0.28, canvasSize.height * 0.32),
        width: canvasSize.width * 0.72,
        height: canvasSize.height * 0.22,
      ),
      contour,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(canvasSize.width * 0.28, canvasSize.height * 0.32),
        width: canvasSize.width * 0.44,
        height: canvasSize.height * 0.13,
      ),
      contour,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(canvasSize.width * 0.74, canvasSize.height * 0.72),
        width: canvasSize.width * 0.5,
        height: canvasSize.height * 0.16,
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0x1F94A3B8),
    );
  }

  void _paintEntries(Canvas canvas, Size canvasSize) {
    // The library can hold a whole national dataset, so the painting path is
    // built from an explicitly bounded, culled selection:
    //   1. skip volumes off screen (or too small to see),
    //   2. cap how many volumes are painted,
    //   3. merge every volume of a class into one path (7 fills / 7 strokes
    //      instead of two draw calls per volume),
    //   4. cap the label count.
    final viewport = Offset.zero & canvasSize;
    final margin = math.max(
      64.0,
      2500 / (metersPerPixel <= 0 ? 1 : metersPerPixel),
    );
    final cullRect = viewport.inflate(margin);

    final visible = <(AirspaceEntry, Rect)>[];
    AirspaceEntry? selected;
    for (final entry in entries) {
      if (!entry.active) continue;
      final rect = _screenRect(entry);
      if (rect == null || !rect.overlaps(cullRect)) continue;
      if (rect.width < _minExtentPx && rect.height < _minExtentPx) continue;
      if (entry.id == selectedId) {
        selected = entry;
        continue;
      }
      visible.add((entry, rect));
    }
    if (visible.length > _maxDrawnEntries) {
      // Off-screen work is already gone; keep the largest volumes, which are
      // the ones a zoomed-out view is actually about.
      visible.sort((a, b) {
        final areaA = a.$2.width * a.$2.height;
        final areaB = b.$2.width * b.$2.height;
        return areaB.compareTo(areaA);
      });
      visible.removeRange(_maxDrawnEntries, visible.length);
    }

    final fills = <Color, Path>{};
    final strokes = <Color, Path>{};
    final labels = <(AirspaceEntry, Rect, Color)>[];
    for (final (entry, rect) in visible) {
      final path = _entryPath(entry);
      if (path == null) continue;
      final color = airspaceClassColor(entry.airspaceClass);
      (fills[color] ??= Path()).addPath(path, Offset.zero);
      (strokes[color] ??= Path()).addPath(path, Offset.zero);
      if (labels.length < _maxLabels &&
          rect.width >= _minLabelWidthPx &&
          rect.height >= _minLabelHeightPx) {
        labels.add((entry, rect, color));
      }
    }
    for (final entry in fills.entries) {
      canvas.drawPath(
        entry.value,
        Paint()
          ..style = PaintingStyle.fill
          ..color = entry.key.withValues(alpha: 0.18),
      );
    }
    for (final entry in strokes.entries) {
      canvas.drawPath(
        entry.value,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeJoin = StrokeJoin.round
          ..color = entry.key,
      );
    }

    final selection = selected;
    if (selection != null) {
      final path = _entryPath(selection);
      if (path != null) {
        final color = airspaceClassColor(selection.airspaceClass);
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.fill
            ..color = color.withValues(alpha: 0.22),
        );
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6
            ..strokeJoin = StrokeJoin.round
            ..color = _selectedColor,
        );
        _paintEntryLabel(canvas, canvasSize, selection, true, color);
      }
    }

    for (final (entry, _, color) in labels) {
      _paintEntryLabel(canvas, canvasSize, entry, false, color);
    }
  }

  /// Screen-space bounds of [entry], from its precomputed bounding box.
  ///
  /// Used for culling only, so the cheap unshifted projection is enough: the
  /// GCJ-02 display shift is tiny next to the cull margin.
  Rect? _screenRect(AirspaceEntry entry) {
    final topLeft = projectRaw(entry.maxLat, entry.minLon);
    final bottomRight = projectRaw(entry.minLat, entry.maxLon);
    if (!topLeft.dx.isFinite ||
        !topLeft.dy.isFinite ||
        !bottomRight.dx.isFinite ||
        !bottomRight.dy.isFinite) {
      return null;
    }
    return Rect.fromLTRB(
      math.min(topLeft.dx, bottomRight.dx),
      math.min(topLeft.dy, bottomRight.dy),
      math.max(topLeft.dx, bottomRight.dx),
      math.max(topLeft.dy, bottomRight.dy),
    );
  }

  /// Screen-space outline of [entry], or null when it has no drawable geometry.
  Path? _entryPath(AirspaceEntry entry) {
    final path = Path();
    if (entry.isCircle) {
      final center = entry.center;
      if (center == null) return null;
      final radius = entry.radiusKm * 1000 / metersPerPixel;
      if (radius <= 0 || !radius.isFinite) return null;
      path.addOval(Rect.fromCircle(center: project(center), radius: radius));
      return path;
    }
    if (entry.points.length < 3) return null;
    path.addPolygon([for (final point in entry.points) project(point)], true);
    return path;
  }

  void _paintEntryLabel(
    Canvas canvas,
    Size canvasSize,
    AirspaceEntry entry,
    bool selected,
    Color color,
  ) {
    final anchor = entry.labelAnchor;
    if (anchor == null) return;
    final screen = project(anchor);
    if (screen.dx < -80 ||
        screen.dx > canvasSize.width + 80 ||
        screen.dy < -30 ||
        screen.dy > canvasSize.height + 30) {
      return;
    }
    final title = _text(
      '${entry.airspaceClass.code} · ${_shortName(entry.name)}',
      fontSize: 9.5,
      fontWeight: FontWeight.w700,
    );
    final subtitle = _text(
      entry.altitudeBandCompact(feet: false),
      fontSize: 8,
      color: _muted,
    );
    final width = math.max(title.width, subtitle.width) + 14;
    final height = title.height + subtitle.height + 7;
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: screen, width: width, height: height),
      const Radius.circular(6),
    );
    canvas.drawRRect(rect, Paint()..color = _labelBackground);
    canvas.drawRRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = selected ? _selectedColor : color,
    );
    title.paint(
      canvas,
      Offset(screen.dx - title.width / 2, screen.dy - title.height),
    );
    subtitle.paint(
      canvas,
      Offset(screen.dx - subtitle.width / 2, screen.dy + 1),
    );
  }

  void _paintDraft(Canvas canvas) {
    if (draft.isEmpty) return;
    const draftColor = Color(0xFF38BDF8);
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = draftColor;
    if (draft.length >= 3) {
      final path = Path()
        ..addPolygon([for (final point in draft) project(point)], true);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.fill
          ..color = draftColor.withValues(alpha: 0.2),
      );
      canvas.drawPath(path, outline);
    } else if (draft.length == 2) {
      canvas.drawLine(project(draft[0]), project(draft[1]), outline);
    }
    for (var index = 0; index < draft.length; index++) {
      final screen = project(draft[index]);
      canvas.drawCircle(screen, 5.5, Paint()..color = const Color(0xFF38BDF8));
      canvas.drawCircle(
        screen,
        5.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = const Color(0xFFFFFFFF),
      );
      final tag = _text(
        'V${index + 1}',
        fontSize: 9,
        fontWeight: FontWeight.w700,
        color: const Color(0xFFE0F2FE),
      );
      tag.paint(canvas, Offset(screen.dx - tag.width / 2, screen.dy - 16));
    }
  }

  void _paintHandles(Canvas canvas) {
    if (tool != _MapTool.select || selectedId == null) return;
    AirspaceEntry? entry;
    for (final item in entries) {
      if (item.id == selectedId) {
        entry = item;
        break;
      }
    }
    if (entry == null) return;
    if (entry.isCircle) {
      final center = entry.center;
      if (center == null) return;
      final centerScreen = project(center);
      final radiusPixels = entry.radiusKm * 1000 / metersPerPixel;
      final knob = centerScreen + Offset(radiusPixels, 0);
      canvas.drawLine(
        centerScreen,
        knob,
        Paint()
          ..strokeWidth = 1.8
          ..color = _selectedColor,
      );
      canvas.drawCircle(centerScreen, 7, Paint()..color = _selectedColor);
      canvas.drawCircle(
        centerScreen,
        7,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = _background,
      );
      canvas.drawCircle(knob, 7.5, Paint()..color = const Color(0xFF38BDF8));
      canvas.drawCircle(
        knob,
        7.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xFFFFFFFF),
      );
      return;
    }
    final points = entry.points;
    for (var index = 0; index < points.length; index++) {
      final next = (index + 1) % points.length;
      final mid = (project(points[index]) + project(points[next])) / 2;
      canvas.drawCircle(mid, 7, Paint()..color = const Color(0xFF0F172A));
      canvas.drawCircle(
        mid,
        7,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = const Color(0xFF10B981),
      );
      final plus = _text(
        '+',
        fontSize: 10,
        fontWeight: FontWeight.w700,
        color: const Color(0xFF10B981),
      );
      plus.paint(canvas, Offset(mid.dx - plus.width / 2, mid.dy - 6));
    }
    for (var index = 0; index < points.length; index++) {
      final screen = project(points[index]);
      final current = index == selectedVertex;
      canvas.drawCircle(
        screen,
        current ? 13 : 10,
        Paint()
          ..color = current
              ? _selectedColor.withValues(alpha: 0.28)
              : const Color(0x3338BDF8),
      );
      canvas.drawCircle(
        screen,
        6.5,
        Paint()..color = current ? _selectedColor : const Color(0xFF38BDF8),
      );
      canvas.drawCircle(
        screen,
        6.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = _background,
      );
      final tag = _text(
        'V${index + 1}',
        fontSize: 9,
        fontWeight: FontWeight.w700,
        color: current ? const Color(0xFFFDE68A) : const Color(0xFFE0F2FE),
      );
      tag.paint(canvas, Offset(screen.dx - tag.width / 2, screen.dy - 20));
    }
  }

  void _paintScaleBar(Canvas canvas, Size canvasSize) {
    const targetPixels = 90.0;
    final targetMeters = targetPixels * metersPerPixel;
    const candidates = [0.5, 1.0, 2.0, 5.0, 10.0, 20.0, 50.0, 100.0, 200.0];
    var kilometers = candidates.last;
    for (final candidate in candidates) {
      if (candidate * 1000 >= targetMeters) {
        kilometers = candidate;
        break;
      }
    }
    final pixels = kilometers * 1000 / metersPerPixel;
    final y = canvasSize.height - 18;
    const x = 16.0;
    final label = _text(
      kilometers < 1
          ? '${kilometers.toStringAsFixed(1)} km'
          : '${kilometers.toStringAsFixed(0)} km',
      fontSize: 9,
      color: _muted,
    );
    // Over imagery the scale bar needs its own backdrop to stay legible.
    if (!showGrid) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(x - 7, y - label.height - 10, x + pixels + 7, y + 8),
          const Radius.circular(6),
        ),
        Paint()..color = const Color(0x990A1120),
      );
    }
    final paint = Paint()
      ..strokeWidth = 1.6
      ..color = _muted;
    canvas.drawLine(Offset(x, y), Offset(x + pixels, y), paint);
    canvas.drawLine(Offset(x, y - 4), Offset(x, y + 4), paint);
    canvas.drawLine(
      Offset(x + pixels, y - 4),
      Offset(x + pixels, y + 4),
      paint,
    );
    label.paint(
      canvas,
      Offset(x + pixels / 2 - label.width / 2, y - label.height - 4),
    );
  }

  TextPainter _text(
    String value, {
    double fontSize = 10,
    Color color = const Color(0xFFF8FAFC),
    FontWeight fontWeight = FontWeight.w600,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(
          fontSize: fontSize,
          color: color,
          fontWeight: fontWeight,
          letterSpacing: 0.1,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    );
    painter.layout();
    return painter;
  }

  @override
  bool shouldRepaint(_AirspaceMapPainter oldDelegate) => true;
}

String _shortName(String name) {
  final runes = name.runes.toList(growable: false);
  if (runes.length <= 9) return name;
  return '${String.fromCharCodes(runes.take(9))}…';
}

// ── Properties / vertices drawer ───────────────────────────────────────────

class _AirspaceEditorDrawer extends StatefulWidget {
  const _AirspaceEditorDrawer({
    super.key,
    required this.entry,
    required this.feet,
    required this.onFeetChanged,
    required this.onClose,
    required this.onSave,
    required this.onDelete,
    required this.onDuplicate,
    required this.onPointsChanged,
    required this.onCenterCommitted,
    required this.onRadiusPreview,
    required this.onRadiusCommit,
    required this.onNotice,
  });

  final AirspaceEntry entry;
  final bool feet;
  final ValueChanged<bool> onFeetChanged;
  final VoidCallback onClose;
  final ValueChanged<AirspaceEntry> onSave;
  final VoidCallback onDelete;
  final VoidCallback onDuplicate;
  final ValueChanged<List<AirspacePoint>> onPointsChanged;
  final ValueChanged<AirspacePoint> onCenterCommitted;
  final ValueChanged<double> onRadiusPreview;
  final ValueChanged<double> onRadiusCommit;
  final ValueChanged<String> onNotice;

  @override
  State<_AirspaceEditorDrawer> createState() => _AirspaceEditorDrawerState();
}

class _AirspaceEditorDrawerState extends State<_AirspaceEditorDrawer> {
  late final TextEditingController _name;
  late final TextEditingController _frequency;
  late final TextEditingController _note;
  late final TextEditingController _floor;
  late final TextEditingController _ceiling;
  late final TextEditingController _radius;
  late AirspaceClass _airspaceClass;
  late bool _active;
  late AirspaceAltitudeRef _floorRef;
  late AirspaceAltitudeRef _ceilingRef;
  _DrawerPane _pane = _DrawerPane.properties;
  bool _convertingUnits = false;

  @override
  void initState() {
    super.initState();
    final entry = widget.entry;
    _airspaceClass = entry.airspaceClass;
    _active = entry.active;
    _floorRef = entry.floorRef;
    _ceilingRef = entry.ceilingRef;
    _name = TextEditingController(text: entry.name);
    _frequency = TextEditingController(text: entry.frequency);
    _note = TextEditingController(text: entry.note);
    _floor = TextEditingController(text: _displayAltitude(entry.floorM));
    _ceiling = TextEditingController(text: _displayAltitude(entry.ceilingM));
    _radius = TextEditingController(text: entry.radiusKm.toStringAsFixed(1));
    _floor.addListener(_onAltitudeChanged);
    _ceiling.addListener(_onAltitudeChanged);
  }

  @override
  void didUpdateWidget(_AirspaceEditorDrawer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.feet != widget.feet) {
      final floor = _parseValue(_floor.text);
      final ceiling = _parseValue(_ceiling.text);
      final factor = widget.feet ? 3.28084 : 1 / 3.28084;
      _convertingUnits = true;
      _floor.text = floor == null ? '' : (floor * factor).round().toString();
      _ceiling.text = ceiling == null
          ? ''
          : (ceiling * factor).round().toString();
      _convertingUnits = false;
    }
    if (widget.entry.isCircle &&
        oldWidget.entry.radiusKm != widget.entry.radiusKm) {
      final text = widget.entry.radiusKm.toStringAsFixed(1);
      if (_radius.text != text) _radius.text = text;
    }
  }

  @override
  void dispose() {
    _floor.removeListener(_onAltitudeChanged);
    _ceiling.removeListener(_onAltitudeChanged);
    _name.dispose();
    _frequency.dispose();
    _note.dispose();
    _floor.dispose();
    _ceiling.dispose();
    _radius.dispose();
    super.dispose();
  }

  void _onAltitudeChanged() {
    if (_convertingUnits || !mounted) return;
    setState(() {});
  }

  String _displayAltitude(double meters) =>
      (widget.feet ? meters * 3.28084 : meters).round().toString();

  static double? _parseValue(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  double _altitudeInMeters(String text) {
    final value = _parseValue(text) ?? 0;
    return widget.feet ? value * 0.3048 : value;
  }

  double? _radiusValue() {
    final value = _parseValue(_radius.text);
    if (value == null) return null;
    return value.clamp(0.5, 15).toDouble();
  }

  void _save() {
    final l10n = AppLocalizations.of(context);
    final name = _name.text.trim();
    if (name.isEmpty) {
      widget.onNotice(l10n.airspaceNameRequired);
      return;
    }
    final radius = _radiusValue();
    widget.onSave(
      widget.entry.copyWith(
        name: name,
        airspaceClass: _airspaceClass,
        active: _active,
        floorRef: _floorRef,
        floorM: _altitudeInMeters(_floor.text),
        ceilingRef: _ceilingRef,
        ceilingM: _altitudeInMeters(_ceiling.text),
        frequency: _frequency.text,
        note: _note.text,
        radiusKm: widget.entry.isCircle ? radius : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final entry = widget.entry;
    return Material(
      color: theme.colorScheme.surfaceContainerHigh,
      elevation: 18,
      clipBehavior: Clip.antiAlias,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: Column(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onClose,
            child: Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 4),
              child: Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 8, 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: airspaceClassColor(
                      _airspaceClass,
                    ).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: airspaceClassColor(
                        _airspaceClass,
                      ).withValues(alpha: 0.5),
                    ),
                  ),
                  child: Text(
                    _airspaceClass.code,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: airspaceClassColor(_airspaceClass),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.airspaceDrawerTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        entry.isCircle
                            ? 'R=${entry.radiusKm.toStringAsFixed(1)} km · '
                                  '${entry.areaKm2.toStringAsFixed(1)} km²'
                            : '${l10n.airspaceVerticesTab(entry.points.length)} · '
                                  '${l10n.airspacePolygonMetrics(entry.areaKm2.toStringAsFixed(1), entry.perimeterKm.toStringAsFixed(1))}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: widget.onDuplicate,
                  child: Text(l10n.airspaceDuplicate),
                ),
                IconButton(
                  onPressed: widget.onClose,
                  tooltip: l10n.close,
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: _DrawerTab(
                    label: l10n.airspacePropertiesTab,
                    selected: _pane == _DrawerPane.properties,
                    onTap: () => setState(() => _pane = _DrawerPane.properties),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _DrawerTab(
                    label: entry.isCircle
                        ? l10n.airspaceCircleCenter
                        : l10n.airspaceVerticesTab(entry.points.length),
                    selected: _pane == _DrawerPane.vertices,
                    onTap: () => setState(() => _pane = _DrawerPane.vertices),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _pane == _DrawerPane.properties
                ? _buildPropertiesPane(l10n, theme)
                : _buildVerticesPane(l10n, theme),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 14, 10),
            child: Row(
              children: [
                OutlinedButton(
                  onPressed: widget.onDelete,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                    side: BorderSide(
                      color: theme.colorScheme.error.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(l10n.delete),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: _save,
                    child: Text(l10n.airspaceSaveChanges),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPropertiesPane(AppLocalizations l10n, ThemeData theme) {
    final entry = widget.entry;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: _LabeledField(
                label: l10n.airspaceNameLabel,
                controller: _name,
              ),
            ),
            const SizedBox(width: 10),
            Column(
              children: [
                Text(
                  l10n.airspaceEnabled,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                Switch(
                  value: _active,
                  onChanged: (value) => setState(() => _active = value),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          l10n.airspaceClassLabel,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final kind in AirspaceClass.values)
              ChoiceChip(
                label: Text(_airspaceClassLabel(kind, l10n)),
                selected: _airspaceClass == kind,
                onSelected: (_) => setState(() => _airspaceClass = kind),
                selectedColor: airspaceClassColor(kind).withValues(alpha: 0.22),
                labelStyle: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: _airspaceClass == kind
                      ? FontWeight.w700
                      : FontWeight.w500,
                ),
                visualDensity: VisualDensity.compact,
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.airspaceAltitudeBand,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              segments: [
                ButtonSegment(value: false, label: Text(l10n.airspaceMeters)),
                ButtonSegment(value: true, label: Text(l10n.airspaceFeet)),
              ],
              selected: {widget.feet},
              onSelectionChanged: (selection) =>
                  widget.onFeetChanged(selection.first),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _AltitudeCard(
                label: l10n.airspaceLowerLimit,
                unitLabel: widget.feet ? 'ft' : 'm',
                controller: _floor,
                reference: _floorRef,
                hint: _conversionHint(_floor.text),
                onReferenceChanged: (value) =>
                    setState(() => _floorRef = value),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _AltitudeCard(
                label: l10n.airspaceUpperLimit,
                unitLabel: widget.feet ? 'ft' : 'm',
                controller: _ceiling,
                reference: _ceilingRef,
                hint: _conversionHint(_ceiling.text),
                onReferenceChanged: (value) =>
                    setState(() => _ceilingRef = value),
              ),
            ),
          ],
        ),
        if (entry.isCircle) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: theme.colorScheme.outlineVariant),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.airspaceCircleRadiusLabel,
                        style: theme.textTheme.labelMedium,
                      ),
                    ),
                    SizedBox(
                      width: 76,
                      child: TextField(
                        controller: _radius,
                        textAlign: TextAlign.end,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                        ],
                        onSubmitted: (value) {
                          final radius = _radiusValue() ?? entry.radiusKm;
                          widget.onRadiusCommit(radius);
                        },
                        decoration: const InputDecoration(
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text('km', style: theme.textTheme.labelSmall),
                  ],
                ),
                Slider(
                  value: _radiusValue() ?? entry.radiusKm,
                  min: 0.5,
                  max: 15,
                  divisions: 145,
                  onChanged: (value) {
                    _radius.text = value.toStringAsFixed(1);
                    widget.onRadiusPreview(value);
                  },
                  onChangeEnd: widget.onRadiusCommit,
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _LabeledField(
                label: l10n.airspaceFrequency,
                controller: _frequency,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: _LabeledField(label: l10n.airspaceNote, controller: _note),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildVerticesPane(AppLocalizations l10n, ThemeData theme) {
    final entry = widget.entry;
    if (entry.isCircle) {
      final center = entry.center;
      return ListView(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
        children: [
          Text(
            l10n.airspaceCircleCenter,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: theme.colorScheme.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.airspaceLatitude,
                        style: theme.textTheme.labelSmall,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        l10n.airspaceLongitude,
                        style: theme.textTheme.labelSmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: _CoordinateField(
                        value: center?.latitude ?? 0,
                        onCommit: (value) => widget.onCenterCommitted(
                          AirspacePoint(
                            latitude: value.clamp(-90, 90),
                            longitude: center?.longitude ?? 0,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _CoordinateField(
                        value: center?.longitude ?? 0,
                        onCommit: (value) => widget.onCenterCommitted(
                          AirspacePoint(
                            latitude: center?.latitude ?? 0,
                            longitude: value.clamp(-180, 180),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    }

    final points = entry.points;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.airspaceVertexSequence,
                  maxLines: 2,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _addVertex,
                icon: const Icon(Icons.add, size: 16),
                label: Text(l10n.airspaceInsertVertex),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            itemCount: points.length,
            separatorBuilder: (context, index) => const SizedBox(height: 6),
            itemBuilder: (context, index) =>
                _buildVertexRow(l10n, theme, index, points[index]),
          ),
        ),
      ],
    );
  }

  Widget _buildVertexRow(
    AppLocalizations l10n,
    ThemeData theme,
    int index,
    AirspacePoint point,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              'V${index + 1}',
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: _CoordinateField(
                    value: point.latitude,
                    onCommit: (value) => _commitVertex(
                      index,
                      AirspacePoint(
                        latitude: value.clamp(-90, 90),
                        longitude: point.longitude,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _CoordinateField(
                    value: point.longitude,
                    onCommit: (value) => _commitVertex(
                      index,
                      AirspacePoint(
                        latitude: point.latitude,
                        longitude: value.clamp(-180, 180),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => _moveVertexUp(index),
            iconSize: 16,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            icon: const Icon(Icons.arrow_upward),
          ),
          IconButton(
            onPressed: () => _deleteVertex(index),
            iconSize: 16,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            color: theme.colorScheme.error,
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }

  String _conversionHint(String raw) {
    final value = _parseValue(raw);
    if (value == null) return '';
    return widget.feet
        ? '≈ ${(value / 3.28084).round()} m'
        : '≈ ${(value * 3.28084).round()} ft';
  }

  void _commitVertex(int index, AirspacePoint point) {
    final points = List<AirspacePoint>.of(widget.entry.points);
    if (index < 0 || index >= points.length) return;
    points[index] = point;
    widget.onPointsChanged(points);
  }

  void _addVertex() {
    final points = List<AirspacePoint>.of(widget.entry.points);
    if (points.isEmpty) return;
    final first = points.first;
    final last = points.last;
    points.add(
      AirspacePoint(
        latitude: (first.latitude + last.latitude) / 2,
        longitude: (first.longitude + last.longitude) / 2,
      ),
    );
    widget.onPointsChanged(points);
    widget.onNotice(
      AppLocalizations.of(context).airspaceVertexInserted(points.length),
    );
  }

  void _moveVertexUp(int index) {
    final points = List<AirspacePoint>.of(widget.entry.points);
    if (points.length < 2) return;
    final previous = (index - 1 + points.length) % points.length;
    final swap = points[index];
    points[index] = points[previous];
    points[previous] = swap;
    widget.onPointsChanged(points);
  }

  void _deleteVertex(int index) {
    final l10n = AppLocalizations.of(context);
    final points = List<AirspacePoint>.of(widget.entry.points);
    if (points.length <= 3) {
      widget.onNotice(l10n.airspaceMinimumVertices);
      return;
    }
    points.removeAt(index);
    widget.onPointsChanged(points);
  }
}

class _DrawerTab extends StatelessWidget {
  const _DrawerTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? theme.colorScheme.primaryContainer
              : theme.colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? theme.colorScheme.primary.withValues(alpha: 0.5)
                : theme.colorScheme.outlineVariant,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelMedium?.copyWith(
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? theme.colorScheme.onPrimaryContainer
                : theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _LabeledField extends StatelessWidget {
  const _LabeledField({required this.label, required this.controller});

  final String label;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          decoration: const InputDecoration(
            isDense: true,
            border: OutlineInputBorder(),
          ),
        ),
      ],
    );
  }
}

class _AltitudeCard extends StatelessWidget {
  const _AltitudeCard({
    required this.label,
    required this.unitLabel,
    required this.controller,
    required this.reference,
    required this.hint,
    required this.onReferenceChanged,
  });

  final String label;
  final String unitLabel;
  final TextEditingController controller;
  final AirspaceAltitudeRef reference;
  final String hint;
  final ValueChanged<AirspaceAltitudeRef> onReferenceChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: theme.textTheme.labelSmall)),
              DropdownButton<AirspaceAltitudeRef>(
                value: reference,
                isDense: true,
                underline: const SizedBox.shrink(),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
                items: [
                  for (final value in AirspaceAltitudeRef.values)
                    DropdownMenuItem(
                      value: value,
                      child: Text(
                        value.code,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) onReferenceChanged(value);
                },
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  textAlign: TextAlign.end,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[-0-9.,]')),
                  ],
                  decoration: const InputDecoration(
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(unitLabel, style: theme.textTheme.labelSmall),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            hint,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _CoordinateField extends StatefulWidget {
  const _CoordinateField({required this.value, required this.onCommit});

  final double value;
  final ValueChanged<double> onCommit;

  @override
  State<_CoordinateField> createState() => _CoordinateFieldState();
}

class _CoordinateFieldState extends State<_CoordinateField> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: _formatted(widget.value));
    _focusNode = FocusNode()..addListener(_handleFocusChange);
  }

  @override
  void didUpdateWidget(_CoordinateField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_focusNode.hasFocus && _controller.text != _formatted(widget.value)) {
      _controller.text = _formatted(widget.value);
    }
  }

  @override
  void dispose() {
    _focusNode
      ..removeListener(_handleFocusChange)
      ..dispose();
    _controller.dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (!_focusNode.hasFocus) _commit();
  }

  void _commit() {
    final value = double.tryParse(_controller.text.trim().replaceAll(',', '.'));
    if (value == null) {
      _controller.text = _formatted(widget.value);
      return;
    }
    if (value != widget.value) widget.onCommit(value);
  }

  static String _formatted(double value) => value.toStringAsFixed(5);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TextField(
      controller: _controller,
      focusNode: _focusNode,
      keyboardType: const TextInputType.numberWithOptions(
        decimal: true,
        signed: true,
      ),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[-0-9.]'))],
      onSubmitted: (_) => _commit(),
      style: theme.textTheme.labelSmall?.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      decoration: const InputDecoration(
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        border: OutlineInputBorder(),
      ),
    );
  }
}
