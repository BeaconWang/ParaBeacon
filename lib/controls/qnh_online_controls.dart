import 'dart:async';

import 'package:flutter/material.dart';

import '../data/sensors/qnh_auto_calibration_service.dart';
import '../data/sensors/qnh_report.dart';
import '../l10n/app_localizations.dart';

/// "Fetch online QNH" button + "Auto-calibrate" switch for the altimeter
/// settings screen, mirroring XCTrack Pro's `prefQnhNetworkSource` preference
/// and its manual "fetch now" action.
///
/// The widget is deliberately state-free: everything it renders comes from
/// [QnhAutoCalibrationService], and every interaction goes back into it. That
/// keeps the fetch/apply state machine unit-testable and lets the sheet embed
/// the controls next to the manual QNH entry without duplicating logic.
class QnhOnlineControls extends StatelessWidget {
  const QnhOnlineControls({
    super.key,
    required this.service,
    this.positionResolver,
  });

  final QnhAutoCalibrationService service;

  /// Optional caller-supplied fix (the dashboard already has a live GPS
  /// position, so the sheet passes it instead of waking the GPS again).
  final QnhPositionResolver? positionResolver;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    return AnimatedBuilder(
      animation: service,
      builder: (context, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              onPressed: service.isFetching ? null : () => _fetch(context),
              icon: service.isFetching
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.cloud_download_outlined),
              label: Text(
                service.isFetching
                    ? l10n.altimeterQnhFetching
                    : l10n.altimeterQnhFetchOnline,
              ),
            ),
            const SizedBox(height: 4),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
              controlAffinity: ListTileControlAffinity.leading,
              secondary: Icon(
                Icons.auto_mode,
                color: service.autoCalibrate
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
              value: service.autoCalibrate,
              onChanged: (value) =>
                  unawaited(service.setAutoCalibrate(value ?? false)),
              title: Text(l10n.altimeterQnhAutoCalibrate),
              subtitle: Text(l10n.altimeterQnhAutoCalibrateDescription),
            ),
            _status(context, theme, l10n),
            const SizedBox(height: 4),
          ],
        );
      },
    );
  }

  Future<void> _fetch(BuildContext context) async {
    final resolver = positionResolver;
    if (resolver == null) {
      await service.fetchNow();
      return;
    }
    final fix = await resolver();
    if (!context.mounted) return;
    await service.fetchNow(latitude: fix?.latitude, longitude: fix?.longitude);
  }

  /// One line of feedback under the controls: progress, error, or the latest
  /// station reading with an explicit "Apply" action when it was not applied.
  Widget _status(BuildContext context, ThemeData theme, AppLocalizations l10n) {
    final muted = theme.colorScheme.onSurfaceVariant;

    if (service.isFetching) {
      return _statusLine(
        theme,
        icon: Icons.cloud_sync_outlined,
        color: muted,
        text: l10n.altimeterQnhFetching,
      );
    }

    final failure = service.lastFailure;
    if (failure != null) {
      return _statusLine(
        theme,
        icon: Icons.error_outline,
        color: theme.colorScheme.error,
        text: _failureMessage(l10n, failure),
      );
    }

    final report = service.lastReport;
    if (report == null) {
      return _statusLine(
        theme,
        icon: Icons.cloud_off_outlined,
        color: muted,
        text: l10n.altimeterQnhNeverSynced,
      );
    }

    final sync = service.lastSyncTime;
    final when = sync == null
        ? l10n.altimeterQnhNeverSynced
        : l10n.altimeterQnhLastSync(
            MaterialLocalizations.of(
              context,
            ).formatTimeOfDay(TimeOfDay.fromDateTime(sync)),
          );
    final summary =
        '${report.qnhHpa.toStringAsFixed(0)} hPa · ${report.shortStation} · $when';

    final pending = service.pendingReport;
    if (pending != null) {
      final blockedInFlight = service.pendingBlockedInFlight;
      return _statusLine(
        theme,
        icon: Icons.cloud_done_outlined,
        color: theme.colorScheme.primary,
        text: summary,
        hint: blockedInFlight
            ? l10n.altimeterQnhPendingInFlight(
                pending.qnhHpa.toStringAsFixed(0),
              )
            : l10n.altimeterQnhFetchedHint,
        action: TextButton(
          onPressed: () => unawaited(service.applyPending()),
          child: Text(l10n.altimeterQnhApply),
        ),
      );
    }

    return _statusLine(
      theme,
      icon: Icons.cloud_done_outlined,
      color: theme.colorScheme.primary,
      text: summary,
      hint: l10n.altimeterQnhApplied(
        report.qnhHpa.toStringAsFixed(0),
        report.shortStation,
      ),
    );
  }

  Widget _statusLine(
    ThemeData theme, {
    required IconData icon,
    required Color color,
    required String text,
    String? hint,
    Widget? action,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text,
                  style: theme.textTheme.bodySmall?.copyWith(color: color),
                ),
                if (hint != null)
                  Text(
                    hint,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          ?action,
        ],
      ),
    );
  }

  String _failureMessage(AppLocalizations l10n, QnhFailure failure) {
    switch (failure) {
      case QnhFailure.noFix:
        return l10n.altimeterQnhFetchFailedNoFix;
      case QnhFailure.network:
        return l10n.altimeterQnhFetchFailedNetwork;
      case QnhFailure.badResponse:
        return l10n.altimeterQnhFetchFailedBadResponse;
      case QnhFailure.noStation:
        return l10n.altimeterQnhFetchFailedNoStation;
    }
  }
}
