import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../airspace_index.dart' as geo;
import 'airspace_alert_geometry.dart';
import 'airspace_alert_suppression.dart';
import 'airspace_alert_zone.dart';

/// Alert tiers, in ascending urgency.
///
/// The ordering of this enum *is* the priority used by the engine: when several
/// volumes qualify, the highest tier wins and ties are broken by distance.
enum AirspaceAlertTier {
  /// Neither proximity nor intrusion thresholds are met.
  clear,

  /// Horizontal distance to the nearest boundary is inside the far-proximity
  /// threshold and the vertical clearance is inside the altitude band.
  approaching,

  /// As [approaching], but the current track/speed (or vertical speed)
  /// projects entry within ~30 seconds.
  imminent,

  /// Horizontally inside the volume *and* within its vertical band.
  inside;

  /// Whether this tier needs the pilot's attention.
  bool get isAlert => this != AirspaceAlertTier.clear;

  /// Whether the banner should be rendered.
  bool get showsBanner => this != AirspaceAlertTier.clear;
}

/// Which altitude the alert compared the airspace band against.
///
/// The zone bands are metres MSL, so the source only decides which measurement
/// is treated as "the" MSL altitude and what the banner labels it.
enum AirspaceAltitudeSource {
  /// Barometric altitude when available, else GPS, else the effective MSL.
  automatic,

  /// Barometric (QNH-corrected) altitude only.
  barometric,

  /// GPS geometric altitude only.
  gps;

  bool get isBarometric => this == AirspaceAltitudeSource.barometric;
}

/// Why the engine produced [AirspaceAlertTier.clear].
enum AirspaceAlertBlockReason {
  /// No blocking — either an alert is active or nothing was near.
  none,

  /// The feature is switched off in settings.
  disabled,

  /// No GPS fix, or the last fix has no usable position.
  noFix,

  /// The reported horizontal accuracy is worse than the configured limit.
  poorAccuracy,

  /// No airspace volume is loaded/enabled.
  noAirspace,
}

/// Altitude-source resolution used by the engine and exposed in the state.
@immutable
class AltitudeResolution {
  const AltitudeResolution({
    required this.altitudeMslM,
    required this.source,
    required this.label,
  });

  /// The MSL altitude actually compared against the airspace band.
  final double altitudeMslM;

  /// User configuration that produced [altitudeMslM].
  final AirspaceAltitudeSource source;

  /// Which feed [altitudeMslM] came from (`baro` / `gps` / `msl`).
  final String label;

  static const AltitudeResolution unavailable = AltitudeResolution(
    altitudeMslM: 0,
    source: AirspaceAltitudeSource.automatic,
    label: 'msl',
  );
}

/// One telemetry snapshot, decoupled from [FlightData] so the engine can be
/// driven by ticks, replay, tests, or a background stream.
@immutable
class AirspaceAlertInput {
  const AirspaceAlertInput({
    required this.latitude,
    required this.longitude,
    required this.altitudeMslM,
    this.altitudeSource = AirspaceAltitudeSource.automatic,
    this.altitudeLabel = 'msl',
    this.groundSpeedKmh = 0,
    this.trackDeg = 0,
    this.verticalSpeedMps = 0,
    this.hasFix = true,
    this.hasTrack = true,
    this.gpsAccuracyM,
    this.timestamp,
  });

  /// WGS-84 position.
  final double latitude;
  final double longitude;

  /// MSL altitude already resolved to the active altitude reference.
  final double altitudeMslM;

  /// Configuration behind [altitudeMslM].
  final AirspaceAltitudeSource altitudeSource;

  /// Feed that produced [altitudeMslM] (`baro`, `gps` or `msl`).
  final String altitudeLabel;

  /// Ground speed in km/h.
  final double groundSpeedKmh;

  /// Track/heading over ground in degrees (0 = north).
  final double trackDeg;

  /// Climb/sink rate in m/s (positive = climbing).
  final double verticalSpeedMps;

  /// Whether a GPS fix is present.
  final bool hasFix;

  /// Whether [trackDeg] is meaningful (a stationary receiver reports 0/N).
  final bool hasTrack;

  /// Reported horizontal accuracy in metres, when known.
  final double? gpsAccuracyM;

  /// Sample time; used for schedules and suppression, and by tests.
  final DateTime? timestamp;

  AltitudeResolution get altitude => AltitudeResolution(
    altitudeMslM: altitudeMslM,
    source: altitudeSource,
    label: altitudeLabel,
  );

  bool get hasUsablePosition =>
      hasFix && latitude.isFinite && longitude.isFinite && latitude.abs() <= 90;
}

/// User-tunable alert behaviour.
@immutable
class AirspaceAlertSettings {
  const AirspaceAlertSettings({
    this.enabled = true,
    this.farProximityM = 1500,
    this.verticalBandM = 300,
    this.imminentSeconds = 30,
    this.snoozeDuration = const Duration(minutes: 15),
    this.minimumSpeedForEtaKmh = 5,
    this.maxGpsAccuracyM = 100,
    this.muteAlarm = false,
    this.respectVarioMute = true,
    this.alarmRepeatInterval = const Duration(seconds: 3),
    this.duckVario = true,
    this.varioDuckLevel = 0.35,
    this.hideZonesAboveMslM,
    this.altitudeSource = AirspaceAltitudeSource.automatic,
    this.voiceEnabled = true,
    this.voiceApproaching = false,
    this.voiceExited = true,
    this.voiceRepeatInterval = const Duration(seconds: 12),
  });

  /// Master switch.
  final bool enabled;

  /// Horizontal distance (metres) at which the "approaching" tier starts.
  final double farProximityM;

  /// Vertical clearance (metres) that still counts as "near the band".
  ///
  /// A zone only warns when the aircraft is close *both* horizontally and
  /// vertically — flying at 3000 m over a surface CTR does not spam alerts.
  final double verticalBandM;

  /// ETA (seconds) below which [AirspaceAlertTier.imminent] escalates.
  final int imminentSeconds;

  /// How long the banner's snooze action silences a volume.
  final Duration snoozeDuration;

  /// Below this ground speed the track is not projected (thermalling, ground
  /// handling), so only the plain proximity tier can fire.
  final double minimumSpeedForEtaKmh;

  /// Fixes worse than this horizontal accuracy are ignored.
  final double maxGpsAccuracyM;

  /// Silences the audio alarm (the banner keeps working).
  final bool muteAlarm;

  /// Also inherit the vario's mute switch, so the pilot who muted the vario for
  /// a phone call is not surprised by an intrusion siren.
  final bool respectVarioMute;

  /// Repeat period of the continuous intrusion alarm.
  final Duration alarmRepeatInterval;

  /// Lower the vario while the alarm sounds, so the two do not fight.
  final bool duckVario;

  /// Vario attenuation applied while the alarm is sounding (0..1).
  final double varioDuckLevel;

  /// When set, volumes whose *floor* is above this MSL altitude are ignored
  /// (the map's "hide airspaces above" filter).
  final double? hideZonesAboveMslM;

  /// Which altitude feed is compared against the zone bands.
  final AirspaceAltitudeSource altitudeSource;

  /// Speak the warnings on-device (offline TTS) instead of only sounding the
  /// alarm, so the pilot can stay heads-up.
  final bool voiceEnabled;

  /// Also announce the *approaching* tier once when entering the proximity
  /// band. Off by default: it fires much more often than the other two tiers.
  final bool voiceApproaching;

  /// Announce once when the aircraft leaves an airspace it was inside.
  final bool voiceExited;

  /// How often the intrusion phrase is repeated while inside a volume. Kept
  /// well above the alarm chirp period so the two do not fight for attention.
  final Duration voiceRepeatInterval;

  AirspaceAlertSettings copyWith({
    bool? enabled,
    double? farProximityM,
    double? verticalBandM,
    int? imminentSeconds,
    Duration? snoozeDuration,
    double? minimumSpeedForEtaKmh,
    double? maxGpsAccuracyM,
    bool? muteAlarm,
    bool? respectVarioMute,
    Duration? alarmRepeatInterval,
    bool? duckVario,
    double? varioDuckLevel,
    double? hideZonesAboveMslM,
    bool clearHideZonesAbove = false,
    AirspaceAltitudeSource? altitudeSource,
    bool? voiceEnabled,
    bool? voiceApproaching,
    bool? voiceExited,
    Duration? voiceRepeatInterval,
  }) => AirspaceAlertSettings(
    enabled: enabled ?? this.enabled,
    farProximityM: farProximityM ?? this.farProximityM,
    verticalBandM: verticalBandM ?? this.verticalBandM,
    imminentSeconds: imminentSeconds ?? this.imminentSeconds,
    snoozeDuration: snoozeDuration ?? this.snoozeDuration,
    minimumSpeedForEtaKmh: minimumSpeedForEtaKmh ?? this.minimumSpeedForEtaKmh,
    maxGpsAccuracyM: maxGpsAccuracyM ?? this.maxGpsAccuracyM,
    muteAlarm: muteAlarm ?? this.muteAlarm,
    respectVarioMute: respectVarioMute ?? this.respectVarioMute,
    alarmRepeatInterval: alarmRepeatInterval ?? this.alarmRepeatInterval,
    duckVario: duckVario ?? this.duckVario,
    varioDuckLevel: varioDuckLevel ?? this.varioDuckLevel,
    hideZonesAboveMslM: clearHideZonesAbove
        ? null
        : (hideZonesAboveMslM ?? this.hideZonesAboveMslM),
    altitudeSource: altitudeSource ?? this.altitudeSource,
    voiceEnabled: voiceEnabled ?? this.voiceEnabled,
    voiceApproaching: voiceApproaching ?? this.voiceApproaching,
    voiceExited: voiceExited ?? this.voiceExited,
    voiceRepeatInterval: voiceRepeatInterval ?? this.voiceRepeatInterval,
  );

  Map<String, Object?> toJson() => {
    'enabled': enabled,
    'farProximityM': farProximityM,
    'verticalBandM': verticalBandM,
    'imminentSeconds': imminentSeconds,
    'snoozeSeconds': snoozeDuration.inSeconds,
    'minimumSpeedForEtaKmh': minimumSpeedForEtaKmh,
    'maxGpsAccuracyM': maxGpsAccuracyM,
    'muteAlarm': muteAlarm,
    'respectVarioMute': respectVarioMute,
    'alarmRepeatSeconds': alarmRepeatInterval.inSeconds,
    'duckVario': duckVario,
    'varioDuckLevel': varioDuckLevel,
    if (hideZonesAboveMslM != null) 'hideZonesAboveMslM': hideZonesAboveMslM,
    'altitudeSource': altitudeSource.name,
    'voiceEnabled': voiceEnabled,
    'voiceApproaching': voiceApproaching,
    'voiceExited': voiceExited,
    'voiceRepeatSeconds': voiceRepeatInterval.inSeconds,
  };

  /// Parses a persisted payload, clamping every value into its valid range so a
  /// corrupted preference cannot disable the safety net silently.
  static AirspaceAlertSettings fromJson(Object? raw) {
    if (raw is! Map) return const AirspaceAlertSettings();
    const defaults = AirspaceAlertSettings();
    double readDouble(String key, double fallback) {
      final value = raw[key];
      return value is num && value.isFinite ? value.toDouble() : fallback;
    }

    int readInt(String key, int fallback) {
      final value = raw[key];
      return value is num ? value.toInt() : fallback;
    }

    bool readBool(String key, bool fallback) {
      final value = raw[key];
      return value is bool ? value : fallback;
    }

    final sourceName = raw['altitudeSource'];
    final source = AirspaceAltitudeSource.values.firstWhere(
      (value) => value.name == sourceName,
      orElse: () => defaults.altitudeSource,
    );
    final hideAbove = raw['hideZonesAboveMslM'];
    return AirspaceAlertSettings(
      enabled: readBool('enabled', defaults.enabled),
      farProximityM: readDouble(
        'farProximityM',
        defaults.farProximityM,
      ).clamp(200.0, 20000.0),
      verticalBandM: readDouble(
        'verticalBandM',
        defaults.verticalBandM,
      ).clamp(0.0, 5000.0),
      imminentSeconds: readInt(
        'imminentSeconds',
        defaults.imminentSeconds,
      ).clamp(5, 180),
      snoozeDuration: Duration(
        seconds: readInt(
          'snoozeSeconds',
          defaults.snoozeDuration.inSeconds,
        ).clamp(60, 7200),
      ),
      minimumSpeedForEtaKmh: readDouble(
        'minimumSpeedForEtaKmh',
        defaults.minimumSpeedForEtaKmh,
      ).clamp(0.0, 80.0),
      maxGpsAccuracyM: readDouble(
        'maxGpsAccuracyM',
        defaults.maxGpsAccuracyM,
      ).clamp(5.0, 1000.0),
      muteAlarm: readBool('muteAlarm', defaults.muteAlarm),
      respectVarioMute: readBool(
        'respectVarioMute',
        defaults.respectVarioMute,
      ),
      alarmRepeatInterval: Duration(
        seconds: readInt(
          'alarmRepeatSeconds',
          defaults.alarmRepeatInterval.inSeconds,
        ).clamp(1, 60),
      ),
      duckVario: readBool('duckVario', defaults.duckVario),
      varioDuckLevel: readDouble(
        'varioDuckLevel',
        defaults.varioDuckLevel,
      ).clamp(0.0, 1.0),
      hideZonesAboveMslM: hideAbove is num && hideAbove.isFinite
          ? hideAbove.toDouble()
          : null,
      altitudeSource: source,
      voiceEnabled: readBool('voiceEnabled', defaults.voiceEnabled),
      voiceApproaching: readBool(
        'voiceApproaching',
        defaults.voiceApproaching,
      ),
      voiceExited: readBool('voiceExited', defaults.voiceExited),
      voiceRepeatInterval: Duration(
        seconds: readInt(
          'voiceRepeatSeconds',
          defaults.voiceRepeatInterval.inSeconds,
        ).clamp(10, 60),
      ),
    );
  }
}

/// The engine's verdict for one telemetry sample.
@immutable
class AirspaceAlertState {
  const AirspaceAlertState({
    required this.tier,
    this.zone,
    this.horizontalM = double.infinity,
    this.verticalM = 0,
    this.verticalRelation = AirspaceVerticalRelation.within,
    this.entryDistanceM,
    this.secondsToEntry,
    this.trackDeg = 0,
    this.groundSpeedKmh = 0,
    this.altitude = AltitudeResolution.unavailable,
    this.blockReason = AirspaceAlertBlockReason.none,
    this.suppressedCount = 0,
    this.evaluatedAt,
  });

  final AirspaceAlertTier tier;

  /// The volume that produced [tier], when any.
  final AirspaceZone? zone;

  /// Horizontal distance to the zone boundary in metres (0 when inside).
  final double horizontalM;

  /// Vertical clearance to the nearest band edge in metres (0 when within).
  final double verticalM;

  /// Which side of the band the aircraft is on.
  final AirspaceVerticalRelation verticalRelation;

  /// Distance along the current track to the boundary, when projecting.
  final double? entryDistanceM;

  /// Projected seconds to entry (horizontal and/or vertical).
  final double? secondsToEntry;

  final double trackDeg;
  final double groundSpeedKmh;

  /// Active altitude reference used for the comparison.
  final AltitudeResolution altitude;

  /// Why the tier is [AirspaceAlertTier.clear].
  final AirspaceAlertBlockReason blockReason;

  /// Number of nearby volumes silenced by snooze/dismiss at this sample.
  final int suppressedCount;

  final DateTime? evaluatedAt;

  static const AirspaceAlertState empty = AirspaceAlertState(
    tier: AirspaceAlertTier.clear,
  );

  bool get isAlert => tier.isAlert;
  bool get isIntrusion => tier == AirspaceAlertTier.inside;
  bool get isImminent => tier == AirspaceAlertTier.imminent;

  /// Whether the aircraft is above the zone ceiling.
  bool get isAboveCeiling =>
      verticalRelation == AirspaceVerticalRelation.aboveCeiling;

  /// Whether the aircraft is below the zone floor.
  bool get isBelowFloor =>
      verticalRelation == AirspaceVerticalRelation.belowFloor;

  /// Signed vertical distance for display: negative below the floor, positive
  /// above the ceiling, 0 inside the band.
  double get signedVerticalM => switch (verticalRelation) {
    AirspaceVerticalRelation.within => 0,
    AirspaceVerticalRelation.aboveCeiling => verticalM,
    AirspaceVerticalRelation.belowFloor => -verticalM,
  };

  AirspaceAlertState copyWith({
    AirspaceAlertTier? tier,
    AirspaceZone? zone,
    double? horizontalM,
    double? verticalM,
    AirspaceVerticalRelation? verticalRelation,
    double? entryDistanceM,
    double? secondsToEntry,
    double? trackDeg,
    double? groundSpeedKmh,
    AltitudeResolution? altitude,
    AirspaceAlertBlockReason? blockReason,
    int? suppressedCount,
    DateTime? evaluatedAt,
    bool clearZone = false,
  }) => AirspaceAlertState(
    tier: tier ?? this.tier,
    zone: clearZone ? null : (zone ?? this.zone),
    horizontalM: horizontalM ?? this.horizontalM,
    verticalM: verticalM ?? this.verticalM,
    verticalRelation: verticalRelation ?? this.verticalRelation,
    entryDistanceM: entryDistanceM ?? this.entryDistanceM,
    secondsToEntry: secondsToEntry ?? this.secondsToEntry,
    trackDeg: trackDeg ?? this.trackDeg,
    groundSpeedKmh: groundSpeedKmh ?? this.groundSpeedKmh,
    altitude: altitude ?? this.altitude,
    blockReason: blockReason ?? this.blockReason,
    suppressedCount: suppressedCount ?? this.suppressedCount,
    evaluatedAt: evaluatedAt ?? this.evaluatedAt,
  );

  /// Identity used to deduplicate high-frequency telemetry: distances are
  /// rounded to a metre and times to 0.1 s, so a jittering fix does not force a
  /// rebuild (or re-trigger audio) on every sample.
  String get signature =>
      '${tier.name}|${zone?.id ?? '-'}|${horizontalM.isFinite ? (horizontalM / 1).round() : 'inf'}'
      '|${(verticalM / 1).round()}|${verticalRelation.name}'
      '|${secondsToEntry == null ? '-' : (secondsToEntry! * 10).round()}'
      '|${blockReason.name}|${altitude.source.name}|${altitude.altitudeMslM.round()}'
      '|$suppressedCount';

  @override
  bool operator ==(Object other) =>
      other is AirspaceAlertState && other.signature == signature;

  @override
  int get hashCode => signature.hashCode;
}

/// Pure airspace alert evaluator.
///
/// Deterministic and side-effect free: give it a telemetry snapshot, the
/// airspace volumes and a clock, and it returns the tier plus everything the
/// banner needs. Audio, persistence, debouncing and widget rebuilds live in
/// [AirspaceAlertStore] / `AirspaceAlertAudioController`.
class AirspaceAlertEngine {
  const AirspaceAlertEngine();

  /// Upper bound on volumes inspected per sample, closest-by-bounding-box
  /// first. Keeps the per-tick cost bounded on a national dataset.
  static const int maxZonesPerEvaluation = 48;

  AirspaceAlertState evaluate({
    required AirspaceAlertInput input,
    required List<AirspaceZone> zones,
    required AirspaceAlertSettings settings,
    AirspaceAlertSuppression suppression = AirspaceAlertSuppression.none,
    DateTime? now,
  }) {
    final at = (now ?? input.timestamp ?? DateTime.now()).toLocal();
    final altitude = input.altitude;

    AirspaceAlertState clear(AirspaceAlertBlockReason reason) =>
        AirspaceAlertState(
          tier: AirspaceAlertTier.clear,
          altitude: altitude,
          blockReason: reason,
          trackDeg: input.trackDeg,
          groundSpeedKmh: input.groundSpeedKmh,
          evaluatedAt: at,
        );

    if (!settings.enabled) {
      return clear(AirspaceAlertBlockReason.disabled);
    }
    if (!input.hasUsablePosition || !input.altitudeMslM.isFinite) {
      return clear(AirspaceAlertBlockReason.noFix);
    }
    final accuracy = input.gpsAccuracyM;
    if (accuracy != null &&
        accuracy.isFinite &&
        accuracy > settings.maxGpsAccuracyM) {
      return clear(AirspaceAlertBlockReason.poorAccuracy);
    }
    if (zones.isEmpty) {
      return clear(AirspaceAlertBlockReason.noAirspace);
    }

    final plane = LocalPlane(
      originLat: input.latitude,
      originLon: input.longitude,
    );
    final speedMps = input.groundSpeedKmh.isFinite
        ? math.max(0.0, input.groundSpeedKmh) / 3.6
        : 0.0;
    final canProject = input.hasTrack &&
        speedMps * 3.6 >= settings.minimumSpeedForEtaKmh &&
        speedMps > 0;

    _Candidate? best;
    var suppressed = 0;

    for (final zone in _closest(zones, input.latitude, input.longitude)) {
      if (!zone.isActiveAt(at)) continue;
      final hideAbove = settings.hideZonesAboveMslM;
      if (hideAbove != null && zone.floorM != null && zone.floorM! > hideAbove) {
        continue;
      }

      final candidate = _measure(
        zone: zone,
        input: input,
        plane: plane,
        settings: settings,
        speedMps: speedMps,
        canProject: canProject,
      );
      if (candidate == null) continue;

      // A silenced volume must not warn *and* must not occlude the next one:
      // dropping it here lets the runner-up volume keep alerting.
      if (suppression.isSuppressed(zone.id, at)) {
        suppressed++;
        continue;
      }
      if (best == null || candidate.isBetterThan(best)) best = candidate;
    }

    if (best == null) {
      return clear(
        AirspaceAlertBlockReason.none,
      ).copyWith(suppressedCount: suppressed);
    }

    return AirspaceAlertState(
      tier: best.tier,
      zone: best.zone,
      horizontalM: best.horizontalM,
      verticalM: best.verticalM,
      verticalRelation: best.verticalRelation,
      entryDistanceM: best.entryDistanceM,
      secondsToEntry: best.secondsToEntry,
      trackDeg: input.trackDeg,
      groundSpeedKmh: input.groundSpeedKmh,
      altitude: altitude,
      blockReason: AirspaceAlertBlockReason.none,
      suppressedCount: suppressed,
      evaluatedAt: at,
    );
  }

  /// Ranks volumes by their cheap bounding-box distance and returns at most
  /// [maxZonesPerEvaluation] of them. A dataset fully outside the aircraft's
  /// neighbourhood costs one arithmetic pass, not one polygon walk each.
  List<AirspaceZone> _closest(
    List<AirspaceZone> zones,
    double lat,
    double lon,
  ) {
    if (zones.length <= maxZonesPerEvaluation) return zones;
    final metresPerLon = geo.metersPerDegLon(lat);
    final ranked = List<AirspaceZone>.of(zones);
    final metric = <AirspaceZone, double>{
      for (final zone in zones)
        zone: zone.boundingBoxDistanceM(lat, lon, mPerDegLon: metresPerLon),
    };
    ranked.sort((a, b) => metric[a]!.compareTo(metric[b]!));
    return ranked.take(maxZonesPerEvaluation).toList(growable: false);
  }

  _Candidate? _measure({
    required AirspaceZone zone,
    required AirspaceAlertInput input,
    required LocalPlane plane,
    required AirspaceAlertSettings settings,
    required double speedMps,
    required bool canProject,
  }) {
    final double horizontalM;
    final bool insideHorizontal;
    double? entryDistanceM;

    if (zone.isCircle) {
      final radius = zone.radiusM ?? 0;
      if (radius <= 0) return null;
      horizontalM = horizontalDistanceToCircle(
        plane,
        input.latitude,
        input.longitude,
        centerLat: zone.centerLat!,
        centerLon: zone.centerLon!,
        radiusM: radius,
      );
      insideHorizontal = horizontalM == 0;
      if (!insideHorizontal) {
        entryDistanceM = rayCircleEntryDistance(
          plane,
          input.latitude,
          input.longitude,
          input.trackDeg,
          centerLat: zone.centerLat!,
          centerLon: zone.centerLon!,
          radiusM: radius,
        );
      }
    } else {
      if (zone.polygon.length < 3) return null;
      horizontalM = horizontalDistanceToRing(
        plane,
        input.latitude,
        input.longitude,
        zone.polygon,
      );
      if (!horizontalM.isFinite) return null;
      insideHorizontal = horizontalM == 0;
      if (!insideHorizontal) {
        entryDistanceM = rayRingEntryDistance(
          plane,
          input.latitude,
          input.longitude,
          input.trackDeg,
          zone.polygon,
        );
      }
    }

    final verticalRelation = zone.verticalRelation(input.altitudeMslM);
    final verticalM = zone.verticalClearanceM(input.altitudeMslM);
    final withinBand = verticalRelation == AirspaceVerticalRelation.within;

    // A volume only warns when the aircraft is close *both* horizontally and
    // vertically (or already inside the band). Being 4 km away with the band
    // straight ahead, or cruising 2 km above a CTR, must stay silent.
    if (!(insideHorizontal && withinBand)) {
      if (horizontalM > settings.farProximityM ||
          verticalM > settings.verticalBandM) {
        return null;
      }
    }

    double? secondsToEntry;
    if (insideHorizontal && withinBand) {
      secondsToEntry = 0;
    } else {
      final horizontalEtaSeconds = insideHorizontal ||
              entryDistanceM == null ||
              !canProject
          ? null
          : entryDistanceM / speedMps;

      double? verticalEtaSeconds;
      if (!withinBand) {
        final rate = input.verticalSpeedMps;
        final converging =
            (verticalRelation == AirspaceVerticalRelation.aboveCeiling &&
                rate < 0) ||
            (verticalRelation == AirspaceVerticalRelation.belowFloor &&
                rate > 0);
        if (converging && rate.abs() > 0.05) {
          verticalEtaSeconds = verticalM / rate.abs();
        }
      }

      final candidates = [
        ?horizontalEtaSeconds,
        ?verticalEtaSeconds,
      ]..sort();
      secondsToEntry = candidates.isEmpty ? null : candidates.first;
    }

    final AirspaceAlertTier tier;
    if (insideHorizontal && withinBand) {
      tier = AirspaceAlertTier.inside;
    } else if (secondsToEntry != null &&
        secondsToEntry <= settings.imminentSeconds) {
      tier = AirspaceAlertTier.imminent;
    } else {
      tier = AirspaceAlertTier.approaching;
    }

    return _Candidate(
      zone: zone,
      tier: tier,
      horizontalM: horizontalM,
      verticalM: verticalM,
      verticalRelation: verticalRelation,
      entryDistanceM: entryDistanceM,
      secondsToEntry: secondsToEntry,
    );
  }
}

/// Internal ranking record.
class _Candidate {
  _Candidate({
    required this.zone,
    required this.tier,
    required this.horizontalM,
    required this.verticalM,
    required this.verticalRelation,
    required this.entryDistanceM,
    required this.secondsToEntry,
  });

  final AirspaceZone zone;
  final AirspaceAlertTier tier;
  final double horizontalM;
  final double verticalM;
  final AirspaceVerticalRelation verticalRelation;
  final double? entryDistanceM;
  final double? secondsToEntry;

  /// Higher tier wins; then the closer boundary; then the smaller vertical
  /// clearance; then the more restrictive category; then a stable id so the
  /// selection does not flicker between two identical volumes.
  bool isBetterThan(_Candidate other) {
    if (tier != other.tier) return tier.index > other.tier.index;
    if (horizontalM != other.horizontalM) return horizontalM < other.horizontalM;
    if (verticalM != other.verticalM) return verticalM < other.verticalM;
    if (zone.category.priority != other.zone.category.priority) {
      return zone.category.priority > other.zone.category.priority;
    }
    return zone.id.compareTo(other.zone.id) < 0;
  }
}
