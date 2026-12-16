import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/dashboard_layout_library.dart';
import '../data/dashboard_layout_remote_service.dart';
import '../data/dashboard_layout_template_source.dart';
import '../data/layout_config_io.dart';
import '../data/layout_store.dart';
import '../data/parabeacon_account_service.dart';
import '../l10n/app_localizations.dart';
import 'app_notice.dart';
import 'sheet_notice_host.dart';

/// Opens the dashboard layout manager: the live dashboard, the layouts saved on
/// this device, the layouts stored for the signed-in ParaBeacon account on the
/// server, and portable layout files (import/export).
///
/// [currentLayout] returns the live dashboard (used to save/upload/export it),
/// [onApplyLayout] installs a whole layout as the live dashboard,
/// [onApplyPage] replaces only the page being viewed with one page of a layout,
/// and [onRenameCurrentPage] renames a page of the live dashboard.
Future<void> showDashboardLayoutManagerSheet(
  BuildContext context, {
  required SavedLayout Function() currentLayout,
  required Future<void> Function(SavedLayout layout) onApplyLayout,
  required Future<void> Function(SavedLayout layout, int pageIndex) onApplyPage,
  required Future<void> Function(int pageIndex, String? title)
  onRenameCurrentPage,
  DashboardLayoutRemoteService? remoteService,
  DashboardLayoutTemplateSource? templateSource,
}) async {
  await DashboardLayoutLibrary.instance.ensureLoaded();
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => SheetNoticeHost(
      child: _DashboardLayoutManagerSheet(
        currentLayout: currentLayout,
        onApplyLayout: onApplyLayout,
        onApplyPage: onApplyPage,
        onRenameCurrentPage: onRenameCurrentPage,
        remoteService: remoteService,
        templateSource: templateSource,
      ),
    ),
  );
}

class _DashboardLayoutManagerSheet extends StatefulWidget {
  const _DashboardLayoutManagerSheet({
    required this.currentLayout,
    required this.onApplyLayout,
    required this.onApplyPage,
    required this.onRenameCurrentPage,
    this.remoteService,
    this.templateSource,
  });

  final SavedLayout Function() currentLayout;
  final Future<void> Function(SavedLayout layout) onApplyLayout;
  final Future<void> Function(SavedLayout layout, int pageIndex) onApplyPage;
  final Future<void> Function(int pageIndex, String? title) onRenameCurrentPage;
  final DashboardLayoutRemoteService? remoteService;
  final DashboardLayoutTemplateSource? templateSource;

  @override
  State<_DashboardLayoutManagerSheet> createState() =>
      _DashboardLayoutManagerSheetState();
}

enum _LocalAction { apply, rename, upload, snapshot, delete }

enum _RemoteAction { apply, update, rename, delete }

class _DashboardLayoutManagerSheetState
    extends State<_DashboardLayoutManagerSheet> {
  final DashboardLayoutLibrary _library = DashboardLayoutLibrary.instance;
  late final DashboardLayoutRemoteService _remote;
  final ParaBeaconAccountService _account = ParaBeaconAccountService.instance;
  late final DashboardLayoutTemplateSource _templateSource;

  List<RemoteDashboardLayout>? _remoteLayouts;
  bool _loadingRemote = false;
  DashboardLayoutRemoteFailure? _remoteFailure;
  bool _busy = false;

  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  String _query = '';
  int _remoteRequestId = 0;

  @override
  void initState() {
    super.initState();
    _remote = widget.remoteService ?? DashboardLayoutRemoteService.instance;
    _templateSource =
        widget.templateSource ?? DashboardLayoutTemplateSource.instance;
    _library.addListener(_onLibraryChanged);
    _templateSource.addListener(_onTemplateSourceChanged);
    unawaited(_templateSource.ensureLoaded());
    unawaited(_refreshRemote());
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _library.removeListener(_onLibraryChanged);
    _templateSource.removeListener(_onTemplateSourceChanged);
    super.dispose();
  }

  void _onTemplateSourceChanged() {
    if (mounted) setState(() {});
  }

  /// Debounces the server-side search so typing does not spam the API.
  void _onSearchChanged(String value) {
    // Keep the clear button in sync with the field contents.
    setState(() {});
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      final query = value.trim();
      if (query == _query) return;
      _query = query;
      unawaited(_refreshRemote());
    });
  }

  void _onLibraryChanged() {
    if (mounted) setState(() {});
  }

  // ---------------------------------------------------------------------
  // Remote layout list
  // ---------------------------------------------------------------------
  Future<void> _refreshRemote() async {
    final requestId = ++_remoteRequestId;
    final query = _query;
    setState(() {
      _loadingRemote = true;
      _remoteFailure = null;
    });
    try {
      await _account.load();
      if (!mounted || requestId != _remoteRequestId) return;
      // The published listing is public: signed-out pilots still browse every
      // server layout, read-only (no uploads, renames, deletes or likes).
      final layouts = await _remote.list(allUsers: true, query: query);
      if (!mounted || requestId != _remoteRequestId) return;
      setState(() => _remoteLayouts = layouts);
      unawaited(_syncTemplateSelection(layouts, query));
    } on DashboardLayoutRemoteException catch (error) {
      if (!mounted || requestId != _remoteRequestId) return;
      setState(() {
        _remoteLayouts = null;
        _remoteFailure = error.failure;
      });
    } on Exception {
      if (!mounted || requestId != _remoteRequestId) return;
      setState(() {
        _remoteLayouts = null;
        _remoteFailure = DashboardLayoutRemoteFailure.network;
      });
    } finally {
      if (mounted && requestId == _remoteRequestId) {
        setState(() => _loadingRemote = false);
      }
    }
  }

  // ---------------------------------------------------------------------
  // Page layout template source
  // ---------------------------------------------------------------------
  /// Keeps the template source valid: a first-time (or deleted) selection
  /// falls back to the highest-scoring server layout. Filtered listings do not
  /// invalidate the selection because they are only a subset.
  Future<void> _syncTemplateSelection(
    List<RemoteDashboardLayout> layouts,
    String query,
  ) async {
    await _templateSource.ensureLoaded();
    if (!mounted) return;
    final current = _templateSource.selection;
    if (current != null && _templateSource.isOfferedBy(current, layouts)) {
      return;
    }
    if (query.isNotEmpty) return;
    if (layouts.isEmpty) {
      if (current != null) await _templateSource.select(null);
      return;
    }
    await _templateSource.selectMostLiked(layouts);
  }

  Future<void> _selectTemplateSource(RemoteDashboardLayout layout) async {
    await _templateSource.select(
      TemplateLayoutRef(id: layout.id, owner: layout.owner, name: layout.name),
    );
  }

  // ---------------------------------------------------------------------
  // Dialogs
  // ---------------------------------------------------------------------
  Future<String?> _promptName({
    required String title,
    required String initialName,
  }) {
    return showDialog<String>(
      context: context,
      builder: (dialogContext) {
        final l10n = AppLocalizations.of(dialogContext);
        return _TextPromptDialog(
          title: title,
          initialValue: initialName,
          label: l10n.dashboardLayoutNameLabel,
          errorText: l10n.dashboardLayoutInvalidName,
        );
      },
    );
  }

  /// Returns the new page title (`''` clears it), or null when cancelled.
  Future<String?> _promptPageTitle({required String initialTitle}) {
    return showDialog<String>(
      context: context,
      builder: (dialogContext) {
        final l10n = AppLocalizations.of(dialogContext);
        return _TextPromptDialog(
          title: l10n.dashboardLayoutRenamePage,
          initialValue: initialTitle,
          label: l10n.dashboardLayoutPageNameLabel,
          helperText: l10n.dashboardLayoutPageNameHint,
          errorText: l10n.dashboardLayoutInvalidName,
          allowEmpty: true,
        );
      },
    );
  }

  Future<_UploadRequest?> _promptUpload({
    required String initialName,
    required List<String?> pageTitles,
  }) {
    return showDialog<_UploadRequest>(
      context: context,
      builder: (dialogContext) =>
          _UploadPagesDialog(initialName: initialName, pageTitles: pageTitles),
    );
  }

  /// Asks whether to apply the whole layout or a single page to the current one.
  Future<_ApplyChoice?> _promptApply({
    required String layoutName,
    required List<String?> pageTitles,
  }) {
    final current = widget.currentLayout();
    return showDialog<_ApplyChoice>(
      context: context,
      builder: (dialogContext) => _ApplyLayoutDialog(
        layoutName: layoutName,
        pageTitles: pageTitles,
        currentPageIndex: current.currentPage,
        currentPageCount: current.pages.length,
      ),
    );
  }

  Future<bool?> _confirm({
    required String message,
    required String confirmLabel,
    String? title,
    bool destructive = false,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        return AlertDialog(
          title: title == null ? null : Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(AppLocalizations.of(dialogContext).cancel),
            ),
            FilledButton(
              style: destructive
                  ? FilledButton.styleFrom(
                      backgroundColor: theme.colorScheme.error,
                      foregroundColor: theme.colorScheme.onError,
                    )
                  : null,
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(confirmLabel),
            ),
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------------------
  // Local layouts
  // ---------------------------------------------------------------------
  Future<void> _saveCurrent() async {
    final l10n = AppLocalizations.of(context);
    final layout = widget.currentLayout();
    final name = await _promptName(
      title: l10n.dashboardLayoutSaveTitle,
      initialName: l10n.dashboardLayoutCurrent,
    );
    if (name == null || !mounted) return;
    try {
      final entry = await _library.add(name: name, layout: layout);
      if (!mounted) return;
      AppNotice.show(
        entry == null
            ? l10n.dashboardLayoutLimitReached
            : l10n.dashboardLayoutSaved,
      );
    } on Exception {
      if (!mounted) return;
      AppNotice.show(l10n.dashboardLayoutSaveFailed);
    }
  }

  Future<void> _applyLocal(SavedDashboardLayout entry) async {
    final l10n = AppLocalizations.of(context);
    final layout = DashboardLayoutLibrary.copyLayout(entry.layout);
    final choice = await _promptApply(
      layoutName: entry.name,
      pageTitles: layout.pages
          .map((page) => page.title)
          .toList(growable: false),
    );
    if (choice == null || !mounted) return;

    final pageIndex = choice.pageIndex;
    if (pageIndex == null) {
      await widget.onApplyLayout(layout);
    } else {
      await widget.onApplyPage(layout, pageIndex);
    }
    if (!mounted) return;
    Navigator.of(context).maybePop();
    AppNotice.show(l10n.dashboardLayoutApplied);
  }

  Future<void> _renameLocal(SavedDashboardLayout entry) async {
    final l10n = AppLocalizations.of(context);
    final name = await _promptName(
      title: l10n.dashboardLayoutRenameTitle,
      initialName: entry.name,
    );
    if (name == null || !mounted || name == entry.name) return;
    final renamed = await _library.rename(entry.id, name);
    if (!mounted) return;
    AppNotice.show(
      renamed ? l10n.dashboardLayoutRenamed : l10n.dashboardLayoutRenameFailed,
    );
  }

  Future<void> _renameCurrentPage(int index) async {
    final l10n = AppLocalizations.of(context);
    final layout = widget.currentLayout();
    if (index < 0 || index >= layout.pages.length) return;
    final title = await _promptPageTitle(
      initialTitle: layout.pages[index].title ?? '',
    );
    if (title == null || !mounted) return;
    try {
      await widget.onRenameCurrentPage(
        index,
        title.trim().isEmpty ? null : title.trim(),
      );
      if (!mounted) return;
      // Re-read the live page titles so the row shows the new name.
      setState(() {});
      AppNotice.show(l10n.dashboardLayoutPageRenamed);
    } on Exception {
      if (!mounted) return;
      AppNotice.show(l10n.dashboardLayoutPageRenameFailed);
    }
  }

  Future<void> _renameLocalPage(SavedDashboardLayout entry, int index) async {
    final l10n = AppLocalizations.of(context);
    if (index < 0 || index >= entry.layout.pages.length) return;
    final title = await _promptPageTitle(
      initialTitle: entry.layout.pages[index].title ?? '',
    );
    if (title == null || !mounted) return;
    final renamed = await _library.renamePage(
      entry.id,
      index,
      title.trim().isEmpty ? null : title.trim(),
    );
    if (!mounted) return;
    AppNotice.show(
      renamed
          ? l10n.dashboardLayoutPageRenamed
          : l10n.dashboardLayoutPageRenameFailed,
    );
  }

  Future<void> _updateSnapshot(SavedDashboardLayout entry) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await _confirm(
      message: l10n.dashboardLayoutSnapshotConfirm(entry.name),
      confirmLabel: l10n.dashboardLayoutSaveSnapshot,
    );
    if (confirmed != true || !mounted) return;
    final updated = await _library.update(
      entry.id,
      layout: widget.currentLayout(),
    );
    if (!mounted) return;
    AppNotice.show(
      updated ? l10n.dashboardLayoutSaved : l10n.dashboardLayoutSaveFailed,
    );
  }

  Future<void> _deleteLocal(SavedDashboardLayout entry) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await _confirm(
      message: l10n.dashboardLayoutDeleteLocalConfirm(entry.name),
      confirmLabel: l10n.dashboardLayoutDelete,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    final deleted = await _library.delete(entry.id);
    if (!mounted) return;
    AppNotice.show(
      deleted ? l10n.dashboardLayoutDeleted : l10n.dashboardLayoutDeleteFailed,
    );
  }

  Future<void> _upload({
    required String name,
    required SavedLayout layout,
    String? remoteId,
    String? localId,
  }) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await _confirm(
      message: l10n.dashboardLayoutUploadConfirm(name),
      confirmLabel: l10n.dashboardLayoutUpload,
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      final uploaded = await _remote.upload(
        id: remoteId,
        name: name,
        layout: layout,
      );
      if (localId != null) {
        await _library.attachRemote(localId, uploaded.id);
      }
      if (!mounted) return;
      AppNotice.show(l10n.dashboardLayoutUploaded);
      await _refreshRemote();
    } on DashboardLayoutRemoteException catch (error) {
      if (!mounted) return;
      AppNotice.show(_remoteFailureMessage(l10n, error.failure));
    } on Exception {
      if (!mounted) return;
      AppNotice.show(l10n.dashboardLayoutUploadFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _uploadLocal(SavedDashboardLayout entry) async {
    final layout = DashboardLayoutLibrary.copyLayout(entry.layout);
    final request = await _promptUpload(
      initialName: entry.name,
      pageTitles: layout.pages
          .map((page) => page.title)
          .toList(growable: false),
    );
    if (request == null || !mounted) return;
    final selected = DashboardLayoutLibrary.selectPages(
      layout,
      request.pageIndexes,
    );
    if (selected == null) return;
    await _upload(
      name: request.name,
      layout: selected,
      remoteId: entry.remoteId,
      localId: entry.id,
    );
  }

  Future<void> _uploadCurrent() async {
    final l10n = AppLocalizations.of(context);
    final layout = widget.currentLayout();
    final request = await _promptUpload(
      initialName: l10n.dashboardLayoutCurrent,
      pageTitles: layout.pages
          .map((page) => page.title)
          .toList(growable: false),
    );
    if (request == null || !mounted) return;
    final selected = DashboardLayoutLibrary.selectPages(
      layout,
      request.pageIndexes,
    );
    if (selected == null) return;
    await _upload(name: request.name, layout: selected);
  }

  // ---------------------------------------------------------------------
  // Portable layout files
  // ---------------------------------------------------------------------
  Future<void> _exportLayout() async {
    final l10n = AppLocalizations.of(context);
    try {
      final saveToDownloads = await _chooseExportDestination(l10n);
      if (!mounted || saveToDownloads == null) return;
      final exported = await LayoutConfigIO.instance.exportAndShare(
        widget.currentLayout(),
        saveToDownloads: saveToDownloads,
      );
      if (!mounted || !exported) return;
      AppNotice.show(
        saveToDownloads
            ? l10n.flightsExportSavedToDownloads
            : l10n.interfaceConfigurationExported,
      );
    } on Exception {
      if (!mounted) return;
      AppNotice.show(l10n.interfaceConfigurationExportFailed);
    }
  }

  Future<void> _importLayout() async {
    final l10n = AppLocalizations.of(context);
    try {
      final isAndroid =
          !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
      final result = await FilePicker.platform.pickFiles(
        dialogTitle: l10n.interfaceConfigurationImport,
        type: isAndroid ? FileType.any : FileType.custom,
        allowedExtensions: isAndroid ? null : [LayoutConfigIO.extension],
        withData: true,
      );
      if (!mounted || result == null || result.files.isEmpty) return;
      final file = result.files.single;
      final bytes = file.bytes;
      final path = file.path;
      if (bytes == null && path == null) throw const FormatException();
      final imported = bytes != null
          ? LayoutConfigIO.instance.parseBundle(bytes)
          : await LayoutConfigIO.instance.importFile(path!);
      if (!mounted) return;

      final confirmed = await _confirm(
        title: l10n.interfaceConfigurationImportTitle,
        message: l10n.interfaceConfigurationImportConfirmation,
        confirmLabel: l10n.interfaceConfigurationImport,
      );
      if (confirmed != true || !mounted) return;

      await widget.onApplyLayout(imported);
      if (!mounted) return;
      Navigator.of(context).maybePop();
      AppNotice.show(l10n.interfaceConfigurationImported);
    } on Exception {
      if (!mounted) return;
      AppNotice.show(l10n.interfaceConfigurationImportFailed);
    }
  }

  /// Android asks where the exported file should go; other platforms share.
  Future<bool?> _chooseExportDestination(AppLocalizations l10n) {
    final isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    if (!isAndroid) return Future<bool?>.value(false);
    return showModalBottomSheet<bool>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l10n.flightsExportDestinationTitle,
                  style: Theme.of(sheetContext).textTheme.titleMedium,
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.download_outlined),
              title: Text(l10n.flightsExportDestinationDownloads),
              onTap: () => Navigator.of(sheetContext).pop(true),
            ),
            ListTile(
              leading: const Icon(Icons.share_outlined),
              title: Text(l10n.flightsExportDestinationShare),
              onTap: () => Navigator.of(sheetContext).pop(false),
            ),
          ],
        ),
      ),
    );
  }

  bool _isOwner(RemoteDashboardLayout layout) {
    if (layout.isMine) return true;
    final username = _account.user?.username;
    return _account.isSignedIn &&
        username != null &&
        username.isNotEmpty &&
        layout.owner == username;
  }

  // ---------------------------------------------------------------------
  // Remote layouts
  // ---------------------------------------------------------------------
  Future<void> _applyRemote(RemoteDashboardLayout layout) async {
    final l10n = AppLocalizations.of(context);
    final choice = await _promptApply(
      layoutName: layout.name,
      pageTitles: layout.pageTitles,
    );
    if (choice == null || !mounted) return;

    final pageIndex = choice.pageIndex;
    final owner = _isOwner(layout) ? null : layout.owner;
    setState(() => _busy = true);
    try {
      final downloaded = await _remote.download(layout.id, owner: owner);
      if (pageIndex == null) {
        await widget.onApplyLayout(downloaded);
      } else {
        if (pageIndex >= downloaded.pages.length) {
          throw const DashboardLayoutRemoteException(
            DashboardLayoutRemoteFailure.server,
          );
        }
        await widget.onApplyPage(downloaded, pageIndex);
      }
      // The apply itself succeeded; the counter update must not turn it into
      // a failure when the server or network rejects it.
      try {
        await _remote.incrementApply(layout.id, owner: owner);
      } on Exception {
        // Best-effort: the layout is already applied locally.
      }
      if (!mounted) return;
      Navigator.of(context).maybePop();
      AppNotice.show(l10n.dashboardLayoutApplied);
    } on DashboardLayoutRemoteException catch (error) {
      if (!mounted) return;
      AppNotice.show(
        error.failure == DashboardLayoutRemoteFailure.server
            ? l10n.dashboardLayoutDownloadFailed
            : _remoteFailureMessage(l10n, error.failure),
      );
    } on Exception {
      if (!mounted) return;
      AppNotice.show(l10n.dashboardLayoutDownloadFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Renames a page of a stored server layout by re-uploading the whole layout
  /// with the same id (the API has no per-page endpoint).
  Future<void> _renameRemotePage(
    RemoteDashboardLayout remote,
    int pageIndex,
  ) async {
    final l10n = AppLocalizations.of(context);
    if (!_isOwner(remote) ||
        pageIndex < 0 ||
        pageIndex >= remote.pageTitles.length) {
      return;
    }
    final title = await _promptPageTitle(
      initialTitle: remote.pageTitles[pageIndex] ?? '',
    );
    if (title == null || !mounted) return;
    final confirmed = await _confirm(
      message: l10n.dashboardLayoutRemotePageConfirm(remote.name),
      confirmLabel: l10n.dashboardLayoutRename,
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      final layout = await _remote.download(remote.id);
      if (pageIndex >= layout.pages.length) {
        throw const DashboardLayoutRemoteException(
          DashboardLayoutRemoteFailure.server,
        );
      }
      layout.pages[pageIndex].title = title.trim().isEmpty
          ? null
          : title.trim();
      await _remote.upload(id: remote.id, name: remote.name, layout: layout);
      if (!mounted) return;
      AppNotice.show(l10n.dashboardLayoutPageRenamed);
      await _refreshRemote();
    } on DashboardLayoutRemoteException catch (error) {
      if (!mounted) return;
      AppNotice.show(_remoteFailureMessage(l10n, error.failure));
    } on Exception {
      if (!mounted) return;
      AppNotice.show(l10n.dashboardLayoutPageRenameFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Likes or unlikes a published layout. The count updates immediately and is
  /// rolled back if the server rejects the change.
  Future<void> _toggleLike(RemoteDashboardLayout layout) async {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final liked = !layout.likedByMe;
    final nextCount = layout.likeCount + (liked ? 1 : -1);
    _replaceRemote(
      layout.withLike(
        likeCount: nextCount < 0 ? 0 : nextCount,
        likedByMe: liked,
      ),
    );
    try {
      final updated = await _remote.setLike(
        layout.id,
        owner: _isOwner(layout) ? null : layout.owner,
        liked: liked,
      );
      _replaceRemote(updated);
    } on DashboardLayoutRemoteException catch (error) {
      _replaceRemote(layout);
      if (!mounted) return;
      AppNotice.show(_remoteFailureMessage(l10n, error.failure));
    } on Exception {
      _replaceRemote(layout);
      if (!mounted) return;
      AppNotice.show(l10n.dashboardLayoutLikeFailed);
    }
  }

  Future<void> _updateRemoteFromDashboard(RemoteDashboardLayout layout) async {
    if (!_isOwner(layout)) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await _confirm(
      message: l10n.dashboardLayoutRemoteSnapshotConfirm(layout.name),
      confirmLabel: l10n.dashboardLayoutSaveSnapshot,
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await _remote.upload(
        id: layout.id,
        name: layout.name,
        layout: widget.currentLayout(),
      );
      if (!mounted) return;
      AppNotice.show(l10n.dashboardLayoutRemoteUpdated);
      await _refreshRemote();
    } on DashboardLayoutRemoteException catch (error) {
      if (!mounted) return;
      AppNotice.show(_remoteFailureMessage(l10n, error.failure));
    } on Exception {
      if (!mounted) return;
      AppNotice.show(l10n.dashboardLayoutUploadFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _replaceRemote(RemoteDashboardLayout updated) {
    final layouts = _remoteLayouts;
    if (!mounted || layouts == null) return;
    final index = layouts.indexWhere(
      (entry) => entry.id == updated.id && entry.owner == updated.owner,
    );
    if (index < 0) return;
    setState(() => layouts[index] = updated);
  }

  Future<void> _renameRemote(RemoteDashboardLayout layout) async {
    if (!_isOwner(layout)) return;
    final l10n = AppLocalizations.of(context);
    final name = await _promptName(
      title: l10n.dashboardLayoutRenameTitle,
      initialName: layout.name,
    );
    if (name == null || !mounted || name == layout.name) return;

    setState(() => _busy = true);
    try {
      await _remote.rename(layout.id, name);
      if (!mounted) return;
      AppNotice.show(l10n.dashboardLayoutRenamed);
      await _refreshRemote();
    } on DashboardLayoutRemoteException catch (error) {
      if (!mounted) return;
      AppNotice.show(_remoteFailureMessage(l10n, error.failure));
    } on Exception {
      if (!mounted) return;
      AppNotice.show(l10n.dashboardLayoutRenameFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteRemote(RemoteDashboardLayout layout) async {
    if (!_isOwner(layout)) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await _confirm(
      message: l10n.dashboardLayoutDeleteRemoteConfirm(layout.name),
      confirmLabel: l10n.dashboardLayoutDelete,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await _remote.delete(layout.id);
      if (!mounted) return;
      AppNotice.show(l10n.dashboardLayoutDeleted);
      await _refreshRemote();
    } on DashboardLayoutRemoteException catch (error) {
      if (!mounted) return;
      AppNotice.show(_remoteFailureMessage(l10n, error.failure));
    } on Exception {
      if (!mounted) return;
      AppNotice.show(l10n.dashboardLayoutDeleteFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _remoteFailureMessage(
    AppLocalizations l10n,
    DashboardLayoutRemoteFailure failure,
  ) => switch (failure) {
    DashboardLayoutRemoteFailure.signInRequired =>
      l10n.dashboardLayoutSignInRequired,
    DashboardLayoutRemoteFailure.notFound => l10n.dashboardLayoutLoadFailed,
    DashboardLayoutRemoteFailure.limitReached =>
      l10n.dashboardLayoutLimitReached,
    DashboardLayoutRemoteFailure.tooLarge => l10n.dashboardLayoutTooLarge,
    DashboardLayoutRemoteFailure.network => l10n.dashboardLayoutLoadFailed,
    DashboardLayoutRemoteFailure.server => l10n.dashboardLayoutLoadFailed,
  };

  // ---------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final current = widget.currentLayout();

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.85,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
            child: Row(
              children: [
                Icon(
                  Icons.dashboard_customize_outlined,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.dashboardLayoutManagerTitle,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  onPressed: _loadingRemote ? null : _refreshRemote,
                  tooltip: l10n.dashboardLayoutRefresh,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          ),
          if (_busy || _loadingRemote)
            const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                8,
                16,
                16 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                _sectionHeader(
                  theme,
                  l10n.dashboardLayoutCurrent,
                  Icons.space_dashboard_outlined,
                ),
                _currentLayoutTile(context, theme, l10n, current),
                const SizedBox(height: 8),
                _fileTile(context, theme, l10n),
                const SizedBox(height: 8),
                _sectionHeader(
                  theme,
                  l10n.dashboardLayoutLocalSection,
                  Icons.save_outlined,
                ),
                if (_library.layouts.isEmpty)
                  _hint(l10n.dashboardLayoutLocalEmpty)
                else
                  for (final entry in _library.layouts)
                    _layoutTile(
                      context: context,
                      name: entry.name,
                      pageTitles: entry.pageTitles,
                      footer: l10n.dashboardLayoutUpdatedAt(
                        _formatDate(context, entry.updatedAt),
                      ),
                      actions: _LocalAction.values,
                      onAction: (action) {
                        switch (action) {
                          case _LocalAction.apply:
                            unawaited(_applyLocal(entry));
                          case _LocalAction.rename:
                            unawaited(_renameLocal(entry));
                          case _LocalAction.upload:
                            unawaited(_uploadLocal(entry));
                          case _LocalAction.snapshot:
                            unawaited(_updateSnapshot(entry));
                          case _LocalAction.delete:
                            unawaited(_deleteLocal(entry));
                        }
                      },
                      onRenamePage: (index) =>
                          unawaited(_renameLocalPage(entry, index)),
                    ),
                const SizedBox(height: 8),
                _sectionHeader(
                  theme,
                  l10n.dashboardLayoutRemoteSection,
                  Icons.cloud_outlined,
                ),
                ..._remoteSection(context, theme, l10n),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _currentLayoutTile(
    BuildContext context,
    ThemeData theme,
    AppLocalizations l10n,
    SavedLayout current,
  ) {
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: theme.colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.space_dashboard,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.dashboardLayoutPageCount(current.pages.length),
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            _pagesPanel(
              context,
              titles: current.pages
                  .map((page) => page.title)
                  .toList(growable: false),
              onRenamePage: _renameCurrentPage,
            ),
            const SizedBox(height: 8),
            OverflowBar(
              alignment: MainAxisAlignment.end,
              overflowAlignment: OverflowBarAlignment.end,
              spacing: 8,
              children: [
                TextButton.icon(
                  onPressed: _busy ? null : _saveCurrent,
                  icon: const Icon(Icons.save_alt, size: 18),
                  label: Text(l10n.dashboardLayoutSaveCurrent),
                ),
                FilledButton.tonalIcon(
                  onPressed: _busy ? null : _uploadCurrent,
                  icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                  label: Text(l10n.dashboardLayoutUpload),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Import/export of portable `.pblayout` files, moved here from Preferences.
  Widget _fileTile(
    BuildContext context,
    ThemeData theme,
    AppLocalizations l10n,
  ) {
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: theme.colorScheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          ListTile(
            dense: true,
            leading: Icon(
              Icons.file_download_outlined,
              color: theme.colorScheme.primary,
            ),
            title: Text(l10n.interfaceConfigurationImport),
            onTap: _busy ? null : _importLayout,
          ),
          const Divider(height: 1),
          ListTile(
            dense: true,
            leading: Icon(
              Icons.file_upload_outlined,
              color: theme.colorScheme.primary,
            ),
            title: Text(l10n.interfaceConfigurationExport),
            onTap: _busy ? null : _exportLayout,
          ),
        ],
      ),
    );
  }

  Widget _layoutTile({
    required BuildContext context,
    required String name,
    required List<String?> pageTitles,
    required String footer,
    required List<Enum> actions,
    required ValueChanged<Enum> onAction,
    void Function(int index)? onRenamePage,
    String owner = '',
    bool isMine = false,
    int? likeCount,
    bool likedByMe = false,
    int? applyCount,
    VoidCallback? onToggleLike,
    bool selectedAsTemplate = false,
    VoidCallback? onSelectAsTemplate,
  }) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final subtitle = [
      l10n.dashboardLayoutPageCount(pageTitles.length),
      if (footer.isNotEmpty) footer,
    ].join(' · ');
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      color: theme.colorScheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        leading: Icon(
          Icons.view_quilt_outlined,
          color: theme.colorScheme.primary,
        ),
        title: Row(
          children: [
            // The name always takes the full title line; the owner badge and
            // the page summary live on the subtitle so long names stay on one
            // line instead of being squeezed by them.
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (onSelectAsTemplate != null) ...[
              const SizedBox(width: 4),
              // Marks the layout whose pages feed the "Page layout template"
              // chooser in edit mode.
              IconButton(
                onPressed: _busy ? null : onSelectAsTemplate,
                tooltip: selectedAsTemplate
                    ? l10n.dashboardLayoutUsingAsTemplate
                    : l10n.dashboardLayoutUseAsTemplate,
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 32,
                  height: 32,
                ),
                icon: Icon(
                  selectedAsTemplate
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  size: 20,
                  color: selectedAsTemplate
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (applyCount != null) ...[
              const SizedBox(width: 4),
              _ApplyCount(
                count: applyCount,
                tooltip: l10n.dashboardLayoutApplyCountTooltip(applyCount),
              ),
            ],
            if (likeCount != null) ...[
              const SizedBox(width: 8),
              // Signed-out readers see the count but cannot like.
              _LikeButton(
                count: likeCount,
                liked: likedByMe,
                tooltip: likedByMe
                    ? l10n.dashboardLayoutUnlike
                    : l10n.dashboardLayoutLike,
                onPressed: _busy || onToggleLike == null ? null : onToggleLike,
              ),
            ],
          ],
        ),
        subtitle: Row(
          children: [
            if (owner.isNotEmpty) ...[
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    color: isMine
                        ? theme.colorScheme.primaryContainer
                        : theme.colorScheme.surfaceContainerHighest,
                  ),
                  child: Text(
                    isMine ? '@$owner · ${l10n.dashboardLayoutYou}' : '@$owner',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: isMine
                          ? theme.colorScheme.onPrimaryContainer
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text(
                subtitle,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _pagesPanel(
            context,
            titles: pageTitles,
            onRenamePage: onRenamePage == null
                ? null
                : (index) {
                    if (_busy) return;
                    onRenamePage(index);
                  },
          ),
          const SizedBox(height: 6),
          OverflowBar(
            alignment: MainAxisAlignment.end,
            overflowAlignment: OverflowBarAlignment.end,
            spacing: 8,
            children: [
              for (final action in actions)
                _actionButton(
                  theme: theme,
                  l10n: l10n,
                  action: action,
                  onPressed: _busy ? null : () => onAction(action),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _actionButton({
    required ThemeData theme,
    required AppLocalizations l10n,
    required Enum action,
    required VoidCallback? onPressed,
  }) {
    final (icon, label, destructive) = switch (action) {
      _LocalAction.apply || _RemoteAction.apply => (
        Icons.check_circle_outline,
        l10n.dashboardLayoutApply,
        false,
      ),
      _LocalAction.rename || _RemoteAction.rename => (
        Icons.drive_file_rename_outline,
        l10n.dashboardLayoutRename,
        false,
      ),
      _LocalAction.upload => (
        Icons.cloud_upload_outlined,
        l10n.dashboardLayoutUpload,
        false,
      ),
      _LocalAction.snapshot || _RemoteAction.update => (
        Icons.sync,
        l10n.dashboardLayoutSaveSnapshot,
        false,
      ),
      _LocalAction.delete || _RemoteAction.delete => (
        Icons.delete_outline,
        l10n.dashboardLayoutDelete,
        true,
      ),
      _ => (Icons.circle_outlined, '', false),
    };
    final color = destructive ? theme.colorScheme.error : null;
    return TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(foregroundColor: color),
      icon: Icon(icon, size: 18),
      label: Text(label),
    );
  }

  List<Widget> _remoteSection(
    BuildContext context,
    ThemeData theme,
    AppLocalizations l10n,
  ) {
    final search = Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextField(
        controller: _searchController,
        textInputAction: TextInputAction.search,
        onChanged: _onSearchChanged,
        onSubmitted: (value) {
          _searchDebounce?.cancel();
          final query = value.trim();
          if (query == _query) return;
          _query = query;
          unawaited(_refreshRemote());
        },
        decoration: InputDecoration(
          isDense: true,
          hintText: l10n.dashboardLayoutSearchHint,
          prefixIcon: const Icon(Icons.search, size: 20),
          suffixIcon: _searchController.text.isEmpty
              ? null
              : IconButton(
                  tooltip: l10n.cancel,
                  icon: const Icon(Icons.clear, size: 18),
                  onPressed: () {
                    _searchDebounce?.cancel();
                    _searchController.clear();
                    if (_query.isEmpty) {
                      setState(() {});
                      return;
                    }
                    _query = '';
                    setState(() {});
                    unawaited(_refreshRemote());
                  },
                ),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );

    final failure = _remoteFailure;
    if (failure != null) {
      return [
        search,
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _remoteFailureMessage(l10n, failure),
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _loadingRemote ? null : _refreshRemote,
                icon: const Icon(Icons.refresh, size: 18),
                label: Text(l10n.dashboardLayoutRefresh),
              ),
            ],
          ),
        ),
      ];
    }
    final layouts = _remoteLayouts;
    if (layouts == null) {
      return [
        search,
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (layouts.isEmpty) {
      return [
        search,
        _hint(
          _query.isEmpty
              ? l10n.dashboardLayoutRemoteEmpty
              : l10n.dashboardLayoutNoMatches,
        ),
      ];
    }
    final templateSelection = _templateSource.selection;
    return [
      search,
      for (final layout in layouts)
        Builder(
          builder: (context) {
            final owner = _isOwner(layout);
            return _layoutTile(
              context: context,
              name: layout.name,
              pageTitles: layout.pageTitles,
              owner: layout.owner,
              isMine: owner,
              selectedAsTemplate:
                  templateSelection != null &&
                  templateSelection.matches(id: layout.id, owner: layout.owner),
              onSelectAsTemplate: () =>
                  unawaited(_selectTemplateSource(layout)),
              footer: layout.updatedAt == null
                  ? ''
                  : l10n.dashboardLayoutUpdatedAt(
                      _formatDate(context, layout.updatedAt!),
                    ),
              // Other pilots' layouts can be applied, but only their owner may
              // update, rename or delete them.
              actions: owner
                  ? _RemoteAction.values
                  : const [_RemoteAction.apply],
              onAction: (action) {
                switch (action) {
                  case _RemoteAction.apply:
                    unawaited(_applyRemote(layout));
                  case _RemoteAction.update:
                    unawaited(_updateRemoteFromDashboard(layout));
                  case _RemoteAction.rename:
                    unawaited(_renameRemote(layout));
                  case _RemoteAction.delete:
                    unawaited(_deleteRemote(layout));
                }
              },
              onRenamePage: owner
                  ? (index) => unawaited(_renameRemotePage(layout, index))
                  : null,
              likeCount: layout.likeCount,
              likedByMe: layout.likedByMe,
              applyCount: layout.applyCount,
              // Liking needs an account; signed-out readers get a read-only count.
              onToggleLike: _account.isSignedIn
                  ? () => unawaited(_toggleLike(layout))
                  : null,
            );
          },
        ),
    ];
  }

  /// One row per page; pages are renameable when [onRenamePage] is provided.
  Widget _pagesPanel(
    BuildContext context, {
    required List<String?> titles,
    void Function(int index)? onRenamePage,
  }) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < titles.length; index++)
          Row(
            children: [
              Icon(
                Icons.article_outlined,
                size: 16,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  titles[index]?.trim().isNotEmpty == true
                      ? titles[index]!
                      : l10n.dashboardLayoutUntitledPage(index + 1),
                  style: theme.textTheme.bodyMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (onRenamePage != null)
                IconButton(
                  onPressed: _busy ? null : () => onRenamePage(index),
                  tooltip: l10n.dashboardLayoutRenamePage,
                  iconSize: 18,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 32,
                    height: 32,
                  ),
                  icon: const Icon(Icons.edit_outlined),
                ),
            ],
          ),
      ],
    );
  }

  Widget _sectionHeader(ThemeData theme, String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 6),
      child: Row(
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _hint(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(
        message,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  static String _formatDate(BuildContext context, DateTime date) {
    final localizations = MaterialLocalizations.of(context);
    final time = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(date),
      alwaysUse24HourFormat: true,
    );
    return '${localizations.formatShortDate(date)} $time';
  }
}

/// Compact read-only indicator showing how many times a layout was applied.
class _ApplyCount extends StatelessWidget {
  const _ApplyCount({required this.count, required this.tooltip});

  final int count;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Tooltip(
      message: tooltip,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.touch_app_outlined,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 4),
            Text(
              '$count',
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact like toggle showing the current like count.
class _LikeButton extends StatelessWidget {
  const _LikeButton({
    required this.count,
    required this.liked,
    required this.tooltip,
    required this.onPressed,
  });

  final int count;
  final bool liked;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Tooltip(
      message: tooltip,
      child: TextButton.icon(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          minimumSize: const Size(0, 32),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          foregroundColor: liked
              ? theme.colorScheme.primary
              : theme.colorScheme.onSurfaceVariant,
        ),
        icon: Icon(liked ? Icons.thumb_up : Icons.thumb_up_outlined, size: 18),
        label: Text('$count'),
      ),
    );
  }
}

/// Choice made in [_ApplyLayoutDialog]: a whole layout or one of its pages.
class _ApplyChoice {
  const _ApplyChoice.entire() : pageIndex = null;

  const _ApplyChoice.page(this.pageIndex);

  /// Index of the page to apply, or null to apply the whole layout.
  final int? pageIndex;
}

/// Asks whether the whole layout or a single page replaces the dashboard.
class _ApplyLayoutDialog extends StatefulWidget {
  const _ApplyLayoutDialog({
    required this.layoutName,
    required this.pageTitles,
    required this.currentPageIndex,
    required this.currentPageCount,
  });

  final String layoutName;
  final List<String?> pageTitles;
  final int currentPageIndex;
  final int currentPageCount;

  @override
  State<_ApplyLayoutDialog> createState() => _ApplyLayoutDialogState();
}

class _ApplyLayoutDialogState extends State<_ApplyLayoutDialog> {
  bool _entire = true;
  late int _pageIndex = widget.currentPageIndex < widget.pageTitles.length
      ? widget.currentPageIndex
      : 0;

  String _pageName(AppLocalizations l10n, int index) {
    final title = widget.pageTitles[index]?.trim();
    return title == null || title.isEmpty
        ? l10n.dashboardLayoutUntitledPage(index + 1)
        : title;
  }

  void _submit() {
    Navigator.of(context).pop(
      _entire ? const _ApplyChoice.entire() : _ApplyChoice.page(_pageIndex),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(l10n.dashboardLayoutApplyTitle),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.layoutName, style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              _modeTile(
                theme: theme,
                selected: _entire,
                icon: Icons.dashboard_outlined,
                title: l10n.dashboardLayoutApplyEntire,
                subtitle: l10n.dashboardLayoutApplyEntireSubtitle,
                onTap: () => setState(() => _entire = true),
              ),
              _modeTile(
                theme: theme,
                selected: !_entire,
                icon: Icons.crop_square,
                title: l10n.dashboardLayoutApplyPage,
                subtitle: l10n.dashboardLayoutApplyPageSubtitle,
                onTap: () => setState(() => _entire = false),
              ),
              if (!_entire) ...[
                const Divider(),
                Text(
                  l10n.dashboardLayoutApplyChoosePage,
                  style: theme.textTheme.labelLarge,
                ),
                for (var index = 0; index < widget.pageTitles.length; index++)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      index == _pageIndex
                          ? Icons.check_circle
                          : Icons.circle_outlined,
                      color: index == _pageIndex
                          ? theme.colorScheme.primary
                          : null,
                    ),
                    title: Text(
                      _pageName(l10n, index),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => setState(() => _pageIndex = index),
                  ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(l10n.dashboardLayoutApply),
        ),
      ],
    );
  }

  Widget _modeTile({
    required ThemeData theme,
    required bool selected,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
        color: selected ? theme.colorScheme.primary : null,
      ),
      title: Row(
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(title)),
        ],
      ),
      subtitle: Text(subtitle),
      onTap: onTap,
    );
  }
}

/// Result of the upload dialog: the layout name plus the page indexes to send.
class _UploadRequest {
  const _UploadRequest(this.name, this.pageIndexes);

  final String name;
  final List<int> pageIndexes;
}

/// Collects the upload name and the pages that should be sent to the server.
class _UploadPagesDialog extends StatefulWidget {
  const _UploadPagesDialog({
    required this.initialName,
    required this.pageTitles,
  });

  final String initialName;
  final List<String?> pageTitles;

  @override
  State<_UploadPagesDialog> createState() => _UploadPagesDialogState();
}

class _UploadPagesDialogState extends State<_UploadPagesDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialName,
  );
  late final List<bool> _selected = List<bool>.filled(
    widget.pageTitles.length,
    true,
  );
  String? _nameError;
  String? _pagesError;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _allSelected => _selected.every((selected) => selected);

  void _toggleAll() {
    final select = !_allSelected;
    setState(() {
      for (var index = 0; index < _selected.length; index++) {
        _selected[index] = select;
      }
      if (select) _pagesError = null;
    });
  }

  void _submit() {
    final l10n = AppLocalizations.of(context);
    final name = DashboardLayoutLibrary.normalizeName(_controller.text);
    final pageIndexes = <int>[
      for (var index = 0; index < _selected.length; index++)
        if (_selected[index]) index,
    ];
    setState(() {
      _nameError = name == null ? l10n.dashboardLayoutInvalidName : null;
      _pagesError = pageIndexes.isEmpty
          ? l10n.dashboardLayoutSelectPagesRequired
          : null;
    });
    if (name == null || pageIndexes.isEmpty) return;
    Navigator.of(context).pop(_UploadRequest(name, pageIndexes));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(l10n.dashboardLayoutUploadTitle),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _controller,
                autofocus: true,
                maxLength: DashboardLayoutLibrary.maxNameRunes,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: l10n.dashboardLayoutNameLabel,
                  errorText: _nameError,
                ),
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.dashboardLayoutSelectPages,
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  TextButton(
                    onPressed: _toggleAll,
                    child: Text(l10n.dashboardLayoutSelectAllPages),
                  ),
                ],
              ),
              for (var index = 0; index < widget.pageTitles.length; index++)
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _selected[index],
                  title: Text(
                    widget.pageTitles[index]?.trim().isNotEmpty == true
                        ? widget.pageTitles[index]!
                        : l10n.dashboardLayoutUntitledPage(index + 1),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onChanged: (value) => setState(() {
                    _selected[index] = value ?? false;
                    if (_selected.any((selected) => selected)) {
                      _pagesError = null;
                    }
                  }),
                ),
              if (_pagesError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    _pagesError!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(l10n.dashboardLayoutUpload),
        ),
      ],
    );
  }
}

/// Dialog that collects and validates a single line of text.
class _TextPromptDialog extends StatefulWidget {
  const _TextPromptDialog({
    required this.title,
    required this.initialValue,
    required this.label,
    required this.errorText,
    this.helperText,
    this.allowEmpty = false,
  });

  final String title;
  final String initialValue;
  final String label;
  final String errorText;
  final String? helperText;

  /// When true, a blank value is accepted and returned as an empty string
  /// (used to clear an optional page title).
  final bool allowEmpty;

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final normalized = widget.allowEmpty
        ? _normalizeAllowEmpty(_controller.text)
        : DashboardLayoutLibrary.normalizeName(_controller.text);
    if (normalized == null) {
      setState(() => _error = widget.errorText);
      return;
    }
    Navigator.of(context).pop(normalized);
  }

  static String? _normalizeAllowEmpty(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return '';
    try {
      return DashboardLayoutLibrary.normalizePageTitle(trimmed) ?? '';
    } on ArgumentError {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: DashboardLayoutLibrary.maxNameRunes,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          labelText: widget.label,
          helperText: widget.helperText,
          errorText: _error,
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _submit, child: Text(l10n.save)),
      ],
    );
  }
}
