import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/flight_derived_stats.dart';
import '../data/flight_details_settings.dart';
import '../data/flight_recorder.dart';
import '../data/xc_scoring.dart';
import '../data/xcontest_flight_upload_service.dart';
import '../l10n/aircraft_l10n.dart';
import '../l10n/app_localizations.dart';
import 'map_picker_sheet.dart' show showMapLocationSheet;

/// Computes the flight-details metrics off the UI isolate when the flight is
/// long enough for the route search to be noticeable.
Future<FlightDerivedStats> computeFlightDetailsStats(FlightTrack track) {
  final settings = FlightDetailsSettings.instance;
  return computeFlightDerivedStatsInBackground(
    FlightDetailsStatsRequest(
      track: track,
      filterVarioOutliers: settings.filterVarioOutliers,
      madMultiplier: settings.madMultiplier,
      windowSeconds: settings.windowSeconds,
      maximumVerticalSpeedMs: settings.maximumVerticalSpeedMs,
      useGpsAltitude: settings.forceGpsAltitude,
    ),
  );
}

/// Full-screen flight log page: flight window, route geometry with XC scoring,
/// altitude, aircraft, performance and export actions.
///
/// Owns its own metrics loading so it can refresh in place after the pilot
/// renames the endpoints, edits the aircraft or drops the sample log.
class FlightDetailsPage extends StatefulWidget {
  const FlightDetailsPage({
    super.key,
    required this.track,
    required this.onClose,
    required this.onEditNames,
    required this.onEditAircraft,
    required this.onDeleteSamples,
    required this.onExportGpx,
    required this.onExportIgc,
    required this.onExportPdf,
    required this.onShareCard,
    this.onReplay,
    this.onReplay3D,
    this.onUploadToXContest,
    this.onUploadToParaBeaconServer,
    this.statsLoader = computeFlightDetailsStats,
  });

  final FlightTrack track;
  final VoidCallback onClose;
  final Future<void> Function() onEditNames;
  final Future<void> Function() onEditAircraft;

  /// Returns true when the samples were actually removed.
  final Future<bool> Function() onDeleteSamples;
  final Future<void> Function() onExportGpx;
  final Future<void> Function() onExportIgc;
  final Future<void> Function() onExportPdf;
  final Future<void> Function() onShareCard;
  final VoidCallback? onReplay;
  final VoidCallback? onReplay3D;
  final Future<void> Function()? onUploadToXContest;

  /// Uploads this record to ParaBeacon Server. Null (or already synchronized)
  /// leaves the action out.
  final Future<void> Function()? onUploadToParaBeaconServer;

  /// Metric worker; injectable so widget tests can supply fixed stats.
  final Future<FlightDerivedStats> Function(FlightTrack track) statsLoader;

  @override
  State<FlightDetailsPage> createState() => _FlightDetailsPageState();
}

class _FlightDetailsPageState extends State<FlightDetailsPage> {
  FlightDerivedStats? _stats;
  bool _statsLoading = false;
  bool _statsFailed = false;
  bool _serverUploading = false;

  /// Altitude summary for the selected source, rebuilt only when the samples or
  /// that source change - a long flight is otherwise walked on every frame.
  Object? _altitudeKey;
  _FlightAltitudes? _altitudeCache;

  FlightTrack get _track => widget.track;

  /// When set, the altitude figures on this page come from the GPS fix instead
  /// of the pressure sensor (see [FlightDetailsSettings.forceGpsAltitude]).
  bool get _forceGpsAltitude => FlightDetailsSettings.instance.forceGpsAltitude;

  /// Min/max/gain/drop for the altitude source currently displayed, or null for
  /// a track without samples.
  _FlightAltitudes? get _altitudes {
    final samples = _track.samples;
    if (samples.isEmpty) return null;
    final key = (
      samples.length,
      samples.last.time.millisecondsSinceEpoch,
      _forceGpsAltitude,
    );
    if (key == _altitudeKey) return _altitudeCache;
    final summary = _FlightAltitudes.of(
      samples,
      useGpsAltitude: _forceGpsAltitude,
    );
    _altitudeKey = key;
    _altitudeCache = summary;
    return summary;
  }

  @override
  void initState() {
    super.initState();
    // Every flight starts on its pressure altitude; the GPS source is a choice
    // for the flight being viewed, not a stored default.
    FlightDetailsSettings.instance.resetForceGpsAltitude();
    if (_track.hasSamples) {
      _statsLoading = true;
      _loadStats();
    }
  }

  Future<void> _loadStats() async {
    try {
      final stats = await widget.statsLoader(_track);
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _statsLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _statsFailed = true;
        _statsLoading = false;
      });
    }
  }

  Future<void> _editNames() async {
    await widget.onEditNames();
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _editAircraft() async {
    await widget.onEditAircraft();
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _deleteSamples() async {
    final removed = await widget.onDeleteSamples();
    if (!mounted || !removed) return;
    setState(() {
      _stats = null;
      _statsLoading = false;
      _statsFailed = false;
      _altitudeKey = null;
    });
  }

  Future<void> _setForceGpsAltitude(bool enabled) async {
    if (_forceGpsAltitude == enabled) return;
    await FlightDetailsSettings.instance.setForceGpsAltitude(enabled);
    if (!mounted) return;
    setState(() => _altitudeKey = null);
    // The altitude totals in the performance card come from the stats worker,
    // which reads the same source.
    if (_track.hasSamples) _loadStats();
  }

  Future<void> _uploadToXContest() async {
    final upload = widget.onUploadToXContest;
    if (upload == null) return;
    await upload();
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _uploadToParaBeaconServer() async {
    final upload = widget.onUploadToParaBeaconServer;
    if (upload == null || _serverUploading) return;
    setState(() => _serverUploading = true);
    try {
      await upload();
    } finally {
      if (mounted) setState(() => _serverUploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = _FlightPalette.of(context);
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Column(
          children: [
            _buildToolbar(palette, l10n),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
                children: [
                  _buildFlightCard(palette, l10n),
                  const SizedBox(height: 14),
                  _buildRouteCard(palette, l10n),
                  const SizedBox(height: 14),
                  _buildAltitudeCard(palette, l10n),
                  const SizedBox(height: 14),
                  _buildAircraftCard(palette, l10n),
                  const SizedBox(height: 14),
                  _buildPerformanceCard(palette, l10n),
                  const SizedBox(height: 14),
                  _buildExportCard(palette, l10n),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Chrome ────────────────────────────────────────────────────────────────

  Widget _buildToolbar(_FlightPalette p, AppLocalizations l10n) {
    final site = _track.takeoffSite?.trim();
    final subtitle = [
      if (site != null && site.isNotEmpty) site,
      _formatDateTime(_track.firstRecordedTime),
    ].join(' · ');
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: p.card,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Row(
        children: [
          _IconTap(
            icon: Icons.close,
            tooltip: l10n.close,
            color: p.textPrimary,
            onTap: widget.onClose,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.flightDetailsTitle,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  style: _mono(p.textMuted, size: 10),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (_track.hasSamples)
            _IconTap(
              icon: Icons.data_array,
              tooltip: l10n.flightDetailDeleteSamples,
              color: p.error,
              onTap: _deleteSamples,
            ),
          if (_track.hasSamples && widget.onReplay3D != null)
            _TextChip(label: '3D', onTap: widget.onReplay3D!, palette: p),
          if (_track.samples.length >= 2 && widget.onReplay != null)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: _IconTap(
                icon: Icons.play_arrow_rounded,
                tooltip: l10n.flightsReplay,
                color: p.onAccent,
                background: p.accentStrong,
                onTap: widget.onReplay!,
              ),
            ),
        ],
      ),
    );
  }

  // ── Flight ────────────────────────────────────────────────────────────────

  Widget _buildFlightCard(_FlightPalette p, AppLocalizations l10n) {
    return _Card(
      palette: p,
      children: [
        _sectionTitle(l10n.flightDetailFlight, p),
        _detailRow(
          l10n.flightDetailStart,
          _formatDateTime(_track.firstRecordedTime),
          p,
        ),
        _detailRow(
          l10n.flightDetailEnd,
          _track.endTime != null
              ? _formatDateTime(_track.lastRecordedTime)
              : '—',
          p,
        ),
        _detailRow(
          l10n.flightDetailDuration,
          _formatDuration(_track.duration),
          p,
        ),
        _detailRow(l10n.flightDetailSamples, '${_track.pointCount}', p),
        if (_track.pilotName?.isNotEmpty ?? false)
          _detailRow(
            l10n.flightDetailPilot,
            _track.pilotName!,
            p,
            labelAsValue: true,
          ),
      ],
    );
  }

  // ── Route & XC scoring ────────────────────────────────────────────────────

  Widget _buildRouteCard(_FlightPalette p, AppLocalizations l10n) {
    final stats = _stats;
    final summary = stats == null ? null : XcScoring.evaluate(stats);
    final faiGeometry = stats == null
        ? null
        : XcScoring.faiTriangleGeometry(stats);
    final flatGeometry = stats == null
        ? null
        : XcScoring.flatTriangleGeometry(stats);
    final takeoff = _endpointText(
      _track.takeoffSite,
      _track.takeoffLatitude,
      _track.takeoffLongitude,
    );
    final landing = _endpointText(
      _track.landingSite,
      _track.landingLatitude,
      _track.landingLongitude,
    );
    final gpsAltitudes = _forceGpsAltitude ? _altitudes : null;
    final takeoffAltitude = gpsAltitudes?.firstM ?? _track.takeoffAltitude;
    final landingAltitude = gpsAltitudes?.lastM ?? _track.landingAltitude;

    return _Card(
      palette: p,
      emphasized: true,
      children: [
        _sectionTitle(
          l10n.flightDetailRouteXcScoring,
          p,
          trailing: summary == null
              ? null
              : Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: p.accentStrong,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    l10n.flightDetailBestScore(
                      summary.best.points.toStringAsFixed(2),
                    ),
                    style: _mono(p.onAccent, size: 10, weight: FontWeight.w700),
                  ),
                ),
        ),
        if (summary != null) ...[
          const SizedBox(height: 6),
          _buildScoreCallout(p, l10n, summary.best),
        ],
        const SizedBox(height: 6),
        _detailRow(
          l10n.flightDetailDistance,
          _formatKm(_track.distanceM),
          p,
          labelSuffix: l10n.flightDetailTrackSubtitle(
            (_track.distanceM / 1000).toStringAsFixed(2),
          ),
        ),
        if (takeoff != null)
          _endpointRow(
            label: l10n.flightDetailTakeoff,
            value: takeoff,
            latitude: _track.takeoffLatitude,
            longitude: _track.takeoffLongitude,
            palette: p,
            l10n: l10n,
          ),
        if (takeoffAltitude != null)
          _detailRow(
            l10n.flightDetailTakeoffAltitude,
            '${takeoffAltitude.round()} m',
            p,
          ),
        if (landing != null)
          _endpointRow(
            label: l10n.flightDetailLanding,
            value: landing,
            latitude: _track.landingLatitude,
            longitude: _track.landingLongitude,
            palette: p,
            l10n: l10n,
          ),
        if (landingAltitude != null)
          _detailRow(
            l10n.flightDetailLandingAltitude,
            '${landingAltitude.round()} m',
            p,
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Divider(height: 1, thickness: 1, color: p.border),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: _InlineLink(
            label: '✎ ${l10n.flightDetailEditNames}',
            palette: p,
            onTap: _editNames,
          ),
        ),
        if (stats != null) ...[
          const SizedBox(height: 2),
          _detailRow(
            l10n.flightDetailStraightDistance,
            _formatKm(stats.straightDistanceM),
            p,
            labelAsValue: true,
          ),
          if (stats.threeTurnpointM > 0)
            _buildRouteGeometryBlock(
              palette: p,
              label: l10n.flightDetailThreeTurnpoints,
              value: _formatKm(stats.threeTurnpointM),
              legsM: stats.threeTurnpointLegsM,
              legLabel: l10n.flightDetailLegsPrefix,
              colors: [
                p.chartPrimary,
                p.chartSecondary,
                p.chartTertiary,
                p.chartQuaternary,
              ],
            ),
          if (stats.faiTriangleM > 0 && faiGeometry != null)
            _buildRouteGeometryBlock(
              palette: p,
              label: l10n.flightDetailFaiTriangle,
              value: _formatKm(stats.faiTriangleM),
              legsM: stats.faiTriangleLegsM,
              legLabel: l10n.flightDetailTriangleLegsPrefix,
              colors: [p.chartTertiary, p.chartQuaternary, p.chartTertiary],
              badge: _badge(
                palette: p,
                text: faiGeometry.meetsFaiShape
                    ? l10n.flightDetailMinLegOk(
                        _percent1(faiGeometry.minLegRatio),
                        (XcScoring.faiMinLegRatio * 100).toStringAsFixed(0),
                      )
                    : l10n.flightDetailMinLegBelow(
                        _percent1(faiGeometry.minLegRatio),
                        (XcScoring.faiMinLegRatio * 100).toStringAsFixed(0),
                      ),
                tone: faiGeometry.meetsFaiShape
                    ? _BadgeTone.positive
                    : _BadgeTone.warning,
              ),
              footer: stats.faiClosingM > 0
                  ? l10n.flightDetailClosingValue(
                      '${stats.faiClosingM.round()} m',
                    )
                  : null,
            ),
          if (stats.flatTriangleM > 0 && flatGeometry != null)
            _buildRouteGeometryBlock(
              palette: p,
              label: l10n.flightDetailFlatTriangle,
              value: _formatKm(stats.flatTriangleM),
              legsM: stats.flatTriangleLegsM,
              legLabel: l10n.flightDetailTriangleLegsPrefix,
              colors: [
                p.chartPrimary,
                p.chartPrimary.withValues(alpha: 0.55),
                p.chartPrimary,
              ],
              badge: _badge(
                palette: p,
                text: flatGeometry.closesWithinRule
                    ? l10n.flightDetailClosingGapOk(
                        _percent1(flatGeometry.closingRatio),
                        (XcScoring.maxClosingRatio * 100).toStringAsFixed(0),
                      )
                    : l10n.flightDetailClosingGapOver(
                        _percent1(flatGeometry.closingRatio),
                        (XcScoring.maxClosingRatio * 100).toStringAsFixed(0),
                      ),
                tone: flatGeometry.closesWithinRule
                    ? _BadgeTone.positive
                    : _BadgeTone.neutral,
              ),
              footer: stats.flatClosingM > 0
                  ? l10n.flightDetailClosingValue(
                      '${stats.flatClosingM.round()} m',
                    )
                  : null,
            ),
          _detailRow(
            l10n.flightDetailMaxFromStart,
            _formatKm(stats.maxDistanceFromStartM),
            p,
          ),
          _detailRow(
            l10n.flightDetailTrackEfficiency,
            l10n.flightDetailTrackEfficiencyValue(
              (stats.trackEfficiency * 100).toStringAsFixed(0),
              (stats.trackEfficiency * 100).toStringAsFixed(1),
            ),
            p,
            valueColor: p.accentStrong,
            labelAsValue: true,
          ),
        ] else if (_statsLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.2),
              ),
            ),
          ),
        if (stats == null && _statsFailed && _track.hasSamples)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              l10n.flightDetailRouteMetricsUnavailable,
              style: TextStyle(fontSize: 12, color: p.textMuted),
            ),
          ),
      ],
    );
  }

  Widget _buildScoreCallout(
    _FlightPalette p,
    AppLocalizations l10n,
    XcRouteScore best,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: p.accentSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.accentSoftBorder),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.flightDetailXcScoreOptimal,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: p.accentSoftText,
                  ),
                ),
              ),
              Text(
                '${best.points.toStringAsFixed(2)} pts',
                style: _mono(
                  p.accentSoftText,
                  size: 14,
                  weight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.flightDetailRouteValue(_routeLabel(l10n, best.type)),
                  style: _mono(p.textPrimary, size: 11),
                ),
              ),
              Text(
                l10n.flightDetailScoreEquation(
                  best.distanceKm.toStringAsFixed(2),
                  best.multiplier.toStringAsFixed(1),
                ),
                style: _mono(p.textPrimary, size: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRouteGeometryBlock({
    required _FlightPalette palette,
    required String label,
    required String value,
    required List<double> legsM,
    required String legLabel,
    required List<Color> colors,
    Widget? badge,
    String? footer,
  }) {
    final total = legsM.fold(0.0, (sum, leg) => sum + leg);
    final ratios = total > 0
        ? [for (final leg in legsM) leg / total]
        : const <double>[];
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: palette.cardMuted,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              ?badge,
            ],
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              Expanded(
                child: Text(
                  value,
                  style: _mono(
                    palette.textPrimary,
                    size: 13,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
              if (footer != null)
                Text(footer, style: _mono(palette.textMuted, size: 11)),
            ],
          ),
          if (ratios.length >= 2) ...[
            const SizedBox(height: 6),
            _SegmentBar(
              fractions: ratios,
              colors: [
                for (var i = 0; i < ratios.length; i++)
                  colors[i % colors.length],
              ],
              trackColor: palette.track,
            ),
          ],
          if (ratios.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              '$legLabel: ${_legsText(legsM, ratios)}',
              style: _mono(palette.textMuted, size: 11, height: 1.5),
            ),
          ],
        ],
      ),
    );
  }

  // ── Altitude ──────────────────────────────────────────────────────────────

  Widget _buildAltitudeCard(_FlightPalette p, AppLocalizations l10n) {
    final altitudes = _altitudes;
    final gps = _forceGpsAltitude ? altitudes : null;
    final maxAlt = gps?.maxM ?? _track.maxAltitude;
    final minAlt = gps?.minM ?? _track.minAltitude;
    return _Card(
      palette: p,
      children: [
        _sectionTitle(
          l10n.flightDetailAltitude,
          p,
          trailing: Text(
            '${minAlt.round()}m–${maxAlt.round()}m',
            style: _mono(p.textMuted, size: 10),
          ),
        ),
        _AltitudeSparkline(
          altitudes: _sparklineAltitudes(
            _track,
            useGpsAltitude: _forceGpsAltitude,
          ),
          palette: p,
        ),
        _detailRow(
          l10n.flightDetailMaxAltitude,
          '${maxAlt.toStringAsFixed(0)} m',
          p,
        ),
        _detailRow(
          l10n.flightDetailMinAltitude,
          '${minAlt.toStringAsFixed(0)} m',
          p,
        ),
        _detailRow(
          l10n.flightDetailMaxClimb,
          '${_track.maxClimb.toStringAsFixed(1)} m/s',
          p,
        ),
        _detailRow(
          l10n.flightDetailMaxSink,
          '${_track.maxSink.toStringAsFixed(1)} m/s',
          p,
        ),
        _divider(p),
        _buildAltitudeSourceRow(p, l10n),
      ],
    );
  }

  /// Lets the pilot re-read the whole page from the GPS fixes, which is what
  /// they need when the pressure sensor was uncalibrated or drifting.
  Widget _buildAltitudeSourceRow(_FlightPalette p, AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        children: [
          Expanded(
            child: Tooltip(
              message: l10n.flightDetailGpsAltitudeHint,
              child: Text(
                l10n.flightDetailGpsAltitude,
                style: TextStyle(fontSize: 13, color: p.textMuted),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Switch(
            key: const ValueKey<String>('flight-details-gps-altitude'),
            value: _forceGpsAltitude,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            onChanged: _setForceGpsAltitude,
          ),
        ],
      ),
    );
  }

  // ── Aircraft ──────────────────────────────────────────────────────────────

  Widget _buildAircraftCard(_FlightPalette p, AppLocalizations l10n) {
    final track = _track;
    return _Card(
      palette: p,
      children: [
        _sectionTitle(l10n.flightDetailAircraft, p),
        if (track.hasAircraftInformation) ...[
          if (track.aircraftName?.isNotEmpty ?? false)
            _detailRow(l10n.flightDetailAircraftName, track.aircraftName!, p),
          if (track.aircraftFaiClass?.isNotEmpty ?? false)
            _detailRow(
              l10n.flightDetailAircraftClass,
              aircraftFaiClassLabel(l10n, track.aircraftFaiClass!),
              p,
              labelAsValue: true,
            ),
          if (track.aircraftManufacturer?.isNotEmpty ?? false)
            _detailRow(
              l10n.flightDetailAircraftManufacturer,
              track.aircraftManufacturer!,
              p,
              labelAsValue: true,
            ),
          if (track.aircraftModel?.isNotEmpty ?? false)
            _detailRow(
              l10n.flightDetailAircraftModel,
              track.aircraftModel!,
              p,
              labelAsValue: true,
            ),
          if (!const {
                '3',
                '11',
                '12',
              }.contains(track.aircraftFaiClass?.trim()) &&
              (track.aircraftCategory?.isNotEmpty ?? false))
            _detailRow(
              l10n.flightDetailAircraftCategory,
              track.aircraftCategory!,
              p,
              labelAsValue: true,
            ),
          if (track.aircraftTandem != null)
            _detailRow(
              l10n.flightDetailAircraftTandem,
              track.aircraftTandem!
                  ? l10n.aircraftTandemYes
                  : l10n.aircraftTandemNo,
              p,
              labelAsValue: true,
            ),
          if (track.aircraftEngineType?.isNotEmpty ?? false)
            _detailRow(
              l10n.flightDetailAircraftEngine,
              track.aircraftEngineType!,
              p,
            ),
          if (track.aircraftTrimSpeedKmh != null)
            _detailRow(
              l10n.flightDetailAircraftTrimSpeed,
              '${track.aircraftTrimSpeedKmh!.toStringAsFixed(1)} km/h',
              p,
            ),
          if (track.aircraftGoalGlideRatio != null)
            _detailRow(
              l10n.flightDetailAircraftGlideRatio,
              track.aircraftGoalGlideRatio!.toStringAsFixed(2),
              p,
            ),
        ],
        Align(
          alignment: Alignment.centerRight,
          child: _InlineLink(
            label: '✎ ${l10n.flightDetailAircraftEdit}',
            palette: p,
            onTap: _editAircraft,
          ),
        ),
      ],
    );
  }

  // ── Performance ───────────────────────────────────────────────────────────

  Widget _buildPerformanceCard(_FlightPalette p, AppLocalizations l10n) {
    final stats = _stats;
    final gpsAltitudes = _forceGpsAltitude ? _altitudes : null;
    if (stats == null) {
      final maxAltGainM = gpsAltitudes?.maxGainM ?? _track.maxAltGainM;
      final elevationDropM = gpsAltitudes?.dropM ?? _track.elevationDropM;
      if (maxAltGainM == null && elevationDropM == null) {
        return const SizedBox.shrink();
      }
      return _Card(
        palette: p,
        children: [
          _sectionTitle(l10n.flightDetailClimbAltitude, p),
          if (maxAltGainM != null)
            _detailRow(
              l10n.flightDetailMaxAltGain,
              '${maxAltGainM.toStringAsFixed(0)} m',
              p,
            ),
          if (elevationDropM != null)
            _detailRow(
              l10n.flightDetailElevationDrop,
              '${elevationDropM.toStringAsFixed(0)} m',
              p,
            ),
        ],
      );
    }

    final movingSeconds = stats.movingTime.inSeconds;
    final climbSeconds = stats.climbTime.inSeconds;
    final glideSeconds = stats.glideTime.inSeconds;
    final sinkSeconds = stats.sinkTime.inSeconds;
    final totalSeconds = math.max(
      movingSeconds,
      climbSeconds + glideSeconds + sinkSeconds,
    );

    return _Card(
      palette: p,
      children: [
        _sectionTitle(l10n.flightDetailSpeedGlide, p),
        _detailRow(
          l10n.flightDetailAvgGroundSpeed,
          '${stats.avgGroundSpeedKph.toStringAsFixed(1)} km/h',
          p,
        ),
        _detailRow(
          l10n.flightDetailAvgCruiseSpeed,
          '${stats.avgCruiseSpeedKph.toStringAsFixed(1)} km/h',
          p,
        ),
        _detailRow(
          l10n.flightDetailMaxSpeed,
          '${stats.maxSpeedKph.toStringAsFixed(1)} km/h',
          p,
        ),
        _detailRow(
          l10n.flightDetailAvgGlideRatio,
          stats.avgGlideRatio > 0
              ? stats.avgGlideRatio.toStringAsFixed(1)
              : '—',
          p,
        ),
        _divider(p),
        _sectionTitle(l10n.flightDetailClimbAltitude, p),
        _detailRow(
          l10n.flightDetailAvgClimb,
          '${stats.avgClimbMs.toStringAsFixed(1)} m/s',
          p,
        ),
        _detailRow(
          l10n.flightDetailAvgSink,
          '${stats.avgSinkMs.toStringAsFixed(1)} m/s',
          p,
        ),
        _detailRow(l10n.flightDetailThermals, '${stats.thermalCount}', p),
        _detailRow(
          l10n.flightDetailAltGained,
          '${stats.altitudeGainedM.toStringAsFixed(0)} m',
          p,
        ),
        _detailRow(
          l10n.flightDetailAltLost,
          '${stats.altitudeLostM.toStringAsFixed(0)} m',
          p,
        ),
        _detailRow(
          l10n.flightDetailMaxAltGain,
          '${(gpsAltitudes?.maxGainM ?? _track.maxAltGainM ?? stats.maxAltGainM).toStringAsFixed(0)} m',
          p,
        ),
        _detailRow(
          l10n.flightDetailElevationDrop,
          '${(gpsAltitudes?.dropM ?? _track.elevationDropM ?? stats.elevationDropM).toStringAsFixed(0)} m',
          p,
        ),
        _divider(p),
        _sectionTitle(l10n.flightDetailTimeBreakdown, p),
        if (totalSeconds > 0) ...[
          _SegmentBar(
            fractions: [
              climbSeconds / totalSeconds,
              glideSeconds / totalSeconds,
              sinkSeconds / totalSeconds,
            ],
            colors: [p.chartSecondary, p.chartPrimary, p.chartTertiary],
            trackColor: p.track,
            height: 7,
          ),
          const SizedBox(height: 8),
        ],
        _detailRow(
          l10n.flightDetailClimbTime,
          _formatDuration(stats.climbTime),
          p,
        ),
        _detailRow(
          l10n.flightDetailGlideTime,
          _formatDuration(stats.glideTime),
          p,
        ),
        _detailRow(
          l10n.flightDetailSinkTime,
          _formatDuration(stats.sinkTime),
          p,
        ),
        _detailRow(
          l10n.flightDetailMovingTime,
          _formatDuration(stats.movingTime),
          p,
        ),
      ],
    );
  }

  // ── Export ────────────────────────────────────────────────────────────────

  Widget _buildExportCard(_FlightPalette p, AppLocalizations l10n) {
    final status = _track.xcontestUploadStatus;
    final uploading =
        status == XContestFlightUploadStatus.uploading ||
        status == XContestFlightUploadStatus.uploadedPrivate ||
        status == XContestFlightUploadStatus.uploadedPublic;
    // XContest only claims a tracklog within 14 days of its flight date, so an
    // older record can no longer be uploaded at all.
    final claimExpired = !XContestFlightUploadService.isWithinClaimWindow(
      _track.startTime,
    );
    final claimable =
        status == XContestFlightUploadStatus.notUploaded ||
        status == XContestFlightUploadStatus.failed;
    // Kept visible (matching the design) even when signed out: the upload
    // action itself walks the pilot through the XContest sign-in.
    final canUpload =
        widget.onUploadToXContest != null &&
        !claimExpired &&
        _track.samples.any((sample) => sample.data.hasFix);

    return _Card(
      palette: p,
      children: [
        Row(
          children: [
            Expanded(child: _sectionTitle(l10n.flightDetailExport, p)),
            ListenableBuilder(
              listenable: XContestFlightUploadService.instance,
              builder: (context, _) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _xcontestStatusIcon(_track.xcontestUploadStatus),
                    size: 13,
                    color: _xcontestStatusColor(p, _track.xcontestUploadStatus),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _xcontestStatusLabel(l10n, _track.xcontestUploadStatus),
                    style: TextStyle(fontSize: 11, color: p.textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _ActionButton(
                label: '🗺 GPX',
                palette: p,
                onTap: widget.onExportGpx,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ActionButton(
                label: '📄 IGC',
                palette: p,
                onTap: widget.onExportIgc,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _ActionButton(
                label: '☁ ${l10n.xcontestUploadButton}',
                palette: p,
                filled: true,
                enabled: canUpload && !uploading,
                onTap: _uploadToXContest,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ActionButton(
                label: '📕 PDF',
                palette: p,
                onTap: widget.onExportPdf,
              ),
            ),
          ],
        ),
        if (claimExpired && claimable) ...[
          const SizedBox(height: 6),
          Text(
            l10n.xcontestUploadExpiredDisabled,
            style: TextStyle(fontSize: 11, height: 1.35, color: p.textMuted),
          ),
        ],
        _xcontestUploadStrip(p, l10n),
        if (widget.onUploadToParaBeaconServer != null) ...[
          const SizedBox(height: 8),
          _ActionButton(
            label: _serverUploadLabel(l10n),
            leading: Icon(
              _track.paraBeaconSyncStatus == ParaBeaconFlightSyncStatus.synced
                  ? Icons.cloud_done_outlined
                  : Icons.dns_outlined,
              size: 15,
            ),
            palette: p,
            soft: true,
            fullWidth: true,
            enabled:
                !_serverUploading &&
                _track.paraBeaconSyncStatus !=
                    ParaBeaconFlightSyncStatus.synced,
            onTap: _uploadToParaBeaconServer,
          ),
        ],
        const SizedBox(height: 8),
        _ActionButton(
          label: '🖼 ${l10n.flightExportShareCard}',
          palette: p,
          soft: true,
          fullWidth: true,
          onTap: widget.onShareCard,
        ),
      ],
    );
  }

  String _serverUploadLabel(AppLocalizations l10n) {
    if (_serverUploading ||
        _track.paraBeaconSyncStatus == ParaBeaconFlightSyncStatus.syncing) {
      return l10n.flightDetailServerUploading;
    }
    if (_track.paraBeaconSyncStatus == ParaBeaconFlightSyncStatus.synced) {
      return l10n.flightDetailServerUploaded;
    }
    return l10n.flightDetailServerUpload;
  }

  /// Inline progress for this record's XContest upload: the flights list no
  /// longer animates uploads, so the details card names the step running now.
  Widget _xcontestUploadStrip(_FlightPalette p, AppLocalizations l10n) {
    return ValueListenableBuilder<XContestUploadProgress?>(
      valueListenable: XContestFlightUploadService.instance.progress,
      builder: (context, progress, _) {
        if (progress == null || progress.trackId != _track.localId) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 13,
                    height: 13,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: p.accent,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _xcontestStageLabel(l10n, progress.stage),
                      style: TextStyle(fontSize: 11, color: p.textMuted),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                minHeight: 2,
                color: p.accent,
                backgroundColor: p.chip,
              ),
            ],
          ),
        );
      },
    );
  }

  // ── Small building blocks ─────────────────────────────────────────────────

  Widget _sectionTitle(String text, _FlightPalette p, {Widget? trailing}) {
    final title = Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.6,
        color: p.accent,
      ),
    );
    if (trailing == null) {
      return Padding(padding: const EdgeInsets.only(bottom: 4), child: title);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Expanded(child: title),
          trailing,
        ],
      ),
    );
  }

  Widget _divider(_FlightPalette p) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Divider(height: 1, thickness: 1, color: p.border),
  );

  Widget _detailRow(
    String label,
    String value,
    _FlightPalette p, {
    Color? valueColor,
    bool labelAsValue = false,
    String? labelSuffix,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                text: label,
                children: [
                  if (labelSuffix != null)
                    TextSpan(
                      text: ' $labelSuffix',
                      style: _mono(p.textMuted, size: 10),
                    ),
                ],
              ),
              style: TextStyle(
                fontSize: 13,
                color: labelAsValue ? p.textPrimary : p.textMuted,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: _mono(
                valueColor ?? p.textPrimary,
                size: 13,
                weight: labelAsValue ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _endpointRow({
    required String label,
    required String value,
    required double? latitude,
    required double? longitude,
    required _FlightPalette palette,
    required AppLocalizations l10n,
  }) {
    final hasCoordinates = _hasValidCoordinates(latitude, longitude);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 13, color: palette.textMuted),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  value,
                  textAlign: TextAlign.right,
                  style: _mono(palette.textPrimary, size: 13),
                ),
              ),
            ],
          ),
          if (hasCoordinates)
            Align(
              alignment: Alignment.centerRight,
              child: _InlineLink(
                label: '🗺 ${l10n.flightDetailShowOnMap}',
                palette: palette,
                onTap: () => showMapLocationSheet(
                  context,
                  latitude: latitude!,
                  longitude: longitude!,
                  title: label,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _badge({
    required _FlightPalette palette,
    required String text,
    required _BadgeTone tone,
  }) {
    final (background, foreground) = switch (tone) {
      _BadgeTone.positive => (palette.positiveSoft, palette.positiveText),
      _BadgeTone.warning => (palette.accentSoft, palette.accentSoftText),
      _BadgeTone.neutral => (palette.chip, palette.textMuted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: _mono(foreground, size: 10, weight: FontWeight.w600),
      ),
    );
  }

  String _routeLabel(AppLocalizations l10n, XcRouteType type) => switch (type) {
    XcRouteType.threeTurnpoint => l10n.flightDetailRouteThreeTurnpoint,
    XcRouteType.flatTriangle => l10n.flightDetailRouteFlatTriangle,
    XcRouteType.faiTriangle => l10n.flightDetailRouteFaiTriangle,
  };
}

enum _BadgeTone { positive, warning, neutral }

// ── Palette ─────────────────────────────────────────────────────────────────

/// Design tokens for the flight details page, derived from the active
/// [ColorScheme] so the page follows the pilot's chosen theme preset.
///
/// The card stack mirrors the reference layout (background → card → muted
/// well) using the theme's surface container ramp, and every accent (section
/// captions, score callout, buttons, route bars) uses the theme's
/// primary/secondary/tertiary roles.
class _FlightPalette {
  const _FlightPalette({
    required this.background,
    required this.card,
    required this.cardMuted,
    required this.chip,
    required this.track,
    required this.border,
    required this.textPrimary,
    required this.textMuted,
    required this.accent,
    required this.accentStrong,
    required this.onAccent,
    required this.accentSoft,
    required this.accentSoftBorder,
    required this.accentSoftText,
    required this.positiveSoft,
    required this.positiveText,
    required this.error,
    required this.chartPrimary,
    required this.chartSecondary,
    required this.chartTertiary,
    required this.chartQuaternary,
  });

  final Color background;
  final Color card;
  final Color cardMuted;
  final Color chip;
  final Color track;
  final Color border;
  final Color textPrimary;
  final Color textMuted;
  final Color accent;
  final Color accentStrong;
  final Color onAccent;
  final Color accentSoft;
  final Color accentSoftBorder;
  final Color accentSoftText;
  final Color positiveSoft;
  final Color positiveText;

  /// Failure colour for destructive actions and rejected uploads.
  final Color error;

  /// Chart tones for route legs, phase stacks and the altitude sparkline.
  final Color chartPrimary;
  final Color chartSecondary;
  final Color chartTertiary;
  final Color chartQuaternary;

  factory _FlightPalette.of(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _FlightPalette(
      background: scheme.surface,
      card: scheme.surfaceContainerLow,
      cardMuted: scheme.surfaceContainerHigh,
      chip: scheme.surfaceContainerHigh,
      track: scheme.surfaceContainerHighest,
      border: scheme.outlineVariant,
      textPrimary: scheme.onSurface,
      textMuted: scheme.onSurfaceVariant,
      accent: scheme.primary,
      accentStrong: scheme.primary,
      onAccent: scheme.onPrimary,
      accentSoft: scheme.primaryContainer,
      accentSoftBorder: scheme.primary.withValues(alpha: 0.35),
      accentSoftText: scheme.onPrimaryContainer,
      positiveSoft: scheme.secondaryContainer,
      positiveText: scheme.onSecondaryContainer,
      error: scheme.error,
      chartPrimary: scheme.primary,
      chartSecondary: scheme.secondary,
      chartTertiary: scheme.tertiary,
      chartQuaternary: scheme.error,
    );
  }
}

// ── Reusable widgets ────────────────────────────────────────────────────────

class _Card extends StatelessWidget {
  const _Card({
    required this.palette,
    required this.children,
    this.emphasized = false,
  });

  final _FlightPalette palette;
  final List<Widget> children;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: emphasized
              ? palette.accentStrong.withValues(alpha: 0.35)
              : palette.border,
          width: emphasized ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

class _IconTap extends StatelessWidget {
  const _IconTap({
    required this.icon,
    required this.onTap,
    required this.color,
    this.tooltip,
    this.background,
  });

  final IconData icon;
  final VoidCallback onTap;
  final Color color;
  final String? tooltip;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final button = InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: background == null
            ? null
            : BoxDecoration(color: background, shape: BoxShape.circle),
        child: Icon(icon, size: background == null ? 17 : 18, color: color),
      ),
    );
    if (tooltip == null) return button;
    return Tooltip(message: tooltip, child: button);
  }
}

class _TextChip extends StatelessWidget {
  const _TextChip({
    required this.label,
    required this.onTap,
    required this.palette,
  });

  final String label;
  final VoidCallback onTap;
  final _FlightPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: palette.chip,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: palette.accent,
            ),
          ),
        ),
      ),
    );
  }
}

class _InlineLink extends StatelessWidget {
  const _InlineLink({
    required this.label,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final _FlightPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: palette.accent,
          ),
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.palette,
    required this.onTap,
    this.leading,
    this.filled = false,
    this.soft = false,
    this.fullWidth = false,
    this.enabled = true,
  });

  final String label;
  final _FlightPalette palette;
  final Future<void> Function() onTap;

  /// Optional glyph shown before [label], coloured like the label.
  final Widget? leading;
  final bool filled;
  final bool soft;
  final bool fullWidth;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final Color background;
    final Color foreground;
    final Border? border;
    if (filled) {
      background = palette.accentStrong;
      foreground = palette.onAccent;
      border = null;
    } else if (soft) {
      background = palette.accentSoft;
      foreground = palette.accentSoftText;
      border = Border.all(color: palette.accentSoftBorder);
    } else {
      background = palette.chip;
      foreground = palette.textPrimary;
      border = Border.all(color: palette.border);
    }
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: InkWell(
        onTap: enabled ? () => onTap() : null,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: fullWidth ? double.infinity : null,
          height: 34,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(10),
            border: border,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leading != null) ...[
                IconTheme(
                  data: IconThemeData(color: foreground, size: 15),
                  child: leading!,
                ),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: foreground,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SegmentBar extends StatelessWidget {
  const _SegmentBar({
    required this.fractions,
    required this.colors,
    required this.trackColor,
    this.height = 6,
  });

  final List<double> fractions;
  final List<Color> colors;
  final Color trackColor;
  final double height;

  @override
  Widget build(BuildContext context) {
    final total = fractions.fold(0.0, (sum, value) => sum + value);
    if (total <= 0) {
      return Container(
        height: height,
        decoration: BoxDecoration(
          color: trackColor,
          borderRadius: BorderRadius.circular(height),
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            for (var i = 0; i < fractions.length; i++)
              Expanded(
                flex: (fractions[i] / total * 1000).round().clamp(1, 100000),
                child: Container(color: colors[i % colors.length]),
              ),
          ],
        ),
      ),
    );
  }
}

/// Wide tracks carry tens of thousands of samples; the sparkline is a few
/// hundred pixels wide, so thinning it to one point per pixel-ish keeps the
/// same silhouette without walking every sample on each paint.
const int _maxSparklinePoints = 400;

List<double> _sparklineAltitudes(
  FlightTrack track, {
  required bool useGpsAltitude,
}) {
  double altitudeOf(FlightSample sample) => useGpsAltitude
      ? sample.data.gpsFirstAltitude
      : sample.data.preferredAltitude;
  final samples = track.samples;
  if (samples.length <= _maxSparklinePoints) {
    return [for (final sample in samples) altitudeOf(sample)];
  }
  final step = (samples.length - 1) / (_maxSparklinePoints - 1);
  return [
    for (var i = 0; i < _maxSparklinePoints - 1; i++)
      altitudeOf(samples[(i * step).floor()]),
    altitudeOf(samples.last),
  ];
}

/// Altitude figures for one flight and one altitude source.
///
/// The definitions mirror [FlightTrack.add] exactly - the same running minimum
/// for the largest gain, the same first-to-last drop and the same handling of
/// out-of-order samples - so switching to GPS only changes which altitude is
/// read, not what each number means.
class _FlightAltitudes {
  const _FlightAltitudes({
    required this.firstM,
    required this.lastM,
    required this.minM,
    required this.maxM,
    required this.maxGainM,
    required this.dropM,
  });

  factory _FlightAltitudes.of(
    List<FlightSample> samples, {
    required bool useGpsAltitude,
  }) {
    double altitudeOf(FlightSample sample) => useGpsAltitude
        ? sample.data.gpsFirstAltitude
        : sample.data.preferredAltitude;

    final firstM = altitudeOf(samples.first);
    var previousTime = samples.first.time;
    var lastM = firstM;
    var minM = firstM;
    var maxM = firstM;
    var maxGainM = 0.0;
    for (final sample in samples.skip(1)) {
      if (!sample.time.isAfter(previousTime)) continue;
      previousTime = sample.time;
      final altitude = altitudeOf(sample);
      lastM = altitude;
      final gain = altitude - minM;
      if (gain > maxGainM) maxGainM = gain;
      if (altitude < minM) minM = altitude;
      if (altitude > maxM) maxM = altitude;
    }
    return _FlightAltitudes(
      firstM: firstM,
      lastM: lastM,
      minM: minM,
      maxM: maxM,
      maxGainM: maxGainM,
      dropM: firstM - lastM,
    );
  }

  /// Altitude of the first and last sample, shown as the take-off and landing
  /// altitudes.
  final double firstM;
  final double lastM;
  final double minM;
  final double maxM;

  /// Largest rise from an earlier low; zero when the flight only descended.
  final double maxGainM;

  /// First-sample altitude minus last-sample altitude.
  final double dropM;
}

/// Miniature altitude profile for the altitude card.
class _AltitudeSparkline extends StatelessWidget {
  const _AltitudeSparkline({required this.altitudes, required this.palette});

  final List<double> altitudes;
  final _FlightPalette palette;

  @override
  Widget build(BuildContext context) {
    if (altitudes.length < 2) return const SizedBox.shrink();
    return Container(
      height: 42,
      margin: const EdgeInsets.only(top: 2, bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.border.withValues(alpha: 0.7)),
      ),
      child: CustomPaint(
        key: const ValueKey<String>('flight-details-altitude-sparkline'),
        painter: _AltitudeSparklinePainter(
          altitudes: altitudes,
          lineColor: palette.chartPrimary,
          startColor: palette.chartSecondary,
          endColor: palette.chartQuaternary,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _AltitudeSparklinePainter extends CustomPainter {
  _AltitudeSparklinePainter({
    required this.altitudes,
    required this.lineColor,
    required this.startColor,
    required this.endColor,
  });

  final List<double> altitudes;
  final Color lineColor;
  final Color startColor;
  final Color endColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final points = _sample();
    if (points.length < 2) return;
    var min = points.first;
    var max = points.first;
    for (final value in points) {
      min = math.min(min, value);
      max = math.max(max, value);
    }
    final span = (max - min) < 0.5 ? 1.0 : max - min;
    final usableHeight = math.max(size.height - 3, 1.0);
    Offset offsetAt(int index) {
      final dx = size.width * index / (points.length - 1);
      final dy =
          1.5 + usableHeight - ((points[index] - min) / span) * usableHeight;
      return Offset(dx, dy);
    }

    final path = Path()..moveTo(offsetAt(0).dx, offsetAt(0).dy);
    for (var i = 1; i < points.length; i++) {
      final offset = offsetAt(i);
      path.lineTo(offset.dx, offset.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(offsetAt(0), 2.2, Paint()..color = startColor);
    canvas.drawCircle(
      offsetAt(points.length - 1),
      2.2,
      Paint()..color = endColor,
    );
  }

  List<double> _sample() {
    const maxPoints = 120;
    if (altitudes.length <= maxPoints) return altitudes;
    final step = (altitudes.length / maxPoints).ceil();
    final sampled = <double>[
      for (var i = 0; i < altitudes.length; i += step) altitudes[i],
    ];
    if (sampled.last != altitudes.last) sampled.add(altitudes.last);
    return sampled;
  }

  @override
  bool shouldRepaint(_AltitudeSparklinePainter oldDelegate) =>
      oldDelegate.altitudes != altitudes ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.startColor != startColor ||
      oldDelegate.endColor != endColor;
}

// ── Formatting helpers ──────────────────────────────────────────────────────

TextStyle _mono(
  Color color, {
  double size = 12,
  FontWeight weight = FontWeight.w500,
  double? height,
}) => TextStyle(
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
  fontFeatures: const [FontFeature.tabularFigures()],
);

String _formatDateTime(DateTime time) {
  final local = time.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)} '
      '${two(local.hour)}:${two(local.minute)}';
}

String _formatDuration(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes % 60;
  final seconds = duration.inSeconds % 60;
  String two(int value) => value.toString().padLeft(2, '0');
  return hours > 0
      ? '$hours:${two(minutes)}:${two(seconds)}'
      : '${two(minutes)}:${two(seconds)}';
}

String _formatKm(double meters) => '${(meters / 1000).toStringAsFixed(2)} km';

String _formatLeg(double meters) => meters >= 1000
    ? '${(meters / 1000).toStringAsFixed(2)} km'
    : '${meters.round()} m';

String _legsText(List<double> legsM, List<double> ratios) {
  final parts = <String>[];
  for (var i = 0; i < legsM.length; i++) {
    final ratio = i < ratios.length ? ' (${_percent1(ratios[i])}%)' : '';
    parts.add('${_formatLeg(legsM[i])}$ratio');
  }
  return parts.join(' · ');
}

String _percent1(double ratio) => (ratio * 100).toStringAsFixed(1);

String? _formatCoords(double? latitude, double? longitude) {
  if (latitude == null || longitude == null) return null;
  final ns = latitude >= 0 ? 'N' : 'S';
  final ew = longitude >= 0 ? 'E' : 'W';
  return '${latitude.abs().toStringAsFixed(4)}°$ns, '
      '${longitude.abs().toStringAsFixed(4)}°$ew';
}

String? _endpointText(String? site, double? latitude, double? longitude) {
  final hasSite = site != null && site.isNotEmpty;
  final coords = _formatCoords(latitude, longitude) ?? '';
  if (hasSite && coords.isNotEmpty) return '$site ($coords)';
  if (hasSite) return site;
  return coords.isNotEmpty ? coords : null;
}

bool _hasValidCoordinates(double? latitude, double? longitude) =>
    latitude != null &&
    longitude != null &&
    latitude.isFinite &&
    longitude.isFinite &&
    latitude >= -90 &&
    latitude <= 90 &&
    longitude >= -180 &&
    longitude <= 180;

String _xcontestStatusLabel(
  AppLocalizations l10n,
  XContestFlightUploadStatus status,
) => switch (status) {
  XContestFlightUploadStatus.notUploaded =>
    l10n.xcontestUploadStatusNotUploaded,
  XContestFlightUploadStatus.uploading => l10n.xcontestUploadStatusUploading,
  XContestFlightUploadStatus.uploadedPrivate =>
    l10n.xcontestUploadStatusPrivate,
  XContestFlightUploadStatus.uploadedPublic => l10n.xcontestUploadStatusPublic,
  XContestFlightUploadStatus.failed => l10n.xcontestUploadStatusFailed,
  XContestFlightUploadStatus.alreadyUploaded =>
    l10n.xcontestUploadStatusAlreadyUploaded,
};

String _xcontestStageLabel(AppLocalizations l10n, XContestUploadStage stage) =>
    switch (stage) {
      XContestUploadStage.preparing => l10n.xcontestUploadStagePreparing,
      XContestUploadStage.authorising => l10n.xcontestUploadStageAuthorising,
      XContestUploadStage.uploading => l10n.xcontestUploadStageUploading,
      XContestUploadStage.claiming => l10n.xcontestUploadStageClaiming,
    };

IconData _xcontestStatusIcon(XContestFlightUploadStatus status) =>
    switch (status) {
      XContestFlightUploadStatus.notUploaded => Icons.cloud_upload_outlined,
      XContestFlightUploadStatus.uploading => Icons.sync,
      XContestFlightUploadStatus.uploadedPrivate => Icons.cloud_done_outlined,
      XContestFlightUploadStatus.uploadedPublic => Icons.public,
      XContestFlightUploadStatus.failed => Icons.error_outline,
      XContestFlightUploadStatus.alreadyUploaded => Icons.cloud_done_outlined,
    };

Color _xcontestStatusColor(
  _FlightPalette palette,
  XContestFlightUploadStatus status,
) => switch (status) {
  XContestFlightUploadStatus.notUploaded => palette.textMuted,
  XContestFlightUploadStatus.failed => palette.error,
  _ => palette.accent,
};
