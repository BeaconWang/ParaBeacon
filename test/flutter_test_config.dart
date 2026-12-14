import 'dart:async';
import 'dart:io';

import 'package:parabeacon/data/flight_store.dart';

/// Keeps every Flutter test process away from the developer's real flight
/// library. Many unrelated widget tests import synthetic tracks through the
/// recorder, which schedules a store save even when the test never mentions
/// [FlightStore] directly.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final directory = await Directory.systemTemp.createTemp(
    'parabeacon_test_store_',
  );
  await FlightStore.instance.useSupportDirectoryForTesting(
    () async => directory,
  );
  try {
    await testMain();
  } finally {
    // Cancel timers and drain file operations before deleting their root.
    await FlightStore.instance.useSupportDirectoryForTesting(
      () async => directory,
    );
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  }
}
