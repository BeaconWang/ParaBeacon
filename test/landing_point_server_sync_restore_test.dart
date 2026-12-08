import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/data/landing_point_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('restores queued server deletions from storage', () async {
    final saved = LandingPoint(
      id: 'client-point-1',
      name: 'Main LZ',
      latitude: 47.1,
      longitude: 8.5,
      createdAt: DateTime.utc(2026, 10, 22),
    );
    SharedPreferences.setMockInitialValues({
      'pb.landingPoints.v1': jsonEncode({
        'points': [saved.toJson()],
        'defaultId': saved.id,
        'server': {
          'accountId': 'account-1',
          'fingerprints': {'stale-point': 'deadbeef'},
          'deletions': ['removed-point', saved.id, 42],
          'hasDefault': true,
          'defaultId': null,
        },
      }),
    });
    final store = LandingPointStore.instance;
    await store.load();

    final plan = store.pendingServerPlan;
    // The stale fingerprint belongs to no saved point, the local id is not a
    // tombstone and the numeric entry is ignored.
    expect(plan.upserts.map((point) => point.id), [saved.id]);
    expect(plan.deletions, ['removed-point']);
    expect(store.isSyncedWithServer(saved), isFalse);
    expect(plan.includeDefault, isTrue);
    expect(plan.defaultId, saved.id);
  });
}
