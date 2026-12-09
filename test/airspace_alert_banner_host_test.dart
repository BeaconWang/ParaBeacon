import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/controls/airspace_alert_banner.dart';
import 'package:parabeacon/data/airspace_alert/airspace_alert_engine.dart';
import 'package:parabeacon/data/airspace_alert/airspace_alert_zone.dart';
import 'package:parabeacon/data/airspace_alert_store.dart';
import 'package:parabeacon/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Regression test for "No Overlay widget found".
//
// The banner must be hosted inside the root navigator's Overlay. When it was
// mounted in the `MaterialApp.builder` stack instead — i.e. *above* the
// Navigator — every `IconButton.tooltip` threw "No Overlay widget found" as soon
// as it was hovered/long-pressed, and the details sheet could not be opened
// because there was no `Navigator` ancestor either.

AirspaceZone _zone() => AirspaceZone(
  id: 'zone-1',
  name: 'CTR Zone A',
  category: AirspaceZoneCategory.ctr,
  shape: AirspaceZoneShape.circle,
  source: AirspaceZoneSource.library,
  centerLat: 46,
  centerLon: 7,
  radiusM: 1000,
  floorM: 600,
  ceilingM: 2000,
);

/// Puts the store into an "imminent" state: 800 m south of the boundary, flying
/// north at 100 km/h → ~28.8 s to entry. Imminent (not inside) keeps the banner
/// free of the pulsing animation, so `pumpAndSettle` can be used.
void _driveImminentAlert(DateTime at) {
  AirspaceAlertStore.instance.evaluate(
    input: AirspaceAlertInput(
      latitude: 46 - 1800 / 111320,
      longitude: 7,
      altitudeMslM: 900,
      groundSpeedKmh: 100,
      trackDeg: 0,
      timestamp: at,
    ),
    zones: [_zone()],
    now: at,
    force: true,
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    AirspaceAlertStore.instance.reset();
  });

  testWidgets('banner in the navigator overlay can show tooltips and details', (
    tester,
  ) async {
    _driveImminentAlert(DateTime(2026, 6, 1, 12));
    expect(AirspaceAlertStore.instance.state.tier, AirspaceAlertTier.imminent);

    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: const Scaffold(body: SizedBox.shrink()),
      ),
    );

    // Same hosting as `main.dart`: an entry in the root navigator's overlay.
    final entry = OverlayEntry(
      builder: (context) => const AirspaceAlertBanner(),
    );
    navigatorKey.currentState!.overlay!.insert(entry);
    addTearDown(entry.remove);
    await tester.pump();

    final bannerContext = tester.element(find.byType(AirspaceAlertBanner));
    expect(
      Overlay.maybeOf(bannerContext),
      isNotNull,
      reason: 'Tooltip requires an Overlay ancestor',
    );
    expect(
      Navigator.maybeOf(bannerContext),
      isNotNull,
      reason: 'the details sheet requires a Navigator ancestor',
    );
    expect(find.text('CTR Zone A'), findsOneWidget);

    // Long-pressing a quick action asks Tooltip for an overlay entry: the
    // original "No Overlay widget found" crash path.
    await tester.longPress(find.byType(Tooltip).first);
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);

    // Tapping the banner opens the details sheet through the Navigator.
    await tester.tap(find.text('CTR Zone A'));
    await tester.pumpAndSettle();
    expect(find.byType(AirspaceAlertDetailsSheet), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
