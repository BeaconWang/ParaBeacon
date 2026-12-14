import 'dart:io';

import 'package:parabeacon/data/flight_store.dart';
import 'package:path/path.dart' as p;

/// Points [FlightStore]'s payload files at a throwaway support directory for
/// one test, so the suite never writes into the real application support
/// folder. Install it in `setUp` and call [dispose] in `tearDown`.
class TempFlightStoreDirectory {
  TempFlightStoreDirectory._(this.directory);

  /// Stands in for the application support directory; the store keeps its
  /// payloads in `<directory>/flights`.
  final Directory directory;

  static Future<TempFlightStoreDirectory> install() async {
    final directory = await Directory.systemTemp.createTemp(
      'parabeacon_flights_',
    );
    await FlightStore.instance.useSupportDirectoryForTesting(
      () async => directory,
    );
    return TempFlightStoreDirectory._(directory);
  }

  /// Payload file of the flight with [localId].
  File payloadFile(String localId) => File(
    p.join(directory.path, 'flights', FlightStore.payloadFileName(localId)),
  );

  Future<void> dispose() async {
    // Drain and cancel this test's work, but deliberately keep the singleton
    // pointed at the throwaway directory. Resetting it to the application
    // support directory here would let a late recorder notification write into
    // the developer's real app data before the next test installs its folder.
    await FlightStore.instance.useSupportDirectoryForTesting(
      () async => directory,
    );
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  }
}
