import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/data/flight_recorder.dart';
import 'package:parabeacon/data/flight_store.dart';
import 'package:parabeacon/data/xcontest_flight_upload_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/flight_store_dir.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TempFlightStoreDirectory store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = await TempFlightStoreDirectory.install();
  });

  tearDown(() => store.dispose());

  test('XContest upload status and pending task survive persistence', () async {
    final start = DateTime.utc(2026, 11, 18, 9, 30);
    final track = FlightTrack(startTime: start)
      ..endTime = start.add(const Duration(minutes: 15))
      ..xcontestUploadStatus = XContestFlightUploadStatus.failed
      ..xcontestAutoUploadPending = true
      ..xcontestAutoUploadDueAt = start.add(const Duration(minutes: 16))
      ..xcontestAutoUploadRetryAt = start.add(const Duration(minutes: 17))
      ..xcontestAutoUploadAttempts = 2;

    await FlightStore.instance.flush([track]);
    final restored = (await FlightStore.instance.load()).single;

    expect(restored.localId, track.localId);
    expect(restored.xcontestUploadStatus, XContestFlightUploadStatus.failed);
    expect(restored.xcontestAutoUploadPending, isTrue);
    expect(
      restored.xcontestAutoUploadDueAt,
      start.add(const Duration(minutes: 16)),
    );
    expect(
      restored.xcontestAutoUploadRetryAt,
      start.add(const Duration(minutes: 17)),
    );
    expect(restored.xcontestAutoUploadAttempts, 2);
  });

  test('existing flight records default to not uploaded', () {
    final start = DateTime.utc(2026, 11, 18, 9, 30);
    final track = FlightTrack(startTime: start)
      ..endTime = start.add(const Duration(minutes: 15));

    final restored = FlightTrack.fromJson(track.toJson())!;

    expect(
      restored.xcontestUploadStatus,
      XContestFlightUploadStatus.notUploaded,
    );
    expect(restored.xcontestAutoUploadPending, isFalse);
  });

  test('flight-library exports omit device-local upload queue metadata', () {
    final start = DateTime.utc(2026, 11, 18, 9, 30);
    final track = FlightTrack(startTime: start)
      ..endTime = start.add(const Duration(minutes: 15))
      ..xcontestUploadStatus = XContestFlightUploadStatus.failed
      ..xcontestAutoUploadPending = true;

    final exported = track.toJson(includeLocalState: false);

    expect(exported.containsKey('localId'), isFalse);
    expect(exported.containsKey('xcontestUploadStatus'), isFalse);
    expect(exported.containsKey('xcontestAutoUploadPending'), isFalse);
  });

  group('XContest claim window', () {
    final now = DateTime.utc(2026, 12, 8, 12);

    test('accepts a flight flown inside the last 14 days', () {
      expect(
        XContestFlightUploadService.isWithinClaimWindow(
          now.subtract(const Duration(days: 3)),
          now: now,
        ),
        isTrue,
      );
      expect(
        XContestFlightUploadService.isWithinClaimWindow(
          now.subtract(const Duration(days: 14)),
          now: now,
        ),
        isTrue,
      );
    });

    test('rejects a flight older than 14 days', () {
      expect(
        XContestFlightUploadService.isWithinClaimWindow(
          now.subtract(const Duration(days: 14, minutes: 1)),
          now: now,
        ),
        isFalse,
      );
    });
  });
}
