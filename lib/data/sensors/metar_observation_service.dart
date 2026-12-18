import 'dart:math' as math;

import '../geo_math.dart';
import 'qnh_service.dart';
import 'qnh_report.dart';
import 'metar_observation.dart';

/// Fetches decoded METAR observations around a position.
///
/// The upstream endpoint only resolves the nearest station for one point, so
/// this samples the centre plus four nearby offsets and de-duplicates the
/// stations that come back. Results are cached briefly.
class MetarObservationService {
  MetarObservationService({QnhService? qnhService, DateTime Function()? now})
    : _qnh = qnhService ?? QnhService(),
      _now = now ?? DateTime.now;

  static final MetarObservationService instance = MetarObservationService();

  final QnhService _qnh;
  final DateTime Function() _now;
  final Map<String, _CachedMetars> _cache = {};

  static const Duration _cacheTtl = Duration(minutes: 10);

  /// Returns up to five nearby METAR observations, nearest first.
  Future<List<MetarObservation>> fetchNearby({
    required double lat,
    required double lon,
    double radiusDeg = 0.45,
  }) async {
    final cacheKey = '${lat.toStringAsFixed(1)},${lon.toStringAsFixed(1)}';
    final cached = _cache[cacheKey];
    if (cached != null && _now().difference(cached.fetchedAt) < _cacheTtl) {
      return cached.observations;
    }

    final cosLat = math.cos(lat.abs().clamp(0.0, 80.0) * math.pi / 180);
    final dLon = radiusDeg / (cosLat > 0.2 ? cosLat : 0.2);
    final samples = <(double, double)>[
      (lat, lon),
      (lat + radiusDeg, lon),
      (lat - radiusDeg, lon),
      (lat, lon + dLon),
      (lat, lon - dLon),
    ];

    final reports = await Future.wait(
      samples.map((s) async {
        try {
          final r = await _qnh.fetchNearest(
            latitude: s.$1,
            longitude: s.$2,
            preferred: QnhSource.metar,
          );
          return r.source == QnhSource.metar ? r : null;
        } catch (_) {
          return null;
        }
      }),
    );

    final seen = <String>{};
    final entries = <(MetarObservation, double)>[];
    for (final report in reports) {
      if (report == null) continue;
      final raw = report.rawMetar ?? report.station;
      final obs = MetarObservation.tryParse(
        raw,
        fallbackTime: report.observedAt,
        latitude: report.latitude,
        longitude: report.longitude,
      );
      if (obs == null) continue;
      if (!seen.add(obs.stationCode)) continue;
      final distance = report.latitude != null && report.longitude != null
          ? GeoMath.distanceMeters(
              lat,
              lon,
              report.latitude!,
              report.longitude!,
            )
          : double.infinity;
      entries.add((obs, distance));
    }
    entries.sort((a, b) => a.$2.compareTo(b.$2));
    final result = entries.take(5).map((e) => e.$1).toList(growable: false);
    _cache[cacheKey] = _CachedMetars(_now(), result);
    return result;
  }
}

class _CachedMetars {
  const _CachedMetars(this.fetchedAt, this.observations);
  final DateTime fetchedAt;
  final List<MetarObservation> observations;
}
