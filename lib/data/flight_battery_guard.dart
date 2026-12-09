import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'device_battery_service.dart';
import 'flight_export_service.dart';
import 'flight_recorder.dart';
import 'recording_settings.dart';

/// Pure threshold policy of [FlightBatteryGuard], extracted so the behaviour
/// can be verified without a real device battery.
///
/// Returns the alert that should be raised *now*, or null when nothing needs to
/// happen (battery fine, charging, not recording, protection disabled, or the
/// threshold was already reported for this flight).
FlightBatteryAlert? flightBatteryAlertFor({
  required int? level,
  required bool isCharging,
  required bool recording,
  required bool protectionEnabled,
  required bool alreadyWarned,
  required bool alreadyCritical,
}) {
  if (!protectionEnabled || !recording || level == null || isCharging) {
    return null;
  }
  // The flight already went through the emergency save: nothing left to do.
  if (alreadyCritical) return null;
  if (level <= FlightBatteryGuard.criticalLevel) {
    return FlightBatteryAlert.critical;
  }
  if (level <= FlightBatteryGuard.warningLevel && !alreadyWarned) {
    return FlightBatteryAlert.warning;
  }
  return null;
}

/// The strength of the low-battery warning raised while recording.
enum FlightBatteryAlert {
  /// The battery is getting low: the pilot should plug in a charger.
  warning,

  /// The battery is about to die: the recording was stopped and saved.
  critical,
}

/// Protects an in-progress recording from a dying device battery.
///
/// A phone that powers off mid-flight stops the app with no chance to react,
/// so the last few minutes of samples only exist in memory. The journal (see
/// `FlightJournal`) already makes those samples durable every few seconds; this
/// guard adds the last line of defence:
///
///  * the battery level is polled every [pollInterval] while recording (instead
///    of the background 30 s cadence);
///  * at [warningLevel] (and not charging) the pilot is warned;
///  * at [criticalLevel] the flight is stopped and saved immediately, and a
///    safety IGC copy is written next to the app documents so the flight can be
///    retrieved even if the flight library itself is lost.
///
/// Everything here is best effort: unsupported platforms simply never report a
/// level, and the guard then stays quiet.
class FlightBatteryGuard extends ChangeNotifier {
  FlightBatteryGuard._();

  /// Shared guard instance.
  static final FlightBatteryGuard instance = FlightBatteryGuard._();

  /// Charge level (%) that raises the advisory warning.
  static const int warningLevel = 15;

  /// Charge level (%) that stops and saves the recording.
  static const int criticalLevel = 5;

  /// How often the level is re-read while recording.
  static const Duration pollInterval = Duration(seconds: 10);

  /// Folder (inside the app documents) holding the safety IGC copies.
  static const String safetyFolderName = 'safety_flights';

  void Function(FlightBatteryAlert alert, FlightTrack? savedTrack)? _onAlert;
  bool _initialized = false;
  bool _warned = false;
  bool _criticalHandled = false;
  bool _saving = false;

  FlightBatteryAlert? _activeAlert;
  String? _safetyExportPath;
  DateTime? _lastPollAt;

  /// The alert currently shown, or null when the battery is fine.
  FlightBatteryAlert? get activeAlert => _activeAlert;

  /// Path of the IGC copy written during the last emergency save, if any.
  String? get lastSafetyExportPath => _safetyExportPath;

  bool get isSaving => _saving;

  /// Starts monitoring. [onAlert] is invoked once per threshold crossing.
  Future<void> init({
    required void Function(FlightBatteryAlert alert, FlightTrack? savedTrack)
    onAlert,
  }) async {
    if (_initialized) return;
    _initialized = true;
    _onAlert = onAlert;
    DeviceBatteryService.instance.addListener(_onBatteryChanged);
    FlightRecorder.instance.addListener(_onRecorderChanged);
    RecordingSettings.instance.addListener(_onSettingsChanged);
    _onRecorderChanged();
    await _evaluate();
  }

  @override
  void dispose() {
    DeviceBatteryService.instance.removeListener(_onBatteryChanged);
    FlightRecorder.instance.removeListener(_onRecorderChanged);
    RecordingSettings.instance.removeListener(_onSettingsChanged);
    super.dispose();
  }

  void _onBatteryChanged() => unawaited(_evaluate());

  void _onSettingsChanged() => unawaited(_evaluate());

  /// The recorder notifies on every stored sample (~1 Hz), which is used as the
  /// clock for the faster battery poll. Deliberately timer-free: a pending
  /// [Timer] would outlive the widget tree in tests and, more importantly, buy
  /// nothing while the app is being killed.
  void _onRecorderChanged() {
    final now = DateTime.now();
    final lastPoll = _lastPollAt;
    final due =
        lastPoll == null || now.difference(lastPoll) >= pollInterval;
    if (due &&
        RecordingSettings.instance.lowBatteryProtection &&
        FlightRecorder.instance.isRecording) {
      _lastPollAt = now;
      unawaited(DeviceBatteryService.instance.refreshNow());
    }
    unawaited(_evaluate());
  }

  Future<void> _evaluate() async {
    final battery = DeviceBatteryService.instance;
    final recording = FlightRecorder.instance.isRecording;
    final protectionEnabled = RecordingSettings.instance.lowBatteryProtection;

    final alert = flightBatteryAlertFor(
      level: battery.level,
      isCharging: battery.isCharging,
      recording: recording,
      protectionEnabled: protectionEnabled,
      alreadyWarned: _warned,
      alreadyCritical: _criticalHandled || _saving,
    );

    if (alert == null) {
      if (!protectionEnabled || !recording || battery.isCharging) _reset();
      return;
    }

    if (alert == FlightBatteryAlert.critical) {
      _criticalHandled = true;
      _warned = true;
      await _handleCritical();
      return;
    }

    _warned = true;
    _activeAlert = FlightBatteryAlert.warning;
    notifyListeners();
    _onAlert?.call(FlightBatteryAlert.warning, null);
  }

  void _reset() {
    if (!_warned && !_criticalHandled && _activeAlert == null) return;
    _warned = false;
    _criticalHandled = false;
    _activeAlert = null;
    notifyListeners();
  }

  Future<void> _handleCritical() async {
    _saving = true;
    FlightTrack? saved;
    try {
      saved = await FlightRecorder.instance.emergencyStopAndSave();
      if (saved != null && saved.hasSamples) {
        _safetyExportPath = await _writeSafetyIgc(saved);
      }
      _activeAlert = FlightBatteryAlert.critical;
      notifyListeners();
      _onAlert?.call(FlightBatteryAlert.critical, saved);
    } finally {
      _saving = false;
    }
  }

  /// Writes an IGC copy of [track] into the app documents folder.
  ///
  /// This is deliberately independent of the flight library: if the library
  /// write or the device storage fails, the IGC file may still be readable when
  /// the phone is charged again and connected to a computer.
  Future<String?> _writeSafetyIgc(FlightTrack track) async {
    try {
      final documents = await getApplicationDocumentsDirectory();
      final folder = Directory(p.join(documents.path, safetyFolderName));
      if (!await folder.exists()) {
        await folder.create(recursive: true);
      }
      final name = track.localId.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_');
      final file = File(p.join(folder.path, '$name.igc'));
      await file.writeAsString(
        FlightExportService.instance.buildIgc(track),
        flush: true,
      );
      return file.path;
    } catch (_) {
      return null;
    }
  }
}
