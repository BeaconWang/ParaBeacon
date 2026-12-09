import 'package:flutter/foundation.dart';

/// Why an airspace alert silenced a volume.
enum AirspaceSuppressionKind {
  /// Temporary (default 15 minutes) — for thermalling near a boundary.
  snooze,

  /// Until local midnight — for a volume the pilot has decided to ignore.
  dismissedForDay,
}

/// One silenced airspace, as shown by the "silenced airspaces" management view.
@immutable
class AirspaceSuppressionEntry {
  const AirspaceSuppressionEntry({
    required this.zoneId,
    required this.kind,
    required this.until,
  });

  final String zoneId;
  final AirspaceSuppressionKind kind;

  /// Instant the suppression stops applying: the snooze deadline, or the next
  /// local midnight for a day dismissal.
  final DateTime until;

  bool isActiveAt(DateTime now) => now.isBefore(until);

  Duration remainingFrom(DateTime now) {
    final left = until.difference(now);
    return left.isNegative ? Duration.zero : left;
  }
}

/// Immutable snooze / dismiss-for-today bookkeeping.
///
/// Kept deliberately free of timers and storage: the alert engine only asks
/// "is this volume silenced right now?", so the whole suppression model is
/// deterministic and therefore unit-testable with an injected clock.
@immutable
class AirspaceAlertSuppression {
  const AirspaceAlertSuppression({
    this.snoozedUntil = const {},
    this.dismissedOn = const {},
  });

  /// Zone id → instant the snooze expires.
  final Map<String, DateTime> snoozedUntil;

  /// Zone id → local date (midnight) the pilot dismissed it for.
  final Map<String, DateTime> dismissedOn;

  static const AirspaceAlertSuppression none = AirspaceAlertSuppression();

  bool get isEmpty => snoozedUntil.isEmpty && dismissedOn.isEmpty;

  bool get isNotEmpty => !isEmpty;

  /// Whether [zoneId] must stay silent at [now].
  bool isSuppressed(String zoneId, DateTime now, {Duration? snoozeDuration}) {
    final snooze = snoozedUntil[zoneId];
    if (snooze != null && now.isBefore(snooze)) return true;
    final dismissed = dismissedOn[zoneId];
    if (dismissed != null && isSameLocalDay(dismissed, now)) return true;
    return false;
  }

  /// Snoozes [zoneId] for [duration] starting at [now].
  AirspaceAlertSuppression snooze(
    String zoneId,
    DateTime now, {
    required Duration duration,
  }) {
    final next = Map<String, DateTime>.of(snoozedUntil)
      ..[zoneId] = now.add(duration);
    // A snooze supersedes a stale day dismissal so restoring later is
    // unambiguous.
    final dismissed = Map<String, DateTime>.of(dismissedOn)..remove(zoneId);
    return AirspaceAlertSuppression(
      snoozedUntil: next,
      dismissedOn: dismissed,
    );
  }

  /// Dismisses [zoneId] for the rest of the local day.
  AirspaceAlertSuppression dismissForToday(String zoneId, DateTime now) {
    final next = Map<String, DateTime>.of(dismissedOn)..[zoneId] = startOfDay(now);
    final snoozed = Map<String, DateTime>.of(snoozedUntil)..remove(zoneId);
    return AirspaceAlertSuppression(
      snoozedUntil: snoozed,
      dismissedOn: next,
    );
  }

  /// Removes every suppression for [zoneId] (both snooze and day dismissal).
  AirspaceAlertSuppression restore(String zoneId) {
    if (!snoozedUntil.containsKey(zoneId) && !dismissedOn.containsKey(zoneId)) {
      return this;
    }
    return AirspaceAlertSuppression(
      snoozedUntil: Map<String, DateTime>.of(snoozedUntil)..remove(zoneId),
      dismissedOn: Map<String, DateTime>.of(dismissedOn)..remove(zoneId),
    );
  }

  /// Removes every suppression.
  AirspaceAlertSuppression restoreAll() =>
      isEmpty ? this : AirspaceAlertSuppression.none;

  /// Drops expired snoozes and dismissals from a previous day.
  ///
  /// Called on every evaluation so a long flight crossing midnight does not
  /// accumulate stale entries (and so a "dismissed for today" volume comes
  /// back the next morning without user action).
  AirspaceAlertSuppression prune(DateTime now) {
    if (isEmpty) return this;
    final snoozed = <String, DateTime>{};
    snoozedUntil.forEach((zoneId, until) {
      if (now.isBefore(until)) snoozed[zoneId] = until;
    });
    final dismissed = <String, DateTime>{};
    dismissedOn.forEach((zoneId, day) {
      if (isSameLocalDay(day, now)) dismissed[zoneId] = day;
    });
    if (snoozed.length == snoozedUntil.length &&
        dismissed.length == dismissedOn.length) {
      return this;
    }
    return AirspaceAlertSuppression(
      snoozedUntil: snoozed,
      dismissedOn: dismissed,
    );
  }

  /// Every currently active suppression, soonest-expiring first.
  List<AirspaceSuppressionEntry> entriesAt(DateTime now) {
    final out = <AirspaceSuppressionEntry>[];
    snoozedUntil.forEach((zoneId, until) {
      if (now.isBefore(until)) {
        out.add(
          AirspaceSuppressionEntry(
            zoneId: zoneId,
            kind: AirspaceSuppressionKind.snooze,
            until: until,
          ),
        );
      }
    });
    dismissedOn.forEach((zoneId, day) {
      if (isSameLocalDay(day, now)) {
        out.add(
          AirspaceSuppressionEntry(
            zoneId: zoneId,
            kind: AirspaceSuppressionKind.dismissedForDay,
            until: startOfDay(now).add(const Duration(days: 1)),
          ),
        );
      }
    });
    out.sort((a, b) => a.until.compareTo(b.until));
    return out;
  }

  Map<String, Object?> toJson() => {
    'snoozedUntil': {
      for (final entry in snoozedUntil.entries)
        entry.key: entry.value.toIso8601String(),
    },
    'dismissedOn': {
      for (final entry in dismissedOn.entries)
        entry.key: entry.value.toIso8601String(),
    },
  };

  /// Parses a persisted payload; malformed records are dropped rather than
  /// failing the whole load.
  static AirspaceAlertSuppression fromJson(Object? raw) {
    if (raw is! Map) return none;
    Map<String, DateTime> read(Object? node) {
      final out = <String, DateTime>{};
      if (node is Map) {
        node.forEach((key, value) {
          if (key is! String || key.isEmpty) return;
          if (value is! String) return;
          final parsed = DateTime.tryParse(value);
          if (parsed == null) return;
          out[key] = parsed;
        });
      }
      return out;
    }

    return AirspaceAlertSuppression(
      snoozedUntil: read(raw['snoozedUntil']),
      dismissedOn: read(raw['dismissedOn']),
    );
  }
}

/// Local midnight of [time].
DateTime startOfDay(DateTime time) {
  final local = time.toLocal();
  return DateTime(local.year, local.month, local.day);
}

/// Whether two instants fall on the same local calendar day.
bool isSameLocalDay(DateTime a, DateTime b) {
  final localA = a.toLocal();
  final localB = b.toLocal();
  return localA.year == localB.year &&
      localA.month == localB.month &&
      localA.day == localB.day;
}
