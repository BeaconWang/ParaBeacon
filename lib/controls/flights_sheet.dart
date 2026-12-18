import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/aircraft_settings.dart';
import '../data/flight_aircraft_editor.dart';
import '../data/flight_derived_stats.dart';
import '../data/flight_details_settings.dart';
import '../data/flight_export_service.dart';
import '../data/flight_library_io.dart';
import '../data/flight_log_sync_service.dart';
import '../data/flight_merge.dart';
import '../data/flight_name_suggestions.dart';
import '../data/flight_recorder.dart';
import '../data/landing_point_flight_import.dart';
import '../data/flight_report_service.dart';
import '../data/flight_share_card_service.dart';
import '../data/flight_store.dart';
import '../data/geo_name_settings.dart';
import '../data/igc_import_service.dart';
import '../data/parabeacon_account_service.dart';
import '../data/xcontest_auth_service.dart';
import '../data/xcontest_flight_upload_service.dart';
import '../data/reverse_geocoder_service.dart';
import '../l10n/app_localizations.dart';
import 'app_notice.dart';
import 'flight_details_page.dart';
import 'flight_replay_sheet.dart';
import 'flight_statistics_sheet.dart';
import 'replay_gaps.dart' show formatGapDuration;
import 'track_3d_sheet.dart';

/// Where imported flights come from (see [_FlightsSheetState._showImportMenu]).
enum _ImportSource {
  /// A `.pbflights.zip` library bundle exported by this app.
  library,

  /// Completed flight records stored in the signed-in ParaBeacon account.
  paraBeaconServer,

  /// A folder of XCTrack `.igc` tracklogs.
  xcTrackFolder,
}

enum _LibraryExportChoice { file, paraBeaconServer }

/// How the user selects XCTrack `.igc` tracklogs on Android (see
/// [_FlightsSheetState._importXcTrackAndroid]).
enum _IgcPickMode {
  /// Grant access to a whole folder (no file-count limit).
  folder,

  /// Multi-select individual files (capped at ~1000 by the system picker).
  files,
}

enum _ExportDestination { downloads, share }

/// Opens the Flights screen (all recorded flights) as a full-screen sheet.
///
/// [syncService] overrides the ParaBeacon Server sync service (tests inject a
/// fake client); production callers leave it unset.
Future<void> showFlightsSheet(
  BuildContext context, {
  FlightLogSyncService? syncService,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    // Background driven by the theme's bottomSheetTheme (see other sheets).
    shape: const RoundedRectangleBorder(),
    constraints: const BoxConstraints.expand(),
    builder: (context) =>
        ScaffoldMessenger(child: _FlightsSheet(syncService: syncService)),
  );
}

Future<FlightTrack?> showFlightRecordPicker(BuildContext context) {
  return showModalBottomSheet<FlightTrack>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(),
    constraints: const BoxConstraints.expand(),
    builder: (context) => const _FlightRecordPicker(),
  );
}

class _FlightRecordPicker extends StatelessWidget {
  const _FlightRecordPicker();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final recorder = FlightRecorder.instance;
    final theme = Theme.of(context);
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Text(
              l10n.landingPointSelectFlight,
              style: theme.textTheme.titleLarge,
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: AnimatedBuilder(
              animation: recorder,
              builder: (context, _) {
                final tracks = recorder.tracks;
                if (tracks.isEmpty) {
                  return Center(child: Text(l10n.flightsNoneRecorded));
                }
                return ListView.separated(
                  itemCount: tracks.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final track = tracks[index];
                    final location = LandingPointFlightLocation.fromTrack(
                      track,
                    );
                    final local = track.startTime.toLocal();
                    final date = MaterialLocalizations.of(
                      context,
                    ).formatMediumDate(local);
                    final time = MaterialLocalizations.of(
                      context,
                    ).formatTimeOfDay(TimeOfDay.fromDateTime(local));
                    final route = <String>[
                      if (track.takeoffSite?.trim().isNotEmpty ?? false)
                        track.takeoffSite!.trim(),
                      if (track.landingSite?.trim().isNotEmpty ?? false)
                        track.landingSite!.trim(),
                    ].join(' → ');
                    final flightSummary = l10n.flightsListSubtitle(
                      _formatPickerDuration(track.duration),
                      (track.distanceM / 1000).toStringAsFixed(2),
                      track.pointCount,
                    );
                    final locationSummary = location == null
                        ? l10n.landingPointFlightNoLocation
                        : '${location.latitude.toStringAsFixed(5)}, '
                              '${location.longitude.toStringAsFixed(5)}';
                    return ListTile(
                      enabled: location != null,
                      leading: Icon(
                        Icons.flight,
                        color: location == null
                            ? theme.disabledColor
                            : theme.colorScheme.primary,
                      ),
                      title: Text(
                        route.isEmpty ? '$date · $time' : route,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '$flightSummary · $locationSummary',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: location == null
                          ? null
                          : () => Navigator.of(context).pop(track),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

String _formatPickerDuration(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60);
  final seconds = duration.inSeconds.remainder(60);
  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
  return '$minutes:${seconds.toString().padLeft(2, '0')}';
}

class _FlightsSheet extends StatefulWidget {
  const _FlightsSheet({this.syncService});

  final FlightLogSyncService? syncService;

  @override
  State<_FlightsSheet> createState() => _FlightsSheetState();
}

class _FlightsSheetState extends State<_FlightsSheet> {
  final FlightRecorder _recorder = FlightRecorder.instance;
  final Set<FlightTrack> _selectedTracks = <FlightTrack>{};
  bool _selectionMode = false;
  bool _syncInFlight = false;
  bool _statusCheckInFlight = false;
  bool _statusRefreshStarted = false;

  FlightLogSyncService get _syncService =>
      widget.syncService ?? FlightLogSyncService.instance;

  /// Every exchange with ParaBeacon Server is tied to the signed-in account, so
  /// the transfer entries stay disabled (and the actions re-check) while no
  /// account is signed in, instead of failing with an authorization error.
  bool get _serverSignedIn => ParaBeaconAccountService.instance.isSignedIn;

  @override
  void initState() {
    super.initState();
    _recorder.addListener(_onChanged);
    // Upload/auth notifications drive the per-flight sync status, so the list
    // reflects a finished upload without waiting for a rebuild elsewhere.
    XContestAuthService.instance.addListener(_onChanged);
    XContestFlightUploadService.instance.addListener(_onChanged);
    // Prime the geo settings for the site-name actions.
    GeoNameSettings.instance.load();
    // Sync state is detected on entry: the list asks the server which records
    // it already holds once it is on screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshServerStatuses();
    });
  }

  @override
  void dispose() {
    _recorder.removeListener(_onChanged);
    XContestAuthService.instance.removeListener(_onChanged);
    XContestFlightUploadService.instance.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (!mounted) return;
    setState(() {});
    // The log is restored after the first frame, so the status check queued on
    // entry may have found an empty list. Retry once the flights are in.
    if (!_statusRefreshStarted && _recorder.tracks.isNotEmpty) {
      _refreshServerStatuses();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tracks = _recorder.tracks;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: IconButtonTheme(
        data: IconButtonThemeData(
          style: IconButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            minimumSize: const Size.square(40),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header.
              _buildHeader(theme, tracks),
              const Divider(height: 1),
              Expanded(
                child: tracks.isEmpty && !_recorder.tracksLoaded
                    ? _loading(theme)
                    : tracks.isEmpty
                    ? _empty(theme)
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        itemCount: tracks.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, i) =>
                            _trackTile(theme, tracks[i]),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Builds the header. When the action buttons don't fit next to the title
  /// on a single row, they wrap onto a second row below the title.
  Widget _buildHeader(ThemeData theme, List<FlightTrack> tracks) {
    final actions = _headerActions(tracks);
    // Compact IconButtons use a 40px target width.
    const buttonWidth = 40.0;

    final titleText = _selectionMode
        ? '${AppLocalizations.of(context).flights} (${_selectedTracks.length})'
        : AppLocalizations.of(context).flights;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final actionsWidth = actions.length * buttonWidth;
          // Measure the actual title width so the row only wraps when the
          // title and buttons would genuinely collide, instead of reserving
          // a fixed amount that leaves a large gap in the middle.
          final titlePainter = TextPainter(
            text: TextSpan(text: titleText, style: theme.textTheme.titleLarge),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          )..layout();
          // Leading icon (24) + gap (10) + title + actions.
          final needed = 24 + 10 + titlePainter.width + actionsWidth;
          final fitsOnOneRow = needed <= constraints.maxWidth;

          final titleRow = Row(
            children: [
              Icon(
                _selectionMode ? Icons.checklist : Icons.route,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  titleText,
                  style: theme.textTheme.titleLarge,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (fitsOnOneRow) ...actions,
            ],
          );

          if (fitsOnOneRow) return titleRow;

          // Not enough room: title on the first row, buttons wrapped below.
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              titleRow,
              Align(
                alignment: Alignment.centerRight,
                child: Wrap(alignment: WrapAlignment.end, children: actions),
              ),
            ],
          );
        },
      ),
    );
  }

  /// The set of header action buttons, in display order.
  List<Widget> _headerActions(List<FlightTrack> tracks) {
    final l10n = AppLocalizations.of(context);
    if (_selectionMode) {
      return [
        IconButton(
          icon: const Icon(Icons.insights_outlined),
          tooltip: l10n.flightsStatisticsSelected,
          onPressed: _selectedTracks.isEmpty
              ? null
              : () => _showStatistics(_selectedTracks.toList(), selected: true),
        ),
        IconButton(
          icon: const Icon(Icons.file_upload_outlined),
          tooltip: l10n.flightsExportSelected,
          onPressed: _selectedTracks.isEmpty
              ? null
              : () => _exportLibrary(_selectedTracks.toList()),
        ),
        IconButton(
          key: const ValueKey<String>('flights-merge-selected'),
          icon: const Icon(Icons.merge_type),
          tooltip: l10n.flightsMerge,
          onPressed: _selectedTracks.isEmpty ? null : _mergeSelectedTracks,
        ),
        IconButton(
          icon: const Icon(Icons.delete_outline),
          tooltip: l10n.delete,
          onPressed: _selectedTracks.isEmpty
              ? null
              : _confirmDeleteSelectedTracks,
        ),
        IconButton(
          icon: const Icon(Icons.close),
          tooltip: l10n.cancel,
          onPressed: _leaveSelectionMode,
        ),
      ];
    }
    return [
      // DEBUG ONLY — inject a random flight record for testing.
      if (kDebugMode)
        IconButton(
          icon: const Icon(Icons.add_circle_outline),
          tooltip: l10n.flightsAddRandomDebug,
          onPressed: () => _recorder.addRandomDebugTrack(),
        ),
      IconButton(
        icon: const Icon(Icons.file_download_outlined),
        tooltip: l10n.flightsImport,
        onPressed: _showImportMenu,
      ),
      if (tracks.isNotEmpty)
        IconButton(
          icon: const Icon(Icons.insights_outlined),
          tooltip: l10n.flightsStatisticsAll,
          onPressed: () => _showStatistics(tracks, selected: false),
        ),
      IconButton(
        icon: const Icon(Icons.file_upload_outlined),
        tooltip: l10n.flightsExportLibrary,
        onPressed: () => _exportLibrary(tracks),
      ),
      if (tracks.isNotEmpty)
        IconButton(
          icon: const Icon(Icons.delete_sweep_outlined),
          tooltip: l10n.flightsClearAll,
          onPressed: _confirmClearAll,
        ),
      IconButton(
        icon: const Icon(Icons.close),
        tooltip: l10n.close,
        onPressed: () => Navigator.of(context).pop(),
      ),
    ];
  }

  /// Shown while the persisted flight log is still being read, so a cold start
  /// doesn't claim that no flights were recorded.
  Widget _loading(ThemeData theme) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
          const SizedBox(height: 12),
          Text(
            l10n.flightsLoading,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _empty(ThemeData theme) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.route_outlined,
            size: 48,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 12),
          Text(
            l10n.flightsNoneRecorded,
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.flightsStartToRecord,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  /// Enters selection mode from a long-press and selects [track].
  void _enterSelectionModeWith(FlightTrack track) {
    if (_selectionMode) {
      _toggleTrackSelection(track);
      return;
    }
    setState(() {
      _selectionMode = true;
      _selectedTracks
        ..clear()
        ..add(track);
    });
  }

  void _leaveSelectionMode() {
    setState(() {
      _selectionMode = false;
      _selectedTracks.clear();
    });
  }

  void _toggleTrackSelection(FlightTrack track) {
    setState(() {
      if (!_selectedTracks.add(track)) _selectedTracks.remove(track);
    });
  }

  Widget _trackTile(ThemeData theme, FlightTrack track) {
    final l10n = AppLocalizations.of(context);
    // The list restores summaries only, so the point count - not the loaded
    // sample list - decides what the record can do.
    final canReplay = track.pointCount >= 2;
    final selected = _selectedTracks.contains(track);
    final takeoffSite = track.takeoffSite?.trim() ?? '';
    final landingSite = track.landingSite?.trim() ?? '';
    final route = switch ((takeoffSite.isNotEmpty, landingSite.isNotEmpty)) {
      (true, true) => '$takeoffSite → $landingSite',
      (true, false) => takeoffSite,
      (false, true) => landingSite,
      (false, false) => '',
    };
    final dateTime = _fmtDateTime(track.startTime);
    return ListTile(
      contentPadding: const EdgeInsetsDirectional.only(start: 16, end: 0),
      leading: _selectionMode
          ? Checkbox(
              value: selected,
              onChanged: (_) => _toggleTrackSelection(track),
            )
          : CircleAvatar(
              backgroundColor: theme.colorScheme.primaryContainer,
              child: Icon(
                Icons.flight,
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
      isThreeLine: true,
      titleAlignment: ListTileTitleAlignment.center,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  route.isEmpty ? dateTime : route,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (track.isAutoFlight) ...[
                const SizedBox(width: 8),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    child: Text(
                      l10n.flightButtonAuto,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (route.isNotEmpty)
            Text(
              dateTime,
              style: theme.textTheme.bodySmall,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.flightsListSubtitle(
              _fmtDuration(track.duration),
              (track.distanceM / 1000).toStringAsFixed(2),
              track.pointCount,
            ),
          ),
          const SizedBox(height: 2),
          Wrap(
            spacing: 12,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _statusChip(
                theme,
                icon: _xcontestServiceIcon,
                label: _xcontestStatusLabel(l10n, track.xcontestUploadStatus),
                color: _xcontestStatusColor(theme, track.xcontestUploadStatus),
                tooltip: 'XContest',
              ),
              _statusChip(
                theme,
                icon: _paraBeaconServiceIcon,
                label: _serverStatusLabel(l10n, track.paraBeaconSyncStatus),
                color: _serverStatusColor(theme, track.paraBeaconSyncStatus),
              ),
            ],
          ),
        ],
      ),
      trailing: _selectionMode
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.play_circle_outline),
                  tooltip: canReplay
                      ? l10n.flightsReplay
                      : l10n.flightsNoPointsToReplay,
                  onPressed: canReplay ? () => _replay(track) : null,
                ),
                IconButton(
                  icon: const Icon(Icons.threed_rotation),
                  tooltip: canReplay
                      ? l10n.flights3dReplay
                      : l10n.flightsNoPointsToReplay,
                  onPressed: canReplay ? () => _replay3D(track) : null,
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: l10n.delete,
                  onPressed: () => _confirmDeleteTrack(track),
                ),
              ],
            ),
      selected: _selectionMode && selected,
      onTap: _selectionMode
          ? () => _toggleTrackSelection(track)
          : () => _showDetail(track),
      onLongPress: () => _enterSelectionModeWith(track),
    );
  }

  String _xcontestStatusLabel(
    AppLocalizations l10n,
    XContestFlightUploadStatus status,
  ) => switch (status) {
    XContestFlightUploadStatus.notUploaded =>
      l10n.xcontestUploadStatusNotUploaded,
    XContestFlightUploadStatus.uploading => l10n.xcontestUploadStatusUploading,
    XContestFlightUploadStatus.uploadedPrivate =>
      l10n.xcontestUploadStatusPrivate,
    XContestFlightUploadStatus.uploadedPublic =>
      l10n.xcontestUploadStatusPublic,
    XContestFlightUploadStatus.failed => l10n.xcontestUploadStatusFailed,
    XContestFlightUploadStatus.alreadyUploaded =>
      l10n.xcontestUploadStatusAlreadyUploaded,
  };

  // Each status chip is labelled by its service, so the glyph identifies the
  // service and the text/colour carry the state: a trophy for the XContest
  // competition and a rack for ParaBeacon Server.
  static const IconData _xcontestServiceIcon = Icons.emoji_events_outlined;
  static const IconData _paraBeaconServiceIcon = Icons.dns_outlined;

  Color _xcontestStatusColor(
    ThemeData theme,
    XContestFlightUploadStatus status,
  ) => switch (status) {
    XContestFlightUploadStatus.notUploaded =>
      theme.colorScheme.onSurfaceVariant,
    XContestFlightUploadStatus.uploading => theme.colorScheme.primary,
    XContestFlightUploadStatus.uploadedPrivate => theme.colorScheme.primary,
    XContestFlightUploadStatus.uploadedPublic => theme.colorScheme.primary,
    XContestFlightUploadStatus.failed => theme.colorScheme.error,
    XContestFlightUploadStatus.alreadyUploaded => theme.colorScheme.primary,
  };

  Widget _statusChip(
    ThemeData theme, {
    required IconData icon,
    required String label,
    required Color color,
    String? tooltip,
  }) {
    // Both chips share these metrics (14px glyph, 4px gap, 2px vertical
    // padding) so their icons and labels line up whether they share a run or
    // wrap onto two lines.
    final chip = Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(color: color),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
    if (tooltip == null) return chip;
    return Tooltip(message: tooltip, child: chip);
  }

  String _serverStatusLabel(
    AppLocalizations l10n,
    ParaBeaconFlightSyncStatus status,
  ) => switch (status) {
    ParaBeaconFlightSyncStatus.unknown => l10n.paraBeaconSyncStatusUnknown,
    ParaBeaconFlightSyncStatus.notSynced => l10n.paraBeaconSyncStatusNotSynced,
    ParaBeaconFlightSyncStatus.syncing => l10n.paraBeaconSyncStatusSyncing,
    ParaBeaconFlightSyncStatus.synced => l10n.paraBeaconSyncStatusSynced,
    ParaBeaconFlightSyncStatus.failed => l10n.paraBeaconSyncStatusFailed,
  };

  Color _serverStatusColor(
    ThemeData theme,
    ParaBeaconFlightSyncStatus status,
  ) => switch (status) {
    ParaBeaconFlightSyncStatus.unknown => theme.colorScheme.onSurfaceVariant,
    ParaBeaconFlightSyncStatus.notSynced => theme.colorScheme.onSurfaceVariant,
    ParaBeaconFlightSyncStatus.syncing => theme.colorScheme.primary,
    ParaBeaconFlightSyncStatus.synced => theme.colorScheme.primary,
    ParaBeaconFlightSyncStatus.failed => theme.colorScheme.error,
  };

  /// Detects which records the servers already hold. Runs once whenever the
  /// record list is opened, silently, so the shown state is current without
  /// the user asking for it.
  ///
  /// The server index describes every record in one round trip, and XContest
  /// reports each upload into the recorder, so a single check settles the
  /// whole list.
  Future<void> _refreshServerStatuses() async {
    if (_statusRefreshStarted || _statusCheckInFlight || _syncInFlight) return;
    final tracks = _recorder.tracks;
    if (tracks.isEmpty) return;
    _statusRefreshStarted = true;
    _statusCheckInFlight = true;
    try {
      final statuses = await _syncService.resolveStatuses(tracks);
      if (!mounted || statuses == null) return;
      final resolvedAt = DateTime.now().toUtc();
      var changed = false;
      for (final track in tracks) {
        final status = statuses[track.localId];
        if (status == null ||
            track.paraBeaconSyncStatus == status ||
            track.paraBeaconSyncStatus == ParaBeaconFlightSyncStatus.syncing) {
          continue;
        }
        track.paraBeaconSyncStatus = status;
        track.paraBeaconSyncedAt = status == ParaBeaconFlightSyncStatus.synced
            ? resolvedAt
            : null;
        changed = true;
      }
      if (!changed) return;
      _recorder.persistAllTrackMeta();
      await FlightStore.instance.flush(_recorder.tracks);
    } on Exception {
      // Signed out or offline: keep the stored statuses until the next open.
    } finally {
      _statusCheckInFlight = false;
    }
  }

  /// Uploads one record on demand (from the flight details) without touching
  /// the rest of the server library.
  Future<void> _uploadToParaBeaconServer(FlightTrack track) async {
    final l10n = AppLocalizations.of(context);
    if (!_serverSignedIn) {
      _snack(l10n.flightsParaBeaconServerSignInRequired);
      return;
    }
    if (_syncInFlight ||
        track.paraBeaconSyncStatus == ParaBeaconFlightSyncStatus.syncing) {
      return;
    }
    final previous = track.paraBeaconSyncStatus;
    setState(
      () => track.paraBeaconSyncStatus = ParaBeaconFlightSyncStatus.syncing,
    );
    _recorder.persistAllTrackMeta();
    try {
      await _syncService.uploadTrack(track);
      if (!mounted) return;
      track.paraBeaconSyncStatus = ParaBeaconFlightSyncStatus.synced;
      track.paraBeaconSyncedAt = DateTime.now().toUtc();
      _snack(l10n.flightDetailServerUploadDone);
    } on FlightLogSingleUploadUnsupported {
      if (!mounted) return;
      track.paraBeaconSyncStatus = previous;
      _snack(l10n.flightDetailServerUploadUnsupported);
    } catch (error) {
      if (!mounted) return;
      track.paraBeaconSyncStatus = ParaBeaconFlightSyncStatus.failed;
      _snack(l10n.flightsParaBeaconServerFailed('$error'));
    } finally {
      _recorder.persistAllTrackMeta();
      await FlightStore.instance.flush(_recorder.tracks);
    }
  }

  Future<void> _replay(
    FlightTrack track, {
    bool keepAltitudeSource = false,
  }) async {
    // A different flight starts from its pressure altitude; only a replay
    // opened from the details page inherits the source chosen there.
    if (!keepAltitudeSource) {
      FlightDetailsSettings.instance.resetForceGpsAltitude();
    }
    if (!await _ensureSamples(track)) return;
    if (!mounted) return;
    showFlightReplaySheet(context, track);
  }

  Future<void> _replay3D(
    FlightTrack track, {
    bool keepAltitudeSource = false,
  }) async {
    if (!keepAltitudeSource) {
      FlightDetailsSettings.instance.resetForceGpsAltitude();
    }
    if (!await _ensureSamples(track)) return;
    if (!mounted) return;
    showTrack3DSheet(context, track);
  }

  Future<void> _showStatistics(
    List<FlightTrack> tracks, {
    required bool selected,
  }) async {
    if (tracks.isEmpty) return;
    for (final track in tracks) {
      await _recorder.ensureSamples(track);
    }
    if (!mounted) return;
    showFlightStatisticsSheet(context, tracks: tracks, selected: selected);
  }

  /// Loads [track]'s stored samples (the list restores summaries only) and
  /// reports whether there is anything to show for it.
  Future<bool> _ensureSamples(FlightTrack track) async {
    if (track.hasSamples) return true;
    if (await _recorder.ensureSamples(track)) return true;
    if (mounted) _snack(AppLocalizations.of(context).flightsNoPointsToReplay);
    return false;
  }

  /// Reads every stored payload back into memory, for whole-library actions
  /// (file export, server sync) that must carry the full records.
  Future<void> _ensureAllSamples() async {
    for (final track in _recorder.tracks) {
      await _recorder.ensureSamples(track);
    }
  }

  // ── Share card ─────────────────────────────────────────────────────────

  Future<void> _saveShareCard(FlightTrack track) async {
    final l10n = AppLocalizations.of(context);
    try {
      final isAndroid =
          !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
      if (isAndroid) {
        final destination = await _chooseExportDestination(l10n);
        if (destination == null || !mounted) return;
        final colorScheme = Theme.of(context).colorScheme;
        if (destination == _ExportDestination.downloads) {
          await _saveExport(
            () => FlightShareCardService.instance.saveToDownloads(
              track,
              l10n,
              colorScheme: colorScheme,
            ),
          );
        } else {
          await FlightShareCardService.instance.shareCard(
            track,
            l10n,
            colorScheme: colorScheme,
          );
          if (mounted) _snack(l10n.flightsShareCardSharedFile);
        }
        return;
      }
      final colorScheme = Theme.of(context).colorScheme;
      final saved = await FlightShareCardService.instance.saveToGallery(
        track,
        l10n,
        colorScheme: colorScheme,
      );
      _snack(
        saved ? l10n.flightsShareCardSaved : l10n.flightsShareCardSharedFile,
      );
    } catch (e) {
      _snack(l10n.flightsShareCardFailed('$e'));
    }
  }

  // ── Reverse-geocoded site names ──────────────────────────────────────────

  Future<void> _resolveSites(FlightTrack track) async {
    final l10n = AppLocalizations.of(context);
    await GeoNameSettings.instance.load();
    if (!GeoNameSettings.instance.isConfigured) {
      _snack(l10n.flightsSetAmapKeyFirst);
      return;
    }
    final fixes = track.samples.where((s) => s.data.hasFix).toList();
    if (fixes.length < 2) {
      _snack(l10n.flightsNoPointsToLocate);
      return;
    }
    _snack(l10n.flightsLookingUpSites);
    try {
      final takeoff = await ReverseGeocoderService.instance.tryLookup(
        fixes.first.data.latitude,
        fixes.first.data.longitude,
      );
      final landing = await ReverseGeocoderService.instance.tryLookup(
        fixes.last.data.latitude,
        fixes.last.data.longitude,
      );
      final updateTakeoff =
          takeoff != null && (track.takeoffSite?.trim().isEmpty ?? true);
      final updateLanding =
          landing != null && (track.landingSite?.trim().isEmpty ?? true);
      if (updateTakeoff) track.takeoffSite = takeoff;
      if (updateLanding) track.landingSite = landing;
      if (updateTakeoff || updateLanding) {
        _recorder.persistTrackMeta(track);
      }
      _snack(
        takeoff == null && landing == null
            ? l10n.flightsNoPlaceNames
            : updateTakeoff || updateLanding
            ? l10n.flightsSiteNamesUpdated
            : l10n.flightsSiteNamesKept,
      );
    } catch (e) {
      _snack(l10n.flightsLookupFailed('$e'));
    }
  }

  Future<void> _editFlightNames(FlightTrack track) async {
    final values = await showDialog<List<String>>(
      context: context,
      builder: (_) => FlightNamesDialog(
        track: track,
        initialPilot: track.pilotName ?? '',
        initialTakeoff: track.takeoffSite ?? '',
        initialLanding: track.landingSite ?? '',
      ),
    );
    if (!mounted || values == null) return;
    String? normalize(String value) {
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    track
      ..pilotName = normalize(values[0])
      ..takeoffSite = normalize(values[1])
      ..landingSite = normalize(values[2]);
    _recorder.persistTrackMeta(track);
  }

  Future<void> _editAircraft(FlightTrack track) async {
    final draft = await showFlightAircraftEditor(context, track);
    if (!mounted || draft == null) return;

    String? normalize(String value) {
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    track
      ..aircraftFaiClass = draft.faiClass
      ..aircraftManufacturer = normalize(draft.manufacturer)
      ..aircraftModel = normalize(draft.model)
      ..aircraftCategory = normalize(draft.category)
      ..aircraftTandem = draft.tandem
      ..aircraftEngineType = draft.engineType
      ..aircraftTrimSpeedKmh = draft.trimSpeedKmh
      ..aircraftGoalGlideRatio = draft.goalGlideRatio;
    _recorder.persistTrackMeta(track);
  }

  // ── Per-flight export ──────────────────────────────────────────────────

  Future<void> _exportGpx(FlightTrack track) async {
    final destination = await _chooseExportDestination(
      AppLocalizations.of(context),
    );
    if (destination == null || !mounted) return;
    final service = FlightExportService.instance;
    await _runExport(
      () => destination == _ExportDestination.downloads
          ? _saveExport(() => service.saveGpxToDownloads(track))
          : service.shareGpx(track),
      'GPX',
    );
  }

  Future<void> _exportIgc(FlightTrack track) async {
    final destination = await _chooseExportDestination(
      AppLocalizations.of(context),
    );
    if (destination == null || !mounted) return;
    final service = FlightExportService.instance;
    await _runExport(
      () => destination == _ExportDestination.downloads
          ? _saveExport(() => service.saveIgcToDownloads(track))
          : service.shareIgc(track),
      'IGC',
    );
  }

  Future<void> _uploadToXContest(
    FlightTrack track, {
    VoidCallback? refreshDetail,
  }) async {
    final l10n = AppLocalizations.of(context);
    final auth = XContestAuthService.instance;
    if (!auth.isSignedIn) {
      _snack(l10n.xcontestUploadSignInRequired);
      return;
    }
    if (!auth.canUploadTracklogs) {
      _snack(l10n.xcontestUploadNeedsRelogin);
      return;
    }
    if (track.xcontestUploadStatus == XContestFlightUploadStatus.uploading ||
        track.xcontestUploadStatus ==
            XContestFlightUploadStatus.uploadedPrivate ||
        track.xcontestUploadStatus ==
            XContestFlightUploadStatus.uploadedPublic) {
      return;
    }

    final service = XContestFlightUploadService.instance;
    final gliderController = TextEditingController(
      text: track.aircraftLabel ?? AircraftSettings.instance.displayName,
    );
    // XContest refuses a claim without a takeoff site and only suggests names
    // after typing, so prefill from the flight's own takeoff name first, then
    // from the last name a claim was made with.
    final detailTakeoff = track.takeoffSite?.trim() ?? '';
    final storedTakeoff = detailTakeoff.isEmpty
        ? ((await service.savedTakeoffName()) ?? '')
        : detailTakeoff;
    debugPrint(
      'xcontest upload dialog: takeoff prefilled from '
      '${detailTakeoff.isNotEmpty ? 'flight details' : 'last claim'} '
      '("$storedTakeoff")',
    );
    final takeoffController = TextEditingController(text: storedTakeoff);
    final commentController = TextEditingController();
    var isPublic = false;
    if (!mounted) return;
    try {
      final expired = !XContestFlightUploadService.isWithinClaimWindow(
        track.startTime,
      );
      final options = await showDialog<Map<String, Object?>>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: Text(l10n.xcontestUploadTitle),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (expired) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Theme.of(
                          dialogContext,
                        ).colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        l10n.xcontestUpload14DayWarning,
                        style: TextStyle(
                          color: Theme.of(
                            dialogContext,
                          ).colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  TextField(
                    controller: gliderController,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: l10n.xcontestUploadGlider,
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: takeoffController,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: l10n.xcontestUploadTakeoff,
                      helperText: l10n.xcontestUploadTakeoffHelper,
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.xcontestUploadPublic),
                    subtitle: Text(l10n.xcontestUploadPrivateByDefault),
                    value: isPublic,
                    onChanged: (value) =>
                        setDialogState(() => isPublic = value ?? false),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: commentController,
                    maxLines: 3,
                    maxLength: 500,
                    decoration: InputDecoration(
                      labelText: l10n.xcontestUploadComment,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(l10n.cancel),
              ),
              FilledButton.icon(
                onPressed:
                    gliderController.text.trim().isEmpty ||
                        takeoffController.text.trim().isEmpty
                    ? null
                    : () => Navigator.of(dialogContext).pop({
                        'glider': gliderController.text.trim(),
                        'takeoff': takeoffController.text.trim(),
                        'public': isPublic,
                        'comment': commentController.text.trim(),
                      }),
                icon: const Icon(Icons.cloud_upload_outlined),
                label: Text(l10n.xcontestUploadButton),
              ),
            ],
          ),
        ),
      );
      if (options == null || !mounted) return;
      final isPublicFlight = options['public'] == true;
      final takeoffName = (options['takeoff'] as String?)?.trim() ?? '';
      unawaited(service.rememberTakeoffName(takeoffName));
      final upload = service.uploadManually(
        track,
        gliderName: options['glider'] as String,
        isPublic: isPublicFlight,
        comment: options['comment'] as String,
        takeoffName: takeoffName,
      );
      refreshDetail?.call();
      final success = await upload;
      if (!mounted) return;
      refreshDetail?.call();
      final alreadyUploaded =
          track.xcontestUploadStatus ==
          XContestFlightUploadStatus.alreadyUploaded;
      _snack(
        alreadyUploaded
            ? l10n.xcontestUploadAlreadySubmitted
            : success
            ? isPublicFlight
                  ? l10n.xcontestUploadSuccessPublic
                  : l10n.xcontestUploadSuccessPrivate
            : (XContestFlightUploadService.instance.lastUploadError ??
                  l10n.xcontestUploadFailed),
      );
    } finally {
      gliderController.dispose();
      takeoffController.dispose();
      commentController.dispose();
    }
  }

  Future<void> _exportPdf(FlightTrack track) async {
    final l10n = AppLocalizations.of(context);
    final destination = await _chooseExportDestination(l10n);
    if (destination == null || !mounted) return;
    final service = FlightReportService.instance;
    await _runExport(
      () => destination == _ExportDestination.downloads
          ? _saveExport(() => service.savePdfToDownloads(track, l10n))
          : service.sharePdf(track, l10n),
      'PDF',
    );
  }

  Future<_ExportDestination?> _chooseExportDestination(AppLocalizations l10n) {
    final isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    if (!isAndroid) return Future.value(_ExportDestination.share);
    return showModalBottomSheet<_ExportDestination>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l10n.flightsExportDestinationTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.download_outlined),
              title: Text(l10n.flightsExportDestinationDownloads),
              onTap: () =>
                  Navigator.of(context).pop(_ExportDestination.downloads),
            ),
            ListTile(
              leading: const Icon(Icons.share_outlined),
              title: Text(l10n.flightsExportDestinationShare),
              onTap: () => Navigator.of(context).pop(_ExportDestination.share),
            ),
          ],
        ),
      ),
    );
  }

  Future<String?> _saveExport(Future<String?> Function() action) async {
    final destination = await action();
    if (destination != null && mounted) {
      _snack(AppLocalizations.of(context).flightsExportSavedToDownloads);
    }
    return destination;
  }

  Future<void> _runExport(
    Future<String?> Function() action,
    String label,
  ) async {
    final l10n = AppLocalizations.of(context);
    try {
      await action();
    } catch (e) {
      _snack(l10n.flightsExportFailed(label, '$e'));
    }
  }

  // ── Library import / export ────────────────────────────────────────────

  /// Presents the import-source chooser: a `.pbflights.zip` bundle, or a folder of
  /// XCTrack `.igc` tracklogs.
  Future<void> _showImportMenu() async {
    final l10n = AppLocalizations.of(context);
    // The note explains the Android-only tracklog location / copy-to-Download
    // workaround, so only surface it on Android.
    final showNote = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final serverSignedIn = _serverSignedIn;
    final choice = await showModalBottomSheet<_ImportSource>(
      context: context,
      // The XCTrack note and the signed-out hint make this list taller than the
      // sheet's height cap on small screens, so it scrolls instead of clipping.
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.cloud_download_outlined),
                title: Text(l10n.flightsImportParaBeaconServer),
                subtitle: serverSignedIn
                    ? null
                    : Text(l10n.flightsParaBeaconServerSignInRequired),
                enabled: serverSignedIn,
                onTap: serverSignedIn
                    ? () => Navigator.of(
                        context,
                      ).pop(_ImportSource.paraBeaconServer)
                    : null,
              ),
              ListTile(
                leading: const Icon(Icons.folder_zip_outlined),
                title: Text(l10n.flightsImportLibrary),
                onTap: () => Navigator.of(context).pop(_ImportSource.library),
              ),
              ListTile(
                leading: const Icon(Icons.folder_open_outlined),
                title: Text(l10n.flightsImportXcTrack),
                subtitle: showNote ? Text(l10n.flightsImportXcTrackNote) : null,
                isThreeLine: showNote,
                onTap: () =>
                    Navigator.of(context).pop(_ImportSource.xcTrackFolder),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case _ImportSource.library:
        await _importLibrary();
      case _ImportSource.paraBeaconServer:
        await _importFromServer();
      case _ImportSource.xcTrackFolder:
        await _importXcTrackFolder();
    }
  }

  /// Imports XCTrack `.igc` tracklogs.
  ///
  ///  * **Android** — the user first chooses how to select: a *folder* (via the
  ///    Storage Access Framework; the native side reads every `.igc` inside it
  ///    with no file-count limit) or individual *files* (multi-select, capped
  ///    at ~1000 by the system picker).
  ///  * **iOS** — the pilot selects the `.igc` files (the picker returns
  ///    readable bytes).
  ///  * **Desktop** — a picked folder is readable through `dart:io`, so the
  ///    whole directory is scanned.
  Future<void> _importXcTrackFolder() async {
    final l10n = AppLocalizations.of(context);
    final isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final isIos = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    try {
      final FlightImportResult? result;
      if (isAndroid) {
        final mode = await _chooseIgcPickMode(l10n);
        if (mode == null || !mounted) return; // cancelled
        result = mode == _IgcPickMode.folder
            ? await _importXcTrackAndroidFolder(l10n)
            : await _importXcTrackFiles(l10n);
      } else if (isIos) {
        result = await _importXcTrackFiles(l10n);
      } else {
        result = await _importXcTrackDirectory(l10n);
      }
      if (!mounted || result == null) return;
      if (result.total == 0) {
        _snack(l10n.flightsImportNoIgc);
        return;
      }
      _snack(
        result.failed > 0
            ? l10n.flightsImportResultFailed(
                result.added,
                result.skipped,
                result.failed,
              )
            : l10n.flightsImportResult(result.added, result.skipped),
      );
    } catch (e) {
      if (mounted) _snack(l10n.flightsImportFailed('$e'));
    }
  }

  /// Android: asks whether to select a folder or individual files.
  Future<_IgcPickMode?> _chooseIgcPickMode(AppLocalizations l10n) {
    return showModalBottomSheet<_IgcPickMode>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l10n.flightsImportXcTrackPickMode,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.insert_drive_file_outlined),
              title: Text(l10n.flightsImportModeFiles),
              subtitle: Text(l10n.flightsImportModeFilesNote),
              onTap: () => Navigator.of(context).pop(_IgcPickMode.files),
            ),
            ListTile(
              leading: const Icon(Icons.folder_open_outlined),
              title: Text(l10n.flightsImportModeFolder),
              subtitle: Text(l10n.flightsImportModeFolderNote),
              onTap: () => Navigator.of(context).pop(_IgcPickMode.folder),
            ),
          ],
        ),
      ),
    );
  }

  /// Android path: pick a folder via SAF and import every `.igc` in it
  /// (recursively), with no file-count limit.
  Future<FlightImportResult?> _importXcTrackAndroidFolder(
    AppLocalizations l10n,
  ) async {
    final result = await IgcImportService.instance.importAndroidFolder();
    // Surface the "importing" hint only once a folder was actually chosen.
    if (result != null && result.total > 0 && mounted) {
      _snack(l10n.flightsImportingXcTrack);
    }
    return result;
  }

  /// Pick one or more `.igc` files and import their bytes (iOS, or Android when
  /// the user chose file-selection mode).
  Future<FlightImportResult?> _importXcTrackFiles(AppLocalizations l10n) async {
    final picked = await FilePicker.platform.pickFiles(
      dialogTitle: l10n.flightsImportXcTrack,
      type: FileType.custom,
      allowedExtensions: [IgcImportService.extension],
      allowMultiple: true,
      withData: true,
    );
    final files = picked?.files;
    if (files == null || files.isEmpty || !mounted) return null;
    final contents = <List<int>>[];
    for (final f in files) {
      final name = f.name.toLowerCase();
      if (!name.endsWith('.${IgcImportService.extension}')) continue;
      final bytes = f.bytes;
      if (bytes != null) contents.add(bytes);
    }
    if (contents.isEmpty) {
      _snack(l10n.flightsImportNoIgc);
      return null;
    }
    _snack(l10n.flightsImportingXcTrack);
    return IgcImportService.instance.importContents(contents);
  }

  /// Desktop path: pick a folder and scan it recursively for `.igc` files.
  Future<FlightImportResult?> _importXcTrackDirectory(
    AppLocalizations l10n,
  ) async {
    final dirPath = await FilePicker.platform.getDirectoryPath(
      dialogTitle: l10n.flightsImportXcTrack,
    );
    if (dirPath == null || !mounted) return null;
    _snack(l10n.flightsImportingXcTrack);
    return IgcImportService.instance.importDirectory(dirPath);
  }

  Future<void> _syncWithServer() async {
    final l10n = AppLocalizations.of(context);
    if (!_serverSignedIn) {
      _snack(l10n.flightsParaBeaconServerSignInRequired);
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.flightsSyncConfirmTitle),
        content: Text(l10n.flightsSyncConfirmMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).pop(true),
            icon: const Icon(Icons.cloud_sync_outlined),
            label: Text(l10n.flightsSyncConfirmAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _syncInFlight) return;

    _syncInFlight = true;
    _snack(l10n.flightsSyncingParaBeaconServer);
    // The server holds full flights, so read every stored payload back first.
    await _ensureAllSamples();
    if (!mounted) return;
    // Tracks already confirmed on the server keep their status; everything else
    // shows as in-flight until the transfer settles.
    final attempted = <FlightTrack>[
      for (final track in _recorder.tracks)
        if (track.paraBeaconSyncStatus != ParaBeaconFlightSyncStatus.synced)
          track,
    ];
    for (final track in attempted) {
      track.paraBeaconSyncStatus = ParaBeaconFlightSyncStatus.syncing;
    }
    _recorder.persistAllTrackMeta();
    try {
      final result = await _syncService.syncTracks(_recorder.tracks);
      if (!mounted) return;
      final syncedAt = DateTime.now().toUtc();
      for (final track in _recorder.tracks) {
        if (!result.syncedLocalIds.contains(track.localId)) continue;
        track
          ..paraBeaconSyncStatus = ParaBeaconFlightSyncStatus.synced
          ..paraBeaconSyncedAt = syncedAt;
      }
      _recorder.persistAllTrackMeta();
      await FlightStore.instance.flush(_recorder.tracks);
      if (!mounted) return;
      _snack(
        l10n.flightsSyncParaBeaconServerResult(
          result.uploaded,
          result.alreadySynced,
          result.removed,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      for (final track in attempted) {
        track.paraBeaconSyncStatus = ParaBeaconFlightSyncStatus.failed;
      }
      _recorder.persistAllTrackMeta();
      await FlightStore.instance.flush(_recorder.tracks);
      if (!mounted) return;
      _snack(l10n.flightsParaBeaconServerFailed('$error'));
    } finally {
      _syncInFlight = false;
    }
  }

  Future<void> _exportLibrary(List<FlightTrack> tracks) async {
    final l10n = AppLocalizations.of(context);
    final title = _selectionMode
        ? l10n.flightsExportSelected
        : l10n.flightsExportLibrary;
    final serverSignedIn = _serverSignedIn;
    final choice = await showModalBottomSheet<_LibraryExportChoice>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
            if (!_selectionMode)
              ListTile(
                leading: const Icon(Icons.cloud_sync_outlined),
                title: Text(l10n.flightsSyncParaBeaconServer),
                subtitle: serverSignedIn
                    ? null
                    : Text(l10n.flightsParaBeaconServerSignInRequired),
                enabled: serverSignedIn,
                onTap: serverSignedIn
                    ? () => Navigator.of(
                        context,
                      ).pop(_LibraryExportChoice.paraBeaconServer)
                    : null,
              ),
            if (tracks.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.folder_zip_outlined),
                title: Text(l10n.flightsExportToFile),
                onTap: () =>
                    Navigator.of(context).pop(_LibraryExportChoice.file),
              ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == _LibraryExportChoice.paraBeaconServer) {
      await _syncWithServer();
      return;
    }

    try {
      final destination = await _chooseExportDestination(l10n);
      if (destination == null || !mounted) return;
      // The archive carries every sample, so read the stored payloads back.
      for (final track in tracks) {
        await _recorder.ensureSamples(track);
      }
      if (!mounted) return;
      final result = await FlightLibraryIO.instance.exportAndShare(
        tracks,
        shareDirectly: destination == _ExportDestination.share,
      );
      if (result == null) return;
      if (_selectionMode) _leaveSelectionMode();
      await _showExportResultDialog(result);
    } catch (e) {
      _snack(l10n.flightsLibraryExportFailed('$e'));
    }
  }

  Future<void> _showExportResultDialog(FlightExportResult result) async {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    await showDialog<void>(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);
        return AlertDialog(
          icon: Icon(
            Icons.check_circle_outline,
            color: theme.colorScheme.primary,
          ),
          title: Text(l10n.flightsExportDoneTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                result.savedToDevice
                    ? l10n.flightsExportDoneSaved
                    : l10n.flightsExportDoneShared,
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              _exportDetailRow(
                theme,
                l10n.flightsExportDetailFlights,
                '${result.flightCount}',
              ),
              _exportDetailRow(
                theme,
                l10n.flightsExportDetailFileName,
                result.fileName,
              ),
              _exportDetailRow(
                theme,
                l10n.flightsExportDetailSize,
                _formatBytes(result.byteSize),
              ),
              if (result.savedToDevice && result.destination != null)
                _exportDetailRow(
                  theme,
                  l10n.flightsExportDetailLocation,
                  _describeDestination(result.destination!),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.close),
            ),
          ],
        );
      },
    );
  }

  Widget _exportDetailRow(ThemeData theme, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    final kb = bytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
    return '${(kb / 1024).toStringAsFixed(2)} MB';
  }

  /// Presents a readable destination for an Android document URI, falling back
  /// to the raw value when it is not a recognizable path.
  String _describeDestination(String destination) {
    if (destination.contains('ParaBeacon')) {
      return 'Downloads/ParaBeacon';
    }
    final decoded = Uri.decodeFull(destination);
    final marker = decoded.lastIndexOf('/');
    if (marker >= 0 && marker < decoded.length - 1) {
      return decoded.substring(marker + 1);
    }
    return decoded;
  }

  Future<void> _importFromServer() async {
    final l10n = AppLocalizations.of(context);
    if (!_serverSignedIn) {
      _snack(l10n.flightsParaBeaconServerSignInRequired);
      return;
    }
    _snack(l10n.flightsImportingParaBeaconServer);
    try {
      final result = await _syncService.importTracks();
      if (!mounted) return;
      _snack(
        l10n.flightsImportParaBeaconServerResult(
          result.added,
          result.skipped,
          result.failed,
        ),
      );
    } catch (e) {
      _snack(l10n.flightsParaBeaconServerFailed('$e'));
    }
  }

  Future<void> _importLibrary() async {
    final l10n = AppLocalizations.of(context);
    try {
      final picked = await FilePicker.platform.pickFiles(
        dialogTitle: l10n.flightsImportLibrary,
        type: FileType.custom,
        // The importer accepts ZIP archives; filtering by the outer .zip
        // extension works with compound .pbflights.zip names on every platform.
        allowedExtensions: ['zip'],
        withData: true,
      );
      final files = picked?.files;
      if (files == null || files.isEmpty || !mounted) return;
      final file = files.first;
      final bytes = file.bytes;
      final path = file.path;
      if (bytes == null && path == null) {
        _snack(l10n.flightsImportFileUnreadable);
        return;
      }
      final result = bytes != null
          ? await FlightLibraryIO.instance.importBytes(bytes)
          : await FlightLibraryIO.instance.importFile(path!);
      _snack(
        result.failed > 0
            ? l10n.flightsImportResultFailed(
                result.added,
                result.skipped,
                result.failed,
              )
            : l10n.flightsImportResult(result.added, result.skipped),
      );
    } catch (e) {
      _snack(l10n.flightsImportFailed('$e'));
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    AppNotice.show(message);
  }

  Future<void> _showDetail(FlightTrack track) async {
    // The page works from the summary alone, but its replay/export actions need
    // the samples, so load them once here instead of on the first tap inside.
    await _recorder.ensureSamples(track);
    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog.fullscreen(
        child: FlightDetailsPage(
          track: track,
          onClose: () => Navigator.of(dialogContext).pop(),
          onEditNames: () => _editFlightNames(track),
          onEditAircraft: () => _editAircraft(track),
          onDeleteSamples: () async {
            final confirmed = await _confirmDeleteSamples(track);
            if (confirmed != true) return false;
            _recorder.deleteTrackSamples(track);
            return true;
          },
          onExportGpx: () => _exportGpx(track),
          onExportIgc: () => _exportIgc(track),
          onExportPdf: () => _exportPdf(track),
          onShareCard: () => _saveShareCard(track),
          onReplay: track.samples.length >= 2
              ? () {
                  Navigator.of(dialogContext).pop();
                  _replay(track, keepAltitudeSource: true);
                }
              : null,
          onReplay3D: track.hasSamples
              ? () {
                  Navigator.of(dialogContext).pop();
                  _replay3D(track, keepAltitudeSource: true);
                }
              : null,
          onUploadToXContest: () => _uploadToXContest(track),
          // A signed-out pilot has no server library to add to, so the action
          // is left out of the page instead of failing when pressed.
          onUploadToParaBeaconServer: _serverSignedIn
              ? () => _uploadToParaBeaconServer(track)
              : null,
        ),
      ),
    );
  }

  Future<bool?> _confirmDeleteSamples(FlightTrack track) {
    final l10n = AppLocalizations.of(context);
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.flightsDeleteSamplesTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _deleteTargetCard(track),
            const SizedBox(height: 12),
            Text(l10n.flightsDeleteSamplesMessage),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmClearAll() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.flightsClearAllTitle),
        content: Text(l10n.flightsClearAllMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.flightsClearAll),
          ),
        ],
      ),
    );
    if (confirmed == true) _recorder.clearTracks();
  }

  Future<void> _confirmDeleteSelectedTracks() async {
    final selectedTracks = _selectedTracks.toList();
    if (selectedTracks.isEmpty) return;

    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.flightsDeleteSelectedTitle(selectedTracks.length)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.4,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final track in List<FlightTrack>.of(
                      selectedTracks,
                    )..sort((a, b) => b.startTime.compareTo(a.startTime)))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: _deleteTargetCard(track),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(l10n.flightsDeleteSelectedMessage),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    _recorder.deleteTracks(selectedTracks);
    if (mounted) _leaveSelectionMode();
  }

  /// Validates the selection, then either explains why it can't be merged or
  /// asks for confirmation and merges.
  Future<void> _mergeSelectedTracks() async {
    final l10n = AppLocalizations.of(context);
    // Merging needs the samples of every selected flight.
    for (final track in _selectedTracks.toList()) {
      await _recorder.ensureSamples(track);
    }
    if (!mounted) return;
    final check = _recorder.checkMerge(_selectedTracks);
    if (!check.canMerge) {
      await _showMergeIssues(check);
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.flightsMergeTitle(check.ordered.length)),
        content: Text(
          l10n.flightsMergeMessage(
            _fmtDateTime(check.ordered.first.firstRecordedTime),
            _fmtDateTime(check.ordered.last.lastRecordedTime),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.flightsMergeConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    // Re-validate: the log may have changed while the dialog was open.
    final result = _recorder.mergeTracks(check.ordered);
    if (!result.succeeded) {
      await _showMergeIssues(result.check);
      return;
    }
    if (!mounted) return;
    _leaveSelectionMode();
    AppNotice.show(l10n.flightsMergeDone);
  }

  Future<void> _showMergeIssues(FlightMergeCheck check) {
    final l10n = AppLocalizations.of(context);
    final maxKm = (FlightMergeValidator.maxDistanceM / 1000).toStringAsFixed(
      FlightMergeValidator.maxDistanceM % 1000 == 0 ? 0 : 1,
    );
    return showDialog<void>(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);
        return AlertDialog(
          key: const ValueKey<String>('flights-merge-issues'),
          icon: Icon(Icons.call_split, color: theme.colorScheme.error),
          title: Text(l10n.flightsMergeNotPossibleTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final issue in check.issues)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.error_outline,
                            size: 18,
                            color: theme.colorScheme.error,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: Text(_mergeIssueText(l10n, issue))),
                      ],
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  l10n.flightsMergeConditions(
                    FlightMergeValidator.maxGap.inMinutes,
                    maxKm,
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.close),
            ),
          ],
        );
      },
    );
  }

  String _mergeIssueText(AppLocalizations l10n, FlightMergeIssue issue) {
    String label(FlightTrack? track) =>
        track == null ? '—' : _fmtDateTime(track.firstRecordedTime);
    final first = label(issue.track);
    final second = label(issue.next);
    switch (issue.kind) {
      case FlightMergeIssueKind.tooFewFlights:
        return l10n.flightsMergeIssueTooFew;
      case FlightMergeIssueKind.recording:
        return l10n.flightsMergeIssueRecording(first);
      case FlightMergeIssueKind.notInLog:
        return l10n.flightsMergeIssueNotInLog(first);
      case FlightMergeIssueKind.noSamples:
        return l10n.flightsMergeIssueNoSamples(first);
      case FlightMergeIssueKind.noFix:
        return l10n.flightsMergeIssueNoFix(first);
      case FlightMergeIssueKind.overlap:
        return l10n.flightsMergeIssueOverlap(
          first,
          second,
          formatGapDuration(issue.duration ?? Duration.zero),
        );
      case FlightMergeIssueKind.gapTooLong:
        return l10n.flightsMergeIssueGap(
          first,
          second,
          formatGapDuration(issue.duration ?? Duration.zero),
          formatGapDuration(FlightMergeValidator.maxGap),
        );
      case FlightMergeIssueKind.tooFar:
        return l10n.flightsMergeIssueDistance(
          first,
          second,
          ((issue.distanceM ?? 0) / 1000).toStringAsFixed(2),
          (FlightMergeValidator.maxDistanceM / 1000).toStringAsFixed(1),
        );
      case FlightMergeIssueKind.aircraftMismatch:
        return l10n.flightsMergeIssueAircraft(
          first,
          second,
          issue.previousValue ?? '—',
          issue.nextValue ?? '—',
        );
      case FlightMergeIssueKind.pilotMismatch:
        return l10n.flightsMergeIssuePilot(
          first,
          second,
          issue.previousValue ?? '—',
          issue.nextValue ?? '—',
        );
    }
  }

  /// Identifies [track] in a delete confirmation the same way the list does
  /// (start date/time title, AUTO badge and summary line, plus the launch site
  /// when known) so the user can verify which record will be deleted.
  Widget _deleteTargetCard(FlightTrack track) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final site = track.takeoffSite?.trim();
    return DecoratedBox(
      key: ValueKey<String>('delete-target-${flightId(track)}'),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer.withAlpha(90),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.colorScheme.error.withAlpha(110)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Row(
          children: [
            Icon(Icons.flight, size: 20, color: theme.colorScheme.error),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          _fmtDateTime(track.startTime),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (track.isAutoFlight) ...[
                        const SizedBox(width: 6),
                        Text(
                          l10n.flightButtonAuto,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    l10n.flightsListSubtitle(
                      _fmtDuration(track.duration),
                      (track.distanceM / 1000).toStringAsFixed(2),
                      track.pointCount,
                    ),
                    style: theme.textTheme.bodySmall,
                  ),
                  if (site != null && site.isNotEmpty)
                    Text(
                      site,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteTrack(FlightTrack track) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.flightsDeleteTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _deleteTargetCard(track),
            const SizedBox(height: 12),
            Text(l10n.flightsDeleteMessage),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed == true) _recorder.deleteTrack(track);
  }

  static String _fmtDateTime(DateTime t) {
    final local = t.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}';
  }

  static String _fmtDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    final s = d.inSeconds % 60;
    String two(int n) => n.toString().padLeft(2, '0');
    return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  }
}

/// Edits the pilot and site names of one flight, with a helper that fills them
/// from the signed-in accounts and the landing points saved in Preferences.
class FlightNamesDialog extends StatefulWidget {
  const FlightNamesDialog({
    super.key,
    required this.track,
    required this.initialPilot,
    required this.initialTakeoff,
    required this.initialLanding,
  });

  final FlightTrack track;
  final String initialPilot;
  final String initialTakeoff;
  final String initialLanding;

  @override
  State<FlightNamesDialog> createState() => _FlightNamesDialogState();
}

class _FlightNamesDialogState extends State<FlightNamesDialog> {
  late final TextEditingController _pilot = TextEditingController(
    text: widget.initialPilot,
  );
  late final TextEditingController _takeoff = TextEditingController(
    text: widget.initialTakeoff,
  );
  late final TextEditingController _landing = TextEditingController(
    text: widget.initialLanding,
  );
  bool _filling = false;
  bool _nothingFound = false;

  @override
  void dispose() {
    _pilot.dispose();
    _takeoff.dispose();
    _landing.dispose();
    super.dispose();
  }

  Future<void> _fillFromSources() async {
    if (_filling) return;
    setState(() {
      _filling = true;
      _nothingFound = false;
    });
    final suggestions = await FlightNameSuggestions.resolve(widget.track);
    if (!mounted) return;
    setState(() {
      _filling = false;
      _nothingFound = suggestions.isEmpty;
      _replaceText(_pilot, suggestions.pilotName);
      _replaceText(_takeoff, suggestions.takeoffSite);
      _replaceText(_landing, suggestions.landingSite);
    });
  }

  void _replaceText(TextEditingController controller, String? value) {
    if (value == null || value == controller.text) return;
    controller.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(l10n.flightNamesDialogTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _pilot,
              maxLength: 120,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: l10n.flightDetailPilot),
            ),
            TextField(
              controller: _takeoff,
              maxLength: 120,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: l10n.flightDetailTakeoffSite,
              ),
            ),
            TextField(
              controller: _landing,
              maxLength: 120,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: l10n.flightDetailLandingSite,
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: _filling ? null : _fillFromSources,
                icon: _filling
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_fix_high),
                label: Text(l10n.flightNamesFillFromSources),
              ),
            ),
            if (_nothingFound)
              Text(
                l10n.flightNamesFillNothingFound,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(
            context,
          ).pop([_pilot.text, _takeoff.text, _landing.text]),
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
