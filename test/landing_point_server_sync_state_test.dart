import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/data/landing_point_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('tracks the incremental server state per landing point', () async {
    SharedPreferences.setMockInitialValues({});
    final store = LandingPointStore.instance;
    await store.load();
    await store.bindServerAccount('account-1');

    final home = LandingPoint.create(
      name: 'Home LZ',
      latitude: 1,
      longitude: 2,
    )!;
    final valley = LandingPoint.create(
      name: 'Valley LZ',
      latitude: 3,
      longitude: 4,
    )!;
    await store.add(home);
    await store.add(valley);

    var plan = store.pendingServerPlan;
    expect(plan.upserts.map((point) => point.id), [valley.id, home.id]);
    expect(plan.deletions, isEmpty);
    expect(plan.includeDefault, isFalse);
    expect(store.isSyncedWithServer(home), isFalse);

    await store.setDefault(home.id);
    plan = store.pendingServerPlan;
    expect(plan.includeDefault, isTrue);
    expect(plan.defaultId, home.id);
    expect(plan.changeCount, 3);

    await store.applyServerPush(
      upserts: plan.upserts,
      deletions: plan.deletions,
      defaultId: plan.defaultId,
      defaultIncluded: plan.includeDefault,
    );
    expect(store.pendingServerPlan.isEmpty, isTrue);
    expect(store.isSyncedWithServer(home), isTrue);
    expect(store.isSyncedWithServer(valley), isTrue);
    expect(store.isDefaultSyncedWithServer, isTrue);

    // Editing one entry makes only that entry pending again.
    await store.update(
      LandingPoint(
        id: home.id,
        name: 'Home LZ north',
        latitude: 1,
        longitude: 2,
        createdAt: home.createdAt,
      ),
    );
    plan = store.pendingServerPlan;
    expect(plan.upserts.map((point) => point.id), [home.id]);
    expect(plan.includeDefault, isFalse);
    expect(plan.changeCount, 1);

    // Deleting a synced entry queues a server-side removal.
    await store.remove(valley.id);
    plan = store.pendingServerPlan;
    expect(plan.deletions, [valley.id]);

    await store.applyServerPush(
      upserts: plan.upserts,
      deletions: plan.deletions,
      defaultIncluded: false,
    );
    expect(store.pendingServerPlan.isEmpty, isTrue);

    // A point that never reached the server leaves no tombstone behind.
    final temporary = LandingPoint.create(
      name: 'Temp',
      latitude: 5,
      longitude: 6,
    )!;
    await store.add(temporary);
    await store.remove(temporary.id);
    expect(store.pendingServerPlan.isEmpty, isTrue);

    final prefs = await SharedPreferences.getInstance();
    final persisted =
        jsonDecode(prefs.getString('pb.landingPoints.v1')!) as Map;
    final serverState = persisted['server'] as Map;
    expect(serverState['accountId'], 'account-1');
    expect(serverState['hasDefault'], isTrue);
    expect((serverState['fingerprints'] as Map).keys, [home.id]);

    // A different pilot must not inherit the previous account's sync state.
    await store.bindServerAccount('account-2');
    expect(store.isSyncedWithServer(store.points.single), isFalse);
    expect(store.pendingServerPlan.deletions, isEmpty);
    expect(store.pendingServerPlan.includeDefault, isTrue);
  });
}
