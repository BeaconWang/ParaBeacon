import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../audio/vario_audio_service.dart';
import '../data/flight_data.dart';
import '../data/flight_details_settings.dart';
import '../data/flight_recorder.dart';
import '../data/map_source.dart';
import '../data/track_3d_settings.dart';
import '../l10n/app_localizations.dart';
import 'replay_gaps.dart';
import 'track_3d_map.dart';
import 'track_3d_painter.dart';

/// Camera limits shared by the gesture input and the on-canvas HUD controls.
const double _kMinPitch = 0.15;
const double _kMaxPitch = 1.45;
const double _kMinZoom = 0.25;
const double _kMaxZoom = 8.0;

/// Opacity of the floating camera controls while they are shown.
const double _kHudOpacity = 0.5;

/// How long the camera controls stay visible after the last interaction.
const Duration _kHudIdleTimeout = Duration(seconds: 3);

/// Opens a 3D replay of a completed [track] as a full-screen sheet.
///
/// The track is rendered as a projected 3D polyline (X/Y ground plane, Z =
/// altitude) that the user can orbit (single-finger drag), pan (two-finger or
/// secondary/middle mouse drag), and zoom (pinch or mouse wheel). Floating
/// controls over the canvas offer the same camera moves on screen: a vertical
/// tilt slider on the left, a vertical zoom slider on the right, a pan pad and
/// a left/right spin slider along the bottom. Those controls sit at half
/// opacity and fade out after three seconds of inactivity. A header toggle can
/// keep the current playback position centred while the view moves; panning by
/// hand clears that option again. A playback cursor animates along the track
/// with optional vario-audio sync, mirroring [showFlightReplaySheet].
///
/// Only flights that still carry per-sample data can be replayed; the caller
/// should gate the entry point on [FlightTrack.hasSamples].
Future<void> showTrack3DSheet(BuildContext context, FlightTrack track) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(),
    constraints: const BoxConstraints.expand(),
    builder: (context) => _Track3DSheet(track: track),
  );
}

class _Track3DSheet extends StatefulWidget {
  const _Track3DSheet({required this.track});

  final FlightTrack track;

  @override
  State<_Track3DSheet> createState() => _Track3DSheetState();
}

class _Track3DSheetState extends State<_Track3DSheet>
    with SingleTickerProviderStateMixin {
  late final List<FlightSample> _samples;
  late final List<double> _sampleOffsetsMs;
  late final Track3DGeometryCache _geometryCache;

  /// Mirrors the flight details' "use GPS altitude" option so the vertical axis
  /// and readouts match the statistics shown for the same flight.
  late final bool _useGpsAltitude;
  late final Ticker _ticker;
  Track3DGroundMap? _groundMap;
  int _groundMapLoadGeneration = 0;
  String? _loadingGroundMapSourceId;
  int? _loadingGroundMapZoomOffset;

  /// Missing-data periods (e.g. ground time between merged flights).
  late final List<ReplayGap> _gaps;
  late final Set<int> _gapAfterIndices;

  // Camera orientation.
  double _yaw = -0.6; // radians, around the vertical (Z) axis
  double _pitch = 0.9; // radians, tilt toward the horizon
  double _zScale = 1.0; // vertical exaggeration
  double _zoom = 1.0; // uniform scene zoom
  Offset _panOffset = Offset.zero;

  // Floating camera controls: shown on any interaction, hidden when idle.
  bool _hudVisible = true;
  Timer? _hudIdleTimer;
  final Set<int> _activePointers = <int>{};

  /// When enabled the pan offset is derived from the playback cursor so the
  /// current position stays at the centre of the canvas. Any manual pan turns
  /// it off again.
  bool _followCursor = false;

  /// Size of the 3D canvas, captured on layout; needed to centre the cursor.
  Size _canvasSize = Size.zero;

  // Playback.
  double _cursorMs = 0.0;
  late final double _spanMs;
  Duration? _lastTick;
  bool _playing = false;
  double _speed = 1.0;
  bool _audioSync = false;

  @override
  void initState() {
    super.initState();
    _samples = List<FlightSample>.of(widget.track.samples);
    final first = _samples.isNotEmpty ? _samples.first.time : DateTime.now();
    _sampleOffsetsMs = [
      for (final sample in _samples)
        sample.time.difference(first).inMilliseconds.toDouble(),
    ];
    _spanMs = math.max(
      1.0,
      _sampleOffsetsMs.isEmpty ? 0.0 : _sampleOffsetsMs.last,
    );
    _useGpsAltitude = FlightDetailsSettings.instance.forceGpsAltitude;
    _geometryCache = Track3DGeometryCache(
      _samples,
      useGpsAltitude: _useGpsAltitude,
    );
    _gaps = replayGapsFor(widget.track, _samples);
    _gapAfterIndices = {for (final gap in _gaps) gap.afterIndex};
    _ticker = createTicker(_onTick);
    _scheduleHudIdleHide();
    Track3DSettings.instance.addListener(_onTrack3DSettingsChanged);
    final mapSourceId = Track3DSettings.instance.mapSourceId;
    if (mapSourceId != 'none') {
      unawaited(_loadGroundMap(mapSourceId));
    }
  }

  @override
  void dispose() {
    _hudIdleTimer?.cancel();
    Track3DSettings.instance.removeListener(_onTrack3DSettingsChanged);
    _groundMap?.dispose();
    _stopAudio();
    _ticker.dispose();
    super.dispose();
  }

  void _onTrack3DSettingsChanged() {
    if (!mounted) return;
    final sourceId = Track3DSettings.instance.mapSourceId;
    if (sourceId == 'none') {
      _groundMap?.dispose();
      _groundMap = null;
      _groundMapLoadGeneration++;
      _loadingGroundMapSourceId = null;
      _loadingGroundMapZoomOffset = null;
      setState(() {});
      return;
    }
    final zoomOffset = Track3DGroundMap.zoomOffsetFor(_zoom);
    if ((_groundMap?.source.id == sourceId &&
            _groundMap?.zoomLevelOffset == zoomOffset) ||
        (_loadingGroundMapSourceId == sourceId &&
            _loadingGroundMapZoomOffset == zoomOffset)) {
      setState(() {});
      return;
    }
    if (_groundMap?.source.id != sourceId) {
      _groundMap?.dispose();
      _groundMap = null;
    }
    setState(() {});
    unawaited(_loadGroundMap(sourceId));
  }

  Future<void> _loadGroundMap(String sourceId) async {
    final zoomOffset = Track3DGroundMap.zoomOffsetFor(_zoom);
    if (sourceId == 'none' ||
        Track3DSettings.instance.mapSourceId != sourceId ||
        (_loadingGroundMapSourceId == sourceId &&
            _loadingGroundMapZoomOffset == zoomOffset) ||
        (_groundMap?.source.id == sourceId &&
            _groundMap?.zoomLevelOffset == zoomOffset)) {
      return;
    }
    final generation = ++_groundMapLoadGeneration;
    _loadingGroundMapSourceId = sourceId;
    _loadingGroundMapZoomOffset = zoomOffset;
    Track3DGroundMap? loadedMap;
    try {
      loadedMap = await Track3DGroundMap.load(
        _samples,
        MapSourceCatalog.byId(sourceId),
        zoomLevelOffset: zoomOffset,
      );
    } catch (_) {
      // The replay remains usable when map tiles are unavailable.
    }
    if (!mounted ||
        generation != _groundMapLoadGeneration ||
        Track3DSettings.instance.mapSourceId != sourceId ||
        Track3DGroundMap.zoomOffsetFor(_zoom) != zoomOffset) {
      loadedMap?.dispose();
      return;
    }
    final previousMap = _groundMap;
    setState(() {
      if (loadedMap != null) _groundMap = loadedMap;
      _loadingGroundMapSourceId = null;
      _loadingGroundMapZoomOffset = null;
    });
    if (loadedMap != null && previousMap != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        previousMap.dispose();
      });
    }
  }

  void _setSceneZoom(double zoom) {
    if (!zoom.isFinite || zoom <= 0) return;
    final clamped = zoom.clamp(_kMinZoom, _kMaxZoom);
    if (_zoom == clamped) return;
    setState(() {
      _zoom = clamped;
      _applyFollowPan(_cursorMs);
    });
    _ensureGroundMapResolution();
  }

  void _setPitch(double pitch) {
    final clamped = pitch.clamp(_kMinPitch, _kMaxPitch);
    if (_pitch == clamped) return;
    setState(() {
      _pitch = clamped;
      _applyFollowPan(_cursorMs);
    });
  }

  void _setYaw(double yaw) {
    if (_yaw == yaw) return;
    setState(() {
      _yaw = yaw;
      _applyFollowPan(_cursorMs);
    });
  }

  void _panScene(double dx, double dy) {
    if (dx == 0 && dy == 0) return;
    setState(() {
      _panOffset += Offset(dx, dy);
      // Panning by hand takes over from the automatic centring.
      _followCursor = false;
    });
  }

  void _orbitScene(double dx, double dy) {
    if (dx == 0 && dy == 0) return;
    setState(() {
      _yaw = _wrapRadians(_yaw + dx * 0.01);
      _pitch = (_pitch + dy * 0.01).clamp(_kMinPitch, _kMaxPitch);
      _applyFollowPan(_cursorMs);
    });
  }

  // ── Cursor following ─────────────────────────────────────────────────────

  void _toggleFollowCursor() {
    setState(() {
      _followCursor = !_followCursor;
      if (_followCursor) {
        _panOffset = _followPanFor(_cursorMs) ?? _panOffset;
      }
    });
  }

  /// Pan offset that puts the sample at [ms] at the centre of the canvas.
  Offset? _followPanFor(double ms) {
    if (_canvasSize.isEmpty) return null;
    final offset = _geometryCache.offsetFromCenter(
      yaw: _yaw,
      pitch: _pitch,
      zScale: _zScale,
      zoom: _zoom,
      panOffset: _panOffset,
      size: _canvasSize,
      index: _indexAt(ms),
    );
    return offset == null ? null : -offset;
  }

  /// Re-centres the current position when the option is checked.
  void _applyFollowPan(double ms) {
    if (!_followCursor) return;
    final pan = _followPanFor(ms);
    if (pan != null) _panOffset = pan;
  }

  void _scheduleFollowRecentre() {
    if (!_followCursor) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_followCursor) return;
      setState(() => _applyFollowPan(_cursorMs));
    });
  }

  /// Keeps a horizontal angle in `[-π, π]` so the spin slider stays in range.
  static double _wrapRadians(double radians) {
    const twoPi = 2 * math.pi;
    var wrapped = radians % twoPi;
    if (wrapped > math.pi) wrapped -= twoPi;
    if (wrapped < -math.pi) wrapped += twoPi;
    return wrapped;
  }

  // ── Floating camera controls ─────────────────────────────────────────────

  /// Shows the camera controls and restarts the idle countdown.
  void _showHud() {
    _hudIdleTimer?.cancel();
    if (!_hudVisible) setState(() => _hudVisible = true);
    _scheduleHudIdleHide();
  }

  void _scheduleHudIdleHide() {
    _hudIdleTimer?.cancel();
    _hudIdleTimer = Timer(_kHudIdleTimeout, _hideHudIfIdle);
  }

  void _hideHudIfIdle() {
    if (!mounted) return;
    // A finger/mouse button still held down counts as ongoing interaction.
    if (_activePointers.isNotEmpty) {
      _scheduleHudIdleHide();
      return;
    }
    if (_hudVisible) setState(() => _hudVisible = false);
  }

  void _onHudPointerDown(PointerDownEvent event) {
    _activePointers.add(event.pointer);
    _showHud();
  }

  void _onHudPointerUp(PointerEvent event) {
    if (!_activePointers.remove(event.pointer)) return;
    if (_activePointers.isEmpty) _scheduleHudIdleHide();
  }

  void _ensureGroundMapResolution() {
    final sourceId = Track3DSettings.instance.mapSourceId;
    if (sourceId == 'none') return;
    final zoomOffset = Track3DGroundMap.zoomOffsetFor(_zoom);
    if ((_groundMap?.source.id == sourceId &&
            _groundMap?.zoomLevelOffset == zoomOffset) ||
        (_loadingGroundMapSourceId == sourceId &&
            _loadingGroundMapZoomOffset == zoomOffset)) {
      return;
    }
    unawaited(_loadGroundMap(sourceId));
  }

  void _resetView() {
    setState(() {
      _yaw = -0.6;
      _pitch = 0.9;
      _zScale = 1.0;
      _zoom = 1.0;
      _panOffset = Offset.zero;
      _applyFollowPan(_cursorMs);
    });
    _ensureGroundMapResolution();
  }

  // ── Playback ─────────────────────────────────────────────────────────────

  void _onTick(Duration elapsed) {
    final last = _lastTick;
    _lastTick = elapsed;
    if (last == null) return;
    final dtMs = (elapsed - last).inMicroseconds / 1000.0;
    if (dtMs <= 0) return;
    final next = _cursorMs + dtMs * replaySpeedAt(_gaps, _cursorMs, _speed);
    if (next >= _spanMs) {
      _setCursor(_spanMs);
      _pause();
      return;
    }
    _setCursor(next);
  }

  void _play() {
    if (_playing || _samples.length < 2) return;
    if (_cursorMs >= _spanMs) _cursorMs = 0.0;
    setState(() => _playing = true);
    _lastTick = null;
    _ticker.start();
    if (_audioSync) _startAudio();
  }

  void _pause() {
    if (!_playing) return;
    setState(() => _playing = false);
    _ticker.stop();
    _lastTick = null;
    _stopAudio();
  }

  void _togglePlay() => _playing ? _pause() : _play();

  void _cycleSpeed() {
    const steps = [1.0, 2.0, 4.0, 8.0, 16.0];
    final i = steps.indexOf(_speed);
    setState(() => _speed = steps[(i + 1) % steps.length]);
  }

  void _toggleAudioSync() {
    setState(() => _audioSync = !_audioSync);
    if (_audioSync && _playing) {
      _startAudio();
    } else {
      _stopAudio();
    }
  }

  void _setCursor(double ms) {
    final next = ms.clamp(0.0, _spanMs);
    setState(() {
      _cursorMs = next;
      _applyFollowPan(next);
    });
    if (_audioSync && _playing) {
      VarioAudioService.instance.setPreviewSpeed(
        replayGapAt(_gaps, _cursorMs) != null
            ? 0.0
            : _currentSample().data.verticalSpeed,
      );
    }
  }

  void _startAudio() => VarioAudioService.instance.beginPreview(
    _currentSample().data.verticalSpeed,
  );
  void _stopAudio() => VarioAudioService.instance.endPreview();

  FlightSample _currentSample() {
    if (_samples.isEmpty) {
      return FlightSample(time: DateTime.now(), data: FlightData.empty);
    }
    return _samples[_currentIndex()];
  }

  int _currentIndex() => _indexAt(_cursorMs);

  int _indexAt(double ms) {
    if (_samples.isEmpty) return 0;
    var low = 0;
    var high = _sampleOffsetsMs.length;
    while (low < high) {
      final mid = low + ((high - low) >> 1);
      if (_sampleOffsetsMs[mid] <= ms) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return (low - 1).clamp(0, _samples.length - 1).toInt();
  }

  String _mapSourceLabel(AppLocalizations l10n, String id) => switch (id) {
    'none' => l10n.settingMapSourceNone,
    'osm' => l10n.settingMapSourceOsm,
    'osmfr' => l10n.settingMapSourceOsmFr,
    'carto-dark' => l10n.settingMapSourceCartoDark,
    'carto-voyager' => l10n.settingMapSourceCartoVoyager,
    'google' => l10n.settingMapSourceGoogle,
    'google-sat' => l10n.settingMapSourceGoogleSat,
    'amap' => l10n.settingMapSourceAmap,
    'amap-sat' => l10n.settingMapSourceAmapSat,
    'opentopomap' => l10n.settingMapSourceOpenTopoMap,
    'esri-world-imagery' => l10n.settingMapSourceEsriImagery,
    _ => id,
  };

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final canReplay = _samples.length >= 2;
    final cur = _currentSample();
    final activeGap = replayGapAt(_gaps, _cursorMs);

    // Any pointer activity in the sheet brings the camera controls back.
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onHudPointerDown,
      onPointerUp: _onHudPointerUp,
      onPointerCancel: _onHudPointerUp,
      onPointerMove: (_) => _showHud(),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                children: [
                  Icon(Icons.threed_rotation, color: theme.colorScheme.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.replay3dTitle,
                      style: theme.textTheme.titleLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    key: const ValueKey<String>('track3d-follow-toggle'),
                    icon: const Icon(Icons.location_searching),
                    selectedIcon: const Icon(Icons.my_location),
                    isSelected: _followCursor,
                    color: _followCursor ? theme.colorScheme.primary : null,
                    tooltip: l10n.replay3dFollowCursor,
                    onPressed: _toggleFollowCursor,
                  ),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.map_outlined),
                    tooltip: l10n.replay3dMapSource,
                    initialValue: Track3DSettings.instance.mapSourceId,
                    onSelected: Track3DSettings.instance.setMapSourceId,
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'none',
                        child: Text(l10n.settingMapSourceNone),
                      ),
                      for (final source in MapSourceCatalog.secureRasterSources)
                        PopupMenuItem(
                          value: source.id,
                          child: Text(_mapSourceLabel(l10n, source.id)),
                        ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.center_focus_strong),
                    tooltip: l10n.replay3dResetView,
                    onPressed: _resetView,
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
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final canvasSize = constraints.biggest;
                  if (canvasSize != _canvasSize) {
                    _canvasSize = canvasSize;
                    // Re-centre once the new canvas size has been laid out.
                    _scheduleFollowRecentre();
                  }
                  return Stack(
                    children: [
                      Positioned.fill(
                        child: _GestureCanvas(
                          yaw: _yaw,
                          pitch: _pitch,
                          zScale: _zScale,
                          zoom: _zoom,
                          panOffset: _panOffset,
                          groundMap: _groundMap,
                          samples: _samples,
                          cursorIndex: _currentIndex(),
                          geometryCache: _geometryCache,
                          gapAfterIndices: _gapAfterIndices,
                          cursorInGap: activeGap != null,
                          onOrbit: _orbitScene,
                          onZoom: (factor) => _setSceneZoom(_zoom * factor),
                          onPan: _panScene,
                        ),
                      ),
                      _buildCameraHud(theme),
                      if (activeGap != null)
                        Positioned(
                          top: 8,
                          left: 0,
                          right: 0,
                          child: IgnorePointer(
                            child: Center(
                              child: ReplayGapBanner(gap: activeGap),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            const Divider(height: 1),
            _readout(theme, cur, inGap: activeGap != null),
            _controls(theme, canReplay),
          ],
        ),
      ),
    );
  }

  // ── Floating camera controls ─────────────────────────────────────────────

  /// Camera controls floating over the 3D canvas: tilt up/down on the left,
  /// zoom on the right, a pan pad above the spin slider and left/right spin
  /// along the bottom.
  ///
  /// The HUD is painted at [_kHudOpacity] and hides itself once the sheet has
  /// been idle for [_kHudIdleTimeout]; any pointer activity brings it back.
  Widget _buildCameraHud(ThemeData theme) {
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: !_hudVisible,
        child: AnimatedOpacity(
          key: const ValueKey<String>('track3d-camera-hud'),
          opacity: _hudVisible ? _kHudOpacity : 0.0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          child: Stack(
            children: [
              // Tilt the view up / down.
              Positioned(
                left: 8,
                top: 12,
                bottom: 12,
                child: _hudVerticalSlider(
                  theme,
                  key: const ValueKey<String>('track3d-pitch-slider'),
                  icon: Icons.unfold_more,
                  value: _pitch,
                  min: _kMinPitch,
                  max: _kMaxPitch,
                  onChanged: _setPitch,
                ),
              ),
              // Zoom the whole scene in / out.
              Positioned(
                right: 8,
                top: 12,
                bottom: 12,
                child: _hudVerticalSlider(
                  theme,
                  key: const ValueKey<String>('track3d-zoom-slider'),
                  icon: Icons.zoom_in,
                  value: _zoom,
                  min: _kMinZoom,
                  max: _kMaxZoom,
                  onChanged: _setSceneZoom,
                ),
              ),
              // Pan the scene up / down / left / right.
              Positioned(
                left: 0,
                right: 0,
                bottom: 58,
                child: Center(
                  child: _PanPad(
                    key: const ValueKey<String>('track3d-pan-pad'),
                    background: theme.colorScheme.surfaceContainerHighest
                        .withAlpha(210),
                    foreground: theme.colorScheme.onSurfaceVariant,
                    accent: theme.colorScheme.primary,
                    onPan: (dx, dy) => _panScene(dx * 1.6, dy * 1.6),
                  ),
                ),
              ),
              // Spin the view left / right.
              Positioned(
                left: 52,
                right: 52,
                bottom: 6,
                child: _hudSpinSlider(theme),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hudSurface(ThemeData theme, Widget child) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withAlpha(210),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withAlpha(140),
        ),
      ),
      child: child,
    );
  }

  Widget _hudVerticalSlider(
    ThemeData theme, {
    Key? key,
    required IconData icon,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    return _hudSurface(
      theme,
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
        child: Column(
          children: [
            Icon(icon, size: 18, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: 2),
            // Expanded keeps the fader inside the canvas on short screens.
            Expanded(
              child: RotatedBox(
                quarterTurns: 3,
                child: SizedBox(
                  height: 40,
                  child: _hudSlider(
                    theme,
                    key: key,
                    value: value,
                    min: min,
                    max: max,
                    onChanged: onChanged,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _hudSpinSlider(ThemeData theme) {
    final iconColor = theme.colorScheme.onSurfaceVariant;
    return _hudSurface(
      theme,
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            Icon(Icons.rotate_left, size: 18, color: iconColor),
            Expanded(
              child: SizedBox(
                height: 40,
                child: _hudSlider(
                  theme,
                  key: const ValueKey<String>('track3d-spin-slider'),
                  value: _yaw,
                  min: -math.pi,
                  max: math.pi,
                  onChanged: _setYaw,
                ),
              ),
            ),
            Icon(Icons.rotate_right, size: 18, color: iconColor),
          ],
        ),
      ),
    );
  }

  Widget _hudSlider(
    ThemeData theme, {
    Key? key,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 2,
        activeTrackColor: theme.colorScheme.primary,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
      ),
      child: Slider(
        key: key,
        value: value.clamp(min, max),
        min: min,
        max: max,
        onChanged: onChanged,
      ),
    );
  }

  Widget _readout(ThemeData theme, FlightSample s, {bool inGap = false}) {
    final l10n = AppLocalizations.of(context);
    final d = s.data;
    final v = d.verticalSpeed;
    final noData = l10n.replayDataGapNoData;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _stat(
            theme,
            l10n.replay3dStatAlt,
            inGap
                ? noData
                : '${d.altitudeFor(useGpsAltitude: _useGpsAltitude).round()} m',
          ),
          _stat(
            theme,
            l10n.replay3dStatSpd,
            inGap ? noData : '${d.groundSpeed.toStringAsFixed(0)} km/h',
          ),
          _stat(
            theme,
            l10n.replay3dStatVario,
            inGap ? noData : '${v >= 0 ? '+' : ''}${v.toStringAsFixed(1)} m/s',
          ),
        ],
      ),
    );
  }

  Widget _stat(ThemeData theme, String label, String value) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Text(value, style: theme.textTheme.titleMedium),
      ],
    );
  }

  Widget _controls(ThemeData theme, bool canReplay) {
    final l10n = AppLocalizations.of(context);
    final elapsed = Duration(milliseconds: _cursorMs.round());
    final total = Duration(milliseconds: _spanMs.round());
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text(_fmt(elapsed), style: theme.textTheme.labelMedium),
              Expanded(
                child: replayGapSlider(
                  context: context,
                  gaps: _gaps,
                  spanMs: _spanMs,
                  slider: Slider(
                    key: const ValueKey<String>('replay-timeline-slider'),
                    value: _spanMs <= 0 ? 0 : _cursorMs.clamp(0.0, _spanMs),
                    max: _spanMs,
                    // Scrubbing keeps the current play/pause state.
                    onChanged: canReplay ? _setCursor : null,
                  ),
                ),
              ),
              Text(_fmt(total), style: theme.textTheme.labelMedium),
            ],
          ),
          ReplayGapSummary(gaps: _gaps),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                icon: const Icon(Icons.replay),
                tooltip: l10n.replayRestart,
                onPressed: canReplay
                    ? () {
                        _pause();
                        _setCursor(0);
                      }
                    : null,
              ),
              IconButton.filled(
                iconSize: 32,
                icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                tooltip: _playing ? l10n.replayPause : l10n.replayPlay,
                onPressed: canReplay ? _togglePlay : null,
              ),
              TextButton(
                onPressed: canReplay ? _cycleSpeed : null,
                child: Text(
                  '${_speed.toStringAsFixed(_speed % 1 == 0 ? 0 : 1)}×',
                ),
              ),
              IconButton(
                icon: Icon(_audioSync ? Icons.volume_up : Icons.volume_off),
                tooltip: _audioSync
                    ? l10n.replayVarioSoundOn
                    : l10n.replayVarioSoundOff,
                color: _audioSync ? theme.colorScheme.primary : null,
                onPressed: canReplay ? _toggleAudioSync : null,
              ),
            ],
          ),
          if (!canReplay)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'This flight has no recorded track points to replay.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }

  static String _fmt(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final h = d.inHours;
    final m = d.inMinutes % 60;
    final s = d.inSeconds % 60;
    return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  }
}

/// Handles orbit (single-finger drag) and whole-scene zoom (pinch or mouse
/// wheel) over the 3D [Track3DPainter].
class _GestureCanvas extends StatefulWidget {
  const _GestureCanvas({
    required this.yaw,
    required this.pitch,
    required this.zScale,
    required this.zoom,
    required this.panOffset,
    required this.groundMap,
    required this.samples,
    required this.cursorIndex,
    required this.geometryCache,
    required this.gapAfterIndices,
    required this.cursorInGap,
    required this.onOrbit,
    required this.onZoom,
    required this.onPan,
  });

  final double yaw;
  final double pitch;
  final double zScale;
  final double zoom;
  final Offset panOffset;
  final Track3DGroundMap? groundMap;
  final List<FlightSample> samples;
  final int cursorIndex;
  final Track3DGeometryCache geometryCache;
  final Set<int> gapAfterIndices;
  final bool cursorInGap;
  final void Function(double dx, double dy) onOrbit;
  final void Function(double factor) onZoom;
  final void Function(double dx, double dy) onPan;

  @override
  State<_GestureCanvas> createState() => _GestureCanvasState();
}

class _GestureCanvasState extends State<_GestureCanvas> {
  double _lastScale = 1.0;
  int? _panPointer;
  Offset? _lastPanPosition;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Listener(
      onPointerDown: (event) {
        final panButtons = kSecondaryMouseButton | kMiddleMouseButton;
        if ((event.buttons & panButtons) != 0) {
          _panPointer = event.pointer;
          _lastPanPosition = event.position;
        }
      },
      onPointerMove: (event) {
        if (_panPointer != event.pointer) return;
        final panButtons = kSecondaryMouseButton | kMiddleMouseButton;
        if ((event.buttons & panButtons) == 0) {
          _panPointer = null;
          _lastPanPosition = null;
          return;
        }
        final previous = _lastPanPosition;
        _lastPanPosition = event.position;
        if (previous != null) {
          final delta = event.position - previous;
          widget.onPan(delta.dx, delta.dy);
        }
      },
      onPointerUp: (event) {
        if (_panPointer == event.pointer) {
          _panPointer = null;
          _lastPanPosition = null;
        }
      },
      onPointerCancel: (event) {
        if (_panPointer == event.pointer) {
          _panPointer = null;
          _lastPanPosition = null;
        }
      },
      onPointerSignal: (event) {
        if (event is PointerScrollEvent) {
          widget.onZoom(math.exp(-event.scrollDelta.dy * 0.0015));
        }
      },
      child: GestureDetector(
        onScaleStart: (_) => _lastScale = 1.0,
        onScaleUpdate: (d) {
          if (d.pointerCount >= 2) {
            final factor = d.scale / (_lastScale == 0 ? 1 : _lastScale);
            _lastScale = d.scale;
            widget.onZoom(factor);
            widget.onPan(d.focalPointDelta.dx, d.focalPointDelta.dy);
          } else {
            widget.onOrbit(d.focalPointDelta.dx, d.focalPointDelta.dy);
          }
        },
        child: CustomPaint(
          painter: Track3DPainter(
            samples: widget.samples,
            yaw: widget.yaw,
            pitch: widget.pitch,
            zScale: widget.zScale,
            zoom: widget.zoom,
            panOffset: widget.panOffset,
            groundMap: widget.groundMap,
            cursorIndex: widget.cursorIndex,
            geometryCache: widget.geometryCache,
            gapAfterIndices: widget.gapAfterIndices,
            cursorInGap: widget.cursorInGap,
            gapColor: replayGapColor,
            gridColor: theme.colorScheme.onSurface.withAlpha(64),
            background: theme.colorScheme.surface,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

/// A round pad that translates the 3D scene: dragging inside it pans the view
/// in the drag direction (up / down / left / right), and the knob follows the
/// finger within the pad to show the current displacement.
class _PanPad extends StatefulWidget {
  const _PanPad({
    super.key,
    required this.background,
    required this.foreground,
    required this.accent,
    required this.onPan,
  });

  final Color background;
  final Color foreground;
  final Color accent;
  final void Function(double dx, double dy) onPan;

  @override
  State<_PanPad> createState() => _PanPadState();
}

class _PanPadState extends State<_PanPad> {
  static const double _diameter = 88;
  static const double _knobRadius = 13;
  static const double _maxTravel = _diameter / 2 - _knobRadius - 12;

  Offset _knob = Offset.zero;

  void _onPanUpdate(DragUpdateDetails details) {
    final delta = details.delta;
    final next = _knob + delta;
    final distance = next.distance;
    setState(() {
      _knob = distance > _maxTravel ? next * (_maxTravel / distance) : next;
    });
    widget.onPan(delta.dx, delta.dy);
  }

  void _release() {
    if (_knob == Offset.zero) return;
    setState(() => _knob = Offset.zero);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanStart: (_) => _release(),
      onPanUpdate: _onPanUpdate,
      onPanEnd: (_) => _release(),
      onPanCancel: _release,
      child: SizedBox(
        width: _diameter,
        height: _diameter,
        child: Stack(
          alignment: Alignment.center,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.background,
                border: Border.all(color: widget.foreground.withAlpha(120)),
              ),
              child: const SizedBox.expand(),
            ),
            for (final entry in const [
              (Alignment.topCenter, Icons.keyboard_arrow_up),
              (Alignment.bottomCenter, Icons.keyboard_arrow_down),
              (Alignment.centerLeft, Icons.keyboard_arrow_left),
              (Alignment.centerRight, Icons.keyboard_arrow_right),
            ])
              Align(
                alignment: entry.$1,
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Icon(entry.$2, size: 16, color: widget.foreground),
                ),
              ),
            Transform.translate(
              offset: _knob,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.accent.withAlpha(190),
                ),
                child: const SizedBox(
                  width: _knobRadius * 2,
                  height: _knobRadius * 2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
