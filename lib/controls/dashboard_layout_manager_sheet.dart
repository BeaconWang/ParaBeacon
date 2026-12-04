import 'dart:async';

import 'package:flutter/material.dart';

import '../data/dashboard_layout_library.dart';
import '../data/dashboard_layout_remote_service.dart';
import '../data/layout_store.dart';
import '../data/parabeacon_account_service.dart';
import '../l10n/app_localizations.dart';
import 'app_notice.dart';
import 'sheet_notice_host.dart';

/// Opens the dashboard layout manager: the layouts saved on this device plus
/// the layouts stored for the signed-in ParaBeacon account on the server.
///
/// [currentLayout] returns the live dashboard (used to save/upload it) and
/// [onApplyLayout] installs a chosen layout as the live dashboard.
Future<void> showDashboardLayoutManagerSheet(
  BuildContext context, {
  required SavedLayout Function() currentLayout,
  required Future<void> Function(SavedLayout layout) onApplyLayout,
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
      ),
    ),
  );
}

class _DashboardLayoutManagerSheet extends StatefulWidget {
  const _DashboardLayoutManagerSheet({
    required this.currentLayout,
    required this.onApplyLayout,
  });

  final SavedLayout Function() currentLayout;
  final Future<void> Function(SavedLayout layout) onApplyLayout;

  @override
  State<_DashboardLayoutManagerSheet> createState() =>
      _DashboardLayoutManagerSheetState();
}

enum _LocalAction { apply, rename, upload, snapshot, delete }

enum _RemoteAction { apply, rename, delete }

class _DashboardLayoutManagerSheetState
    extends State<_DashboardLayoutManagerSheet> {
  final DashboardLayoutLibrary _library = DashboardLayoutLibrary.instance;
  final DashboardLayoutRemoteService _remote =
      DashboardLayoutRemoteService.instance;
  final ParaBeaconAccountService _account = ParaBeaconAccountService.instance;

  List<RemoteDashboardLayout>? _remoteLayouts;
  bool _loadingRemote = false;
  DashboardLayoutRemoteFailure? _remoteFailure;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _library.addListener(_onLibraryChanged);
    unawaited(_refreshRemote());
  }

  @override
  void dispose() {
    _library.removeListener(_onLibraryChanged);
    super.dispose();
  }

  void _onLibraryChanged() {
    if (mounted) setState(() {});
  }

  // ---------------------------------------------------------------------
  // Remote layout list
  // ---------------------------------------------------------------------
  Future<void> _refreshRemote() async {
    if (_loadingRemote) return;
    setState(() {
      _loadingRemote = true;
      _remoteFailure = null;
    });
    try {
      await _account.load();
      if (!_account.isSignedIn) {
        if (!mounted) return;
        setState(() {
          _remoteLayouts = null;
          _remoteFailure = DashboardLayoutRemoteFailure.signInRequired;
        });
        return;
      }
      final layouts = await _remote.list();
      if (!mounted) return;
      setState(() => _remoteLayouts = layouts);
    } on DashboardLayoutRemoteException catch (error) {
      if (!mounted) return;
      setState(() {
        _remoteLayouts = null;
        _remoteFailure = error.failure;
      });
    } on Exception {
      if (!mounted) return;
      setState(() {
        _remoteLayouts = null;
        _remoteFailure = DashboardLayoutRemoteFailure.network;
      });
    } finally {
      if (mounted) setState(() => _loadingRemote = false);
    }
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
      builder: (dialogContext) => _LayoutNameDialog(
        title: title,
        initialName: initialName,
      ),
    );
  }

  Future<bool?> _confirm({
    required String message,
    required String confirmLabel,
    bool destructive = false,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        return AlertDialog(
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
    final confirmed = await _confirm(
      message: l10n.dashboardLayoutApplyConfirm(entry.name),
      confirmLabel: l10n.dashboardLayoutApply,
    );
    if (confirmed != true || !mounted) return;
    await widget.onApplyLayout(DashboardLayoutLibrary.copyLayout(entry.layout));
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

  Future<void> _updateSnapshot(SavedDashboardLayout entry) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await _confirm(
      message: l10n.dashboardLayoutApplyConfirm(entry.name),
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

  Future<void> _uploadLocal(SavedDashboardLayout entry) => _upload(
    name: entry.name,
    layout: DashboardLayoutLibrary.copyLayout(entry.layout),
    remoteId: entry.remoteId,
    localId: entry.id,
  );

  Future<void> _uploadCurrent() async {
    final l10n = AppLocalizations.of(context);
    final name = await _promptName(
      title: l10n.dashboardLayoutUploadTitle,
      initialName: l10n.dashboardLayoutCurrent,
    );
    if (name == null || !mounted) return;
    await _upload(name: name, layout: widget.currentLayout());
  }

  // ---------------------------------------------------------------------
  // Remote layouts
  // ---------------------------------------------------------------------
  Future<void> _applyRemote(RemoteDashboardLayout layout) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await _confirm(
      message: l10n.dashboardLayoutApplyConfirm(layout.name),
      confirmLabel: l10n.dashboardLayoutApply,
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      final downloaded = await _remote.download(layout.id);
      await widget.onApplyLayout(downloaded);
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

  Future<void> _renameRemote(RemoteDashboardLayout layout) async {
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
            _pageList(context, current.pages.map((page) => page.title).toList()),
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

  Widget _layoutTile({
    required BuildContext context,
    required String name,
    required List<String?> pageTitles,
    required String footer,
    required List<Enum> actions,
    required ValueChanged<Enum> onAction,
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
        title: Text(name),
        subtitle: Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _pageList(context, pageTitles),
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
      _LocalAction.snapshot => (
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
    final failure = _remoteFailure;
    if (failure != null) {
      return [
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
      return const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (layouts.isEmpty) return [_hint(l10n.dashboardLayoutRemoteEmpty)];
    return [
      for (final layout in layouts)
        _layoutTile(
          context: context,
          name: layout.name,
          pageTitles: layout.pageTitles,
          footer: layout.updatedAt == null
              ? ''
              : l10n.dashboardLayoutUpdatedAt(
                  _formatDate(context, layout.updatedAt!),
                ),
          actions: _RemoteAction.values,
          onAction: (action) {
            switch (action) {
              case _RemoteAction.apply:
                unawaited(_applyRemote(layout));
              case _RemoteAction.rename:
                unawaited(_renameRemote(layout));
              case _RemoteAction.delete:
                unawaited(_deleteRemote(layout));
            }
          },
        ),
    ];
  }

  Widget _pageList(BuildContext context, List<String?> titles) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (var index = 0; index < titles.length; index++)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: theme.colorScheme.outlineVariant),
            ),
            child: Text(
              titles[index]?.trim().isNotEmpty == true
                  ? titles[index]!
                  : l10n.dashboardLayoutUntitledPage(index + 1),
              style: theme.textTheme.labelSmall,
            ),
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

/// Modal dialog that collects (and validates) a layout name.
class _LayoutNameDialog extends StatefulWidget {
  const _LayoutNameDialog({required this.title, required this.initialName});

  final String title;
  final String initialName;

  @override
  State<_LayoutNameDialog> createState() => _LayoutNameDialogState();
}

class _LayoutNameDialogState extends State<_LayoutNameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialName,
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final value = DashboardLayoutLibrary.normalizeName(_controller.text);
    if (value == null) {
      setState(
        () => _error = AppLocalizations.of(context).dashboardLayoutInvalidName,
      );
      return;
    }
    Navigator.of(context).pop(value);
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
          labelText: l10n.dashboardLayoutNameLabel,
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
