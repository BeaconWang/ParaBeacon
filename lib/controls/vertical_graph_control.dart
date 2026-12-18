import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/flight_data.dart';
import '../data/flight_data_provider.dart';
import '../data/flight_recorder.dart';
import 'decimal_places.dart';

/// A live altitude and vertical-acceleration history graph inspired by
/// XCTrack's Vertical graph widget.
///
/// It shows the most recent [intervalSeconds] of recorded altitude samples and
/// overlays vertical acceleration derived from the change in vertical speed.
/// While a flight is active it follows the current track and appends the latest
/// live snapshot on each recorder update.
/// After landing it keeps showing the last completed track until another flight
/// starts.
class VerticalGraphControl extends StatelessWidget {
  final double intervalSeconds;
  final double verticalStep;
  final double dotSize;
  final bool showVerticalAcceleration;
  final double verticalAccelerationFillOpacity;

  const VerticalGraphControl({
    super.key,
    this.intervalSeconds = 60.0,
    this.verticalStep = 10.0,
    this.dotSize = 2.6,
    this.showVerticalAcceleration = true,
    this.verticalAccelerationFillOpacity = 30.0,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: FlightRecorder.instance,
      builder: (context, _) {
        // Read the transformed data without subscribing to it: the recorder
        // already rebuilds this graph once per stored sample, so a 10-50 Hz
        // sensor feed cannot rebuild it (and re-slice the track) on every tick.
        final liveData = FlightDataProvider.transformerOf(context).data;
        final recorder = FlightRecorder.instance;
        final currentTrack = recorder.currentTrack;
        final track = currentTrack ?? recorder.lastCompletedTrack;
        return CustomPaint(
          painter: _VerticalGraphPainter(
            samples: _visibleSamples(
              track,
              currentTrack == null ? null : liveData,
              intervalSeconds,
            ),
            intervalSeconds: intervalSeconds,
            verticalStep: verticalStep,
            dotSize: dotSize,
            showVerticalAcceleration: showVerticalAcceleration,
            verticalAccelerationFillOpacity: verticalAccelerationFillOpacity,
            altitudePrecision: DecimalPlacesScope.rangeOf(
              context,
              'altitudeDecimals',
            ),
            accelerationPrecision: DecimalPlacesScope.rangeOf(
              context,
              'accelerationDecimals',
            ),
            theme: Theme.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          ),
          child: const SizedBox.expand(),
        );
      },
    );
  }

  /// Long intervals can cover thousands of samples; cap the painted points
  /// while always keeping the newest one.
  static const int _maxGraphSamples = 900;

  /// The visible tail of [track] plus, while recording, the newest live
  /// snapshot. Only the windowed slice is copied, so the cost is bounded by the
  /// graph interval instead of the whole flight.
  static List<FlightSample> _visibleSamples(
    FlightTrack? track,
    FlightData? liveData,
    double intervalSeconds,
  ) {
    final all = track?.samples;
    if (all == null || all.isEmpty) {
      if (liveData == null) return const [];
      return [
        FlightSample(
          time: liveData.timestamp ?? DateTime.now(),
          data: liveData,
        ),
      ];
    }

    final liveSample = liveData == null
        ? null
        : FlightSample(
            time: liveData.timestamp ?? DateTime.now(),
            data: liveData,
          );
    final includeLive =
        liveSample != null && liveSample.time.isAfter(all.last.time);
    final windowEnd = includeLive ? liveSample.time : all.last.time;
    final cutoff = windowEnd.subtract(
      Duration(
        milliseconds: (intervalSeconds.clamp(1.0, 3600.0) * 1000).round(),
      ),
    );

    final start = _firstSampleAtOrAfter(all, cutoff);
    // Keep one sample of lead-in so the line reaches the window edge.
    final first = start > 0 ? start - 1 : 0;
    final visible = [...all.sublist(first)];
    if (includeLive) visible.add(liveSample);
    return _thin(visible);
  }

  /// Index of the first sample at or after [cutoff]. Samples are time-ordered,
  /// so this is a binary search rather than a full scan.
  static int _firstSampleAtOrAfter(
    List<FlightSample> samples,
    DateTime cutoff,
  ) {
    var low = 0;
    var high = samples.length;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (samples[mid].time.isBefore(cutoff)) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }

  /// Thins an over-long window by even stride, preserving the newest sample.
  static List<FlightSample> _thin(List<FlightSample> samples) {
    if (samples.length <= _maxGraphSamples) return samples;
    final step = (samples.length - 1) / (_maxGraphSamples - 1);
    return [
      for (var i = 0; i < _maxGraphSamples - 1; i++)
        samples[(i * step).floor()],
      samples.last,
    ];
  }
}

class _VerticalGraphPainter extends CustomPainter {
  final List<FlightSample> samples;
  final double intervalSeconds;
  final double verticalStep;
  final double dotSize;
  final bool showVerticalAcceleration;
  final double verticalAccelerationFillOpacity;
  final DecimalPlaceRange? altitudePrecision;
  final DecimalPlaceRange? accelerationPrecision;
  final ThemeData theme;
  final TextScaler textScaler;

  _VerticalGraphPainter({
    required this.samples,
    required this.intervalSeconds,
    required this.verticalStep,
    required this.dotSize,
    required this.showVerticalAcceleration,
    required this.verticalAccelerationFillOpacity,
    required this.altitudePrecision,
    required this.accelerationPrecision,
    required this.theme,
    required this.textScaler,
  });

  double _verticalAccelerationFor(
    FlightSample current,
    FlightSample previous,
    FlightSample beforePrevious,
  ) {
    final currentDt =
        current.time.difference(previous.time).inMilliseconds / 1000.0;
    final previousDt =
        previous.time.difference(beforePrevious.time).inMilliseconds / 1000.0;
    if (currentDt <= 0 || previousDt <= 0) return 0.0;

    final currentVerticalSpeed =
        (current.data.verticalSpeed + previous.data.verticalSpeed) / 2.0;
    final previousVerticalSpeed =
        (previous.data.verticalSpeed + beforePrevious.data.verticalSpeed) / 2.0;
    return (currentVerticalSpeed - previousVerticalSpeed) /
        ((currentDt + previousDt) / 2.0);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final background = Paint()
      ..color = theme.colorScheme.surfaceContainerHighest;
    canvas.drawRect(Offset.zero & size, background);
    if (samples.length < 2 || size.width <= 0 || size.height <= 0) {
      _drawEmpty(canvas, size);
      return;
    }

    // Plot margins match the design mock (44 / 10 / 12 / 22).
    const left = 44.0;
    const right = 10.0;
    const top = 12.0;
    const bottom = 22.0;
    final graph = Rect.fromLTRB(
      left,
      top,
      math.max(left + 1, size.width - right),
      math.max(top + 1, size.height - bottom),
    );

    var minAltitude = samples.first.data.altitude;
    var maxAltitude = minAltitude;
    for (final sample in samples.skip(1)) {
      minAltitude = math.min(minAltitude, sample.data.altitude);
      maxAltitude = math.max(maxAltitude, sample.data.altitude);
    }

    final step = verticalStep.clamp(1.0, 5000.0).toDouble();
    final range = math.max(step, maxAltitude - minAltitude);
    final center = (minAltitude + maxAltitude) / 2.0;
    final graphMin = ((center - range / 2) / step).floor() * step;
    final graphMax = ((center + range / 2) / step).ceil() * step;
    final altitudeSpan = math.max(step, graphMax - graphMin);

    final accelerationValues = <double>[];
    if (showVerticalAcceleration) {
      accelerationValues.addAll(const <double>[0.0, 0.0]);
      for (var i = 2; i < samples.length; i++) {
        accelerationValues.add(
          _verticalAccelerationFor(samples[i], samples[i - 1], samples[i - 2]),
        );
      }
    }
    final accelerationAbsMax = accelerationValues
        .map((value) => value.abs())
        .fold<double>(0.0, math.max);
    // Keep the acceleration trace readable even when the current flight is
    // smooth, while allowing stronger manoeuvres to expand the right axis.
    final accelerationScale = math.max(1.0, accelerationAbsMax * 1.15);

    // Fixed semantic palette from the design mock instead of theme roles: the
    // theme presets recolour `primary` / `secondary` / `tertiary` (amber, cyan,
    // orange …), which would break the altitude-is-sky / acceleration-is-violet
    // reading convention.
    final isDark = theme.brightness == Brightness.dark;
    final altitudeColor = isDark
        ? const Color(0xFF38BDF8)
        : const Color(0xFF0284C7);
    final accelerationColor = isDark
        ? const Color(0xFFC084FC)
        : const Color(0xFF9333EA);
    final dotColor = isDark ? const Color(0xFF34D399) : const Color(0xFF059669);
    final labelColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);

    final gridPaint = Paint()
      ..color = (isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A))
          .withAlpha(31)
      ..strokeWidth = 1;
    final labelStyle =
        theme.textTheme.labelSmall?.copyWith(
          color: labelColor,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ) ??
        TextStyle(color: labelColor, fontSize: 10, fontWeight: FontWeight.w600);
    final accelerationLabelStyle = labelStyle.copyWith(
      color: accelerationColor,
    );
    final labelPaint = TextPainter(
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    );

    for (
      var altitude = graphMin;
      altitude <= graphMax + step / 2;
      altitude += step
    ) {
      final y =
          graph.bottom - ((altitude - graphMin) / altitudeSpan) * graph.height;
      canvas.drawLine(Offset(graph.left, y), Offset(graph.right, y), gridPaint);
      labelPaint.text = TextSpan(
        text: formatDecimalValue(
          altitude,
          autoDecimals: 0,
          range: altitudePrecision,
        ),
        style: labelStyle,
      );
      labelPaint.layout(maxWidth: left - 4);
      labelPaint.paint(
        canvas,
        Offset(left - labelPaint.width - 6, y - labelPaint.height / 2),
      );
    }

    if (showVerticalAcceleration) {
      final accelerationMaxLabel = TextPainter(
        text: TextSpan(
          text:
              '+${formatDecimalValue(accelerationScale, autoDecimals: 1, range: accelerationPrecision)}',
          style: accelerationLabelStyle,
        ),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout();
      final accelerationZeroLabel = TextPainter(
        text: TextSpan(
          text: formatDecimalValue(
            0,
            autoDecimals: 0,
            range: accelerationPrecision,
          ),
          style: accelerationLabelStyle,
        ),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout();
      final accelerationMinLabel = TextPainter(
        text: TextSpan(
          text:
              '-${formatDecimalValue(accelerationScale, autoDecimals: 1, range: accelerationPrecision)}',
          style: accelerationLabelStyle,
        ),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout();
      accelerationMaxLabel.paint(
        canvas,
        Offset(graph.right - accelerationMaxLabel.width, graph.top),
      );
      accelerationZeroLabel.paint(
        canvas,
        Offset(
          graph.right - accelerationZeroLabel.width,
          graph.center.dy - accelerationZeroLabel.height / 2,
        ),
      );
      accelerationMinLabel.paint(
        canvas,
        Offset(
          graph.right - accelerationMinLabel.width,
          graph.bottom - accelerationMinLabel.height,
        ),
      );
    }

    final intervalLabel = TextPainter(
      text: TextSpan(text: '${intervalSeconds.round()}s', style: labelStyle),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout();
    final zeroLabel = TextPainter(
      text: TextSpan(text: '0s', style: labelStyle),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout();
    intervalLabel.paint(canvas, Offset(graph.left, graph.bottom + 2));
    zeroLabel.paint(
      canvas,
      Offset(graph.right - zeroLabel.width, graph.bottom + 2),
    );

    // Keep the horizontal axis fixed: the right edge is always 0 seconds and
    // the left edge is always the configured interval (60s by default). Older
    // samples therefore occupy only the visible portion instead of stretching
    // to fill the graph.
    final windowMs = (intervalSeconds.clamp(1.0, 3600.0) * 1000.0)
        .round()
        .toDouble();
    final windowEnd = samples.last.time;
    Offset point(FlightSample sample) {
      final ageMs = windowEnd.difference(sample.time).inMilliseconds;
      final x =
          graph.left + (1.0 - (ageMs / windowMs).clamp(0.0, 1.0)) * graph.width;
      final y =
          graph.bottom -
          ((sample.data.altitude - graphMin) / altitudeSpan).clamp(0.0, 1.0) *
              graph.height;
      return Offset(x, y);
    }

    Offset accelerationPoint(int index) {
      final sample = samples[index];
      final ageMs = windowEnd.difference(sample.time).inMilliseconds;
      final x =
          graph.left + (1.0 - (ageMs / windowMs).clamp(0.0, 1.0)) * graph.width;
      final acceleration = accelerationValues[index];
      final y =
          graph.center.dy -
          (acceleration / accelerationScale).clamp(-1.0, 1.0) *
              graph.height /
              2.0;
      return Offset(x, y);
    }

    if (showVerticalAcceleration) {
      final baseline = graph.center.dy;
      final fillAlpha =
          (verticalAccelerationFillOpacity.clamp(0.0, 100.0) * 2.55).round();
      final positiveFill = Paint()
        ..color = const Color(0xFF10B981).withAlpha(fillAlpha)
        ..style = PaintingStyle.fill;
      final negativeFill = Paint()
        ..color = const Color(0xFFEF4444).withAlpha(fillAlpha)
        ..style = PaintingStyle.fill;

      Offset baselinePoint(double x) => Offset(x, baseline);
      for (var i = 1; i < accelerationValues.length; i++) {
        final previousValue = accelerationValues[i - 1];
        final currentValue = accelerationValues[i];
        final previousPoint = accelerationPoint(i - 1);
        final currentPoint = accelerationPoint(i);
        final previousBaseline = baselinePoint(previousPoint.dx);
        final currentBaseline = baselinePoint(currentPoint.dx);

        if (previousValue == 0.0 ||
            currentValue == 0.0 ||
            previousValue.sign == currentValue.sign) {
          final fill = (previousValue + currentValue) >= 0
              ? positiveFill
              : negativeFill;
          final area = Path()
            ..moveTo(previousPoint.dx, baseline)
            ..lineTo(previousPoint.dx, previousPoint.dy)
            ..lineTo(currentPoint.dx, currentPoint.dy)
            ..lineTo(currentPoint.dx, baseline)
            ..close();
          canvas.drawPath(area, fill);
          continue;
        }

        final fraction = previousValue / (previousValue - currentValue);
        final crossingX =
            previousPoint.dx + (currentPoint.dx - previousPoint.dx) * fraction;
        final crossing = baselinePoint(crossingX);
        final previousFill = previousValue > 0 ? positiveFill : negativeFill;
        final currentFill = currentValue > 0 ? positiveFill : negativeFill;
        final previousArea = Path()
          ..moveTo(previousBaseline.dx, previousBaseline.dy)
          ..lineTo(previousPoint.dx, previousPoint.dy)
          ..lineTo(crossing.dx, crossing.dy)
          ..close();
        final currentArea = Path()
          ..moveTo(crossing.dx, crossing.dy)
          ..lineTo(currentPoint.dx, currentPoint.dy)
          ..lineTo(currentBaseline.dx, currentBaseline.dy)
          ..close();
        canvas.drawPath(previousArea, previousFill);
        canvas.drawPath(currentArea, currentFill);
      }

      final accelerationLine = Path();
      for (var i = 0; i < accelerationValues.length; i++) {
        final p = accelerationPoint(i);
        if (i == 0) {
          accelerationLine.moveTo(p.dx, p.dy);
        } else {
          accelerationLine.lineTo(p.dx, p.dy);
        }
      }
      canvas.drawPath(
        accelerationLine,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..strokeJoin = StrokeJoin.round
          ..color = accelerationColor,
      );
    }

    final line = Path();
    for (var i = 0; i < samples.length; i++) {
      final p = point(samples[i]);
      if (i == 0) {
        line.moveTo(p.dx, p.dy);
      } else {
        line.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeJoin = StrokeJoin.round
        ..color = altitudeColor,
    );

    final dotPaint = Paint()..color = dotColor;
    final radius = dotSize.clamp(1.0, 10.0).toDouble();
    for (final sample in samples) {
      canvas.drawCircle(point(sample), radius, dotPaint);
    }
  }

  void _drawEmpty(Canvas canvas, Size size) {
    final isDark = theme.brightness == Brightness.dark;
    final text = TextPainter(
      text: TextSpan(
        text: 'Waiting for flight data',
        style: (theme.textTheme.bodySmall ?? const TextStyle()).copyWith(
          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout(maxWidth: size.width);
    text.paint(
      canvas,
      Offset((size.width - text.width) / 2, (size.height - text.height) / 2),
    );
  }

  @override
  bool shouldRepaint(covariant _VerticalGraphPainter oldDelegate) {
    return oldDelegate.samples != samples ||
        oldDelegate.intervalSeconds != intervalSeconds ||
        oldDelegate.verticalStep != verticalStep ||
        oldDelegate.dotSize != dotSize ||
        oldDelegate.showVerticalAcceleration != showVerticalAcceleration ||
        oldDelegate.verticalAccelerationFillOpacity !=
            verticalAccelerationFillOpacity ||
        oldDelegate.textScaler != textScaler ||
        oldDelegate.theme != theme;
  }
}
