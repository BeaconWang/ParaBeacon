import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import 'control_catalog.dart';
import 'control_preview.dart';

/// Control ids that are only offered in the "Add Control" picker while running
/// a debug build. In release/profile builds these are hidden from the chooser.
const Set<String> _debugOnlyControlIds = {'debug_sensor'};

/// A modal bottom sheet that lets the user pick a control to add to the
/// dashboard, grouped by category (like XCTrack's "Add widget" chooser).
///
/// Returns the selected [ControlType] via [Navigator.pop], or null if
/// dismissed.
Future<ControlType?> showAddControlSheet(
  BuildContext context, {
  required Map<String, int> controlCounts,
}) {
  return showModalBottomSheet<ControlType>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    // Background driven by the theme's bottomSheetTheme (see other sheets).
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => _AddControlSheet(controlCounts: controlCounts),
  );
}

class _AddControlSheet extends StatefulWidget {
  final Map<String, int> controlCounts;

  const _AddControlSheet({required this.controlCounts});

  @override
  State<_AddControlSheet> createState() => _AddControlSheetState();
}

class _AddControlSheetState extends State<_AddControlSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final query = _query.trim().toLowerCase();

    // Filter directories/controls by the search query. Debug-only controls
    // (e.g. the Debug Sensor) are hidden entirely outside debug builds, and
    // sections left with nothing to show (or hidden by the query) are dropped
    // so the list stays free of empty headings.
    final directories = ControlCatalog.directories
        .map((directory) {
          final available = directory.controls.where(
            (c) => kDebugMode || !_debugOnlyControlIds.contains(c.id),
          );
          final matches = query.isEmpty
              ? available.toList()
              : available
                    .where((c) => c.labelOf(l10n).toLowerCase().contains(query))
                    .toList();
          return (directory, matches);
        })
        .where((entry) => entry.$2.isNotEmpty)
        .toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      minChildSize: 0.45,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Row(
                children: [
                  Text(l10n.addControl, style: theme.textTheme.titleLarge),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                autofocus: false,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: l10n.searchControls,
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: EdgeInsets.zero,
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: directories.every((entry) => entry.$2.isEmpty)
                  ? Center(
                      child: Text(
                        query.isEmpty
                            ? l10n.noControlsAvailable
                            : l10n.noControlsMatch(_query),
                        style: theme.textTheme.bodyMedium,
                      ),
                    )
                  : ListView.builder(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
                      itemCount: directories.length,
                      itemBuilder: (context, index) {
                        final (directory, controls) = directories[index];
                        return _DirectorySection(
                          directory: directory,
                          controls: controls,
                          controlCounts: widget.controlCounts,
                          onSelected: (control) =>
                              Navigator.of(context).pop(control),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _DirectorySection extends StatelessWidget {
  final ControlDirectory directory;
  final List<ControlType> controls;
  final Map<String, int> controlCounts;
  final ValueChanged<ControlType> onSelected;

  const _DirectorySection({
    required this.directory,
    required this.controls,
    required this.controlCounts,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
          child: Row(
            children: [
              Icon(directory.icon, size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Text(
                directory.titleOf(l10n).toUpperCase(),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.primary,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
        ),
        if (controls.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Text(
              l10n.noControlsInDirectory,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 180,
              mainAxisExtent: 122,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: controls.length,
            itemBuilder: (context, index) {
              final control = controls[index];
              return _ControlTile(
                control: control,
                count: controlCounts[control.id] ?? 0,
                onTap: () => onSelected(control),
              );
            },
          ),
      ],
    );
  }
}

class _ControlTile extends StatelessWidget {
  final ControlType control;
  final int count;
  final VoidCallback onTap;

  const _ControlTile({
    required this.control,
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Thumbnail drawn from the live theme, so it matches the
              // dashboard in both light and dark mode.
              Expanded(child: ControlPreview(control: control)),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      control.labelOf(l10n),
                      style: theme.textTheme.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (count > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      constraints: const BoxConstraints(minWidth: 20),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        '$count',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          color: theme.colorScheme.onSecondaryContainer,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
