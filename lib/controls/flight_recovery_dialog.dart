import 'package:flutter/material.dart';

import '../data/flight_recorder.dart';
import '../l10n/app_localizations.dart';

/// What the pilot chose in the interrupted-flight prompt.
enum FlightRecoveryChoice {
  /// Add the recovered recording(s) to the flight log.
  restore,

  /// Throw the recovered recording(s) away.
  discard,

  /// Keep the recovered recording(s) *and* pull anything missing from
  /// ParaBeacon Server.
  restoreAndSyncServer,
}

/// Prompts the pilot about recordings recovered from the crash-safe journal
/// after an app/device shutdown during a flight.
///
/// [serverSyncAvailable] hides the "restore from server" action while no
/// ParaBeacon account is signed in, because the server library is only
/// readable with that account.
Future<FlightRecoveryChoice?> showFlightRecoveryDialog(
  BuildContext context, {
  required List<InterruptedFlight> flights,
  bool serverSyncAvailable = true,
}) {
  final l10n = AppLocalizations.of(context);
  return showDialog<FlightRecoveryChoice>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      icon: const Icon(Icons.restore_page_outlined),
      title: Text(l10n.flightRecoveryTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.flightRecoveryBody),
          const SizedBox(height: 12),
          for (final flight in flights.take(3))
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                describeInterruptedFlight(flight),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          if (flights.length > 3)
            Text(
              l10n.flightRecoveryMulti(flights.length),
              style: Theme.of(context).textTheme.bodySmall,
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () =>
              Navigator.of(context).pop(FlightRecoveryChoice.discard),
          child: Text(l10n.flightRecoveryDiscard),
        ),
        if (serverSyncAvailable)
          TextButton(
            onPressed: () => Navigator.of(
              context,
            ).pop(FlightRecoveryChoice.restoreAndSyncServer),
            child: Text(l10n.flightRecoveryFromServer),
          ),
        FilledButton(
          onPressed: () =>
              Navigator.of(context).pop(FlightRecoveryChoice.restore),
          child: Text(l10n.flightRecoveryRestore),
        ),
      ],
    ),
  );
}

/// "2026-12-07 13:20 · 1h42m · 38.6 km" for one recovered recording.
String describeInterruptedFlight(InterruptedFlight flight) {
  final start = flight.startTime.toLocal();
  final date =
      '${start.year}-${_two(start.month)}-${_two(start.day)} '
      '${_two(start.hour)}:${_two(start.minute)}';
  final duration = flight.duration;
  final durationText = duration.inHours > 0
      ? '${duration.inHours}h${_two(duration.inMinutes % 60)}m'
      : '${duration.inMinutes}m';
  final kilometers = flight.distanceM / 1000.0;
  final distanceText = kilometers >= 100
      ? kilometers.toStringAsFixed(0)
      : kilometers.toStringAsFixed(1);
  return '$date · $durationText · $distanceText km';
}

String _two(int value) => value.toString().padLeft(2, '0');
