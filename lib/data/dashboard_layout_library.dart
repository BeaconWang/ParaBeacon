import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../controls/dash_page.dart';
import '../controls/placed_control.dart';
import 'layout_store.dart';

/// A named dashboard layout kept on this device, managed from the dashboard
/// layout manager and optionally uploaded to the ParaBeacon Server.
@immutable
class SavedDashboardLayout {
  const SavedDashboardLayout({
    required this.id,
    required this.name,
    required this.layout,
    required this.updatedAt,
    this.remoteId,
  });

  final String id;
  final String name;
  final SavedLayout layout;
  final DateTime updatedAt;

  /// Id of the matching layout on the ParaBeacon Server, once it has been
  /// uploaded. Set so a later upload updates that copy instead of adding a
  /// duplicate.
  final String? remoteId;

  int get pageCount => layout.pages.length;

  /// Page titles in page order, with null for untitled pages.
  List<String?> get pageTitles =>
      layout.pages.map((page) => page.title).toList(growable: false);

  SavedDashboardLayout copyWith({
    String? name,
    SavedLayout? layout,
    DateTime? updatedAt,
    String? remoteId,
  }) => SavedDashboardLayout(
    id: id,
    name: name ?? this.name,
    layout: layout ?? this.layout,
    updatedAt: updatedAt ?? this.updatedAt,
    remoteId: remoteId ?? this.remoteId,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    if (remoteId != null) 'remoteId': remoteId,
    'gridSize': layout.gridSize,
    'currentPage': layout.currentPage,
    'pages': layout.pages.map((page) => page.toJson()).toList(),
  };

  /// Server-side layout ids are limited to a conservative, URL-safe charset.
  static bool isValidRemoteId(String value) =>
      value.length <= 64 && RegExp(r'^[A-Za-z0-9._-]+$').hasMatch(value);

  /// Rebuilds an entry from [toJson] output, or null when the record is not
  /// structurally valid.
  static SavedDashboardLayout? tryParse(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final id = value['id'];
    final name = value['name'];
    final updatedAt = value['updatedAt'];
    final gridSize = value['gridSize'];
    final pagesJson = value['pages'];
    if (id is! String ||
        !DashboardLayoutLibrary.isValidId(id) ||
        name is! String ||
        !DashboardLayoutLibrary.isValidName(name) ||
        gridSize is! num ||
        !gridSize.isFinite ||
        gridSize < 16 ||
        gridSize > 120 ||
        pagesJson is! List ||
        pagesJson.isEmpty ||
        pagesJson.length > DashboardLayoutLibrary.maxPages) {
      return null;
    }

    final pages = <DashPage>[];
    final pageIds = <String>{};
    for (final pageJson in pagesJson) {
      if (pageJson is! Map<String, dynamic>) return null;
      final page = DashPage.fromJson(pageJson);
      if (!pageIds.add(page.id)) return null;
      pages.add(page);
    }

    final rawCurrentPage = (value['currentPage'] as num?)?.toInt() ?? 0;
    final rawRemoteId = value['remoteId'];
    return SavedDashboardLayout(
      id: id,
      name: name.trim(),
      layout: SavedLayout(
        pages: pages,
        gridSize: gridSize.toDouble(),
        currentPage: rawCurrentPage.clamp(0, pages.length - 1),
      ),
      updatedAt:
          DateTime.tryParse(updatedAt is String ? updatedAt : '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      remoteId: rawRemoteId is String && isValidRemoteId(rawRemoteId)
          ? rawRemoteId
          : null,
    );
  }
}

/// Persists the user's named dashboard layouts locally (SharedPreferences).
///
/// This is a library of *snapshots* of the dashboard; the live, always-current
/// dashboard itself is still persisted by [LayoutStore].
class DashboardLayoutLibrary extends ChangeNotifier {
  DashboardLayoutLibrary._();
  static final DashboardLayoutLibrary instance = DashboardLayoutLibrary._();

  /// A blank, non-singleton library backed by the same storage key, used by
  /// tests that need isolated state.
  @visibleForTesting
  static DashboardLayoutLibrary createForTest() => DashboardLayoutLibrary._();

  static const _storageKey = 'pb.layout.library.v1';

  /// Bump when the serialized shape changes incompatibly.
  static const _schemaVersion = 1;

  static const int maxLayouts = 50;
  static const int maxNameRunes = 60;
  static const int maxPages = 100;

  /// Guards the total SharedPreferences payload: every entry is embedded whole.
  static const int maxStoredBytes = 2 * 1024 * 1024;

  final List<SavedDashboardLayout> _layouts = <SavedDashboardLayout>[];
  bool _loaded = false;
  Future<void>? _loading;

  List<SavedDashboardLayout> get layouts =>
      List<SavedDashboardLayout>.unmodifiable(_layouts);

  bool get isLoaded => _loaded;

  bool get isFull => _layouts.length >= maxLayouts;

  SavedDashboardLayout? byId(String id) {
    for (final layout in _layouts) {
      if (layout.id == id) return layout;
    }
    return null;
  }

  /// Loads the library once; concurrent callers share the same future.
  Future<void> ensureLoaded() {
    if (_loaded) return Future<void>.value();
    return _loading ??= _load().whenComplete(() => _loading = null);
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      _layouts.clear();
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic> &&
            decoded['version'] == _schemaVersion &&
            decoded['layouts'] is List) {
          for (final entry in decoded['layouts'] as List) {
            final layout = SavedDashboardLayout.tryParse(entry);
            if (layout == null || byId(layout.id) != null) continue;
            if (_layouts.length >= maxLayouts) break;
            _layouts.add(layout);
          }
        }
      }
    } catch (_) {
      // Corrupt or unreadable storage: start from an empty library.
      _layouts.clear();
    } finally {
      _loaded = true;
      notifyListeners();
    }
  }

  /// Saves a new named layout. Returns null when the library is full.
  ///
  /// Throws [ArgumentError] for an invalid name and [FormatException] when the
  /// library would exceed the storage budget.
  Future<SavedDashboardLayout?> add({
    required String name,
    required SavedLayout layout,
  }) async {
    await ensureLoaded();
    final normalized = normalizeName(name);
    if (normalized == null) {
      throw ArgumentError.value(name, 'name', 'Invalid layout name');
    }
    if (isFull) return null;

    final entry = SavedDashboardLayout(
      id: _newLayoutId(),
      name: normalized,
      layout: copyLayout(layout),
      updatedAt: DateTime.now(),
    );
    await _commit([entry, ..._layouts]);
    return entry;
  }

  /// Renames a stored layout. Returns false when it no longer exists.
  Future<bool> rename(String id, String name) async {
    await ensureLoaded();
    final normalized = normalizeName(name);
    if (normalized == null) {
      throw ArgumentError.value(name, 'name', 'Invalid layout name');
    }
    final index = _layouts.indexWhere((layout) => layout.id == id);
    if (index < 0) return false;
    final next = List<SavedDashboardLayout>.of(_layouts);
    next[index] = next[index].copyWith(
      name: normalized,
      updatedAt: DateTime.now(),
    );
    await _commit(next);
    return true;
  }

  /// Replaces the stored snapshot (used by "save current dashboard" and by
  /// "update layout from the dashboard").
  Future<bool> update(String id, {required SavedLayout layout}) async {
    await ensureLoaded();
    final index = _layouts.indexWhere((entry) => entry.id == id);
    if (index < 0) return false;
    final next = List<SavedDashboardLayout>.of(_layouts);
    next[index] = next[index].copyWith(
      layout: copyLayout(layout),
      updatedAt: DateTime.now(),
    );
    await _commit(next);
    return true;
  }

  /// Records the id of the ParaBeacon Server copy of a local layout.
  Future<bool> attachRemote(String id, String remoteId) async {
    await ensureLoaded();
    if (!SavedDashboardLayout.isValidRemoteId(remoteId)) return false;
    final index = _layouts.indexWhere((layout) => layout.id == id);
    if (index < 0) return false;
    final next = List<SavedDashboardLayout>.of(_layouts);
    next[index] = next[index].copyWith(remoteId: remoteId);
    await _commit(next);
    return true;
  }

  /// Renames a page inside a stored layout. A null or blank [title] clears it.
  Future<bool> renamePage(String id, int pageIndex, String? title) async {
    await ensureLoaded();
    final normalized = normalizePageTitle(title);
    final index = _layouts.indexWhere((layout) => layout.id == id);
    if (index < 0) return false;
    final entry = _layouts[index];
    if (pageIndex < 0 || pageIndex >= entry.layout.pages.length) return false;
    final layout = copyLayout(entry.layout);
    layout.pages[pageIndex].title = normalized;
    final next = List<SavedDashboardLayout>.of(_layouts);
    next[index] = entry.copyWith(layout: layout, updatedAt: DateTime.now());
    await _commit(next);
    return true;
  }

  Future<bool> delete(String id) async {
    await ensureLoaded();
    final index = _layouts.indexWhere((layout) => layout.id == id);
    if (index < 0) return false;
    final next = List<SavedDashboardLayout>.of(_layouts)..removeAt(index);
    await _commit(next);
    return true;
  }

  /// Persists [next] and only then makes it the live list, so a failed size
  /// check never leaves the in-memory library out of sync with storage.
  Future<void> _commit(List<SavedDashboardLayout> next) async {
    final payload = jsonEncode({
      'version': _schemaVersion,
      'layouts': next.map((layout) => layout.toJson()).toList(),
    });
    if (utf8.encode(payload).length > maxStoredBytes) {
      throw const FormatException('Layout library is too large.');
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, payload);
    } catch (_) {
      // Best-effort persistence; keep the in-memory library usable.
    }
    _layouts
      ..clear()
      ..addAll(next);
    notifyListeners();
  }

  /// Deep-copies [layout] so a stored snapshot never shares the mutable
  /// [PlacedControl] instances with the live dashboard.
  static SavedLayout copyLayout(SavedLayout layout) {
    final pages = <DashPage>[];
    for (final page in layout.pages) {
      pages.add(_copyPage(page));
    }
    return SavedLayout(
      pages: pages,
      gridSize: layout.gridSize,
      currentPage: layout.currentPage.clamp(0, pages.length - 1),
    );
  }

  /// A copy of [layout] holding only the pages at [indexes], in page order.
  ///
  /// Used to upload a subset of pages; returns null when nothing is selected.
  static SavedLayout? selectPages(SavedLayout layout, Iterable<int> indexes) {
    final selected = indexes.toSet();
    final pages = <DashPage>[];
    for (var index = 0; index < layout.pages.length; index++) {
      if (selected.contains(index)) pages.add(_copyPage(layout.pages[index]));
    }
    if (pages.isEmpty) return null;
    return SavedLayout(
      pages: pages,
      gridSize: layout.gridSize,
      currentPage: 0,
    );
  }

  static DashPage _copyPage(DashPage page) {
    final controls = <PlacedControl>[];
    for (final control in page.controls) {
      final copy = PlacedControl.fromJson(control.toJson());
      if (copy != null) controls.add(copy);
    }
    return DashPage(
      id: page.id,
      controls: controls,
      icon: page.icon,
      title: page.title,
    );
  }

  /// Normalizes a layout name, or returns null when it is not acceptable
  /// (blank, too long, or containing control characters).
  static String? normalizeName(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty ||
        trimmed.runes.length > maxNameRunes ||
        trimmed.contains(RegExp(r'[\x00-\x1f\x7f]'))) {
      return null;
    }
    return trimmed;
  }

  /// Normalizes a page title. Blank means "untitled" (null); a title that is
  /// too long or contains control characters is rejected with [ArgumentError].
  static String? normalizePageTitle(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.runes.length > maxNameRunes ||
        trimmed.contains(RegExp(r'[\x00-\x1f\x7f]'))) {
      throw ArgumentError.value(value, 'title', 'Invalid page title');
    }
    return trimmed;
  }

  static bool isValidName(String value) => normalizeName(value) != null;

  static bool isValidId(String value) =>
      value.length <= 64 && RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(value);

  static String _newLayoutId() {
    final random = Random.secure();
    final buffer = StringBuffer('layout_');
    for (var i = 0; i < 16; i++) {
      buffer.write(random.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }
}
