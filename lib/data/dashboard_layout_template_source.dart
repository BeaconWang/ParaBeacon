import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dashboard_layout_remote_service.dart';
import 'layout_store.dart';

/// A dashboard layout published on the ParaBeacon Server, addressed by the
/// owner's username because server ids are only unique per account.
@immutable
class TemplateLayoutRef {
  const TemplateLayoutRef({
    required this.id,
    required this.owner,
    required this.name,
  });

  final String id;

  /// Username of the pilot who published the layout; empty for the signed-in
  /// account's own layouts.
  final String owner;

  final String name;

  bool matches({required String id, required String owner}) =>
      this.id == id && this.owner == owner;

  Map<String, dynamic> toJson() => {'id': id, 'owner': owner, 'name': name};

  /// Rebuilds a reference from [toJson] output, or null when it is not
  /// structurally valid.
  static TemplateLayoutRef? tryParse(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final id = value['id'];
    final owner = value['owner'];
    final name = value['name'];
    if (id is! String || !DashboardLayoutRemoteService.isValidLayoutId(id)) {
      return null;
    }
    if (owner is! String ||
        owner.runes.length > 32 ||
        owner.contains(RegExp(r'[\x00-\x1f\x7f]'))) {
      return null;
    }
    if (name is! String ||
        name.trim().isEmpty ||
        name.trim().runes.length > DashboardLayoutRemoteService.maxNameRunes ||
        name.contains(RegExp(r'[\x00-\x1f\x7f]'))) {
      return null;
    }
    return TemplateLayoutRef(id: id, owner: owner, name: name.trim());
  }
}

/// Remembers which ParaBeacon Server dashboard layout feeds the "Page layout
/// template" chooser in edit mode, and downloads its pages on demand.
///
/// The selection is persisted locally so the templates survive restarts; the
/// downloaded bundle is cached in memory and dropped when the selection changes.
class DashboardLayoutTemplateSource extends ChangeNotifier {
  DashboardLayoutTemplateSource({DashboardLayoutRemoteService? remote})
    : _remote = remote ?? DashboardLayoutRemoteService.instance;

  static final DashboardLayoutTemplateSource instance =
      DashboardLayoutTemplateSource();

  /// A non-singleton source backed by the same storage key, for tests.
  @visibleForTesting
  static DashboardLayoutTemplateSource createForTest({
    DashboardLayoutRemoteService? remote,
  }) => DashboardLayoutTemplateSource(remote: remote);

  static const _storageKey = 'pb.layout.template-source.v1';

  final DashboardLayoutRemoteService _remote;

  TemplateLayoutRef? _selection;
  bool _loaded = false;
  Future<void>? _loading;
  SavedLayout? _cachedLayout;
  TemplateLayoutRef? _cachedFor;

  /// The layout whose pages are offered as page templates, or null when none
  /// has been picked.
  TemplateLayoutRef? get selection => _selection;

  bool get isLoaded => _loaded;

  /// Loads the remembered selection once; concurrent callers share the future.
  Future<void> ensureLoaded() {
    if (_loaded) return Future<void>.value();
    return _loading ??= _load().whenComplete(() => _loading = null);
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      _selection = raw == null || raw.isEmpty
          ? null
          : TemplateLayoutRef.tryParse(jsonDecode(raw));
    } catch (_) {
      // Corrupt or unreadable storage: no selection.
      _selection = null;
    } finally {
      _loaded = true;
      notifyListeners();
    }
  }

  /// Selects [selection] as the template source (null clears the selection).
  Future<void> select(TemplateLayoutRef? selection) async {
    await ensureLoaded();
    if (_isSameSelection(selection)) return;
    _selection = selection;
    _cachedLayout = null;
    _cachedFor = null;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (selection == null) {
        await prefs.remove(_storageKey);
      } else {
        await prefs.setString(_storageKey, jsonEncode(selection.toJson()));
      }
    } on Exception {
      // Keep the in-memory selection; it only means it won't survive a restart.
    }
  }

  /// The highest-scoring layout in [layouts] (`apply_count + like_count * 10`),
  /// or null when empty.
  static RemoteDashboardLayout? mostLiked(
    Iterable<RemoteDashboardLayout> layouts,
  ) {
    RemoteDashboardLayout? best;
    for (final layout in layouts) {
      if (best == null || layout.score > best.score) best = layout;
    }
    return best;
  }

  /// Selects the highest-scoring layout, used as the default until the pilot
  /// picks one explicitly. An existing selection that is still offered is
  /// kept.
  Future<void> selectMostLiked(Iterable<RemoteDashboardLayout> layouts) async {
    await ensureLoaded();
    final current = _selection;
    if (current != null && isOfferedBy(current, layouts)) return;
    final best = mostLiked(layouts);
    if (best == null) return;
    await select(
      TemplateLayoutRef(id: best.id, owner: best.owner, name: best.name),
    );
  }

  /// True when [selection] is still offered by [layouts].
  bool isOfferedBy(
    TemplateLayoutRef selection,
    Iterable<RemoteDashboardLayout> layouts,
  ) {
    for (final layout in layouts) {
      if (selection.matches(id: layout.id, owner: layout.owner)) return true;
    }
    return false;
  }

  /// Downloads the selected layout, reusing the cached bundle when possible.
  ///
  /// Returns null when nothing is selected. Throws
  /// [DashboardLayoutRemoteException] when the download fails.
  Future<SavedLayout?> loadSelectedLayout({bool refresh = false}) async {
    await ensureLoaded();
    final selection = _selection;
    if (selection == null) return null;
    if (!refresh &&
        _cachedLayout != null &&
        _cachedFor != null &&
        _cachedFor!.matches(id: selection.id, owner: selection.owner)) {
      return _cachedLayout;
    }
    final layout = await _remote.download(
      selection.id,
      owner: selection.owner.isEmpty ? null : selection.owner,
    );
    _cachedLayout = layout;
    _cachedFor = selection;
    return layout;
  }

  /// Drops the cached bundle so the next load fetches the layout again.
  void clearCache() {
    _cachedLayout = null;
    _cachedFor = null;
  }

  bool _isSameSelection(TemplateLayoutRef? other) {
    final current = _selection;
    if (current == null || other == null) return current == other;
    return current.matches(id: other.id, owner: other.owner) &&
        current.name == other.name;
  }
}
