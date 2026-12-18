import 'package:flutter/foundation.dart';

import 'asfc_auth_service.dart';
import 'flight_recorder.dart';
import 'geo_math.dart';
import 'landing_point_store.dart';
import 'parabeacon_account_service.dart';
import 'xcontest_auth_service.dart';

/// Names a flight can be filled with on demand: the pilot name of the signed-in
/// account and the saved landing points that sit at the flight's two ends.
@immutable
class FlightNameSuggestions {
  const FlightNameSuggestions({
    this.pilotName,
    this.takeoffSite,
    this.landingSite,
  });

  /// A saved landing point only names a site when it is this close to the
  /// flight's own takeoff or landing position. Landing points are the spots a
  /// pilot flies from or to, so anything farther away would mislabel the flight.
  static const double siteMatchRadiusMeters = 5000;

  final String? pilotName;
  final String? takeoffSite;
  final String? landingSite;

  bool get isEmpty =>
      pilotName == null && takeoffSite == null && landingSite == null;

  /// Resolves every name the accounts and the saved landing points can offer
  /// for [track]. Accounts are read from memory only, so this works offline.
  static Future<FlightNameSuggestions> resolve(FlightTrack track) async {
    final pilotName = await _pilotNameFromSignedInAccounts();
    final store = LandingPointStore.instance;
    try {
      await store.load();
    } on Exception {
      // An unreadable store leaves the site names empty rather than failing.
    }
    final fixes = track.samples
        .where((sample) => sample.data.hasFix)
        .toList(growable: false);
    final takeoffLatitude = fixes.isNotEmpty
        ? fixes.first.data.latitude
        : track.takeoffLatitude;
    final takeoffLongitude = fixes.isNotEmpty
        ? fixes.first.data.longitude
        : track.takeoffLongitude;
    final landingLatitude = fixes.isNotEmpty
        ? fixes.last.data.latitude
        : track.landingLatitude;
    final landingLongitude = fixes.isNotEmpty
        ? fixes.last.data.longitude
        : track.landingLongitude;
    return FlightNameSuggestions(
      pilotName: pilotName,
      takeoffSite: siteNameNear(
        store.points,
        latitude: takeoffLatitude,
        longitude: takeoffLongitude,
      ),
      landingSite: siteNameNear(
        store.points,
        latitude: landingLatitude,
        longitude: landingLongitude,
      ),
    );
  }

  /// The name of the landing point closest to the given position, or null when
  /// no saved point is within [siteMatchRadiusMeters].
  static String? siteNameNear(
    Iterable<LandingPoint> points, {
    required double? latitude,
    required double? longitude,
  }) {
    if (latitude == null ||
        longitude == null ||
        !latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      return null;
    }
    LandingPoint? nearest;
    var shortestDistance = double.infinity;
    for (final point in points) {
      final distance = GeoMath.distanceMeters(
        latitude,
        longitude,
        point.latitude,
        point.longitude,
      );
      if (distance < shortestDistance) {
        shortestDistance = distance;
        nearest = point;
      }
    }
    if (nearest == null || shortestDistance > siteMatchRadiusMeters) {
      return null;
    }
    return nearest.name;
  }

  /// The pilot name to use for a flight, preferring the ParaBeacon account and
  /// falling back to XContest and then ASFC.
  static String? pilotNameFromAccounts({
    String? paraBeacon,
    String? xContest,
    String? asfc,
  }) {
    for (final candidate in [paraBeacon, xContest, asfc]) {
      final trimmed = candidate?.trim();
      if (trimmed != null && trimmed.isNotEmpty) return trimmed;
    }
    return null;
  }

  static Future<String?> _pilotNameFromSignedInAccounts() async {
    String? paraBeacon;
    String? xContest;
    String? asfc;

    final account = ParaBeaconAccountService.instance;
    await _loadQuietly(account.load);
    if (account.isSignedIn) {
      final user = account.user;
      paraBeacon = _nonEmpty(user?.displayName) ?? _nonEmpty(user?.username);
    }

    final xc = XContestAuthService.instance;
    await _loadQuietly(xc.load);
    if (xc.isSignedIn) {
      xContest = _nonEmpty(xc.fullName) ?? _nonEmpty(xc.username);
    }

    final asfcAuth = AsfcAuthService.instance;
    await _loadQuietly(asfcAuth.load);
    if (asfcAuth.isSignedIn) {
      asfc =
          _nonEmpty(asfcAuth.certificateStatus.fullName) ??
          _nonEmpty(asfcAuth.username);
    }

    return pilotNameFromAccounts(
      paraBeacon: paraBeacon,
      xContest: xContest,
      asfc: asfc,
    );
  }

  /// Reading a saved session is local and quick; the bound keeps the fill
  /// action responsive if the secure storage plugin stalls.
  static Future<void> _loadQuietly(Future<void> Function() load) async {
    try {
      await load().timeout(const Duration(seconds: 2));
    } on Exception {
      // An unreadable store leaves that account signed out for this lookup.
    }
  }

  static String? _nonEmpty(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}
