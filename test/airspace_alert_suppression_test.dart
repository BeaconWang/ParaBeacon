import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/data/airspace_alert/airspace_alert_engine.dart';
import 'package:parabeacon/data/airspace_alert/airspace_alert_suppression.dart';
import 'package:parabeacon/data/airspace_alert/airspace_alert_zone.dart';
import 'package:parabeacon/data/airspace_alert_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Snooze / dismiss-for-today behaviour, both as a pure model and through the
// store's quick actions (which is what the banner buttons call).

const double _centreLat = 46.0;
const double _centreLon = 7.0;
const double _metresPerDegLat = 111320.0;

const AirspaceAlertEngine _engine = AirspaceAlertEngine();

AirspaceZone _zone({String id = 'zone-1'}) {
  final dLat = 1000 / _metresPerDegLat;
  final dLon = 1000 / (_metresPerDegLat * math.cos(_centreLat * math.pi / 180));
  return AirspaceZone(
    id: id,
    name: 'Test CTR',
    category: AirspaceZoneCategory.ctr,
    shape: AirspaceZoneShape.polygon,
    source: AirspaceZoneSource.library,
    polygon: [
      [_centreLat - dLat, _centreLon - dLon],
      [_centreLat - dLat, _centreLon + dLon],
      [_centreLat + dLat, _centreLon + dLon],
      [_centreLat + dLat, _centreLon - dLon],
    ],
    floorM: 0,
    ceilingM: 2000,
  );
}

AirspaceAlertInput _insideInput(DateTime at) => AirspaceAlertInput(
  latitude: _centreLat,
  longitude: _centreLon,
  altitudeMslM: 600,
  groundSpeedKmh: 0,
  trackDeg: 0,
  timestamp: at,
);

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
  });

  group('AirspaceAlertSuppression', () {
    final now = DateTime(2026, 6, 1, 12, 0);

    test('a 15-minute snooze expires after exactly 15 minutes', () {
      final suppression = AirspaceAlertSuppression.none.snooze(
        'zone-1',
        now,
        duration: const Duration(minutes: 15),
      );

      expect(suppression.isSuppressed('zone-1', now), isTrue);
      expect(
        suppression.isSuppressed(
          'zone-1',
          now.add(const Duration(minutes: 14, seconds: 59)),
        ),
        isTrue,
      );
      expect(
        suppression.isSuppressed('zone-1', now.add(const Duration(minutes: 15))),
        isFalse,
      );
      expect(suppression.isSuppressed('zone-2', now), isFalse);
    });

    test('dismiss-for-today lasts until local midnight only', () {
      final suppression = AirspaceAlertSuppression.none.dismissForToday(
        'zone-1',
        now,
      );

      expect(
        suppression.isSuppressed('zone-1', DateTime(2026, 6, 1, 23, 59)),
        isTrue,
      );
      expect(
        suppression.isSuppressed('zone-1', DateTime(2026, 6, 2, 0, 1)),
        isFalse,
      );
    });

    test('prune drops expired snoozes and yesterday\'s dismissals', () {
      final suppression = AirspaceAlertSuppression.none
          .snooze('a', now, duration: const Duration(minutes: 15))
          .dismissForToday('b', now);

      final later = now.add(const Duration(minutes: 30));
      final pruned = suppression.prune(later);

      expect(pruned.snoozedUntil.containsKey('a'), isFalse);
      expect(pruned.isSuppressed('b', later), isTrue);

      final nextDay = pruned.prune(DateTime(2026, 6, 2, 9));
      expect(nextDay.isEmpty, isTrue);
    });

    test('restore and restoreAll clear the matching entries', () {
      final suppression = AirspaceAlertSuppression.none
          .snooze('a', now, duration: const Duration(minutes: 15))
          .dismissForToday('b', now);

      expect(suppression.entriesAt(now).length, 2);
      expect(suppression.restore('a').isSuppressed('a', now), isFalse);
      expect(suppression.restore('a').isSuppressed('b', now), isTrue);
      expect(suppression.restoreAll().isEmpty, isTrue);
    });

    test('round-trips through JSON', () {
      final suppression = AirspaceAlertSuppression.none
          .snooze('a', now, duration: const Duration(minutes: 15))
          .dismissForToday('b', now);

      final restored = AirspaceAlertSuppression.fromJson(suppression.toJson());
      expect(restored.isSuppressed('a', now), isTrue);
      expect(restored.isSuppressed('b', now), isTrue);
    });

    test('malformed JSON degrades to no suppressions', () {
      expect(AirspaceAlertSuppression.fromJson(null).isEmpty, isTrue);
      expect(
        AirspaceAlertSuppression.fromJson({'snoozedUntil': 'nope'}).isEmpty,
        isTrue,
      );
    });
  });

  group('engine + suppression', () {
    test('a snoozed intrusion reports clear with a suppressed count', () {
      final now = DateTime(2026, 6, 1, 12);
      final state = _engine.evaluate(
        input: _insideInput(now),
        zones: [_zone()],
        settings: const AirspaceAlertSettings(),
        suppression: AirspaceAlertSuppression.none.snooze(
          'zone-1',
          now,
          duration: const Duration(minutes: 15),
        ),
      );

      expect(state.tier, AirspaceAlertTier.clear);
      expect(state.suppressedCount, 1);
    });
  });

  group('AirspaceAlertStore quick actions', () {
    test('snoozeActive clears the banner immediately and keeps it clear', () {
      final store = AirspaceAlertStore.forTesting();
      final now = DateTime(2026, 6, 1, 12);
      final zone = _zone();

      store.evaluate(
        input: _insideInput(now),
        zones: [zone],
        now: now,
        force: true,
      );
      expect(store.state.tier, AirspaceAlertTier.inside);

      store.snoozeActive(now: now);
      expect(store.state.tier, AirspaceAlertTier.clear);
      expect(store.suppression.isSuppressed('zone-1', now), isTrue);

      // Still silenced on the next sample.
      store.evaluate(
        input: _insideInput(now.add(const Duration(minutes: 1))),
        zones: [zone],
        now: now.add(const Duration(minutes: 1)),
        force: true,
      );
      expect(store.state.tier, AirspaceAlertTier.clear);
      expect(store.state.suppressedCount, 1);

      // ...and the intrusion returns once the 15 minutes are over.
      final after = now.add(const Duration(minutes: 16));
      store.evaluate(
        input: _insideInput(after),
        zones: [zone],
        now: after,
        force: true,
      );
      expect(store.state.tier, AirspaceAlertTier.inside);
      expect(store.suppression.isEmpty, isTrue);
    });

    test('dismissActiveForToday silences for the day only', () {
      final store = AirspaceAlertStore.forTesting();
      final now = DateTime(2026, 6, 1, 12);
      final zone = _zone();

      store.evaluate(
        input: _insideInput(now),
        zones: [zone],
        now: now,
        force: true,
      );
      expect(store.state.tier, AirspaceAlertTier.inside);

      store.dismissActiveForToday(now: now);
      expect(store.silencedAirspaces(now: now).length, 1);
      expect(
        store.silencedAirspaces(now: now).single.entry.kind,
        AirspaceSuppressionKind.dismissedForDay,
      );

      // Later the same day: still silent.
      store.evaluate(
        input: _insideInput(DateTime(2026, 6, 1, 22)),
        zones: [zone],
        now: DateTime(2026, 6, 1, 22),
        force: true,
      );
      expect(store.state.tier, AirspaceAlertTier.clear);

      // Next morning the volume warns again without any user action.
      final nextDay = DateTime(2026, 6, 2, 8);
      store.evaluate(
        input: _insideInput(nextDay),
        zones: [zone],
        now: nextDay,
        force: true,
      );
      expect(store.state.tier, AirspaceAlertTier.inside);
      expect(store.silencedAirspaces(now: nextDay), isEmpty);
    });

    test('restoreZone re-enables a dismissed volume', () {
      final store = AirspaceAlertStore.forTesting();
      final now = DateTime(2026, 6, 1, 12);
      final zone = _zone();

      store.evaluate(
        input: _insideInput(now),
        zones: [zone],
        now: now,
        force: true,
      );
      store.dismissActiveForToday(now: now);
      expect(store.silencedAirspaces(now: now).length, 1);

      store.restoreZone('zone-1');
      expect(store.silencedAirspaces(now: now), isEmpty);

      store.evaluate(
        input: _insideInput(now),
        zones: [zone],
        now: now,
        force: true,
      );
      expect(store.state.tier, AirspaceAlertTier.inside);
    });

    test('reset clears a stale alert when telemetry stops', () {
      final store = AirspaceAlertStore.forTesting();
      final now = DateTime(2026, 6, 1, 12);

      store.evaluate(
        input: _insideInput(now),
        zones: [_zone()],
        now: now,
        force: true,
      );
      expect(store.state.tier, AirspaceAlertTier.inside);

      store.reset(reason: AirspaceAlertBlockReason.noFix);
      expect(store.state.tier, AirspaceAlertTier.clear);
      expect(store.state.blockReason, AirspaceAlertBlockReason.noFix);
    });

    test('duplicate samples do not notify listeners twice', () {
      final store = AirspaceAlertStore.forTesting();
      final now = DateTime(2026, 6, 1, 12);
      final zone = _zone();
      var notifications = 0;
      store.addListener(() => notifications++);

      store.evaluate(
        input: _insideInput(now),
        zones: [zone],
        now: now,
        force: true,
      );
      final afterFirst = notifications;
      expect(afterFirst, 1);

      // Same geometry, one metre of altitude drift: no material change.
      store.evaluate(
        input: AirspaceAlertInput(
          latitude: _centreLat,
          longitude: _centreLon,
          altitudeMslM: 600.2,
          timestamp: now.add(const Duration(milliseconds: 250)),
        ),
        zones: [zone],
        now: now.add(const Duration(milliseconds: 250)),
        force: true,
      );
      expect(notifications, afterFirst);
    });

    test('the throttle swallows samples closer than 200 ms', () {
      final store = AirspaceAlertStore.forTesting();
      final now = DateTime(2026, 6, 1, 12);

      expect(
        store.evaluate(
          input: _insideInput(now),
          zones: [_zone()],
          now: now,
          force: true,
        ),
        isTrue,
      );
      expect(
        store.evaluate(
          input: _insideInput(now.add(const Duration(milliseconds: 50))),
          zones: [_zone()],
          now: now.add(const Duration(milliseconds: 50)),
        ),
        isFalse,
      );
    });
  });
}
