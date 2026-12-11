import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'aircraft_settings.dart';
import 'auto_flight_detector.dart';
import 'flight_data.dart';
import 'flight_journal.dart';
import 'flight_merge.dart';
import 'flight_state.dart';
import 'flight_store.dart';
import 'flight_timestamp.dart';
import 'recording_settings.dart';

/// One recorded sample of the full flight-data snapshot at a moment in time.
///
/// This captures the whole [FlightData] (position, altitudes, vario, speed,
/// heading, plus maintenance fields) so a recorded track can be replayed or
/// exported without losing information.
@immutable
class FlightSample {
  const FlightSample({required this.time, required this.data});

  final DateTime time;
  final FlightData data;

  /// Serializes the sample (its time plus the [FlightData] snapshot).
  ///
  /// The per-point field set honors [RecordingSettings.detail]: the full
  /// snapshot by default, or the compact XCTrack/IGC-style field set when the
  /// user selected [RecordingDetail.xctrack].
  Map<String, dynamic> toJson() => {
    't': flightTimestampMilliseconds(time),
    'd': data.toJson(compact: RecordingSettings.instance.compactSamples),
  };

  /// Inverse of [toJson]. Returns null when the timestamp is missing/invalid.
  static FlightSample? fromJson(Map<String, dynamic> json) {
    final t = parseFlightTimestamp(json['t']);
    if (t == null) return null;
    final d = json['d'];
    final data = d is Map<String, dynamic>
        ? FlightData.fromJson(d)
        : FlightData.empty;
    return FlightSample(time: t, data: data);
  }
}

abstract interface class FlightSampleSource implements Listenable {
  List<FlightSample> get currentFlightSamples;
}

/// A period inside a flight track with no recorded data, e.g. the ground time
/// between two flights that were merged into one record. [start] is the last
/// sample before the gap and [end] the first sample after it.
@immutable
class FlightDataGap {
  const FlightDataGap({required this.start, required this.end});

  final DateTime start;
  final DateTime end;

  Duration get duration => end.difference(start);

  /// Whether [time] lies strictly inside the missing-data period.
  bool contains(DateTime time) => time.isAfter(start) && time.isBefore(end);

  Map<String, dynamic> toJson() => {
    's': flightTimestampMilliseconds(start),
    'e': flightTimestampMilliseconds(end),
  };

  static FlightDataGap? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final start = parseFlightTimestamp(json['s']);
    final end = parseFlightTimestamp(json['e']);
    if (start == null || end == null || !end.isAfter(start)) return null;
    return FlightDataGap(start: start, end: end);
  }

  @override
  bool operator ==(Object other) =>
      other is FlightDataGap && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);
}

enum XContestFlightUploadStatus {
  notUploaded,
  uploading,
  uploadedPrivate,
  uploadedPublic,
  failed,

  /// XContest already holds this exact IGC (`igcNotUnique`). The flight is on
  /// the server, so the upload queue must stop resubmitting it, but the
  /// visibility chosen for that earlier submission is unknown.
  alreadyUploaded,
}

/// Whether a flight record is present in the signed-in ParaBeacon Server
/// flight library.
enum ParaBeaconFlightSyncStatus {
  /// The server has not been asked about this record yet (for example a record
  /// captured or imported before the account was linked). The flight list
  /// resolves these on open.
  unknown,

  /// Checked against the server: the record is not there yet.
  notSynced,

  /// A synchronization or status check is running for this record.
  syncing,

  /// Confirmed on the server.
  synced,

  /// The last sync or status check for this record failed.
  failed,
}

/// A completed or in-progress flight track: the ordered samples plus rolling
/// statistics that are updated incrementally (O(1) per sample) rather than
/// recomputed over the whole list.
class FlightTrack {
  FlightTrack({required this.startTime, String? localId})
    : localId = localId ?? startTime.toUtc().microsecondsSinceEpoch.toString();

  /// Restores a completed track from a persisted summary. Per-sample data
  /// (the [samples] list) is intentionally not persisted — only the summary
  /// statistics that the Flights sheet displays.
  FlightTrack._fromSummary({
    required this.startTime,
    required this.endTime,
    String? localId,
    required double distanceM,
    required double maxAltitude,
    required double minAltitude,
    required double maxClimb,
    required double maxSink,
    required int pointCount,
    required double? maxAltGainM,
    required double? elevationDropM,
    double? gpsMaxClimb,
    double? gpsMaxSink,
    double? baroMaxClimb,
    double? baroMaxSink,
    bool? hasBaroData,
  }) : localId =
           localId ?? startTime.toUtc().microsecondsSinceEpoch.toString() {
    _distanceM = distanceM;
    _maxAltitude = maxAltitude;
    _minAltitude = minAltitude;
    _maxClimb = maxClimb;
    _maxSink = maxSink;
    _gpsMaxClimb = gpsMaxClimb;
    _gpsMaxSink = gpsMaxSink;
    _baroMaxClimb = baroMaxClimb;
    _baroMaxSink = baroMaxSink;
    _hasBaroData = hasBaroData;
    if (hasBaroData != null) {
      _maxClimb = hasBaroData
          ? (baroMaxClimb ?? maxClimb)
          : (gpsMaxClimb ?? maxClimb);
      _maxSink = hasBaroData
          ? (baroMaxSink ?? maxSink)
          : (gpsMaxSink ?? maxSink);
    }
    _maxAltGainM = maxAltGainM;
    _elevationDropM = elevationDropM;
    _persistedPointCount = pointCount;
  }

  DateTime startTime;
  DateTime? endTime;
  final String localId;

  XContestFlightUploadStatus xcontestUploadStatus =
      XContestFlightUploadStatus.notUploaded;
  bool xcontestAutoUploadPending = false;
  DateTime? xcontestAutoUploadDueAt;
  DateTime? xcontestAutoUploadRetryAt;
  int xcontestAutoUploadAttempts = 0;

  /// Whether this flight already exists in the signed-in account's ParaBeacon
  /// Server flight library. The server identifies a record by its start time
  /// and point count, so re-recording or trimming a flight makes it pending
  /// again. New records start as [ParaBeaconFlightSyncStatus.unknown] until the
  /// flight list checks them against the server.
  ParaBeaconFlightSyncStatus paraBeaconSyncStatus =
      ParaBeaconFlightSyncStatus.unknown;

  /// When the flight was last confirmed on ParaBeacon Server.
  DateTime? paraBeaconSyncedAt;

  /// Whether this flight was started by automatic take-off detection. Null is
  /// used only for synthetic debug tracks with independently randomized markers.
  bool? startedAutomatically;

  /// Whether this flight was ended by automatic landing detection. Null is
  /// used only for synthetic debug tracks with independently randomized markers.
  bool? endedAutomatically;

  /// True only when automatic detection started and ended this flight.
  bool get isAutoFlight =>
      startedAutomatically == true && endedAutomatically == true;

  /// Optional post-flight metadata (set from the Flights sheet, persisted with
  /// the track and included in exports / share cards).
  ///
  /// Aircraft configuration captured when this flight starts. It is stored on
  /// the flight so later edits to the active aircraft do not change history;
  /// users can correct this snapshot from the flight details screen.
  String? aircraftFaiClass;
  String? aircraftManufacturer;
  String? aircraftModel;
  String? aircraftName;
  String? aircraftCategory;
  bool? aircraftTandem;
  String? aircraftEngineType;
  double? aircraftTrimSpeedKmh;
  double? aircraftGoalGlideRatio;

  bool get hasAircraftInformation =>
      aircraftFaiClass != null ||
      aircraftManufacturer?.isNotEmpty == true ||
      aircraftModel?.isNotEmpty == true ||
      aircraftName?.isNotEmpty == true ||
      aircraftCategory?.isNotEmpty == true ||
      aircraftTandem != null ||
      aircraftEngineType != null ||
      aircraftTrimSpeedKmh != null ||
      aircraftGoalGlideRatio != null;

  /// Human-readable aircraft for this flight: manufacturer + model, falling
  /// back to the stored aircraft name. Null when nothing identifies it.
  String? get aircraftLabel {
    final makeAndModel = [
      aircraftManufacturer?.trim() ?? '',
      aircraftModel?.trim() ?? '',
    ].where((value) => value.isNotEmpty).join(' ');
    if (makeAndModel.isNotEmpty) return makeAndModel;
    final name = aircraftName?.trim();
    return name == null || name.isEmpty ? null : name;
  }

  /// Reverse-geocoded place names for the launch and landing, when resolved.
  String? takeoffSite;
  String? landingSite;

  /// Pilot in command. Populated from the IGC `HFPLT` header on import; null
  /// for live recordings that carry no configured pilot.
  String? pilotName;

  /// All recorded samples (full snapshots), in chronological order. Empty for
  /// tracks restored from a persisted summary.
  final List<FlightSample> samples = [];

  final List<FlightDataGap> _dataGaps = [];

  /// Periods without recorded data (currently created by merging flights),
  /// in chronological order. Distance and vario statistics never span them.
  List<FlightDataGap> get dataGaps => List.unmodifiable(_dataGaps);

  bool get hasDataGaps => _dataGaps.isNotEmpty;

  /// Whether the step from a sample at [from] to one at [to] spans a gap.
  bool crossesDataGap(DateTime from, DateTime to) {
    for (final gap in _dataGaps) {
      if (!from.isAfter(gap.start) && !to.isBefore(gap.end)) return true;
    }
    return false;
  }

  /// The gap containing [time], if any.
  FlightDataGap? dataGapAt(DateTime time) {
    for (final gap in _dataGaps) {
      if (gap.contains(time)) return gap;
    }
    return null;
  }

  void _setDataGaps(Iterable<FlightDataGap> gaps) {
    final sorted = gaps.toSet().toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    _dataGaps
      ..clear()
      ..addAll(sorted);
  }

  static List<FlightDataGap> _parseDataGaps(Object? json) {
    if (json is! List) return const [];
    return [for (final item in json) ?FlightDataGap.fromJson(item)];
  }

  /// Builds one track from chronologically ordered [ordered] tracks that all
  /// carry samples. An overlap no longer than
  /// [FlightMergeValidator.maxOverlap] is tolerated (see that constant): the
  /// later track then repeats the previous track's final fix, so those
  /// duplicated leading samples are dropped and the merged track stays
  /// chronological. The time between consecutive tracks is recorded as a
  /// [FlightDataGap]; statistics are rebuilt from the samples and never span a
  /// gap. Validation is the caller's responsibility (see
  /// `FlightMergeValidator`).
  factory FlightTrack.merge(List<FlightTrack> ordered) {
    if (ordered.length < 2 || ordered.any((t) => !t.hasSamples)) {
      throw ArgumentError('At least two tracks with samples are required.');
    }
    final first = ordered.first;
    final last = ordered.last;
    final merged = FlightTrack(startTime: first.samples.first.time)
      ..startedAutomatically = first.startedAutomatically
      ..endedAutomatically = last.endedAutomatically
      ..takeoffSite = first.takeoffSite
      ..landingSite = last.landingSite;

    // Drop the leading samples of a track that are not after the last kept
    // sample of the previous one (duplicated boundary fix). At least two
    // samples of every track are retained so a short record is never lost.
    final kept = <List<FlightSample>>[];
    DateTime? cursor;
    for (final track in ordered) {
      final samples = track.samples;
      var from = 0;
      while (cursor != null &&
          samples.length - from > 2 &&
          !samples[from].time.isAfter(cursor)) {
        from++;
      }
      final slice = from == 0 ? samples : samples.sublist(from);
      kept.add(slice);
      cursor = slice.last.time;
    }

    T? pick<T>(T? Function(FlightTrack t) read) {
      for (final track in ordered) {
        final value = read(track);
        if (value == null) continue;
        if (value is String && value.trim().isEmpty) continue;
        return value;
      }
      return null;
    }

    merged
      ..aircraftFaiClass = pick((t) => t.aircraftFaiClass)
      ..aircraftManufacturer = pick((t) => t.aircraftManufacturer)
      ..aircraftModel = pick((t) => t.aircraftModel)
      ..aircraftName = pick((t) => t.aircraftName)
      ..aircraftCategory = pick((t) => t.aircraftCategory)
      ..aircraftTandem = pick((t) => t.aircraftTandem)
      ..aircraftEngineType = pick((t) => t.aircraftEngineType)
      ..aircraftTrimSpeedKmh = pick((t) => t.aircraftTrimSpeedKmh)
      ..aircraftGoalGlideRatio = pick((t) => t.aircraftGoalGlideRatio)
      ..pilotName = pick((t) => t.pilotName);

    // Gaps must be known before samples are folded so stats skip them.
    // A tolerated overlap leaves no gap at the boundary.
    merged._setDataGaps([
      for (final track in ordered) ...track._dataGaps,
      for (var i = 1; i < kept.length; i++)
        if (kept[i].first.time.isAfter(kept[i - 1].last.time))
          FlightDataGap(start: kept[i - 1].last.time, end: kept[i].first.time),
    ]);
    for (final samples in kept) {
      for (final sample in samples) {
        merged.add(sample);
      }
    }
    merged.endTime = merged.samples.last.time;
    return merged;
  }

  // ── Incrementally-maintained statistics ────────────────────────────────────
  double _distanceM = 0.0;
  double _maxAltitude = double.negativeInfinity;
  double _minAltitude = double.infinity;
  double _maxClimb = 0.0;
  double _maxSink = 0.0;
  double? _gpsMaxClimb;
  double? _gpsMaxSink;
  double? _baroMaxClimb;
  double? _baroMaxSink;
  bool? _hasBaroData;
  DateTime? _varioWindowStart;
  double? _varioWindowPreviousAltitude;
  double _varioWindowChange = 0.0;
  double? _maxAltGainM;
  double? _elevationDropM;
  double? _firstSampleAltitude;

  // Launch / landing coordinates, captured from the first and last fix so they
  // remain available even after the per-sample data has been dropped.
  double? _takeoffLat;
  double? _takeoffLon;
  double? _landingLat;
  double? _landingLon;

  // Launch / landing altitude (meters), captured the same way.
  double? _takeoffAltitude;
  double? _landingAltitude;
  FlightSample? _lastFixSample;

  /// Point count carried across a persistence round-trip when [samples] is
  /// empty (i.e. the track was restored from disk).
  int? _persistedPointCount;

  /// Set when the track was restored from the summary index and its per-sample
  /// payload is still stored (see [FlightStore.loadSamples]). Keeps a later
  /// save from replacing the payload with a samples-less one.
  bool _samplesPendingRestore = false;

  /// Whether the per-sample data is still stored and can be loaded with
  /// [attachSamples] (see [FlightStore.loadSamples]).
  bool get samplesPendingRestore => _samplesPendingRestore;

  /// Marks the track as restored from the summary index, i.e. its samples are
  /// still on disk and have not been read yet.
  void markSamplesPendingRestore() {
    _samplesPendingRestore = true;
  }

  /// Attaches samples read back from the stored payload.
  ///
  /// The summary statistics were persisted alongside the samples, so they are
  /// kept as they are instead of being re-folded sample by sample.
  void attachSamples(List<FlightSample> restored) {
    if (restored.isEmpty) return;
    samples
      ..clear()
      ..addAll(restored);
    _samplesPendingRestore = false;
  }

  /// Cumulative distance between successive, chronologically increasing fixes.
  double get distanceM => _distanceM;

  /// Highest / lowest barometric-first altitude seen (meters). Zero before any sample.
  double get maxAltitude =>
      _maxAltitude == double.negativeInfinity ? 0.0 : _maxAltitude;
  double get minAltitude =>
      _minAltitude == double.infinity ? 0.0 : _minAltitude;

  /// XCTrack's maximum 30-second climb/sink interval rates, in m/s; pressure
  /// altitude is used when available, otherwise GNSS altitude is used.
  double get maxClimb => _maxClimb;
  double get maxSink => _maxSink;

  /// Largest altitude gain from a preceding low to a later high, if known.
  double? get maxAltGainM => _maxAltGainM;

  /// First-sample altitude minus the latest sample altitude, if known.
  double? get elevationDropM => _elevationDropM;

  /// Launch / landing coordinates, or null when unknown (no fix seen).
  double? get takeoffLatitude => _takeoffLat;
  double? get takeoffLongitude => _takeoffLon;
  double? get landingLatitude => _landingLat;
  double? get landingLongitude => _landingLon;

  /// Launch / landing altitude in meters, or null when unknown.
  double? get takeoffAltitude => _takeoffAltitude;
  double? get landingAltitude => _landingAltitude;

  int get pointCount => _persistedPointCount ?? samples.length;

  /// Whether this track still carries per-sample data (and can be replayed).
  bool get hasSamples => samples.isNotEmpty;

  /// Drops the per-sample data while preserving the summary statistics
  /// (distance, altitude/vario extremes and point count). After this the track
  /// behaves like one restored from disk: it still shows in the Flights list
  /// but can no longer be replayed. No-op if there are no samples.
  void clearSamples() {
    if (samples.isEmpty) return;
    // Freeze the current point count so [pointCount] keeps reporting it once
    // the live [samples] list is emptied.
    _persistedPointCount = samples.length;
    samples.clear();
    _lastFixSample = null;
    _samplesPendingRestore = false;
  }

  /// Removes samples before [startIndex] and after [endIndex] (both inclusive
  /// retained indices), then rebuilds the summary from the remaining samples.
  /// At least two samples must remain so the flight stays replayable.
  bool trimSamples({required int startIndex, required int endIndex}) {
    if (samples.length < 2 ||
        startIndex < 0 ||
        endIndex >= samples.length ||
        endIndex - startIndex < 1) {
      return false;
    }
    if (startIndex == 0 && endIndex == samples.length - 1) return false;

    final trimmedBeginning = startIndex > 0;
    final trimmedEnd = endIndex < samples.length - 1;
    final retained = List<FlightSample>.of(
      samples.sublist(startIndex, endIndex + 1),
    );
    samples.clear();
    _distanceM = 0.0;
    _maxAltitude = double.negativeInfinity;
    _minAltitude = double.infinity;
    _maxClimb = 0.0;
    _maxSink = 0.0;
    _gpsMaxClimb = null;
    _gpsMaxSink = null;
    _baroMaxClimb = null;
    _baroMaxSink = null;
    _hasBaroData = null;
    _varioWindowStart = null;
    _varioWindowPreviousAltitude = null;
    _varioWindowChange = 0.0;
    _maxAltGainM = null;
    _elevationDropM = null;
    _firstSampleAltitude = null;
    _takeoffLat = null;
    _takeoffLon = null;
    _landingLat = null;
    _landingLon = null;
    _takeoffAltitude = null;
    _landingAltitude = null;
    _lastFixSample = null;
    _persistedPointCount = null;
    if (trimmedBeginning) takeoffSite = null;
    if (trimmedEnd) landingSite = null;
    _setDataGaps(
      _dataGaps.where(
        (gap) =>
            !gap.start.isBefore(retained.first.time) &&
            !gap.end.isAfter(retained.last.time),
      ),
    );

    for (final sample in retained) {
      add(sample);
    }
    if (endTime != null || trimmedEnd) endTime = retained.last.time;
    return true;
  }

  DateTime get firstRecordedTime =>
      samples.isNotEmpty ? samples.first.time : startTime;

  DateTime get lastRecordedTime =>
      samples.isNotEmpty ? samples.last.time : (endTime ?? DateTime.now());

  Duration get duration => samples.isNotEmpty
      ? samples.last.time.difference(samples.first.time)
      : (endTime ?? DateTime.now()).difference(startTime);

  /// Appends a sample and folds it into XCTrack-compatible summary statistics.
  void add(FlightSample s) {
    final prev = samples.isNotEmpty ? samples.last : null;
    samples.add(s);
    if (prev == null) startTime = s.time;

    final chronological = prev == null || s.time.isAfter(prev.time);
    if (!chronological) return;

    if (prev != null &&
        _dataGaps.isNotEmpty &&
        crossesDataGap(prev.time, s.time)) {
      // No data was recorded across the gap: neither distance nor vario
      // windows may bridge it.
      _lastFixSample = null;
      _varioWindowStart = null;
      _varioWindowPreviousAltitude = null;
      _varioWindowChange = 0.0;
    }

    final alt = s.data.preferredAltitude;
    if (prev == null) _takeoffAltitude = alt;
    _landingAltitude = alt;

    _maxAltGainM ??= 0.0;
    if (_minAltitude != double.infinity) {
      final gain = alt - _minAltitude;
      if (gain > _maxAltGainM!) _maxAltGainM = gain;
    }
    _firstSampleAltitude ??= alt;
    _elevationDropM = _firstSampleAltitude! - alt;
    if (alt > _maxAltitude) _maxAltitude = alt;
    if (alt < _minAltitude) _minAltitude = alt;

    _foldVarioWindow(time: s.time, altitude: alt);
    if (s.data.baroAltitude != null) _hasBaroData = true;

    if (s.data.hasFix) {
      _takeoffLat ??= s.data.latitude;
      _takeoffLon ??= s.data.longitude;
      _landingLat = s.data.latitude;
      _landingLon = s.data.longitude;

      final previousFix = _lastFixSample;
      if (previousFix != null) {
        _distanceM += _haversineM(
          previousFix.data.latitude,
          previousFix.data.longitude,
          s.data.latitude,
          s.data.longitude,
        );
      }
      _lastFixSample = s;
    }
  }

  void _foldVarioWindow({required DateTime time, required double altitude}) {
    final start = _varioWindowStart;
    final previous = _varioWindowPreviousAltitude;
    if (start == null || previous == null) {
      _varioWindowStart = time;
      _varioWindowPreviousAltitude = altitude;
      _varioWindowChange = 0.0;
      return;
    }

    _varioWindowChange += altitude - previous;
    _varioWindowPreviousAltitude = altitude;

    final elapsed = time.difference(start);
    if (elapsed < const Duration(seconds: 30)) return;
    final rate = _varioWindowChange / (elapsed.inMilliseconds / 1000.0);
    if (rate > _maxClimb) _maxClimb = rate;
    if (rate < _maxSink) _maxSink = rate;
    _varioWindowStart = null;
    _varioWindowPreviousAltitude = null;
    _varioWindowChange = 0.0;
  }

  /// Serializes the track's summary (no per-sample data) to a JSON map. Used
  /// by the persistent flight store so completed flights survive an app
  /// restart.
  Map<String, dynamic> toSummaryJson({bool includeLocalState = true}) {
    return {
      if (includeLocalState) 'localId': localId,
      'startTime': flightTimestampMilliseconds(startTime),
      if (includeLocalState) 'xcontestUploadStatus': xcontestUploadStatus.name,
      if (includeLocalState && xcontestAutoUploadPending)
        'xcontestAutoUploadPending': xcontestAutoUploadPending,
      if (includeLocalState && xcontestAutoUploadDueAt != null)
        'xcontestAutoUploadDueAt': flightTimestampMilliseconds(
          xcontestAutoUploadDueAt!,
        ),
      if (includeLocalState && xcontestAutoUploadRetryAt != null)
        'xcontestAutoUploadRetryAt': flightTimestampMilliseconds(
          xcontestAutoUploadRetryAt!,
        ),
      if (includeLocalState && xcontestAutoUploadAttempts > 0)
        'xcontestAutoUploadAttempts': xcontestAutoUploadAttempts,
      if (includeLocalState) 'paraBeaconSyncStatus': paraBeaconSyncStatus.name,
      if (includeLocalState && paraBeaconSyncedAt != null)
        'paraBeaconSyncedAt': flightTimestampMilliseconds(paraBeaconSyncedAt!),
      'endTime': endTime == null ? null : flightTimestampMilliseconds(endTime!),
      'distanceM': _distanceM,
      'maxAltitude': _maxAltitude == double.negativeInfinity
          ? 0.0
          : _maxAltitude,
      'minAltitude': _minAltitude == double.infinity ? 0.0 : _minAltitude,
      'maxClimb': _maxClimb,
      'maxSink': _maxSink,
      if (_gpsMaxClimb != null) 'gpsMaxClimb': _gpsMaxClimb,
      if (_gpsMaxSink != null) 'gpsMaxSink': _gpsMaxSink,
      if (_baroMaxClimb != null) 'baroMaxClimb': _baroMaxClimb,
      if (_baroMaxSink != null) 'baroMaxSink': _baroMaxSink,
      if (_hasBaroData != null) 'hasBaroData': _hasBaroData,
      if (_maxAltGainM != null) 'maxAltGainM': _maxAltGainM,
      if (_elevationDropM != null) 'elevationDropM': _elevationDropM,
      'pointCount': pointCount,
      if (startedAutomatically != null)
        'startedAutomatically': startedAutomatically,
      if (endedAutomatically != null) 'endedAutomatically': endedAutomatically,
      // Aircraft configuration snapshot captured at takeoff.
      if (aircraftFaiClass != null) 'aircraftFaiClass': aircraftFaiClass,
      if (aircraftManufacturer?.isNotEmpty ?? false)
        'aircraftManufacturer': aircraftManufacturer,
      if (aircraftModel?.isNotEmpty ?? false) 'aircraftModel': aircraftModel,
      if (aircraftName?.isNotEmpty ?? false) 'aircraftName': aircraftName,
      if (aircraftCategory?.isNotEmpty ?? false)
        'aircraftCategory': aircraftCategory,
      if (aircraftTandem != null) 'aircraftTandem': aircraftTandem,
      if (aircraftEngineType != null) 'aircraftEngineType': aircraftEngineType,
      if (aircraftTrimSpeedKmh != null)
        'aircraftTrimSpeedKmh': aircraftTrimSpeedKmh,
      if (aircraftGoalGlideRatio != null)
        'aircraftGoalGlideRatio': aircraftGoalGlideRatio,
      // Optional post-flight metadata (omitted when unset to keep payloads lean).
      if (takeoffSite?.isNotEmpty ?? false) 'takeoffSite': takeoffSite,
      if (landingSite?.isNotEmpty ?? false) 'landingSite': landingSite,
      if (pilotName?.isNotEmpty ?? false) 'pilotName': pilotName,
      if (_takeoffLat != null) 'takeoffLat': _takeoffLat,
      if (_takeoffLon != null) 'takeoffLon': _takeoffLon,
      if (_landingLat != null) 'landingLat': _landingLat,
      if (_landingLon != null) 'landingLon': _landingLon,
      if (_takeoffAltitude != null) 'takeoffAlt': _takeoffAltitude,
      if (_landingAltitude != null) 'landingAlt': _landingAltitude,
      if (_dataGaps.isNotEmpty)
        'dataGaps': [for (final gap in _dataGaps) gap.toJson()],
    };
  }

  /// Copies the optional metadata fields out of a persisted [json] map.
  void _restoreMeta(Map<String, dynamic> json) {
    final uploadStatusName = json['xcontestUploadStatus'] as String?;
    xcontestUploadStatus = XContestFlightUploadStatus.values.firstWhere(
      (status) => status.name == uploadStatusName,
      orElse: () => XContestFlightUploadStatus.notUploaded,
    );
    xcontestAutoUploadPending =
        json['xcontestAutoUploadPending'] as bool? ?? false;
    xcontestAutoUploadDueAt = parseFlightTimestamp(
      json['xcontestAutoUploadDueAt'],
    );
    xcontestAutoUploadRetryAt = parseFlightTimestamp(
      json['xcontestAutoUploadRetryAt'],
    );
    xcontestAutoUploadAttempts =
        (json['xcontestAutoUploadAttempts'] as num?)?.toInt() ?? 0;
    final paraBeaconStatusName = json['paraBeaconSyncStatus'] as String?;
    paraBeaconSyncStatus = ParaBeaconFlightSyncStatus.values.firstWhere(
      (status) => status.name == paraBeaconStatusName,
      orElse: () => ParaBeaconFlightSyncStatus.unknown,
    );
    paraBeaconSyncedAt = parseFlightTimestamp(json['paraBeaconSyncedAt']);
    startedAutomatically = json['startedAutomatically'] as bool?;
    endedAutomatically = json['endedAutomatically'] as bool?;
    aircraftFaiClass = json['aircraftFaiClass'] as String?;
    aircraftManufacturer = json['aircraftManufacturer'] as String?;
    aircraftModel = json['aircraftModel'] as String?;
    aircraftName = json['aircraftName'] as String?;
    aircraftCategory = json['aircraftCategory'] as String?;
    aircraftTandem = json['aircraftTandem'] as bool?;
    aircraftEngineType = json['aircraftEngineType'] as String?;
    aircraftTrimSpeedKmh = (json['aircraftTrimSpeedKmh'] as num?)?.toDouble();
    aircraftGoalGlideRatio = (json['aircraftGoalGlideRatio'] as num?)
        ?.toDouble();
    // Records saved before equipment tracking was removed may only identify
    // the wing through the legacy free-text glider name; keep it as the
    // aircraft model. Harness and helmet names are intentionally dropped.
    final legacyGlider = (json['gliderName'] as String?)?.trim();
    if (aircraftLabel == null &&
        legacyGlider != null &&
        legacyGlider.isNotEmpty) {
      aircraftModel = legacyGlider;
    }
    takeoffSite = json['takeoffSite'] as String?;
    landingSite = json['landingSite'] as String?;
    pilotName = json['pilotName'] as String?;
    _takeoffLat = (json['takeoffLat'] as num?)?.toDouble();
    _takeoffLon = (json['takeoffLon'] as num?)?.toDouble();
    _landingLat = (json['landingLat'] as num?)?.toDouble();
    _landingLon = (json['landingLon'] as num?)?.toDouble();
    _takeoffAltitude = (json['takeoffAlt'] as num?)?.toDouble();
    _landingAltitude = (json['landingAlt'] as num?)?.toDouble();
    _setDataGaps(_parseDataGaps(json['dataGaps']));
    _elevationDropM ??= _takeoffAltitude != null && _landingAltitude != null
        ? _takeoffAltitude! - _landingAltitude!
        : null;
  }

  /// Inverse of [toSummaryJson]. Returns null if the payload is malformed
  /// (missing/unparseable start/end times).
  static FlightTrack? fromSummaryJson(Map<String, dynamic> json) {
    final start = parseFlightTimestamp(json['startTime']);
    if (start == null) return null;
    final end = parseFlightTimestamp(json['endTime']);
    if (end == null) return null;
    return FlightTrack._fromSummary(
      startTime: start,
      endTime: end,
      localId: json['localId'] as String?,
      distanceM: (json['distanceM'] as num?)?.toDouble() ?? 0.0,
      maxAltitude: (json['maxAltitude'] as num?)?.toDouble() ?? 0.0,
      minAltitude: (json['minAltitude'] as num?)?.toDouble() ?? 0.0,
      maxClimb: (json['maxClimb'] as num?)?.toDouble() ?? 0.0,
      maxSink: (json['maxSink'] as num?)?.toDouble() ?? 0.0,
      pointCount: (json['pointCount'] as num?)?.toInt() ?? 0,
      maxAltGainM: (json['maxAltGainM'] as num?)?.toDouble(),
      elevationDropM: (json['elevationDropM'] as num?)?.toDouble(),
      gpsMaxClimb: (json['gpsMaxClimb'] as num?)?.toDouble(),
      gpsMaxSink: (json['gpsMaxSink'] as num?)?.toDouble(),
      baroMaxClimb: (json['baroMaxClimb'] as num?)?.toDouble(),
      baroMaxSink: (json['baroMaxSink'] as num?)?.toDouble(),
      hasBaroData: json['hasBaroData'] as bool?,
    ).._restoreMeta(json);
  }

  /// Serializes the full track — summary statistics *and* every per-sample
  /// snapshot — so a completed flight can be replayed after an app restart.
  /// The [samples] array is omitted when empty (e.g. a track whose samples
  /// were deleted), in which case [fromJson] restores a summary-only track.
  Map<String, dynamic> toJson({bool includeLocalState = true}) {
    final map = toSummaryJson(includeLocalState: includeLocalState);
    if (samples.isNotEmpty) {
      map['samples'] = samples.map((s) => s.toJson()).toList();
    }
    return map;
  }

  /// Inverse of [toJson]. Restores the full track when a `samples` array is
  /// present (statistics are re-derived from the samples), otherwise falls
  /// back to a summary-only track via [fromSummaryJson]. Returns null on a
  /// malformed payload.
  static FlightTrack? fromJson(Map<String, dynamic> json) {
    final samplesJson = json['samples'];
    if (samplesJson is! List || samplesJson.isEmpty) {
      // No per-sample data persisted — restore summary only.
      return fromSummaryJson(json);
    }

    final start = parseFlightTimestamp(json['startTime']);
    if (start == null) return null;

    final track = FlightTrack(
      startTime: start,
      localId: json['localId'] as String?,
    ).._setDataGaps(_parseDataGaps(json['dataGaps']));
    for (final s in samplesJson) {
      if (s is Map<String, dynamic>) {
        final sample = FlightSample.fromJson(s);
        // Re-fold through [add] so distance/altitude/vario stats are rebuilt
        // exactly as they were during recording.
        if (sample != null) track.add(sample);
      }
    }

    // If, after parsing, we somehow have no usable samples, degrade to the
    // persisted summary rather than returning an empty track.
    if (track.samples.isEmpty) return fromSummaryJson(json);

    track.endTime = track.samples.last.time;
    track._restoreMeta(json);
    return track;
  }

  /// Parses only the `samples` array of a persisted payload.
  ///
  /// Used to attach the samples of a track restored from the summary index
  /// without rebuilding its statistics, which were stored with the payload.
  static List<FlightSample> samplesFromJson(Object? json) {
    if (json is! List) return const [];
    final samples = <FlightSample>[];
    for (final item in json) {
      if (item is! Map<String, dynamic>) continue;
      final sample = FlightSample.fromJson(item);
      if (sample != null) samples.add(sample);
    }
    return samples;
  }

  static double _haversineM(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const r = 6371000.0;
    final dLat = _rad(lat2 - lat1);
    final dLon = _rad(lon2 - lon1);
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_rad(lat1)) *
            math.cos(_rad(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return r * c;
  }

  static double _rad(double deg) => deg * (math.pi / 180.0);
}

/// Continuously records the full flight-data feed while a flight is in progress.
///
/// Design (an optimized consolidation of the reference project's separate
/// track-recording / flight-clock / live-buffer services):
///
///  * **Single source of truth** — it observes the shared [FlightState] for
///    start/stop instead of maintaining its own recording flag, so the Flight
///    button, auto-detection and recording never disagree.
///  * **Records the whole [FlightData]** (not just GPS) so altitude/pressure/
///    temperature/vario/etc. are all preserved.
///  * **Throttled sampling** — a new sample is stored only when at least
///    [minInterval] has elapsed *and* the aircraft moved at least
///    [minDistanceM] (or altitude changed enough), which avoids piling up
///    redundant points while stationary.
///  * **Incremental statistics** — distance/altitude/vario extremes are folded
///    in per sample (O(1)) rather than recomputed over the whole track.
///  * **Auto take-off / landing** — when [FlightState.autoDetect] is on, XCTrack's
///    point-speed take-off test and 30-second/altitude/wind landing test drive
///    the flight state. Landing can be automatic, manually confirmed, or
///    disabled; a take-off point within 65 seconds reopens the same track.

/// Kind of a flight start / end handled by the [FlightRecorder].
enum FlightTransitionKind {
  /// A new flight record was started.
  takeoff,

  /// An automatic takeoff within the quick-relaunch window reopened (merged
  /// into) the previous flight record.
  resumedTakeoff,

  /// The current flight record was completed.
  landing,
}

/// A flight start / end, emitted after the recorder has processed it.
@immutable
class FlightTransition {
  const FlightTransition({
    required this.kind,
    required this.automatic,
    this.track,
  });

  final FlightTransitionKind kind;

  /// Whether automatic detection (rather than the user) triggered it.
  final bool automatic;

  /// The track that was started / resumed / completed, if any.
  final FlightTrack? track;
}

/// A recording recovered from the crash-safe journal after the app (or the
/// whole device) stopped mid-flight. Recovered tracks are not in the flight log
/// until [FlightRecorder.restoreInterrupted] is called.
class InterruptedFlight {
  const InterruptedFlight({required this.track, required this.lastSampleTime});

  /// The recording rebuilt from the journal, with its per-sample data intact.
  final FlightTrack track;

  /// Timestamp of the last point that made it to disk.
  final DateTime? lastSampleTime;

  DateTime get startTime => track.startTime;
  DateTime? get endTime => track.endTime;
  Duration get duration => track.duration;
  double get distanceM => track.distanceM;
  int get pointCount => track.pointCount;
  String get localId => track.localId;
}

class FlightRecorder extends ChangeNotifier implements FlightSampleSource {
  FlightRecorder._();
  static final FlightRecorder instance = FlightRecorder._();

  final StreamController<FlightTransition> _transitions =
      StreamController<FlightTransition>.broadcast();

  /// Flight starts / ends (including quick relaunches that resume the
  /// previous record), e.g. for voice announcements.
  Stream<FlightTransition> get transitions => _transitions.stream;

  // ── Tunables ────────────────────────────────────────────────────────────
  /// Minimum time between stored samples.
  static const Duration minInterval = Duration(seconds: 1);

  /// Minimum horizontal movement (m) required to store a new sample when the
  /// [minInterval] gate would otherwise pass. Also stored if altitude changed
  /// by [minAltitudeDeltaM].
  static const double minDistanceM = 3.0;
  static const double minAltitudeDeltaM = 1.0;

  final AutoFlightDetector _autoFlightDetector = AutoFlightDetector();

  FlightState? _flightState;
  FlightDataView? _source;
  bool _bound = false;

  FlightTrack? _current;
  bool _wasFlying = false;
  bool _automaticLandingTransition = false;
  bool _automaticTakeoffTransition = false;
  bool _landingConfirmationPending = false;
  DateTime? _transitionPointTime;
  FlightTrack? _quickRelaunchTrack;
  DateTime? _quickRelaunchAt;

  /// True when [_quickRelaunchTrack] was a short record discarded at landing:
  /// it is kept off the log but can still be resumed by a quick relaunch.
  bool _quickRelaunchTrackDiscarded = false;

  FlightSample? _lastStored;

  /// Crash-safe journal for the recording currently in progress, so a dead
  /// battery (or a killed app) can't take the whole flight with it.
  FlightJournal _journal = FlightJournal.instance;

  /// Swaps the journal out (tests only): the default one writes into the
  /// platform's application-support directory.
  @visibleForTesting
  void useJournalForTesting(FlightJournal journal) => _journal = journal;

  /// Recordings recovered from the journal that are waiting for the pilot's
  /// decision (restore or discard).
  List<InterruptedFlight> _interrupted = const [];

  /// The most recently completed track (available after landing/stop).
  FlightTrack? _lastCompleted;
  FlightTrack? get lastCompletedTrack => _lastCompleted;

  /// All completed flight records, newest first. Backs the Flights screen.
  final List<FlightTrack> _tracks = [];

  /// Whether the persisted log has been read into [_tracks] yet. Writing the
  /// library before that would replace the stored flights with an empty list.
  bool _tracksLoaded = false;

  /// Whether the persisted log has been restored. The Flights screen shows a
  /// loading state until this is true, instead of claiming there are no flights.
  bool get tracksLoaded => _tracksLoaded;

  List<FlightTrack> get tracks => List.unmodifiable(_tracks);

  /// Reads [track]'s per-sample payload back from storage.
  ///
  /// The flight list restores summaries only (the samples of a long log take
  /// seconds to decode), so an action that needs the points - replay, details,
  /// export, upload - calls this first. Returns whether the track now carries
  /// samples; a track whose samples were deleted stays summary-only.
  Future<bool> ensureSamples(FlightTrack track) async {
    if (track.hasSamples) return true;
    final attached = await FlightStore.instance.loadSamples(track);
    if (attached) notifyListeners();
    return attached;
  }

  /// Removes a completed track from the log.
  void deleteTrack(FlightTrack track) {
    deleteTracks([track]);
  }

  /// Removes several completed tracks from the log with a single save and
  /// notification. Returns how many tracks were actually removed.
  int deleteTracks(Iterable<FlightTrack> tracks) {
    var removed = 0;
    for (final track in tracks.toList()) {
      if (!_tracks.remove(track)) continue;
      removed++;
      if (identical(_quickRelaunchTrack, track)) {
        _quickRelaunchTrack = null;
        _quickRelaunchAt = null;
        _quickRelaunchTrackDiscarded = false;
      }
    }
    if (removed == 0) return 0;
    if (_lastCompleted != null && !_tracks.contains(_lastCompleted)) {
      _lastCompleted = _tracks.isNotEmpty ? _tracks.first : null;
    }
    FlightStore.instance.save(_tracks);
    notifyListeners();
    return removed;
  }

  /// Whether [track]'s recorded session lasted less than [threshold].
  static bool isShorterThan(FlightTrack track, Duration threshold) {
    final end = track.endTime;
    final duration = end != null
        ? end.difference(track.startTime)
        : track.duration;
    return !duration.isNegative && duration < threshold;
  }

  /// Logged flights whose recorded session lasted less than [threshold].
  List<FlightTrack> tracksShorterThan(Duration threshold) =>
      _tracks.where((track) => isShorterThan(track, threshold)).toList();

  /// Whether a just-completed recording should be discarded silently because
  /// short-flight cleanup is enabled and it falls below the threshold.
  bool _shouldDiscardNewRecord(FlightTrack track) {
    final settings = RecordingSettings.instance;
    return settings.autoDeleteShortFlights &&
        isShorterThan(
          track,
          Duration(seconds: settings.shortFlightThresholdSeconds),
        );
  }

  /// Drops the per-sample data of a logged track while keeping the flight in
  /// the log (its summary statistics are preserved). The flight can no longer
  /// be replayed afterwards. No-op if the track isn't logged or has no samples.
  void deleteTrackSamples(FlightTrack track) {
    if (!_tracks.contains(track)) return;
    if (track.xcontestAutoUploadPending ||
        track.xcontestUploadStatus == XContestFlightUploadStatus.uploading) {
      return;
    }
    if (!track.hasSamples) return;
    track.clearSamples();
    // Samples are persisted, so re-save to make the deletion durable.
    FlightStore.instance.save(_tracks);
    notifyListeners();
  }

  /// Trims a logged track to the inclusive sample range and persists the
  /// rebuilt summary. At least two samples must remain.
  bool trimTrackSamples(
    FlightTrack track, {
    required int startIndex,
    required int endIndex,
  }) {
    if (!_tracks.contains(track)) return false;
    if (!track.trimSamples(startIndex: startIndex, endIndex: endIndex)) {
      return false;
    }
    FlightStore.instance.save(_tracks);
    notifyListeners();
    return true;
  }

  /// Checks whether [tracks] can be merged (see [FlightMergeValidator]).
  FlightMergeCheck checkMerge(Iterable<FlightTrack> tracks) =>
      FlightMergeValidator.check(
        tracks,
        recording: _current,
        isLogged: _tracks.contains,
      );

  /// Merges [tracks] into a single record that replaces them in the log. The
  /// time between consecutive flights is kept as a [FlightDataGap]. Nothing
  /// changes when validation fails; the returned check lists every reason.
  FlightMergeResult mergeTracks(Iterable<FlightTrack> tracks) {
    final check = checkMerge(tracks);
    if (!check.canMerge) return FlightMergeResult(check: check);

    final merged = FlightTrack.merge(check.ordered);
    for (final track in check.ordered) {
      _tracks.remove(track);
      if (identical(_quickRelaunchTrack, track)) {
        _quickRelaunchTrack = null;
        _quickRelaunchAt = null;
        _quickRelaunchTrackDiscarded = false;
      }
    }
    _tracks
      ..add(merged)
      ..sort((a, b) => b.startTime.compareTo(a.startTime));
    if (_lastCompleted == null ||
        !_tracks.contains(_lastCompleted) ||
        check.ordered.contains(_lastCompleted)) {
      _lastCompleted = _tracks.first;
    }
    FlightStore.instance.save(_tracks);
    notifyListeners();
    return FlightMergeResult(check: check, merged: merged);
  }

  /// Clears the entire flight log.
  void clearTracks() {
    _quickRelaunchTrack = null;
    _quickRelaunchAt = null;
    _quickRelaunchTrackDiscarded = false;
    if (_tracks.isEmpty) return;
    _tracks.clear();
    _lastCompleted = null;
    FlightStore.instance.save(_tracks);
    notifyListeners();
  }

  /// Merges externally-sourced [tracks] (e.g. imported from a `.pbflights.zip`
  /// bundle) into the log, then re-sorts newest-first, persists and notifies.
  /// Callers are responsible for duplicate filtering.
  void importTracks(List<FlightTrack> tracks) {
    if (tracks.isEmpty) return;
    _tracks.addAll(tracks);
    _tracks.sort((a, b) => b.startTime.compareTo(a.startTime));
    _lastCompleted = _tracks.isNotEmpty ? _tracks.first : null;
    FlightStore.instance.save(_tracks);
    notifyListeners();
  }

  /// Persists in-place edits to a logged [track]'s optional metadata (aircraft,
  /// pilot name, and site names) and notifies listeners.
  /// No-op if the track isn't in the log.
  void persistTrackMeta(FlightTrack track) {
    if (!_tracks.contains(track)) return;
    FlightStore.instance.save(_tracks);
    notifyListeners();
  }

  /// Persists local-only metadata that was updated across many tracks at once
  /// (e.g. ParaBeacon Server sync status) and notifies listeners.
  void persistAllTrackMeta() {
    FlightStore.instance.save(_tracks);
    notifyListeners();
  }

  /// DEBUG ONLY — inserts a synthetic completed flight with a full, randomized
  /// per-sample track (real [FlightSample]s carrying GPS position, altitude and
  /// vertical speed) so the Flights screen *and* the replay screen can both be
  /// exercised without a real flight. Statistics are derived from the samples
  /// by [FlightTrack.add], exactly like a genuine recording.
  /// The start/end automation markers are randomized independently so the
  /// Flights list can exercise AUTO and non-AUTO appearances.
  /// No-op in release/profile builds.
  void addRandomDebugTrack() {
    if (!kDebugMode) return;
    final rnd = math.Random();

    // Random start within the last ~30 days and a random duration.
    final now = DateTime.now();
    final start = now.subtract(
      Duration(
        days: rnd.nextInt(30),
        hours: rnd.nextInt(24),
        minutes: rnd.nextInt(60),
      ),
    );
    final durationMin = 5 + rnd.nextInt(55); // 5 .. 60 min
    final sampleCount = math.max(2, durationMin * 6); // ~1 sample / 10 s

    final track = FlightTrack(startTime: start)
      ..startedAutomatically = rnd.nextBool()
      ..endedAutomatically = rnd.nextBool();

    // Keep the generated replay in an interior-China region. The bounds are
    // deliberately conservative so the random walk cannot enter a neighboring
    // country or drift into the sea during the longest generated flight.
    const minChinaLat = 28.5;
    const maxChinaLat = 33.5;
    const minChinaLng = 100.0;
    const maxChinaLng = 108.0;
    var lat = 30.25 + rnd.nextDouble() * 0.8; // Chengdu / Sichuan vicinity
    var lng = 103.6 + rnd.nextDouble() * 1.0;
    var heading = rnd.nextDouble() * 360.0; // degrees
    var altitude = 300.0 + rnd.nextDouble() * 1500.0; // launch altitude (m)

    // Meters-per-degree conversions at this latitude for the step math.
    const double mPerDegLat = 111320.0;
    final double mPerDegLng =
        mPerDegLat * math.cos(lat * math.pi / 180.0).abs().clamp(1e-6, 1.0);

    final spanMs = durationMin * 60 * 1000;
    final dtMs = spanMs ~/ (sampleCount - 1); // ms between samples

    for (var i = 0; i < sampleCount; i++) {
      final t = start.add(Duration(milliseconds: dtMs * i));

      // Smooth-ish random walk: nudge heading and vertical speed each step.
      heading = (heading + (rnd.nextDouble() - 0.5) * 40.0) % 360.0;
      final groundSpeedKph = 25.0 + rnd.nextDouble() * 20.0; // 25 .. 45 km/h
      final vSpeed = (rnd.nextDouble() - 0.45) * 4.0; // ~ -1.8 .. +2.2 m/s

      // Integrate altitude over the step, clamped to a plausible band.
      altitude = (altitude + vSpeed * (dtMs / 1000.0)).clamp(0.0, 4000.0);

      // Advance position along the heading by (speed × dt).
      final stepM = (groundSpeedKph / 3.6) * (dtMs / 1000.0);
      final rad = heading * math.pi / 180.0;
      lat += (stepM * math.cos(rad)) / mPerDegLat;
      lng += (stepM * math.sin(rad)) / mPerDegLng;
      // Enforce the regional guarantee for every generated sample.
      lat = lat.clamp(minChinaLat, maxChinaLat);
      lng = lng.clamp(minChinaLng, maxChinaLng);

      track.add(
        FlightSample(
          time: t,
          data: FlightData(
            verticalSpeed: vSpeed,
            groundSpeed: groundSpeedKph,
            altitude: altitude,
            baroAltitude: altitude,
            gpsAltitude: altitude,
            latitude: lat,
            longitude: lng,
            heading: heading,
            gpsAccuracy: 3.0 + rnd.nextDouble() * 5.0,
            satellites: 6 + rnd.nextInt(8),
            hasFix: true,
            timestamp: t,
          ),
        ),
      );
    }
    track.endTime = start.add(Duration(milliseconds: spanMs));

    // Keep the log newest-first (matches _finishRecording / loadPersisted).
    _tracks.insert(0, track);
    _tracks.sort((a, b) => b.startTime.compareTo(a.startTime));
    _lastCompleted = _tracks.first;
    FlightStore.instance.save(_tracks);
    notifyListeners();
  }

  /// Loads previously-persisted flight tracks from disk (best-effort).
  /// Idempotent — calling more than once merges nothing; the on-disk list
  /// replaces the in-memory one.
  ///
  /// The list is restored from the stored summaries, so it appears as soon as
  /// the index is read; the per-sample payloads stay on disk until a flight is
  /// opened (see [ensureSamples]).
  Future<void> loadPersisted() async {
    final loaded = await FlightStore.instance.load();
    _tracksLoaded = true;
    if (loaded.isEmpty) {
      notifyListeners();
      return;
    }
    _tracks
      ..clear()
      ..addAll(loaded);
    _lastCompleted = _tracks.first;
    notifyListeners();
    // The dashboard keeps showing the newest flight (the vario graph), so it
    // gets its samples straight away; everything else loads on demand.
    unawaited(ensureSamples(_lastCompleted!));
  }

  /// Pushes the in-progress recording to disk right now.
  ///
  /// Called when the app is backgrounded: the process may be killed before it
  /// runs again (an orderly shutdown when the battery runs out, for example), so
  /// everything that is still only in memory needs to reach the journal.
  Future<void> flushToDisk() async {
    await _journal.flush();
    // Never write the flight library before it was read: an empty in-memory
    // list would otherwise replace the user's whole log on disk.
    if (_tracksLoaded) await FlightStore.instance.flush(_tracks);
  }

  /// Stops and saves the current recording immediately instead of waiting for
  /// an automatic landing, then flushes the flight log to disk.
  ///
  /// Used by the low-battery guard so the flight is durable before the device
  /// powers off. Returns the recording that was stopped, or null when nothing
  /// was being recorded.
  Future<FlightTrack?> emergencyStopAndSave() async {
    final track = _current;
    await _journal.flush();
    if (track != null) {
      final fs = _flightState;
      // Stopping the flight state is what completes the recording (see
      // [_onFlightStateChanged]), so the track is logged exactly once.
      if (fs != null && fs.isFlying) {
        fs.stop();
      } else {
        _finishRecording();
      }
    }
    if (_tracksLoaded) await FlightStore.instance.flush(_tracks);
    return track;
  }

  /// Recordings recovered from the journal that are waiting for a decision.
  List<InterruptedFlight> get interruptedFlights =>
      List<InterruptedFlight>.unmodifiable(_interrupted);

  /// Scans the crash-safe journal for flights that were interrupted by a crash,
  /// a killed process or a power-off.
  ///
  /// Call after [loadPersisted] so recordings that were already saved (the
  /// journal delete may simply not have run yet) are recognised and skipped.
  Future<List<InterruptedFlight>> recoverInterrupted() async {
    final found = await _journal.recoverable();
    final pending = <InterruptedFlight>[];
    for (final journaled in found) {
      final track = FlightTrack.fromJson(journaled.trackJson);
      if (track == null) continue;
      if (_isLogged(track)) {
        await _journal.discard(journaled.localId);
        continue;
      }
      track.endTime = journaled.lastSampleTime ?? track.lastRecordedTime;
      pending.add(
        InterruptedFlight(
          track: track,
          lastSampleTime: journaled.lastSampleTime,
        ),
      );
    }
    _interrupted = List<InterruptedFlight>.unmodifiable(pending);
    if (pending.isNotEmpty) notifyListeners();
    return pending;
  }

  /// Adds recovered recordings to the flight log (newest first) and removes
  /// their journals. Returns how many flights were actually added.
  int restoreInterrupted([Iterable<InterruptedFlight>? flights]) {
    final picked = (flights ?? _interrupted).toList();
    if (picked.isEmpty) return 0;
    var added = 0;
    for (final flight in picked) {
      final track = flight.track;
      if (_isLogged(track)) {
        unawaited(_journal.discard(track.localId));
        continue;
      }
      // The app never saw the landing, so this was not an automatic end.
      track.startedAutomatically = null;
      track.endedAutomatically = false;
      _tracks.add(track);
      added++;
      unawaited(_journal.discard(track.localId));
    }
    if (added > 0) {
      _tracks.sort((a, b) => b.startTime.compareTo(a.startTime));
      _lastCompleted = _tracks.first;
      FlightStore.instance.save(_tracks);
    }
    _interrupted = _interrupted
        .where((flight) => !picked.contains(flight))
        .toList(growable: false);
    notifyListeners();
    return added;
  }

  /// Deletes the recovered recordings (and their journals) without logging them.
  Future<void> discardInterrupted([
    Iterable<InterruptedFlight>? flights,
  ]) async {
    final picked = (flights ?? _interrupted).toList();
    if (picked.isEmpty) return;
    for (final flight in picked) {
      await _journal.discard(flight.localId);
    }
    _interrupted = _interrupted
        .where((flight) => !picked.contains(flight))
        .toList(growable: false);
    notifyListeners();
  }

  /// Whether [track] (recovered from a journal) is already in the flight log.
  bool _isLogged(FlightTrack track) {
    for (final existing in _tracks) {
      if (existing.localId == track.localId) return true;
      final startDelta = existing.startTime
          .difference(track.startTime)
          .inSeconds
          .abs();
      if (startDelta <= 5 && existing.pointCount == track.pointCount) {
        return true;
      }
    }
    return false;
  }

  /// The in-progress track, or null when not recording.
  FlightTrack? get currentTrack => _current;

  @override
  List<FlightSample> get currentFlightSamples =>
      _current?.samples ?? const <FlightSample>[];

  bool get isRecording => _current != null;
  int get pointCount => _current?.pointCount ?? 0;
  bool get hasPendingLandingConfirmation => _landingConfirmationPending;

  /// Resolves the manual landing prompt. A negative answer leaves the flight
  /// running and puts the detector into its anti-repeat cooldown.
  void resolveLandingConfirmation(bool landed) {
    if (!_landingConfirmationPending) return;
    _landingConfirmationPending = false;
    _autoFlightDetector.resolveLandingConfirmation();
    if (landed) _flightState?.stop();
    notifyListeners();
  }

  /// Binds to the shared flight state and a data view. Idempotent.
  ///
  /// [source] is normally the data-transform layer so recorded samples use the
  /// same derived values (e.g. averaged vertical speed) the controls display.
  void bind(FlightDataView source, {FlightState? flightState}) {
    final fs = flightState ?? FlightState.instance;
    if (_bound && _source == source && _flightState == fs) return;
    _unbind();
    _source = source;
    _flightState = fs;
    _wasFlying = fs.isFlying;
    source.addListener(_onData);
    fs.addListener(_onFlightStateChanged);
    _bound = true;
    if (fs.isFlying) _beginRecording();
  }

  void _unbind() {
    _source?.removeListener(_onData);
    _flightState?.removeListener(_onFlightStateChanged);
    _bound = false;
  }

  @override
  void dispose() {
    _unbind();
    super.dispose();
  }

  void _onFlightStateChanged() {
    final flying = _flightState?.isFlying ?? false;
    if (flying == _wasFlying) return;
    _wasFlying = flying;
    final transitionPointTime = _transitionPointTime;
    _transitionPointTime = null;
    if (flying) {
      final automaticTakeoff = _automaticTakeoffTransition;
      _automaticTakeoffTransition = false;
      final resumed = _beginRecording(
        allowQuickRelaunch: automaticTakeoff,
        automaticTakeoff: automaticTakeoff,
        at: transitionPointTime,
      );
      _transitions.add(
        FlightTransition(
          kind: resumed
              ? FlightTransitionKind.resumedTakeoff
              : FlightTransitionKind.takeoff,
          automatic: automaticTakeoff,
          track: _current,
        ),
      );
    } else {
      final automaticLanding = _automaticLandingTransition;
      _automaticLandingTransition = false;
      final completed = _current;
      final logged = _finishRecording(automaticLanding: automaticLanding);
      _transitions.add(
        FlightTransition(
          kind: FlightTransitionKind.landing,
          automatic: automaticLanding,
          track: completed,
        ),
      );
      // Keep the just-ended flight resumable during the quick-relaunch window
      // so a follow-up takeoff continues it rather than starting a new flight.
      // This covers an automatic landing (a brief touch-and-go) and also a
      // *manual* stop while automatic detection is enabled: if the pilot stops
      // but motion continues and auto-takeoff fires again shortly after, that
      // is treated as continuing the same flight. A manual stop records no
      // transition time, so the completed track's end time anchors the window.
      final keepResumable =
          completed != null &&
          (automaticLanding || (_flightState?.autoDetect ?? false));
      if (keepResumable) {
        _quickRelaunchTrack = completed;
        _quickRelaunchAt =
            transitionPointTime ?? completed.endTime ?? DateTime.now().toUtc();
        _quickRelaunchTrackDiscarded = !logged;
      } else {
        _quickRelaunchTrack = null;
        _quickRelaunchAt = null;
        _quickRelaunchTrackDiscarded = false;
      }
    }
    notifyListeners();
  }

  /// Starts (or, for a quick relaunch, resumes) the current track. Returns
  /// true when the previous track was resumed instead of starting a new one.
  bool _beginRecording({
    bool allowQuickRelaunch = false,
    bool automaticTakeoff = false,
    DateTime? at,
  }) {
    final relaunchTrack = _quickRelaunchTrack;
    final relaunchAt = _quickRelaunchAt;
    final relaunchDelta = at != null && relaunchAt != null
        ? at.difference(relaunchAt)
        : null;
    if (allowQuickRelaunch &&
        relaunchTrack != null &&
        relaunchAt != null &&
        relaunchDelta != null &&
        !relaunchDelta.isNegative &&
        relaunchDelta < AutoFlightDetector.quickRelaunchWindow &&
        (_quickRelaunchTrackDiscarded || _tracks.remove(relaunchTrack))) {
      _quickRelaunchTrackDiscarded = false;
      relaunchTrack.endTime = null;
      relaunchTrack.endedAutomatically = false;
      _current = relaunchTrack;
      _lastStored = relaunchTrack.samples.isEmpty
          ? null
          : relaunchTrack.samples.last;
      _quickRelaunchTrack = null;
      _quickRelaunchAt = null;
      _lastCompleted = _tracks.isNotEmpty ? _tracks.first : null;
      FlightStore.instance.save(_tracks);
      // Rewrite the journal with every sample kept in memory so the resumed
      // flight stays protected from the start of the recording, not just from
      // the touch-and-go.
      unawaited(_journal.begin(relaunchTrack));
      return true;
    }

    _quickRelaunchTrack = null;
    _quickRelaunchAt = null;
    _quickRelaunchTrackDiscarded = false;
    final aircraft = AircraftSettings.instance;
    _current = FlightTrack(startTime: at?.toUtc() ?? DateTime.now().toUtc())
      ..aircraftFaiClass = aircraft.faiClass
      ..aircraftManufacturer = aircraft.manufacturer
      ..aircraftModel = aircraft.model
      ..aircraftCategory = aircraft.isParagliderClass
          ? aircraft.paragliderCategory
          : aircraft.isHangGliderClass
          ? aircraft.hangGliderCategory
          : null
      ..aircraftTandem = aircraft.tandem
      ..aircraftEngineType = aircraft.engineType
      ..aircraftTrimSpeedKmh = aircraft.trimSpeedKmh
      ..aircraftGoalGlideRatio = aircraft.goalGlideRatio
      ..startedAutomatically = automaticTakeoff
      ..endedAutomatically = false;
    _lastStored = null;
    unawaited(_journal.begin(_current!));
    return false;
  }

  /// Completes the current recording. Returns true when it was added to the
  /// log, false when there was none or it was silently discarded as short.
  bool _finishRecording({bool automaticLanding = false}) {
    final t = _current;
    _current = null;
    _lastStored = null;
    if (t == null) return false;
    // The flight is over (recorded or discarded): its journal is no longer
    // needed for crash recovery.
    unawaited(_journal.finish(t.localId));
    t.endedAutomatically = automaticLanding;
    if (t.samples.isNotEmpty) {
      t.startTime = t.firstRecordedTime;
      t.endTime = t.lastRecordedTime;
    } else {
      t.endTime = DateTime.now().toUtc();
    }
    if (_shouldDiscardNewRecord(t)) return false;
    _lastCompleted = t;
    // Keep empty-but-valid sessions visible even if no sensor sample arrived.
    _tracks.insert(0, t);
    FlightStore.instance.save(_tracks);
    return true;
  }

  void _onData() {
    final source = _source;
    final fs = _flightState;
    if (source == null || fs == null) return;
    final data = source.data;
    final observedAt = DateTime.now();
    final sampleTime = (data.gpsTimestamp ?? data.timestamp ?? observedAt)
        .toUtc();
    final action = _autoFlightDetector.update(
      data: data,
      observedAt: observedAt,
      isFlying: fs.isFlying,
      flightStartedAt: fs.startedAt,
      autoDetectEnabled: fs.autoDetect,
      landingMode: fs.landingMode,
      takeoffSpeedKph: fs.takeoffSpeedKph,
      trimSpeedKph: AircraftSettings.instance.trimSpeedKmh,
      minimumFlightBeforeLanding: Duration(
        seconds: fs.minimumLandingFlightSeconds,
      ),
      landingSpeedFactor: fs.landingSpeedSensitivity,
    );
    switch (action) {
      case AutoFlightAction.takeoff:
        _automaticTakeoffTransition = true;
        _transitionPointTime = sampleTime;
        fs.start(at: sampleTime);
      case AutoFlightAction.automaticLanding:
        _automaticLandingTransition = true;
        _transitionPointTime = sampleTime;
        fs.stop();
      case AutoFlightAction.requestLandingConfirmation:
        _landingConfirmationPending = true;
        notifyListeners();
      case null:
        break;
    }
    final now = sampleTime;

    // Record only while a flight is in progress.
    final track = _current;
    if (track == null) return;
    if (!_shouldStore(data, now)) return;

    final sample = FlightSample(time: now, data: data);
    track.add(sample);
    _lastStored = sample;
    // Mirror the point into the crash-safe journal (buffered, no per-sample IO).
    _journal.append(sample);
    notifyListeners();
  }

  /// Time + distance/altitude gate to avoid redundant points.
  ///
  /// Two modes are supported (see [RecordingSettings.intervalMode]):
  ///  * [RecordingIntervalMode.smart] (default): store at most once per second
  ///    AND only when the aircraft moved ≥ [minDistanceM] horizontally or the
  ///    altitude changed ≥ [minAltitudeDeltaM]. Skips redundant points while
  ///    stationary.
  ///  * [RecordingIntervalMode.fixed1s]: store one point every second
  ///    regardless of movement (fixed 1 Hz).
  bool _shouldStore(FlightData data, DateTime now) {
    final last = _lastStored;
    if (last == null) return true;
    if (now.difference(last.time) < minInterval) return false;

    // Fixed 1 s mode: the 1-second gate above is the only condition.
    if (RecordingSettings.instance.intervalMode ==
        RecordingIntervalMode.fixed1s) {
      return true;
    }

    // Smart mode: also require a minimum movement or altitude change so we
    // don't pile up redundant points while stationary.
    if (data.hasFix && last.data.hasFix) {
      final moved = FlightTrack._haversineM(
        last.data.latitude,
        last.data.longitude,
        data.latitude,
        data.longitude,
      );
      final climbed = (data.altitude - last.data.altitude).abs();
      if (moved < minDistanceM && climbed < minAltitudeDeltaM) return false;
    }
    return true;
  }
}
