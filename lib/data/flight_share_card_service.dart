import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/aircraft_l10n.dart';
import '../l10n/app_localizations.dart';
import 'flight_derived_stats.dart';
import 'flight_details_settings.dart';
import 'flight_file_output_service.dart';
import 'flight_recorder.dart';
import 'gcj02.dart';
import 'map_source.dart';
import 'map_tile_cache.dart';
import 'share_card_settings.dart';
import 'xc_scoring.dart';

/// Renders the portrait PNG "share card" for one flight and saves it to the
/// device photo gallery (falling back to the share sheet when the gallery isn't
/// available or permission is denied).
///
/// The poster layout follows the flight-log share card blueprint: a brand row
/// with the pilot pill, the site and time window, four headline figures, a
/// satellite track map, the altitude profile, the XC route geometry with its
/// closing gaps, the speed/glide/climb block and the time breakdown.
///
/// Everything is drawn on a [ui.Canvas] — no widget-to-image capture — so it
/// works headlessly. Layout runs twice: once with a null canvas to measure the
/// content, then again to paint at the measured height.
class FlightShareCardService {
  FlightShareCardService._();
  static final FlightShareCardService instance = FlightShareCardService._();

  static const double _w = 1080;
  static const double _minHeight = 1920;
  static const double _pagePad = 52;
  static const double _cardPad = 36;
  static const double _cardGap = 26;
  static const double _cardRadius = 34;
  static const double _tileGap = 16;

  /// Renders the card for [track] and returns the PNG bytes. All on-card text
  /// is localized through [l10n], so the card follows the app's current
  /// language (e.g. Chinese when the app is set to Chinese).
  Future<List<int>> renderPng(
    FlightTrack track,
    AppLocalizations l10n, {
    required ColorScheme colorScheme,
  }) async {
    final settings = FlightDetailsSettings.instance;
    final stats = FlightDerivedStats.compute(
      track,
      filterVarioOutliers: settings.filterVarioOutliers,
      madMultiplier: settings.madMultiplier,
      windowSeconds: settings.windowSeconds,
      maximumVerticalSpeedMs: settings.maximumVerticalSpeedMs,
    );
    final compactLayout = ShareCardSettings.instance.compactLayout;

    // Pass 1: measure the content so the poster is exactly as tall as needed.
    final contentBottom = await _paintCard(
      null,
      track,
      stats,
      l10n,
      colorScheme,
      compact: compactLayout,
    );
    // Summary-only flights have far less content, so they get a shorter poster
    // instead of an almost empty page.
    final minHeight = track.hasSamples ? _minHeight : 1100.0;
    final cardHeight = math
        .max(minHeight, (contentBottom + _pagePad * 0.6).ceilToDouble())
        .toInt();

    // Pass 2: paint for real at the measured size.
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    await _paintCard(
      canvas,
      track,
      stats,
      l10n,
      colorScheme,
      compact: compactLayout,
      size: Size(_w, cardHeight.toDouble()),
    );

    final picture = recorder.endRecording();
    final image = await picture.toImage(_w.round(), cardHeight);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return bytes!.buffer.asUint8List();
  }

  /// Renders the card and saves it to the gallery. Returns true on success.
  /// On failure (no gallery / permission), writes a temp file and opens the
  /// share sheet instead, returning false.
  Future<bool> saveToGallery(
    FlightTrack track,
    AppLocalizations l10n, {
    required ColorScheme colorScheme,
  }) async {
    final bytes = await renderPng(track, l10n, colorScheme: colorScheme);
    final dir = await getTemporaryDirectory();
    final fileName = '${flightSlug(track)}.png';
    final path = p.join(dir.path, fileName);
    await File(path).writeAsBytes(bytes, flush: true);

    try {
      final hasAccess = await Gal.hasAccess();
      if (!hasAccess) {
        final granted = await Gal.requestAccess();
        if (!granted) {
          await _share(path, fileName);
          return false;
        }
      }
      await Gal.putImage(path, album: 'ParaBeacon');
      return true;
    } catch (_) {
      await _share(path, fileName);
      return false;
    }
  }

  Future<String?> saveToDownloads(
    FlightTrack track,
    AppLocalizations l10n, {
    required ColorScheme colorScheme,
  }) async {
    final bytes = await renderPng(track, l10n, colorScheme: colorScheme);
    return FlightFileOutputService.instance.saveToDownloads(
      bytes: bytes,
      fileName: '${flightSlug(track)}.png',
      mimeType: 'image/png',
    );
  }

  Future<String> shareCard(
    FlightTrack track,
    AppLocalizations l10n, {
    required ColorScheme colorScheme,
  }) async {
    final bytes = await renderPng(track, l10n, colorScheme: colorScheme);
    final fileName = '${flightSlug(track)}.png';
    final dir = await getTemporaryDirectory();
    final path = p.join(dir.path, fileName);
    await File(path).writeAsBytes(bytes, flush: true);
    await _share(path, fileName);
    return path;
  }

  Future<void> _share(String path, String fileName) async {
    await Share.shareXFiles([
      XFile(path, mimeType: 'image/png', name: fileName),
    ], subject: 'ParaBeacon flight');
  }

  // ── Poster layout ──────────────────────────────────────────────────────

  /// Paints (or, with a null [canvas], measures) the whole poster and returns
  /// the bottom edge of the footer.
  Future<double> _paintCard(
    Canvas? canvas,
    FlightTrack track,
    FlightDerivedStats stats,
    AppLocalizations l10n,
    ColorScheme colorScheme, {
    required bool compact,
    Size? size,
  }) async {
    if (canvas != null && size != null) {
      _paintBackground(canvas, size, colorScheme);
    }
    final left = _pagePad;
    final width = _w - _pagePad * 2;
    var y = _pagePad + 4.0;

    y = _paintHeader(
      canvas,
      track,
      stats,
      l10n,
      colorScheme,
      left: left,
      width: width,
      top: y,
    );

    // The complete flight summary always comes first, whatever the record has.
    y += _cardGap;
    y = _paintSummarySection(
      canvas,
      track,
      stats,
      l10n,
      colorScheme,
      left: left,
      width: width,
      top: y,
    );

    if (track.hasSamples) {
      y += _cardGap;
      y = await _paintTrackSection(
        canvas,
        track,
        l10n,
        colorScheme,
        left: left,
        width: width,
        top: y,
        compact: compact,
      );
      y += _cardGap;
      y = _paintAltitudeSection(
        canvas,
        track,
        l10n,
        colorScheme,
        left: left,
        width: width,
        top: y,
        compact: compact,
      );
      if (stats.threeTurnpointM > 0) {
        y += _cardGap;
        y = _paintRouteSection(
          canvas,
          track,
          stats,
          l10n,
          colorScheme,
          left: left,
          width: width,
          top: y,
        );
      }
      y += _cardGap;
      y = _paintPerformanceSection(
        canvas,
        track,
        stats,
        l10n,
        colorScheme,
        left: left,
        width: width,
        top: y,
        compact: compact,
      );
      y += _cardGap;
      y = _paintTimeSection(
        canvas,
        stats,
        l10n,
        colorScheme,
        left: left,
        width: width,
        top: y,
      );
    }

    y += _cardGap + 8;
    // Short cards (summary-only flights) keep the footer pinned to the bottom
    // of the poster instead of leaving empty space under it.
    final footerTop = size == null
        ? y
        : math.max(y, size.height - _pagePad - 54);
    return _paintFooter(
      canvas,
      track,
      l10n,
      colorScheme,
      left: left,
      width: width,
      top: footerTop,
    );
  }

  // ── Header ─────────────────────────────────────────────────────────────

  double _paintHeader(
    Canvas? canvas,
    FlightTrack track,
    FlightDerivedStats stats,
    AppLocalizations l10n,
    ColorScheme colorScheme, {
    required double left,
    required double width,
    required double top,
  }) {
    final accent = colorScheme.primary;
    var y = top;

    if (canvas != null) {
      canvas.drawCircle(Offset(left + 14, y + 20), 14, Paint()..color = accent);
      canvas.drawCircle(
        Offset(left + 14, y + 20),
        5.5,
        Paint()..color = colorScheme.onPrimary,
      );
    }
    final brand = _drawText(
      canvas,
      'ParaBeacon',
      Offset(left + 40, y - 2),
      fontSize: 34,
      weight: FontWeight.w800,
      color: colorScheme.onSurface,
      maxLines: 1,
    );
    var brandRowHeight = math.max(46.0, brand.height);

    final pilotLine = _pilotLine(track, l10n);
    if (pilotLine != null) {
      final pilot = _drawText(
        null,
        pilotLine,
        Offset.zero,
        fontSize: 22,
        weight: FontWeight.w500,
        color: colorScheme.onSurfaceVariant,
        maxWidth: width * 0.55,
        maxLines: 1,
      );
      const pillHeight = 46.0;
      final pillWidth = pilot.width + 58;
      final pillRect = Rect.fromLTWH(
        left + width - pillWidth,
        y - 3,
        pillWidth,
        pillHeight,
      );
      if (canvas != null) {
        final rrect = RRect.fromRectAndRadius(
          pillRect,
          const Radius.circular(23),
        );
        canvas.drawRRect(
          rrect,
          Paint()
            ..color = colorScheme.surfaceContainerHigh.withValues(alpha: 0.85),
        );
        canvas.drawRRect(
          rrect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = colorScheme.outlineVariant,
        );
        canvas.drawCircle(
          Offset(pillRect.left + 20, pillRect.center.dy),
          5,
          Paint()..color = accent,
        );
        pilot.paint(
          canvas,
          Offset(pillRect.left + 36, pillRect.center.dy - pilot.height / 2),
        );
      }
      brandRowHeight = math.max(brandRowHeight, pillHeight);
    }
    y += brandRowHeight + 26;

    // Site name and the flight window.
    final site = track.takeoffSite?.trim();
    final title = (site != null && site.isNotEmpty)
        ? site
        : _fmtDateOnly(track.firstRecordedTime);
    final range = _dateRange(track);
    final rangePainter = _drawText(
      null,
      range,
      Offset.zero,
      fontSize: 26,
      weight: FontWeight.w600,
      color: colorScheme.onSurfaceVariant,
      maxWidth: width * 0.46,
      maxLines: 1,
    );
    final titlePainter = _drawText(
      canvas,
      title,
      Offset(left, y + 2),
      fontSize: 62,
      weight: FontWeight.w800,
      color: colorScheme.onSurface,
      maxWidth: width - rangePainter.width - 28,
      maxLines: 2,
    );
    if (canvas != null && rangePainter.width > 0) {
      rangePainter.paint(
        canvas,
        Offset(
          left + width - rangePainter.width,
          y + 2 + titlePainter.height - rangePainter.height - 10,
        ),
      );
    }
    y += math.max(titlePainter.height, rangePainter.height + 12) + 24;

    // Four headline figures.
    final tiles = <(String, String, Color)>[
      (
        l10n.flightDetailDistance.toUpperCase(),
        _fmtKm(track.distanceM),
        accent,
      ),
      (
        l10n.flightDetailDuration.toUpperCase(),
        _fmtDurationShort(track.duration),
        colorScheme.onSurface,
      ),
      (
        l10n.flightDetailMaxAltitude.toUpperCase(),
        '${track.maxAltitude.round()} m',
        colorScheme.onSurface,
      ),
      (
        l10n.flightDetailMaxSpeed.toUpperCase(),
        '${stats.maxSpeedKph.toStringAsFixed(1)} km/h',
        colorScheme.onSurface,
      ),
    ];
    final tileWidth = (width - _tileGap * 3) / 4;
    const tileHeight = 116.0;
    for (var i = 0; i < tiles.length; i++) {
      _paintKpiTile(
        canvas,
        Rect.fromLTWH(
          left + i * (tileWidth + _tileGap),
          y,
          tileWidth,
          tileHeight,
        ),
        label: tiles[i].$1,
        value: tiles[i].$2,
        valueColor: tiles[i].$3,
        colorScheme: colorScheme,
      );
    }
    return y + tileHeight;
  }

  void _paintKpiTile(
    Canvas? canvas,
    Rect rect, {
    required String label,
    required String value,
    required Color valueColor,
    required ColorScheme colorScheme,
  }) {
    if (canvas == null) return;
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(22));
    canvas.drawRRect(rrect, Paint()..color = _wellFill(colorScheme));
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = colorScheme.outlineVariant.withValues(alpha: 0.55),
    );
    _drawText(
      canvas,
      label,
      Offset(rect.left + 22, rect.top + 20),
      fontSize: 19,
      weight: FontWeight.w700,
      color: colorScheme.onSurfaceVariant,
      maxWidth: rect.width - 40,
      maxLines: 1,
      letterSpacing: 1.1,
    );
    _drawText(
      canvas,
      value,
      Offset(rect.left + 22, rect.top + 54),
      fontSize: 34,
      weight: FontWeight.w800,
      color: valueColor,
      maxWidth: rect.width - 40,
      maxLines: 1,
    );
  }

  // ── Track map ──────────────────────────────────────────────────────────

  Future<double> _paintTrackSection(
    Canvas? canvas,
    FlightTrack track,
    AppLocalizations l10n,
    ColorScheme colorScheme, {
    required double left,
    required double width,
    required double top,
    required bool compact,
  }) async {
    final height = compact ? 400.0 : 480.0;
    if (canvas == null) return top + height;

    final rect = Rect.fromLTWH(left, top, width, height);
    final rrect = RRect.fromRectAndRadius(
      rect,
      const Radius.circular(_cardRadius),
    );
    _paintSurface(canvas, rrect, colorScheme);
    canvas.save();
    canvas.clipRRect(rrect);

    final samples = track.samples.where((s) => s.data.hasFix).toList();
    final sourceId = ShareCardSettings.instance.mapSourceId;
    final mapSource = sourceId == 'none'
        ? null
        : MapSourceCatalog.byId(sourceId);
    Offset? mapCenter;
    double? mapScale;
    var hasTiles = false;

    if (mapSource != null && samples.length >= 2) {
      final mapPoints = samples
          .map(
            (sample) => _sourceWorldCoordinate(
              sample.data.latitude,
              sample.data.longitude,
              mapSource,
            ),
          )
          .toList();
      var minX = double.infinity;
      var maxX = double.negativeInfinity;
      var minY = double.infinity;
      var maxY = double.negativeInfinity;
      for (final point in mapPoints) {
        minX = math.min(minX, point.dx);
        maxX = math.max(maxX, point.dx);
        minY = math.min(minY, point.dy);
        maxY = math.max(maxY, point.dy);
      }
      final spanX = math.max(1e-9, maxX - minX);
      final spanY = math.max(1e-9, maxY - minY);
      mapScale = math.min((width - 130) / spanX, (height - 130) / spanY);
      mapCenter = Offset((minX + maxX) / 2, (minY + maxY) / 2);
      hasTiles = await _paintMapTiles(
        canvas,
        rect,
        source: mapSource,
        center: mapCenter,
        scale: mapScale,
      );
      if (hasTiles) {
        canvas.drawRect(
          rect,
          Paint()..color = Colors.black.withValues(alpha: 0.24),
        );
      }
    }

    final gridPaint = Paint()
      ..color = hasTiles
          ? Colors.white.withValues(alpha: 0.12)
          : colorScheme.outlineVariant.withValues(alpha: 0.35)
      ..strokeWidth = 1.2;
    for (var i = 1; i < 4; i++) {
      final x = rect.left + rect.width * i / 4;
      final y = rect.top + rect.height * i / 4;
      canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), gridPaint);
      canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), gridPaint);
    }

    if (samples.length < 2) {
      _drawText(
        canvas,
        l10n.flightShareCardNoTrack,
        Offset(rect.left + rect.width / 2 - 150, rect.center.dy - 16),
        fontSize: 28,
        color: hasTiles ? Colors.white : colorScheme.onSurfaceVariant,
        maxWidth: 300,
        maxLines: 1,
      );
      canvas.restore();
      return top + height;
    }

    // Fallback fit for when no raster tiles are available.
    var minLat = 90.0;
    var maxLat = -90.0;
    var minLon = 180.0;
    var maxLon = -180.0;
    for (final sample in samples) {
      minLat = math.min(minLat, sample.data.latitude);
      maxLat = math.max(maxLat, sample.data.latitude);
      minLon = math.min(minLon, sample.data.longitude);
      maxLon = math.max(maxLon, sample.data.longitude);
    }
    final spanLat = math.max(1e-6, maxLat - minLat);
    final spanLon = math.max(1e-6, maxLon - minLon);
    final fallbackScale = math.min(
      (width - 130) / spanLon,
      (height - 130) / spanLat,
    );
    final fallbackLeft = rect.left + (width - spanLon * fallbackScale) / 2;
    final fallbackTop = rect.top + (height - spanLat * fallbackScale) / 2;

    Offset project(double latitude, double longitude) {
      if (mapCenter != null && mapScale != null && mapSource != null) {
        final point = _sourceWorldCoordinate(latitude, longitude, mapSource);
        return Offset(
          rect.center.dx + (point.dx - mapCenter.dx) * mapScale,
          rect.center.dy + (point.dy - mapCenter.dy) * mapScale,
        );
      }
      return Offset(
        fallbackLeft + (longitude - minLon) * fallbackScale,
        fallbackTop + (maxLat - latitude) * fallbackScale,
      );
    }

    var minAlt = double.infinity;
    var maxAlt = double.negativeInfinity;
    for (final sample in samples) {
      minAlt = math.min(minAlt, sample.data.preferredAltitude);
      maxAlt = math.max(maxAlt, sample.data.preferredAltitude);
    }
    final altSpan = math.max(1.0, maxAlt - minAlt);

    final haloPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 13
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.black.withValues(alpha: 0.28);
    final segmentPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (var i = 1; i < samples.length; i++) {
      final a = project(
        samples[i - 1].data.latitude,
        samples[i - 1].data.longitude,
      );
      final b = project(samples[i].data.latitude, samples[i].data.longitude);
      canvas.drawLine(a, b, haloPaint);
      segmentPaint.color = _altitudeColor(
        ((samples[i].data.preferredAltitude - minAlt) / altSpan).clamp(
          0.0,
          1.0,
        ),
      );
      canvas.drawLine(a, b, segmentPaint);
    }

    final start = project(
      samples.first.data.latitude,
      samples.first.data.longitude,
    );
    final end = project(
      samples.last.data.latitude,
      samples.last.data.longitude,
    );
    _paintMapPin(
      canvas,
      start,
      '${l10n.flightDetailTakeoff} ${samples.first.data.preferredAltitude.round()} m',
      colorScheme.secondary,
      rect,
      colorScheme,
      alignLeft: start.dx < rect.center.dx,
    );
    _paintMapPin(
      canvas,
      end,
      '${l10n.flightDetailLanding} ${samples.last.data.preferredAltitude.round()} m',
      colorScheme.error,
      rect,
      colorScheme,
      alignLeft: end.dx < rect.center.dx,
    );

    canvas.restore();

    // Overlay chips (kept inside the rounded card corners).
    _paintMapChip(
      canvas,
      rect,
      mapSource == null
          ? l10n.flightReportTrackMap.toUpperCase()
          : '${l10n.flightReportTrackMap.toUpperCase()} · ${mapSource.label.toUpperCase()}',
      alignment: Alignment.topLeft,
      colorScheme: colorScheme,
    );
    final coordinates = _formatCoordinates(
      track.takeoffLatitude,
      track.takeoffLongitude,
    );
    if (coordinates != null) {
      _paintMapChip(
        canvas,
        rect,
        coordinates,
        alignment: Alignment.topRight,
        colorScheme: colorScheme,
        fontSize: 18,
      );
    }

    final meanLatitude =
        samples.fold<double>(0, (sum, sample) => sum + sample.data.latitude) /
        samples.length;
    final metersPerPixel = mapScale != null
        ? 40075016.686 * math.cos(meanLatitude * math.pi / 180) / mapScale
        : 111320 * math.cos(meanLatitude * math.pi / 180) / fallbackScale;
    _paintScaleBar(canvas, rect, metersPerPixel, colorScheme);

    if (hasTiles && mapSource != null) {
      final attribution = _drawText(
        null,
        mapSource.attribution,
        Offset.zero,
        fontSize: 15,
        weight: FontWeight.w500,
        color: Colors.white.withValues(alpha: 0.8),
        maxWidth: rect.width * 0.55,
        maxLines: 1,
        shadow: const Shadow(color: Colors.black54, blurRadius: 6),
      );
      attribution.paint(
        canvas,
        Offset(rect.right - attribution.width - 22, rect.bottom - 32),
      );
    }

    return top + height;
  }

  void _paintMapPin(
    Canvas canvas,
    Offset point,
    String label,
    Color color,
    Rect bounds,
    ColorScheme colorScheme, {
    required bool alignLeft,
  }) {
    canvas.drawCircle(point, 16, Paint()..color = Colors.white);
    canvas.drawCircle(point, 12, Paint()..color = color);
    canvas.drawCircle(
      point,
      4,
      Paint()..color = Colors.white.withValues(alpha: 0.95),
    );

    final text = _drawText(
      null,
      label,
      Offset.zero,
      fontSize: 20,
      weight: FontWeight.w600,
      color: Colors.white,
      maxWidth: bounds.width * 0.42,
      maxLines: 1,
    );
    final pillWidth = text.width + 24;
    final left = alignLeft
        ? math.min(point.dx + 24, bounds.right - pillWidth - 14)
        : math.max(point.dx - 24 - pillWidth, bounds.left + 14);
    final top = math.max(point.dy - 44, bounds.top + 70);
    final rect = Rect.fromLTWH(left, top, pillWidth, 32);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(10)),
      Paint()..color = Colors.black.withValues(alpha: 0.62),
    );
    text.paint(
      canvas,
      Offset(rect.left + 12, rect.center.dy - text.height / 2),
    );
  }

  void _paintMapChip(
    Canvas canvas,
    Rect bounds,
    String text, {
    required Alignment alignment,
    required ColorScheme colorScheme,
    double fontSize = 19,
  }) {
    final painter = _drawText(
      null,
      text,
      Offset.zero,
      fontSize: fontSize,
      weight: FontWeight.w700,
      color: Colors.white,
      maxWidth: bounds.width * 0.42,
      maxLines: 1,
    );
    final width = painter.width + 28;
    const height = 36.0;
    final left = alignment == Alignment.topRight
        ? bounds.right - width - 20
        : bounds.left + 20;
    final rect = Rect.fromLTWH(left, bounds.top + 18, width, height);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(12)),
      Paint()..color = Colors.black.withValues(alpha: 0.55),
    );
    painter.paint(
      canvas,
      Offset(rect.left + 14, rect.center.dy - painter.height / 2),
    );
  }

  void _paintScaleBar(
    Canvas canvas,
    Rect bounds,
    double metersPerPixel,
    ColorScheme colorScheme,
  ) {
    if (!metersPerPixel.isFinite || metersPerPixel <= 0) return;
    const candidates = [
      50.0,
      100.0,
      200.0,
      500.0,
      1000.0,
      2000.0,
      5000.0,
      10000.0,
      20000.0,
      50000.0,
    ];
    const maxWidth = 210.0;
    var distance = candidates.first;
    for (final candidate in candidates) {
      if (candidate / metersPerPixel <= maxWidth) distance = candidate;
    }
    final barWidth = (distance / metersPerPixel).clamp(24.0, maxWidth);
    final y = bounds.bottom - 46;
    final startX = bounds.left + 24;
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(startX, y), Offset(startX + barWidth, y), paint);
    canvas.drawLine(Offset(startX, y - 7), Offset(startX, y + 7), paint);
    canvas.drawLine(
      Offset(startX + barWidth, y - 7),
      Offset(startX + barWidth, y + 7),
      paint,
    );
    _drawText(
      canvas,
      _fmtDistanceShort(distance),
      Offset(startX, y - 34),
      fontSize: 17,
      weight: FontWeight.w600,
      color: Colors.white,
      maxLines: 1,
      shadow: const Shadow(color: Colors.black54, blurRadius: 6),
    );
  }

  // ── Altitude profile ───────────────────────────────────────────────────

  double _paintAltitudeSection(
    Canvas? canvas,
    FlightTrack track,
    AppLocalizations l10n,
    ColorScheme colorScheme, {
    required double left,
    required double width,
    required double top,
    required bool compact,
  }) {
    final pad = _cardPad;
    final chartHeight = compact ? 120.0 : 160.0;
    final height = pad + 30 + 12 + chartHeight + 12 + 24 + pad - 6;

    final contentLeft = left + pad;
    final contentWidth = width - pad * 2;
    final plotRect = Rect.fromLTWH(
      contentLeft,
      top + pad + 42,
      contentWidth,
      chartHeight,
    );

    if (canvas == null) return top + height;

    final rect = Rect.fromLTWH(left, top, width, height);
    _paintSurface(
      canvas,
      RRect.fromRectAndRadius(rect, const Radius.circular(_cardRadius)),
      colorScheme,
    );
    _drawText(
      canvas,
      l10n.flightDetailAltitude.toUpperCase(),
      Offset(contentLeft, top + pad - 2),
      fontSize: 21,
      weight: FontWeight.w700,
      color: colorScheme.primary,
      maxWidth: contentWidth * 0.45,
      maxLines: 1,
      letterSpacing: 1.4,
    );
    final summary = l10n.shareCardMaxMinAlt(
      '${track.maxAltitude.round()} m',
      '${track.minAltitude.round()} m',
    );
    final summaryPainter = _drawText(
      null,
      summary,
      Offset.zero,
      fontSize: 21,
      weight: FontWeight.w600,
      color: colorScheme.primary,
      maxWidth: contentWidth * 0.55,
      maxLines: 1,
    );
    summaryPainter.paint(
      canvas,
      Offset(contentLeft + contentWidth - summaryPainter.width, top + pad),
    );

    _paintAltitudeChart(canvas, plotRect, track, colorScheme);

    _drawText(
      canvas,
      _fmtClock(track.firstRecordedTime),
      Offset(plotRect.left, plotRect.bottom + 8),
      fontSize: 19,
      color: colorScheme.onSurfaceVariant,
      maxLines: 1,
    );
    final endLabel = _fmtClock(track.lastRecordedTime);
    final endPainter = _drawText(
      null,
      endLabel,
      Offset.zero,
      fontSize: 19,
      color: colorScheme.onSurfaceVariant,
      maxLines: 1,
    );
    endPainter.paint(
      canvas,
      Offset(plotRect.right - endPainter.width, plotRect.bottom + 8),
    );
    return top + height;
  }

  void _paintAltitudeChart(
    Canvas canvas,
    Rect plot,
    FlightTrack track,
    ColorScheme colorScheme,
  ) {
    final samples = track.samples;
    if (samples.length < 2) return;

    var minAlt = double.infinity;
    var maxAlt = double.negativeInfinity;
    for (final sample in samples) {
      final altitude = sample.data.preferredAltitude;
      minAlt = math.min(minAlt, altitude);
      maxAlt = math.max(maxAlt, altitude);
    }
    final span = math.max(1.0, maxAlt - minAlt);

    final gridPaint = Paint()
      ..color = colorScheme.outlineVariant.withValues(alpha: 0.45)
      ..strokeWidth = 1.1;
    for (final fraction in const [0.0, 0.5, 1.0]) {
      final y = plot.top + plot.height * fraction;
      _dashedLine(
        canvas,
        Offset(plot.left, y),
        Offset(plot.right, y),
        gridPaint,
      );
    }

    final step = math.max(1, (samples.length / 240).ceil());
    final line = Path();
    final area = Path()..moveTo(plot.left, plot.bottom);
    var maxPoint = Offset(plot.left, plot.bottom);
    var minPoint = Offset(plot.left, plot.top);
    var maxSeen = double.negativeInfinity;
    var minSeen = double.infinity;
    var first = true;
    for (var index = 0; index < samples.length; index += step) {
      final point = _altitudePoint(
        plot,
        samples[index].data.preferredAltitude,
        index / (samples.length - 1),
        minAlt,
        span,
      );
      if (first) {
        line.moveTo(point.dx, point.dy);
        area.lineTo(point.dx, point.dy);
        first = false;
      } else {
        line.lineTo(point.dx, point.dy);
        area.lineTo(point.dx, point.dy);
      }
      final altitude = samples[index].data.preferredAltitude;
      if (altitude > maxSeen) {
        maxSeen = altitude;
        maxPoint = point;
      }
      if (altitude < minSeen) {
        minSeen = altitude;
        minPoint = point;
      }
    }
    final lastPoint = _altitudePoint(
      plot,
      samples.last.data.preferredAltitude,
      1,
      minAlt,
      span,
    );
    line.lineTo(lastPoint.dx, lastPoint.dy);
    area.lineTo(lastPoint.dx, lastPoint.dy);
    area
      ..lineTo(plot.right, plot.bottom)
      ..close();

    canvas.drawPath(
      area,
      Paint()
        ..shader = ui.Gradient.linear(plot.topCenter, plot.bottomCenter, [
          colorScheme.primary.withValues(alpha: 0.34),
          colorScheme.primary.withValues(alpha: 0.02),
        ]),
    );
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = colorScheme.primary,
    );

    canvas.drawCircle(maxPoint, 7, Paint()..color = colorScheme.primary);
    canvas.drawCircle(minPoint, 7, Paint()..color = colorScheme.surface);
    canvas.drawCircle(
      minPoint,
      7,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = colorScheme.secondary,
    );

    final maxLabel = _drawText(
      null,
      '${maxAlt.round()} m',
      Offset.zero,
      fontSize: 17,
      weight: FontWeight.w600,
      color: colorScheme.primary,
      maxLines: 1,
    );
    maxLabel.paint(
      canvas,
      Offset(
        math.min(maxPoint.dx + 12, plot.right - maxLabel.width),
        math.max(plot.top - 2, maxPoint.dy - maxLabel.height - 6),
      ),
    );
    final minLabel = _drawText(
      null,
      '${minAlt.round()} m',
      Offset.zero,
      fontSize: 17,
      weight: FontWeight.w600,
      color: colorScheme.onSurfaceVariant,
      maxLines: 1,
    );
    minLabel.paint(
      canvas,
      Offset(
        math.min(minPoint.dx + 12, plot.right - minLabel.width),
        math.min(plot.bottom - minLabel.height, minPoint.dy + 6),
      ),
    );
  }

  Offset _altitudePoint(
    Rect plot,
    double altitude,
    double fraction,
    double minAltitude,
    double span,
  ) => Offset(
    plot.left + plot.width * fraction.clamp(0.0, 1.0),
    plot.bottom -
        ((altitude - minAltitude) / span).clamp(0.0, 1.0) * plot.height,
  );

  // ── Route metrics ──────────────────────────────────────────────────────

  double _paintRouteSection(
    Canvas? canvas,
    FlightTrack track,
    FlightDerivedStats stats,
    AppLocalizations l10n,
    ColorScheme colorScheme, {
    required double left,
    required double width,
    required double top,
  }) {
    final pad = _cardPad;
    final contentLeft = left + pad;
    final contentWidth = width - pad * 2;

    final titlePainter = _drawText(
      null,
      l10n.shareCardRouteClosing.toUpperCase(),
      Offset.zero,
      fontSize: 21,
      weight: FontWeight.w700,
      color: colorScheme.primary,
      maxWidth: contentWidth * 0.44,
      maxLines: 1,
      letterSpacing: 1.4,
    );
    final summary = l10n.shareCardMaxFromStartEff(
      _fmtKm(stats.maxDistanceFromStartM),
      l10n.flightDetailTrackEfficiencyValue(
        (stats.trackEfficiency * 100).toStringAsFixed(0),
        (stats.trackEfficiency * 100).toStringAsFixed(1),
      ),
    );
    final summaryPainter = _drawText(
      null,
      summary,
      Offset.zero,
      fontSize: 20,
      weight: FontWeight.w500,
      color: colorScheme.onSurfaceVariant,
      maxWidth: contentWidth * 0.54,
      maxLines: 2,
    );
    final headerHeight = math.max(titlePainter.height, summaryPainter.height);

    const tileGap = 14.0;
    const tileHeight = 104.0;
    final tileWidth = (contentWidth - tileGap) / 2;

    final faiGeometry = XcScoring.faiTriangleGeometry(stats);
    final flatGeometry = XcScoring.flatTriangleGeometry(stats);
    final faiTone = _ruleTone(
      colorScheme,
      passed: faiGeometry?.meetsFaiShape ?? false,
      neutralWhenFailed: false,
    );
    final flatTone = _ruleTone(
      colorScheme,
      passed: flatGeometry?.closesWithinRule ?? false,
      neutralWhenFailed: true,
    );

    final blocks = <_RouteBlock>[
      _RouteBlock(
        title: l10n.shareCardThreeTurnpointLegs,
        trailing: l10n.shareCardSegments(stats.threeTurnpointLegsM.length),
        body: _legsLine(stats.threeTurnpointLegsM),
        accent: colorScheme.onSurfaceVariant,
        segments: stats.threeTurnpointLegsM,
        segmentColors: [
          colorScheme.primary,
          colorScheme.secondary,
          colorScheme.tertiary,
          colorScheme.error,
        ],
      ),
      if (stats.faiTriangleM > 0)
        _RouteBlock(
          title:
              '${l10n.flightDetailFaiTriangle} · ${_fmtKm(stats.faiTriangleM)}',
          trailing: '',
          badge: faiGeometry == null
              ? null
              : faiGeometry.meetsFaiShape
              ? l10n.flightDetailMinLegOk(
                  _percent1(faiGeometry.minLegRatio),
                  _percent0(XcScoring.faiMinLegRatio),
                )
              : l10n.flightDetailMinLegBelow(
                  _percent1(faiGeometry.minLegRatio),
                  _percent0(XcScoring.faiMinLegRatio),
                ),
          badgeBackground: faiTone.$1,
          badgeForeground: faiTone.$2,
          body: _withClosingLine(
            l10n,
            stats.faiClosingM,
            _legsLine(stats.faiTriangleLegsM),
          ),
          accent: colorScheme.tertiary,
          segments: stats.faiTriangleLegsM,
          segmentColors: [
            colorScheme.tertiary,
            colorScheme.error,
            colorScheme.tertiary,
          ],
        ),
      if (stats.flatTriangleM > 0)
        _RouteBlock(
          title:
              '${l10n.flightDetailFlatTriangle} · ${_fmtKm(stats.flatTriangleM)}',
          trailing: '',
          badge: flatGeometry == null
              ? null
              : flatGeometry.closesWithinRule
              ? l10n.flightDetailClosingGapOk(
                  _percent1(flatGeometry.closingRatio),
                  _percent0(XcScoring.maxClosingRatio),
                )
              : l10n.flightDetailClosingGapOver(
                  _percent1(flatGeometry.closingRatio),
                  _percent0(XcScoring.maxClosingRatio),
                ),
          badgeBackground: flatTone.$1,
          badgeForeground: flatTone.$2,
          body: _withClosingLine(
            l10n,
            stats.flatClosingM,
            _legsLine(stats.flatTriangleLegsM),
          ),
          accent: colorScheme.secondary,
          segments: stats.flatTriangleLegsM,
          segmentColors: [
            colorScheme.secondary,
            colorScheme.secondary.withValues(alpha: 0.55),
            colorScheme.secondary,
          ],
        ),
    ];
    final blockHeights = [
      for (final block in blocks)
        _routeBlockHeight(block, contentWidth - 36, colorScheme),
    ];
    final blocksHeight =
        blockHeights.fold<double>(0, (sum, h) => sum + h) +
        12 * (blocks.length - 1);

    final height =
        pad + headerHeight + 16 + tileHeight + 14 + blocksHeight + pad;

    if (canvas == null) return top + height;

    final rect = Rect.fromLTWH(left, top, width, height);
    _paintSurface(
      canvas,
      RRect.fromRectAndRadius(rect, const Radius.circular(_cardRadius)),
      colorScheme,
    );

    titlePainter.paint(canvas, Offset(contentLeft, top + pad));
    summaryPainter.paint(
      canvas,
      Offset(contentLeft + contentWidth - summaryPainter.width, top + pad),
    );

    var y = top + pad + headerHeight + 16;
    _paintFigureTile(
      canvas,
      Rect.fromLTWH(contentLeft, y, tileWidth, tileHeight),
      label: l10n.flightDetailStraightDistance.toUpperCase(),
      value: _fmtKm(stats.straightDistanceM),
      colorScheme: colorScheme,
    );
    _paintFigureTile(
      canvas,
      Rect.fromLTWH(
        contentLeft + tileWidth + tileGap,
        y,
        tileWidth,
        tileHeight,
      ),
      label: l10n.flightDetailThreeTurnpoints.toUpperCase(),
      value: _fmtKm(stats.threeTurnpointM),
      colorScheme: colorScheme,
      valueColor: colorScheme.primary,
    );
    y += tileHeight + 14;

    for (var i = 0; i < blocks.length; i++) {
      _paintRouteBlock(
        canvas,
        Rect.fromLTWH(contentLeft, y, contentWidth, blockHeights[i]),
        blocks[i],
        colorScheme,
      );
      y += blockHeights[i] + 12;
    }
    return top + height;
  }

  double _routeBlockHeight(
    _RouteBlock block,
    double maxWidth,
    ColorScheme colorScheme,
  ) {
    final painter = _drawText(
      null,
      block.body,
      Offset.zero,
      fontSize: 23,
      weight: FontWeight.w500,
      color: colorScheme.onSurfaceVariant,
      maxWidth: maxWidth,
      maxLines: 3,
      heightFactor: 1.45,
    );
    return _routeTitleTop + 30 + _routeBarBlock(block) + painter.height + 18;
  }

  /// Vertical space between the title row and the legs line: the leg bar when
  /// the route has at least two legs, a plain gap otherwise.
  static double _routeBarBlock(_RouteBlock block) =>
      block.segments.length >= 2 ? 26 : 8;

  static const double _routeTitleTop = 15;

  void _paintRouteBlock(
    Canvas canvas,
    Rect rect,
    _RouteBlock block,
    ColorScheme colorScheme,
  ) {
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(22));
    canvas.drawRRect(rrect, Paint()..color = _wellFill(colorScheme));
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = colorScheme.outlineVariant.withValues(alpha: 0.55),
    );

    var titleWidth = rect.width - 36;
    final badge = block.badge;
    if (badge != null) {
      final painter = _drawText(
        null,
        badge,
        Offset.zero,
        fontSize: 18,
        weight: FontWeight.w700,
        color: block.badgeForeground ?? colorScheme.onSurfaceVariant,
        maxLines: 1,
      );
      final pillRect = Rect.fromLTWH(
        rect.right - 18 - painter.width - 22,
        rect.top + _routeTitleTop,
        painter.width + 22,
        30,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(pillRect, const Radius.circular(9)),
        Paint()
          ..color = block.badgeBackground ?? colorScheme.surfaceContainerHigh,
      );
      painter.paint(
        canvas,
        Offset(pillRect.left + 11, pillRect.center.dy - painter.height / 2),
      );
      titleWidth = pillRect.left - rect.left - 18 - 14;
    } else if (block.trailing.isNotEmpty) {
      final trailing = _drawText(
        null,
        block.trailing,
        Offset.zero,
        fontSize: 20,
        weight: FontWeight.w600,
        color: block.accent,
        maxLines: 1,
      );
      trailing.paint(
        canvas,
        Offset(rect.right - 18 - trailing.width, rect.top + _routeTitleTop + 6),
      );
      titleWidth = rect.width - 36 - trailing.width - 14;
    }

    _drawText(
      canvas,
      block.title,
      Offset(rect.left + 18, rect.top + _routeTitleTop),
      fontSize: 24,
      weight: FontWeight.w700,
      color: colorScheme.onSurface,
      maxWidth: titleWidth,
      maxLines: 1,
    );

    if (block.segments.length >= 2) {
      _paintLegBar(
        canvas,
        Rect.fromLTWH(
          rect.left + 18,
          rect.top + _routeTitleTop + 38,
          rect.width - 36,
          8,
        ),
        block.segments,
        block.segmentColors,
        colorScheme,
      );
    }

    _drawText(
      canvas,
      block.body,
      Offset(
        rect.left + 18,
        rect.top + _routeTitleTop + 30 + _routeBarBlock(block),
      ),
      fontSize: 23,
      weight: FontWeight.w500,
      color: colorScheme.onSurfaceVariant,
      maxWidth: rect.width - 36,
      maxLines: 3,
      heightFactor: 1.45,
    );
  }

  /// Proportional bar showing each leg's share of the route.
  void _paintLegBar(
    Canvas canvas,
    Rect rect,
    List<double> legsM,
    List<Color> colors,
    ColorScheme colorScheme,
  ) {
    final total = legsM.fold<double>(0, (sum, leg) => sum + leg);
    if (total <= 0 || colors.isEmpty) return;
    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(rect.height / 2),
    );
    canvas.drawRRect(
      rrect,
      Paint()..color = colorScheme.surfaceContainerHighest,
    );
    canvas.save();
    canvas.clipRRect(rrect);
    var x = rect.left;
    for (var i = 0; i < legsM.length; i++) {
      final width = rect.width * legsM[i] / total;
      canvas.drawRect(
        Rect.fromLTWH(x, rect.top, width, rect.height),
        Paint()..color = colors[i % colors.length],
      );
      x += width;
    }
    canvas.restore();
  }

  /// Colours for a rule verdict pill: positive when it passes, warning (or
  /// neutral) when it fails.
  (Color, Color) _ruleTone(
    ColorScheme colorScheme, {
    required bool passed,
    required bool neutralWhenFailed,
  }) {
    if (passed) {
      return (colorScheme.secondaryContainer, colorScheme.onSecondaryContainer);
    }
    return neutralWhenFailed
        ? (colorScheme.surfaceContainerHighest, colorScheme.onSurfaceVariant)
        : (colorScheme.primaryContainer, colorScheme.onPrimaryContainer);
  }

  void _paintFigureTile(
    Canvas? canvas,
    Rect rect, {
    required String label,
    required String value,
    required ColorScheme colorScheme,
    Color? valueColor,
  }) {
    if (canvas == null) return;
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(20));
    canvas.drawRRect(rrect, Paint()..color = _wellFill(colorScheme));
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = colorScheme.outlineVariant.withValues(alpha: 0.5),
    );
    _drawText(
      canvas,
      label,
      Offset(rect.left + 18, rect.top + 16),
      fontSize: 18,
      weight: FontWeight.w700,
      color: colorScheme.onSurfaceVariant,
      maxWidth: rect.width - 36,
      maxLines: 1,
      letterSpacing: 1.0,
    );
    _drawText(
      canvas,
      value,
      Offset(rect.left + 18, rect.top + 48),
      fontSize: 30,
      weight: FontWeight.w800,
      color: valueColor ?? colorScheme.onSurface,
      maxWidth: rect.width - 36,
      maxLines: 1,
    );
  }

  // ── Speed, glide and climb ─────────────────────────────────────────────

  double _paintPerformanceSection(
    Canvas? canvas,
    FlightTrack track,
    FlightDerivedStats stats,
    AppLocalizations l10n,
    ColorScheme colorScheme, {
    required double left,
    required double width,
    required double top,
    required bool compact,
  }) {
    final pad = _cardPad;
    final contentLeft = left + pad;
    final contentWidth = width - pad * 2;
    const tileHeight = 104.0;
    final tileWidth = (contentWidth - _tileGap * 3) / 4;
    final titleHeight = 30.0;

    final tiles = <(String, String, Color)>[
      (
        l10n.shareCardAvgGround.toUpperCase(),
        '${stats.avgGroundSpeedKph.toStringAsFixed(1)} km/h',
        colorScheme.onSurface,
      ),
      (
        l10n.shareCardAvgCruise.toUpperCase(),
        '${stats.avgCruiseSpeedKph.toStringAsFixed(1)} km/h',
        colorScheme.onSurface,
      ),
      (
        l10n.shareCardAvgGlide.toUpperCase(),
        stats.avgGlideRatio > 0 ? stats.avgGlideRatio.toStringAsFixed(1) : '—',
        colorScheme.onSurface,
      ),
      (
        l10n.shareCardMaxClimbSink.toUpperCase(),
        '${track.maxClimb.toStringAsFixed(1)} / ${track.maxSink.toStringAsFixed(1)}',
        colorScheme.onSurface,
      ),
    ];

    final extras = <(String, String)>[
      (l10n.flightDetailAvgClimb, '${stats.avgClimbMs.toStringAsFixed(1)} m/s'),
      (l10n.flightDetailAvgSink, '${stats.avgSinkMs.toStringAsFixed(1)} m/s'),
      (l10n.flightDetailThermals, '${stats.thermalCount}'),
      (
        l10n.flightDetailAltGained,
        '${stats.altitudeGainedM.toStringAsFixed(0)} m',
      ),
      (l10n.flightDetailAltLost, '${stats.altitudeLostM.toStringAsFixed(0)} m'),
      (
        l10n.flightDetailMaxAltGain,
        '${(track.maxAltGainM ?? stats.maxAltGainM).toStringAsFixed(0)} m',
      ),
      (
        l10n.flightDetailElevationDrop,
        '${(track.elevationDropM ?? stats.elevationDropM).toStringAsFixed(0)} m',
      ),
      (
        l10n.flightDetailTakeoffAltitude,
        track.takeoffAltitude != null
            ? '${track.takeoffAltitude!.round()} m'
            : '—',
      ),
      (
        l10n.flightDetailLandingAltitude,
        track.landingAltitude != null
            ? '${track.landingAltitude!.round()} m'
            : '—',
      ),
    ];
    // Compact keeps a 2×2 highlight block; the full layout lists everything.
    final columns = compact ? 2 : 3;
    final shown = compact ? extras.take(4).toList(growable: false) : extras;
    final rows = (shown.length + columns - 1) ~/ columns;
    final rowHeight = compact ? 58.0 : 60.0;

    final telemetry = compact ? null : _telemetryLine(track, l10n);
    final telemetryPainter = telemetry == null
        ? null
        : _drawText(
            null,
            telemetry,
            Offset.zero,
            fontSize: 19,
            color: colorScheme.onSurfaceVariant,
            maxWidth: contentWidth,
            maxLines: 2,
            heightFactor: 1.4,
          );

    final extraHeight =
        (compact ? 16.0 : 22.0) +
        rows * rowHeight +
        (telemetryPainter == null ? 0 : telemetryPainter.height + 14);

    final height = pad + titleHeight + 12 + tileHeight + extraHeight + pad;

    if (canvas == null) return top + height;

    final rect = Rect.fromLTWH(left, top, width, height);
    _paintSurface(
      canvas,
      RRect.fromRectAndRadius(rect, const Radius.circular(_cardRadius)),
      colorScheme,
    );
    _drawText(
      canvas,
      l10n.shareCardSpeedGlideClimb.toUpperCase(),
      Offset(contentLeft, top + pad - 2),
      fontSize: 21,
      weight: FontWeight.w700,
      color: colorScheme.primary,
      maxWidth: contentWidth,
      maxLines: 1,
      letterSpacing: 1.4,
    );

    var y = top + pad + titleHeight + 12;
    for (var i = 0; i < tiles.length; i++) {
      final x = contentLeft + i * (tileWidth + _tileGap);
      _paintKpiTile(
        canvas,
        Rect.fromLTWH(x, y, tileWidth, tileHeight),
        label: tiles[i].$1,
        value: tiles[i].$2,
        valueColor: tiles[i].$3,
        colorScheme: colorScheme,
      );
    }
    y += tileHeight;

    y += compact ? 16 : 22;
    final cellWidth = contentWidth / columns;
    for (var i = 0; i < shown.length; i++) {
      final row = i ~/ columns;
      final column = i % columns;
      final x = contentLeft + column * cellWidth;
      final cellY = y + row * rowHeight;
      _drawText(
        canvas,
        shown[i].$1,
        Offset(x, cellY),
        fontSize: 18,
        color: colorScheme.onSurfaceVariant,
        maxWidth: cellWidth - 16,
        maxLines: 1,
      );
      _drawText(
        canvas,
        shown[i].$2,
        Offset(x, cellY + 24),
        fontSize: 24,
        weight: FontWeight.w700,
        color: colorScheme.onSurface,
        maxWidth: cellWidth - 16,
        maxLines: 1,
      );
    }
    y += rows * rowHeight;
    if (telemetryPainter != null) {
      telemetryPainter.paint(canvas, Offset(contentLeft, y + 4));
    }
    return top + height;
  }

  // ── Time breakdown ─────────────────────────────────────────────────────

  double _paintTimeSection(
    Canvas? canvas,
    FlightDerivedStats stats,
    AppLocalizations l10n,
    ColorScheme colorScheme, {
    required double left,
    required double width,
    required double top,
  }) {
    final pad = _cardPad;
    final contentLeft = left + pad;
    final contentWidth = width - pad * 2;
    const titleHeight = 30.0;
    const barHeight = 16.0;
    const tileHeight = 96.0;
    final height = pad + titleHeight + 14 + barHeight + 18 + tileHeight + pad;

    if (canvas == null) return top + height;

    final rect = Rect.fromLTWH(left, top, width, height);
    _paintSurface(
      canvas,
      RRect.fromRectAndRadius(rect, const Radius.circular(_cardRadius)),
      colorScheme,
    );
    _drawText(
      canvas,
      l10n.flightDetailTimeBreakdown.toUpperCase(),
      Offset(contentLeft, top + pad - 2),
      fontSize: 21,
      weight: FontWeight.w700,
      color: colorScheme.primary,
      maxWidth: contentWidth * 0.5,
      maxLines: 1,
      letterSpacing: 1.4,
    );
    final moving =
        '${l10n.flightDetailMovingTime} ${_fmtDurationFull(stats.movingTime)}';
    final movingPainter = _drawText(
      null,
      moving,
      Offset.zero,
      fontSize: 20,
      weight: FontWeight.w600,
      color: colorScheme.onSurfaceVariant,
      maxWidth: contentWidth * 0.55,
      maxLines: 1,
    );
    movingPainter.paint(
      canvas,
      Offset(contentLeft + contentWidth - movingPainter.width, top + pad + 2),
    );

    final barRect = Rect.fromLTWH(
      contentLeft,
      top + pad + titleHeight + 14,
      contentWidth,
      barHeight,
    );
    final phases = <(String, Duration, Color)>[
      (l10n.shareCardClimb, stats.climbTime, colorScheme.secondary),
      (l10n.shareCardGlide, stats.glideTime, colorScheme.primary),
      (l10n.shareCardSink, stats.sinkTime, colorScheme.tertiary),
    ];
    final total = math.max(
      1,
      stats.climbTime.inSeconds +
          stats.glideTime.inSeconds +
          stats.sinkTime.inSeconds,
    );
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(barRect, Radius.circular(barHeight / 2)),
    );
    var x = barRect.left;
    for (final phase in phases) {
      final segmentWidth = barRect.width * phase.$2.inSeconds / total;
      canvas.drawRect(
        Rect.fromLTWH(x, barRect.top, segmentWidth, barRect.height),
        Paint()..color = phase.$3,
      );
      x += segmentWidth;
    }
    canvas.restore();

    final tileWidth = (contentWidth - _tileGap * 2) / 3;
    final tileTop = barRect.bottom + 18;
    for (var i = 0; i < phases.length; i++) {
      _paintPhaseTile(
        canvas,
        Rect.fromLTWH(
          contentLeft + i * (tileWidth + _tileGap),
          tileTop,
          tileWidth,
          tileHeight,
        ),
        label: phases[i].$1,
        value: _fmtDurationFull(phases[i].$2),
        color: phases[i].$3,
        colorScheme: colorScheme,
      );
    }
    return top + height;
  }

  void _paintPhaseTile(
    Canvas canvas,
    Rect rect, {
    required String label,
    required String value,
    required Color color,
    required ColorScheme colorScheme,
  }) {
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(18));
    canvas.drawRRect(rrect, Paint()..color = _wellFill(colorScheme));
    canvas.drawCircle(
      Offset(rect.left + 20, rect.top + 24),
      5.5,
      Paint()..color = color,
    );
    _drawText(
      canvas,
      label,
      Offset(rect.left + 34, rect.top + 14),
      fontSize: 18,
      weight: FontWeight.w600,
      color: colorScheme.onSurfaceVariant,
      maxWidth: rect.width - 48,
      maxLines: 1,
    );
    _drawText(
      canvas,
      value,
      Offset(rect.left + 18, rect.top + 46),
      fontSize: 27,
      weight: FontWeight.w800,
      color: colorScheme.onSurface,
      maxWidth: rect.width - 32,
      maxLines: 1,
    );
  }

  // ── Flight summary ──────────────────────────────────────────────────────

  /// The complete flight summary: log window, sample count, launch/landing
  /// with coordinates and altitudes, aircraft, pilot, trim/glide settings and
  /// the best XC score. Rendered for every record, sample log or not.
  double _paintSummarySection(
    Canvas? canvas,
    FlightTrack track,
    FlightDerivedStats stats,
    AppLocalizations l10n,
    ColorScheme colorScheme, {
    required double left,
    required double width,
    required double top,
  }) {
    final pad = _cardPad;
    final contentLeft = left + pad;
    final contentWidth = width - pad * 2;
    const titleHeight = 30.0;
    const columnGap = 30.0;
    final cellWidth = (contentWidth - columnGap) / 2;
    final score = XcScoring.evaluate(stats);

    final cells = <(String, String)>[
      (l10n.flightDetailStart, _fmtDateTime(track.firstRecordedTime)),
      (
        l10n.flightDetailEnd,
        track.endTime != null ? _fmtDateTime(track.lastRecordedTime) : '—',
      ),
      (l10n.flightDetailDuration, _fmtDurationFull(track.duration)),
      (l10n.flightDetailSamples, '${track.pointCount}'),
      (
        l10n.flightDetailTakeoff,
        _endpointLine(
          track.takeoffSite,
          track.takeoffLatitude,
          track.takeoffLongitude,
          track.takeoffAltitude,
        ),
      ),
      (
        l10n.flightDetailLanding,
        _endpointLine(
          track.landingSite,
          track.landingLatitude,
          track.landingLongitude,
          track.landingAltitude,
        ),
      ),
      (l10n.flightDetailAircraft, _aircraftLine(track, l10n)),
      if (track.pilotName?.trim().isNotEmpty ?? false)
        (l10n.flightDetailPilot, track.pilotName!.trim()),
      if (!const {'3', '11', '12'}.contains(track.aircraftFaiClass?.trim()) &&
          (track.aircraftCategory?.isNotEmpty ?? false))
        (l10n.flightDetailAircraftCategory, track.aircraftCategory!),
      if (track.aircraftTrimSpeedKmh != null)
        (
          l10n.flightDetailAircraftTrimSpeed,
          '${track.aircraftTrimSpeedKmh!.toStringAsFixed(1)} km/h',
        ),
      if (track.aircraftGoalGlideRatio != null)
        (
          l10n.flightDetailAircraftGlideRatio,
          track.aircraftGoalGlideRatio!.toStringAsFixed(2),
        ),
      if (track.aircraftTandem != null)
        (
          l10n.flightDetailAircraftTandem,
          track.aircraftTandem!
              ? l10n.aircraftTandemYes
              : l10n.aircraftTandemNo,
        ),
      if (track.aircraftEngineType?.trim().isNotEmpty ?? false)
        (l10n.flightDetailAircraftEngine, track.aircraftEngineType!.trim()),
      if (score != null)
        (
          l10n.flightDetailXcScoreOptimal,
          '${score.best.points.toStringAsFixed(2)} pts · '
              '${_routeLabel(l10n, score.best.type)} · '
              '${l10n.flightDetailScoreEquation(score.best.distanceKm.toStringAsFixed(2), score.best.multiplier.toStringAsFixed(1))}',
        ),
    ];

    final values = [
      for (final cell in cells)
        _drawText(
          null,
          cell.$2,
          Offset.zero,
          fontSize: 22,
          weight: FontWeight.w600,
          color: colorScheme.onSurface,
          maxWidth: cellWidth,
          maxLines: 2,
          heightFactor: 1.35,
        ),
    ];
    final rowCount = (cells.length + 1) ~/ 2;
    final rowHeights = <double>[
      for (var row = 0; row < rowCount; row++)
        math.max(
          62.0,
          32 +
              math.max(
                values[row * 2].height,
                row * 2 + 1 < values.length ? values[row * 2 + 1].height : 0,
              ),
        ),
    ];
    final rowsHeight = rowHeights.fold<double>(0, (sum, value) => sum + value);
    final height = pad + titleHeight + 10 + rowsHeight + pad - 8;

    if (canvas == null) return top + height;

    final rect = Rect.fromLTWH(left, top, width, height);
    _paintSurface(
      canvas,
      RRect.fromRectAndRadius(rect, const Radius.circular(_cardRadius)),
      colorScheme,
    );
    _drawText(
      canvas,
      l10n.shareCardFlightSummary.toUpperCase(),
      Offset(contentLeft, top + pad - 2),
      fontSize: 21,
      weight: FontWeight.w700,
      color: colorScheme.primary,
      maxWidth: contentWidth * 0.5,
      maxLines: 1,
      letterSpacing: 1.4,
    );

    var y = top + pad + titleHeight + 10;
    for (var row = 0; row < rowCount; row++) {
      for (var column = 0; column < 2; column++) {
        final index = row * 2 + column;
        if (index >= cells.length) break;
        final x = contentLeft + column * (cellWidth + columnGap);
        _drawText(
          canvas,
          cells[index].$1.toUpperCase(),
          Offset(x, y),
          fontSize: 17,
          weight: FontWeight.w700,
          color: colorScheme.onSurfaceVariant,
          maxWidth: cellWidth,
          maxLines: 1,
          letterSpacing: 1.0,
        );
        values[index].paint(canvas, Offset(x, y + 24));
      }
      y += rowHeights[row];
    }
    return top + height;
  }

  // ── Footer ─────────────────────────────────────────────────────────────

  double _paintFooter(
    Canvas? canvas,
    FlightTrack track,
    AppLocalizations l10n,
    ColorScheme colorScheme, {
    required double left,
    required double width,
    required double top,
  }) {
    if (canvas != null) {
      canvas.drawLine(
        Offset(left, top),
        Offset(left + width, top),
        Paint()
          ..color = colorScheme.outlineVariant.withValues(alpha: 0.5)
          ..strokeWidth = 1.2,
      );
    }
    const textTop = 20.0;
    _drawText(
      canvas,
      l10n.flightShareCardFooter(track.pointCount),
      Offset(left, top + textTop),
      fontSize: 20,
      color: colorScheme.onSurfaceVariant,
      maxWidth: width * 0.6,
      maxLines: 1,
    );
    final date = _fmtDateOnly(track.lastRecordedTime);
    final datePainter = _drawText(
      null,
      date,
      Offset.zero,
      fontSize: 20,
      weight: FontWeight.w700,
      color: colorScheme.primary,
      maxLines: 1,
    );
    if (canvas != null) {
      datePainter.paint(
        canvas,
        Offset(left + width - datePainter.width, top + textTop),
      );
    }
    return top + textTop + 34;
  }

  // ── Surfaces, background and map tiles ─────────────────────────────────

  void _paintBackground(Canvas canvas, Size size, ColorScheme colorScheme) {
    if (ShareCardSettings.instance.flatDesign) {
      canvas.drawRect(Offset.zero & size, Paint()..color = colorScheme.surface);
      return;
    }
    final isDark = colorScheme.brightness == Brightness.dark;
    final accentMix = isDark ? 0.3 : 0.13;
    final secondaryMix = isDark ? 0.2 : 0.09;
    final glowAlpha = isDark ? 0.24 : 0.14;
    final rect = Offset.zero & size;
    final gradient = ui.Gradient.linear(
      rect.topLeft,
      Offset(size.width * 0.32, size.height),
      [
        Color.lerp(colorScheme.surface, colorScheme.primary, accentMix)!,
        Color.lerp(colorScheme.surface, colorScheme.surfaceContainerLow, 0.55)!,
        Color.lerp(
          colorScheme.surfaceContainer,
          colorScheme.secondary,
          secondaryMix,
        )!,
      ],
      const [0.0, 0.52, 1.0],
    );
    canvas.drawRect(rect, Paint()..shader = gradient);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(size.width * 0.94, size.height * 0.04),
          size.width * 1.1,
          [
            colorScheme.primary.withValues(alpha: glowAlpha),
            colorScheme.primary.withValues(alpha: 0),
          ],
          const [0, 1],
        ),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(size.width * 0.88, size.height * 0.48),
          size.width * 0.72,
          [
            colorScheme.secondary.withValues(alpha: glowAlpha * 0.65),
            colorScheme.secondary.withValues(alpha: 0),
          ],
          const [0, 1],
        ),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(size.width * 0.04, size.height * 0.98),
          size.width * 0.85,
          [
            colorScheme.tertiary.withValues(alpha: glowAlpha * 0.55),
            colorScheme.tertiary.withValues(alpha: 0),
          ],
          const [0, 1],
        ),
    );
  }

  void _paintSurface(
    Canvas canvas,
    RRect rrect,
    ColorScheme colorScheme, {
    bool elevated = false,
    Color? accentColor,
  }) {
    final rect = rrect.outerRect;
    final startColor = elevated
        ? colorScheme.surfaceContainerHigh
        : colorScheme.surfaceContainerLow;
    final endColor = elevated
        ? colorScheme.surfaceContainerHighest
        : colorScheme.surfaceContainer;
    final isDark = colorScheme.brightness == Brightness.dark;
    final tintAmount = isDark ? 0.07 : 0.035;
    final glassAlpha = isDark ? 0.82 : 0.76;
    final tintedStart = accentColor == null
        ? startColor
        : Color.lerp(startColor, accentColor, tintAmount)!;
    final tintedEnd = accentColor == null
        ? endColor
        : Color.lerp(endColor, accentColor, tintAmount * 0.65)!;
    final borderColor = accentColor == null
        ? colorScheme.outlineVariant
        : Color.lerp(colorScheme.outlineVariant, accentColor, 0.18)!;
    if (ShareCardSettings.instance.flatDesign) {
      final flatTinted = accentColor == null
          ? startColor
          : Color.lerp(startColor, accentColor, isDark ? 0.14 : 0.08)!;
      canvas.drawRRect(rrect, Paint()..color = flatTinted);
      canvas.drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = borderColor,
      );
      return;
    }
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = ui.Gradient.linear(rect.topLeft, rect.bottomRight, [
          tintedStart.withValues(alpha: glassAlpha),
          tintedEnd.withValues(alpha: glassAlpha * 0.9),
        ]),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = ui.Gradient.linear(rect.topCenter, rect.center, [
          Colors.white.withValues(alpha: isDark ? 0.12 : 0.2),
          Colors.white.withValues(alpha: 0),
        ]),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = borderColor.withValues(alpha: 0.9),
    );
  }

  /// Fill for tiles and inner blocks sitting on a section card.
  Color _wellFill(ColorScheme colorScheme) {
    if (ShareCardSettings.instance.flatDesign) {
      return colorScheme.surfaceContainerHigh;
    }
    final isDark = colorScheme.brightness == Brightness.dark;
    return colorScheme.surface.withValues(alpha: isDark ? 0.55 : 0.7);
  }

  Future<bool> _paintMapTiles(
    Canvas canvas,
    Rect rect, {
    required MapSource source,
    required Offset center,
    required double scale,
  }) async {
    final template = source.url;
    if (template == null || template.isEmpty) return false;
    final zoom = (math.log(scale / 256) / math.ln2)
        .floor()
        .clamp(0, source.maxZoom.floor())
        .toInt();
    final tileCount = 1 << zoom;
    final west = center.dx - rect.width / (2 * scale);
    final east = center.dx + rect.width / (2 * scale);
    final north = center.dy - rect.height / (2 * scale);
    final south = center.dy + rect.height / (2 * scale);
    final minX = (west * tileCount).floor().clamp(0, tileCount - 1).toInt();
    final maxX = (east * tileCount).floor().clamp(0, tileCount - 1).toInt();
    final minY = (north * tileCount).floor().clamp(0, tileCount - 1).toInt();
    final maxY = (south * tileCount).floor().clamp(0, tileCount - 1).toInt();
    if ((maxX - minX + 1) * (maxY - minY + 1) > 64) return false;

    final coordinates = [
      for (var x = minX; x <= maxX; x++)
        for (var y = minY; y <= maxY; y++) (x: x, y: y),
    ];
    final tiles = await Future.wait(
      coordinates.map((coordinate) async {
        final x = coordinate.x;
        final y = coordinate.y;
        final url = template
            .replaceAll('{z}', '$zoom')
            .replaceAll('{x}', '$x')
            .replaceAll('{y}', '$y');
        try {
          final response = await MapTileCacheService.instance.httpClient
              .get(Uri.parse(url))
              .timeout(const Duration(seconds: 8));
          if (response.statusCode != 200 ||
              response.bodyBytes.isEmpty ||
              response.bodyBytes.length > 10 * 1024 * 1024) {
            return null;
          }
          final codec = await ui.instantiateImageCodec(response.bodyBytes);
          try {
            final frame = await codec.getNextFrame();
            return (x: x, y: y, image: frame.image);
          } finally {
            codec.dispose();
          }
        } catch (_) {
          return null;
        }
      }),
    );

    var paintedAny = false;
    final tileSize = scale / tileCount;
    for (final tile in tiles) {
      if (tile == null) continue;
      final destination = Rect.fromLTWH(
        rect.center.dx + (tile.x / tileCount - center.dx) * scale,
        rect.center.dy + (tile.y / tileCount - center.dy) * scale,
        tileSize,
        tileSize,
      );
      try {
        canvas.drawImageRect(
          tile.image,
          Rect.fromLTWH(
            0,
            0,
            tile.image.width.toDouble(),
            tile.image.height.toDouble(),
          ),
          destination,
          Paint()..filterQuality = FilterQuality.medium,
        );
        paintedAny = true;
      } finally {
        tile.image.dispose();
      }
    }
    return paintedAny;
  }

  Offset _sourceWorldCoordinate(
    double latitude,
    double longitude,
    MapSource source,
  ) {
    final coordinate = source.requiresGcjShift
        ? Gcj02.wgsToGcj(latitude, longitude)
        : [latitude, longitude];
    final lat = coordinate[0].clamp(-85.05112878, 85.05112878) * math.pi / 180;
    final lon = coordinate[1].clamp(-180.0, 180.0);
    final sinLatitude = math.sin(lat);
    final y =
        0.5 - math.log((1 + sinLatitude) / (1 - sinLatitude)) / (4 * math.pi);
    return Offset((lon + 180) / 360, y.clamp(0.0, 1.0));
  }

  Color _altitudeColor(double t) {
    const stops = <Color>[
      Color(0xFF3B82F6), // low  – blue
      Color(0xFF22D3EE), // cyan
      Color(0xFF39D98A), // green
      Color(0xFFFACC15), // amber
      Color(0xFFF97316), // high – orange
    ];
    final x = t.clamp(0.0, 1.0) * (stops.length - 1);
    final i = x.floor().clamp(0, stops.length - 2);
    return Color.lerp(stops[i], stops[i + 1], x - i)!;
  }

  // ── Text and line helpers ──────────────────────────────────────────────

  /// Lays out (and, when [canvas] is non-null, paints) a run of text.
  ///
  /// Always returns the painter so callers can measure in the first pass and
  /// reuse the exact same layout when painting.
  TextPainter _drawText(
    Canvas? canvas,
    String text,
    Offset offset, {
    required double fontSize,
    required Color color,
    FontWeight weight = FontWeight.w500,
    double? maxWidth,
    int maxLines = 1,
    double heightFactor = 1.2,
    double letterSpacing = 0,
    Shadow? shadow,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: weight,
          height: heightFactor,
          letterSpacing: letterSpacing,
          shadows: shadow == null ? null : [shadow],
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: maxLines,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth ?? (_w - offset.dx - 40));
    if (canvas != null) painter.paint(canvas, offset);
    return painter;
  }

  void _dashedLine(
    Canvas canvas,
    Offset from,
    Offset to,
    Paint paint, {
    double dash = 10,
    double gap = 8,
  }) {
    final total = (to - from).distance;
    if (total <= 0) return;
    final direction = (to - from) / total;
    var drawn = 0.0;
    while (drawn < total) {
      final end = math.min(drawn + dash, total);
      canvas.drawLine(from + direction * drawn, from + direction * end, paint);
      drawn = end + gap;
    }
  }

  // ── Formatting helpers ─────────────────────────────────────────────────

  String? _pilotLine(FlightTrack track, AppLocalizations l10n) {
    final pilot = track.pilotName?.trim();
    final aircraft = [
      track.aircraftManufacturer,
      track.aircraftModel,
    ].where((value) => value != null && value.trim().isNotEmpty).join(' ');
    final details = [
      if (pilot != null && pilot.isNotEmpty) pilot,
      if (aircraft.isNotEmpty) aircraft,
    ];
    if (details.isEmpty) return null;
    return l10n.shareCardPilotLine(details.join(' · '));
  }

  String? _telemetryLine(FlightTrack track, AppLocalizations l10n) {
    final samples = track.samples;
    if (samples.isEmpty) return null;
    final data = samples.last.data;
    final parts = <String>[
      ?_formatCoordinates(track.landingLatitude, track.landingLongitude),
      if ((data.gpsAccuracy ?? 0) > 0)
        '${l10n.dataMonitorGpsAccuracy} ±${data.gpsAccuracy!.toStringAsFixed(1)} m',
      if (data.windSpeed > 0)
        '${l10n.dataMonitorWindSpeed} ${data.windSpeed.toStringAsFixed(1)} km/h',
      if ((data.pressure ?? 0) > 0)
        '${l10n.dataMonitorPressure} ${data.pressure!.toStringAsFixed(0)} hPa',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  static String _fmtKm(double meters) =>
      '${(meters / 1000).toStringAsFixed(2)} km';

  static String _legsLine(List<double> legsM) {
    if (legsM.isEmpty) return '—';
    final total = legsM.fold<double>(0, (sum, leg) => sum + leg);
    return legsM
        .map((value) {
          final label = value >= 1000
              ? '${(value / 1000).toStringAsFixed(2)} km'
              : '${value.round()} m';
          return total > 0 ? '$label (${_percent1(value / total)}%)' : label;
        })
        .join('  ·  ');
  }

  static String _percent0(double ratio) => (ratio * 100).toStringAsFixed(0);

  static String _percent1(double ratio) => (ratio * 100).toStringAsFixed(1);

  /// Prefixes the closing gap to a triangle's legs line.
  static String _withClosingLine(
    AppLocalizations l10n,
    double closingM,
    String legs,
  ) {
    if (closingM <= 0) return legs;
    final closing = l10n.flightDetailClosingValue('${closingM.round()} m');
    return legs == '—' ? closing : '$closing  ·  $legs';
  }

  static String _fmtDistanceShort(double meters) => meters >= 1000
      ? '${(meters / 1000).toStringAsFixed(meters % 1000 == 0 ? 0 : 1)} km'
      : '${meters.round()} m';

  static String _fmtDateOnly(DateTime t) {
    final local = t.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)}';
  }

  static String _fmtClock(DateTime t) {
    final local = t.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.hour)}:${two(local.minute)}:${two(local.second)}';
  }

  static String _dateRange(FlightTrack track) {
    final start = track.firstRecordedTime.toLocal();
    final day = _fmtDateOnly(start);
    final from = _fmtClock(start);
    if (track.endTime == null) return '$day · $from';
    return '$day · $from – ${_fmtClock(track.lastRecordedTime)}';
  }

  static String _fmtDurationShort(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes % 60;
    if (hours > 0) return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
    return '${minutes}m';
  }

  static String _fmtDurationFull(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final hours = d.inHours;
    final minutes = d.inMinutes % 60;
    final seconds = d.inSeconds % 60;
    return hours > 0
        ? '${hours}h ${two(minutes)}m ${two(seconds)}s'
        : '${two(minutes)}m ${two(seconds)}s';
  }

  static String? _formatCoordinates(double? latitude, double? longitude) {
    if (latitude == null || longitude == null) return null;
    final northSouth = latitude >= 0 ? 'N' : 'S';
    final eastWest = longitude >= 0 ? 'E' : 'W';
    return '${latitude.abs().toStringAsFixed(4)}°$northSouth, '
        '${longitude.abs().toStringAsFixed(4)}°$eastWest';
  }

  static String _fmtDateTime(DateTime t) =>
      '${_fmtDateOnly(t)} ${_fmtClock(t)}';

  /// Site name, coordinates and altitude of one end of the flight.
  static String _endpointLine(
    String? site,
    double? latitude,
    double? longitude,
    double? altitudeM,
  ) {
    final name = site?.trim();
    final coordinate = _formatCoordinates(latitude, longitude);
    final parts = <String>[
      if (name != null && name.isNotEmpty) name,
      ?coordinate,
      if (altitudeM != null) '${altitudeM.round()} m',
    ];
    return parts.isEmpty ? '—' : parts.join(' · ');
  }

  /// FAI class, make/model and nickname of the aircraft, when known.
  String _aircraftLine(FlightTrack track, AppLocalizations l10n) {
    final manufacturerModel = [
      track.aircraftManufacturer,
      track.aircraftModel,
    ].where((value) => value != null && value.trim().isNotEmpty).join(' ');
    final parts = <String>[
      if (track.aircraftFaiClass?.trim().isNotEmpty ?? false)
        aircraftFaiClassLabel(l10n, track.aircraftFaiClass!.trim()),
      if (manufacturerModel.isNotEmpty) manufacturerModel,
      if (track.aircraftName?.trim().isNotEmpty ?? false)
        track.aircraftName!.trim(),
    ];
    return parts.isEmpty ? '—' : parts.join(' · ');
  }

  String _routeLabel(AppLocalizations l10n, XcRouteType type) => switch (type) {
    XcRouteType.threeTurnpoint => l10n.flightDetailRouteThreeTurnpoint,
    XcRouteType.flatTriangle => l10n.flightDetailRouteFlatTriangle,
    XcRouteType.faiTriangle => l10n.flightDetailRouteFaiTriangle,
  };
}

/// One inner card of the route section: a title, an optional rule badge or
/// trailing note, a proportional leg bar and the wrapped legs line.
class _RouteBlock {
  const _RouteBlock({
    required this.title,
    required this.trailing,
    required this.body,
    required this.accent,
    this.badge,
    this.badgeBackground,
    this.badgeForeground,
    this.segments = const [],
    this.segmentColors = const [],
  });

  final String title;
  final String trailing;

  /// Rule verdict pill (FAI 28% shape, flat 20% closing).
  final String? badge;
  final Color? badgeBackground;
  final Color? badgeForeground;

  final String body;
  final Color accent;

  /// Leg lengths used for the proportional bar.
  final List<double> segments;
  final List<Color> segmentColors;
}
