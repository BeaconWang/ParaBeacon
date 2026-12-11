import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../data/flight_recorder.dart';
import '../data/map_source.dart' show MapSourceCatalog;
import '../data/track_3d_settings.dart';
import '../l10n/app_localizations.dart';
import 'replay_gaps.dart';
import 'track_3d_map.dart';
import 'track_3d_painter.dart';

/// Opacity of the floating camera controls over the 3D canvas.
const double _kHudOpacity = 0.5;

/// How long the camera controls stay visible after the last interaction.
const Duration _kHudIdleTimeout = Duration(seconds: 3);

/// Camera limits shared by the gesture input and the on-canvas HUD controls.
const double _kMinPitch = 0.15;
const double _kMaxPitch = 1.45;
const double _kMinZoom = 0.25;
const double _kMaxZoom = 8.0;

/// An embeddable 3D replay canvas: the track is rendered as a projected 3D
/// polyline (X/Y ground plane, Z = altitude) that the user can orbit, pan and
/// zoom, with optional ground-map tiles behind it.
///
/// This is the 3D half of the dual-view replay (see
/// `showFlightReplaySheet`). It is driven from the outside — the caller owns
/// the playback cursor ([cursorIndex]) so this view and the 2D map always show
/// the same instant of the flight.
///
/// The floating camera controls mirror the standalone 3D replay: a vertical
/// tilt slider on the left, a vertical zoom slider on the right, a pan pad and
/// a left/right spin slider along the bottom. They sit at [_kHudOpacity] so
/// they do not hide the track underneath.
class ReplayTrack3DView extends StatefulWidget {
  const ReplayTrack3DView({
    super.key,
    required this.samples,
    required this.cursorIndex,
    required this.cursorInGap,
    required this.gapAfterIndices,
    required this.followCursor,
    required this.onToggleFollow,
    this.useGpsAltitude = false,
    this.showCameraControls = true,
  });

  final List<FlightSample> samples;

  /// Read the vertical axis from the GPS fix instead of the recorded altitude
  /// (the flight details' "use GPS altitude" option).
  final bool useGpsAltitude;
  final int cursorIndex;
  final bool cursorInGap;
  final Set<int> gapAfterIndices;

  /// When enabled the scene pans so the playback cursor stays centred; any
  /// manual pan is kept relative to that.
  final bool followCursor;
  final VoidCallback onToggleFollow;

  /// Set to false in very tight layouts where the sliders would cover the
  /// track (the gesture input still works).
  final bool showCameraControls;

  @override
  State<ReplayTrack3DView> createState() => _ReplayTrack3DViewState();
}

class _ReplayTrack3DViewState extends State<ReplayTrack3DView> {
  late Track3DGeometryCache _geometryCache;

  // Camera orientation.
  double _yaw = -0.6; // radians, around the vertical (Z) axis
  double _pitch = 0.9; // radians, tilt toward the horizon
  double _zScale = 1.0; // vertical exaggeration
  double _zoom = 1.0; // uniform scene zoom
  Offset _panOffset = Offset.zero;

  /// Size of the 3D canvas, captured on layout; needed to centre the cursor.
  Size _canvasSize = Size.zero;

  Track3DGroundMap? _groundMap;
  int _groundMapLoadGeneration = 0;
  String? _loadingGroundMapSourceId;
  int? _loadingGroundMapZoomOffset;

  // Gesture bookkeeping for two-finger pan / secondary-button drag.
  double _lastScale = 1.0;
  int? _panPointer;
  Offset? _lastPanPosition;

  // Floating camera controls: shown on any interaction, hidden when idle.
  bool _hudVisible = true;
  Timer? _hudIdleTimer;
  final Set<int> _activePointers = <int>{};

  @override
  void initState() {
    super.initState();
    _geometryCache = Track3DGeometryCache(
      widget.samples,
      useGpsAltitude: widget.useGpsAltitude,
    );
    Track3DSettings.instance.addListener(_onSettingsChanged);
    final mapSourceId = Track3DSettings.instance.mapSourceId;
    if (mapSourceId != 'none') unawaited(_loadGroundMap(mapSourceId));
    _scheduleHudIdleHide();
  }

  @override
  void didUpdateWidget(covariant ReplayTrack3DView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.samples, widget.samples) ||
        oldWidget.useGpsAltitude != widget.useGpsAltitude) {
      _geometryCache = Track3DGeometryCache(
        widget.samples,
        useGpsAltitude: widget.useGpsAltitude,
      );
    }
    // didUpdateWidget is followed by a build, so mutate the pan directly here
    // instead of scheduling another frame with setState.
    if (widget.followCursor &&
        (!oldWidget.followCursor ||
            oldWidget.cursorIndex != widget.cursorIndex)) {
      final offset = _followOffset();
      if (offset != null) _panOffset = -offset;
    }
  }

  @override
  void dispose() {
    _hudIdleTimer?.cancel();
    Track3DSettings.instance.removeListener(_onSettingsChanged);
    _groundMap?.dispose();
    super.dispose();
  }

  // ── Floating camera controls (idle hide) ─────────────────────────────────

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

  // ── Ground map ───────────────────────────────────────────────────────────

  void _onSettingsChanged() {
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
        widget.samples,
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

  // ── Camera ───────────────────────────────────────────────────────────────

  /// Pan offset that puts the current cursor sample at the canvas centre.
  Offset? _followOffset() {
    if (_canvasSize.isEmpty) return null;
    return _geometryCache.offsetFromCenter(
      yaw: _yaw,
      pitch: _pitch,
      zScale: _zScale,
      zoom: _zoom,
      panOffset: _panOffset,
      size: _canvasSize,
      index: widget.cursorIndex,
    );
  }

  void _recentreOnCursor() {
    if (!widget.followCursor) return;
    final offset = _followOffset();
    if (offset != null) _panOffset = -offset;
  }

  void _setZoom(double zoom) {
    if (!zoom.isFinite || zoom <= 0) return;
    final clamped = zoom.clamp(_kMinZoom, _kMaxZoom);
    if (_zoom == clamped) return;
    setState(() {
      _zoom = clamped;
      _recentreOnCursor();
    });
    _ensureGroundMapResolution();
  }

  void _setPitch(double pitch) {
    final clamped = pitch.clamp(_kMinPitch, _kMaxPitch);
    if (_pitch == clamped) return;
    setState(() {
      _pitch = clamped;
      _recentreOnCursor();
    });
  }

  void _setYaw(double yaw) {
    if (_yaw == yaw) return;
    setState(() {
      _yaw = yaw;
      _recentreOnCursor();
    });
  }

  void _orbit(double dx, double dy) {
    if (dx == 0 && dy == 0) return;
    setState(() {
      _yaw = _wrapRadians(_yaw + dx * 0.01);
      _pitch = (_pitch + dy * 0.01).clamp(_kMinPitch, _kMaxPitch);
      _recentreOnCursor();
    });
  }

  void _pan(double dx, double dy) {
    if (dx == 0 && dy == 0) return;
    setState(() => _panOffset += Offset(dx, dy));
  }

  void _resetView() {
    setState(() {
      _yaw = -0.6;
      _pitch = 0.9;
      _zScale = 1.0;
      _zoom = 1.0;
      _panOffset = Offset.zero;
      _recentreOnCursor();
    });
    _ensureGroundMapResolution();
  }

  /// Keeps a horizontal angle in `[-π, π]` so the spin slider stays in range.
  static double _wrapRadians(double radians) {
    const twoPi = 2 * math.pi;
    var wrapped = radians % twoPi;
    if (wrapped > math.pi) wrapped -= twoPi;
    if (wrapped < -math.pi) wrapped += twoPi;
    return wrapped;
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    // Any pointer activity in the pane brings the camera controls back.
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onHudPointerDown,
      onPointerUp: _onHudPointerUp,
      onPointerCancel: _onHudPointerUp,
      onPointerMove: (_) => _showHud(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          // Drop the HUD when the pane is too small to hold it (the gestures
          // still work).
          final showHud =
              widget.showCameraControls &&
              size.width >= 120 &&
              size.height >= 120;
          if (size != _canvasSize) {
            _canvasSize = size;
            // Re-centre once the resized canvas has been laid out.
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted || !widget.followCursor) return;
              final offset = _followOffset();
              if (offset != null) setState(() => _panOffset = -offset);
            });
          }
          return Stack(
            children: [
              Positioned.fill(
                child: Listener(
                  onPointerDown: (event) {
                    const panButtons =
                        kSecondaryMouseButton | kMiddleMouseButton;
                    if ((event.buttons & panButtons) != 0) {
                      _panPointer = event.pointer;
                      _lastPanPosition = event.position;
                    }
                  },
                  onPointerMove: (event) {
                    if (_panPointer != event.pointer) return;
                    const panButtons =
                        kSecondaryMouseButton | kMiddleMouseButton;
                    if ((event.buttons & panButtons) == 0) {
                      _panPointer = null;
                      _lastPanPosition = null;
                      return;
                    }
                    final previous = _lastPanPosition;
                    _lastPanPosition = event.position;
                    if (previous != null) {
                      final delta = event.position - previous;
                      _pan(delta.dx, delta.dy);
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
                      _setZoom(
                        _zoom * math.exp(-event.scrollDelta.dy * 0.0015),
                      );
                    }
                  },
                  child: GestureDetector(
                    onScaleStart: (_) => _lastScale = 1.0,
                    onScaleUpdate: (details) {
                      if (details.pointerCount >= 2) {
                        final factor =
                            details.scale / (_lastScale == 0 ? 1 : _lastScale);
                        _lastScale = details.scale;
                        _setZoom(_zoom * factor);
                        _pan(
                          details.focalPointDelta.dx,
                          details.focalPointDelta.dy,
                        );
                      } else {
                        _orbit(
                          details.focalPointDelta.dx,
                          details.focalPointDelta.dy,
                        );
                      }
                    },
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: Track3DPainter(
                          samples: widget.samples,
                          yaw: _yaw,
                          pitch: _pitch,
                          zScale: _zScale,
                          zoom: _zoom,
                          panOffset: _panOffset,
                          groundMap: _groundMap,
                          cursorIndex: widget.cursorIndex,
                          geometryCache: _geometryCache,
                          gapAfterIndices: widget.gapAfterIndices,
                          cursorInGap: widget.cursorInGap,
                          gapColor: replayGapColor,
                          gridColor: theme.colorScheme.onSurface.withAlpha(64),
                          background: theme.colorScheme.surface,
                        ),
                        size: Size.infinite,
                      ),
                    ),
                  ),
                ),
              ),
              if (showHud)
                Positioned.fill(
                  // The HUD stays hit-testable while visible so the sliders,
                  // pad and spin control work in the embedded 3D view; once it
                  // has faded out it stops absorbing gestures.
                  child: IgnorePointer(
                    ignoring: !_hudVisible,
                    child: AnimatedOpacity(
                      key: const ValueKey<String>('replay3d-camera-hud'),
                      opacity: _hudVisible ? _kHudOpacity : 0.0,
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                      child: _cameraHud(theme, size),
                    ),
                  ),
                ),
              if (showHud)
                Positioned(
                  top: 4,
                  right: 4,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _cameraButton(
                        theme,
                        icon: widget.followCursor
                            ? Icons.my_location
                            : Icons.location_searching,
                        tooltip: l10n.replay3dFollowCursor,
                        active: widget.followCursor,
                        onPressed: widget.onToggleFollow,
                      ),
                      _cameraButton(
                        theme,
                        icon: Icons.center_focus_strong,
                        tooltip: l10n.replay3dResetView,
                        onPressed: _resetView,
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  /// Floating camera controls: tilt up/down on the left, zoom on the right, a
  /// pan pad above the spin slider and left/right spin along the bottom.
  ///
  /// Everything is sized from the pane so the controls still fit when the 3D
  /// view shares the screen with the 2D map.
  Widget _cameraHud(ThemeData theme, Size size) {
    final padSize = (math.min(size.width, size.height) * 0.34)
        .clamp(56.0, 88.0)
        .toDouble();
    return Stack(
      children: [
        Positioned(
          left: 6,
          top: 8,
          bottom: 8,
          child: _verticalSlider(
            theme,
            key: const ValueKey<String>('replay3d-pitch-slider'),
            icon: Icons.unfold_more,
            value: _pitch,
            min: _kMinPitch,
            max: _kMaxPitch,
            onChanged: _setPitch,
          ),
        ),
        Positioned(
          right: 6,
          top: 8,
          bottom: 8,
          child: _verticalSlider(
            theme,
            key: const ValueKey<String>('replay3d-zoom-slider'),
            icon: Icons.zoom_in,
            value: _zoom,
            min: _kMinZoom,
            max: _kMaxZoom,
            onChanged: _setZoom,
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: padSize * 0.4 + 6,
          child: Center(
            child: _PanPad(
              key: const ValueKey<String>('replay3d-pan-pad'),
              diameter: padSize,
              background: theme.colorScheme.surfaceContainerHighest.withAlpha(
                210,
              ),
              foreground: theme.colorScheme.onSurfaceVariant,
              accent: theme.colorScheme.primary,
              onPan: (dx, dy) => _pan(dx * 1.6, dy * 1.6),
            ),
          ),
        ),
        Positioned(left: 46, right: 46, bottom: 4, child: _spinSlider(theme)),
      ],
    );
  }

  Widget _spinSlider(ThemeData theme) {
    final iconColor = theme.colorScheme.onSurfaceVariant;
    return _hudSurface(
      theme,
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          children: [
            Icon(Icons.rotate_left, size: 16, color: iconColor),
            Expanded(
              child: SizedBox(
                height: 36,
                child: _hudSlider(
                  theme,
                  key: const ValueKey<String>('replay3d-spin-slider'),
                  value: _yaw,
                  min: -math.pi,
                  max: math.pi,
                  onChanged: _setYaw,
                ),
              ),
            ),
            Icon(Icons.rotate_right, size: 16, color: iconColor),
          ],
        ),
      ),
    );
  }

  Widget _verticalSlider(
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
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
        child: Column(
          children: [
            Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: 2),
            // Expanded keeps the fader inside the pane on short screens.
            Expanded(
              child: RotatedBox(
                quarterTurns: 3,
                child: SizedBox(
                  height: 36,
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

  Widget _hudSurface(ThemeData theme, Widget child) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withAlpha(210),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withAlpha(140),
        ),
      ),
      child: child,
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

  Widget _cameraButton(
    ThemeData theme, {
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    bool active = false,
  }) {
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        color: theme.colorScheme.surfaceContainerHighest.withAlpha(210),
        shape: const CircleBorder(),
        child: IconButton(
          tooltip: tooltip,
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints.tightFor(width: 32, height: 32),
          padding: EdgeInsets.zero,
          iconSize: 18,
          color: active
              ? theme.colorScheme.primary
              : theme.colorScheme.onSurfaceVariant,
          onPressed: onPressed,
          icon: Icon(icon),
        ),
      ),
    );
  }
}

/// A round pad that translates the 3D scene: dragging inside it pans the view
/// in the drag direction, and the knob follows the finger to show the current
/// displacement.
class _PanPad extends StatefulWidget {
  const _PanPad({
    super.key,
    required this.diameter,
    required this.background,
    required this.foreground,
    required this.accent,
    required this.onPan,
  });

  final double diameter;
  final Color background;
  final Color foreground;
  final Color accent;
  final void Function(double dx, double dy) onPan;

  @override
  State<_PanPad> createState() => _PanPadState();
}

class _PanPadState extends State<_PanPad> {
  static const double _knobRadius = 13;

  Offset _knob = Offset.zero;

  double get _maxTravel =>
      math.max(0.0, widget.diameter / 2 - _knobRadius - 12);

  void _onPanUpdate(DragUpdateDetails details) {
    final delta = details.delta;
    final next = _knob + delta;
    final distance = next.distance;
    final maxTravel = _maxTravel;
    setState(() {
      _knob = distance > maxTravel && distance > 0
          ? next * (maxTravel / distance)
          : next;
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
        width: widget.diameter,
        height: widget.diameter,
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
                  padding: const EdgeInsets.all(2),
                  child: Icon(entry.$2, size: 14, color: widget.foreground),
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
