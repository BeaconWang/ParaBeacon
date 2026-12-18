import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FlightDetailsSettings extends ChangeNotifier {
  FlightDetailsSettings._();

  static final FlightDetailsSettings instance = FlightDetailsSettings._();

  static const _filterOutliersKey = 'pb.flightDetails.filterVarioOutliers';
  static const _madMultiplierKey = 'pb.flightDetails.outlierMadMultiplier';
  static const _windowSecondsKey = 'pb.flightDetails.outlierWindowSeconds';
  static const _maximumRateKey = 'pb.flightDetails.maximumVerticalSpeed';
  // Written by an earlier build that remembered the choice across flights.
  static const _legacyForceGpsAltitudeKey = 'pb.flightDetails.forceGpsAltitude';

  bool _filterVarioOutliers = true;
  double _madMultiplier = 4.0;
  int _windowSeconds = 30;
  double _maximumVerticalSpeedMs = 20.0;
  bool _forceGpsAltitude = false;
  bool _loaded = false;

  bool get filterVarioOutliers => _filterVarioOutliers;
  double get madMultiplier => _madMultiplier;
  int get windowSeconds => _windowSeconds;
  double get maximumVerticalSpeedMs => _maximumVerticalSpeedMs;

  /// When set, the flight-details view reads altitudes from the GPS fix instead
  /// of the pressure sensor, for flights recorded with an out-of-calibration
  /// (or missing) barometer. The choice belongs to the flight being viewed: it
  /// is kept in memory only, and every flight-details page starts from the
  /// pressure sensor (see [resetForceGpsAltitude]).
  bool get forceGpsAltitude => _forceGpsAltitude;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final preferences = await SharedPreferences.getInstance();
      _filterVarioOutliers = preferences.getBool(_filterOutliersKey) ?? true;
      _madMultiplier = (preferences.getDouble(_madMultiplierKey) ?? 4.0).clamp(
        2.0,
        8.0,
      );
      _windowSeconds = (preferences.getInt(_windowSecondsKey) ?? 30).clamp(
        10,
        120,
      );
      _maximumVerticalSpeedMs = (preferences.getDouble(_maximumRateKey) ?? 20.0)
          .clamp(5.0, 40.0);
      // A saved choice must not switch later flights to GPS behind the pilot's
      // back now that the altitude source is decided per flight.
      await preferences.remove(_legacyForceGpsAltitudeKey);
    } catch (_) {
      // Keep the safe defaults when preference storage is unavailable.
    }
    notifyListeners();
  }

  Future<void> setFilterVarioOutliers(bool enabled) async {
    if (_filterVarioOutliers == enabled) return;
    _filterVarioOutliers = enabled;
    notifyListeners();
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(_filterOutliersKey, enabled);
    } catch (_) {
      // The in-memory choice still applies for this session.
    }
  }

  Future<void> setMadMultiplier(double value) async {
    final normalized = value.clamp(2.0, 8.0).toDouble();
    if (_madMultiplier == normalized) return;
    _madMultiplier = normalized;
    notifyListeners();
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setDouble(_madMultiplierKey, normalized);
    } catch (_) {
      // The in-memory choice still applies for this session.
    }
  }

  Future<void> setWindowSeconds(double value) async {
    final normalized = value.round().clamp(10, 120);
    if (_windowSeconds == normalized) return;
    _windowSeconds = normalized;
    notifyListeners();
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setInt(_windowSecondsKey, normalized);
    } catch (_) {
      // The in-memory choice still applies for this session.
    }
  }

  Future<void> setMaximumVerticalSpeedMs(double value) async {
    final normalized = value.clamp(5.0, 40.0).toDouble();
    if (_maximumVerticalSpeedMs == normalized) return;
    _maximumVerticalSpeedMs = normalized;
    notifyListeners();
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setDouble(_maximumRateKey, normalized);
    } catch (_) {
      // The in-memory choice still applies for this session.
    }
  }

  /// Switches the flight being viewed to or from the GPS fixes. The choice is
  /// not persisted, so it lasts until the next flight-details page opens.
  Future<void> setForceGpsAltitude(bool enabled) async {
    if (_forceGpsAltitude == enabled) return;
    _forceGpsAltitude = enabled;
    notifyListeners();
  }

  /// Puts the altitude source back on the pressure sensor without notifying
  /// listeners, for a flight-details page that is only now opening - nothing
  /// can have reacted to the previous flight's choice yet.
  void resetForceGpsAltitude() {
    _forceGpsAltitude = false;
  }
}
