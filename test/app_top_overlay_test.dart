import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/audio/altitude_announcement_speaker.dart';
import 'package:parabeacon/controls/airspace_alert_banner.dart';
import 'package:parabeacon/controls/app_top_overlay.dart';
import 'package:parabeacon/data/airspace_alert/airspace_alert_engine.dart';
import 'package:parabeacon/data/airspace_alert/airspace_alert_zone.dart';
import 'package:parabeacon/data/airspace_alert_store.dart';
import 'package:parabeacon/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Regression test for the spoken airspace warning covering the warning banner.
//
// Both surfaces used to be pinned to `Alignment.topCenter` independently: the
// banner in the root navigator's overlay, the announcement caption in the
// `MaterialApp.builder` stack — which paints *above* the Navigator. Every
// spoken airspace warning therefore landed straight on top of the banner that
// says the same thing, hiding the name, class and distance fields.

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

  testWidgets('the spoken caption never covers the airspace banner', (
    tester,
  ) async {
    _driveImminentAlert(DateTime(2026, 6, 1, 12));
    expect(AirspaceAlertStore.instance.state.tier, AirspaceAlertTier.imminent);

    final speaker = AltitudeAnnouncementSpeaker();
    addTearDown(speaker.dispose);

    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: const Scaffold(body: SizedBox.shrink()),
      ),
    );

    // Same hosting as `main.dart`: one overlay entry, both surfaces inside it.
    final entry = OverlayEntry(
      builder: (context) => AppTopOverlay(speaker: speaker),
    );
    navigatorKey.currentState!.overlay!.insert(entry);
    addTearDown(entry.remove);
    await tester.pumpAndSettle();

    expect(find.text('CTR Zone A'), findsOneWidget);
    final bannerBottom = tester.getRect(find.byType(AirspaceAlertBanner)).bottom;

    // The airspace warning is spoken through the shared TTS engine, which
    // publishes the phrase as a caption.
    const spoken = 'CTR Zone A, enter in 30 seconds';
    speaker.caption.value = spoken;
    await tester.pumpAndSettle();

    final caption = find.text(spoken);
    expect(caption, findsOneWidget);
    expect(find.text('CTR Zone A'), findsOneWidget);

    final captionTop = tester.getRect(caption).top;
    expect(
      captionTop,
      greaterThanOrEqualTo(bannerBottom),
      reason: 'the caption must stack below the banner, not over it',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('without a caption the banner still hugs the top edge', (
    tester,
  ) async {
    _driveImminentAlert(DateTime(2026, 6, 1, 12));

    final speaker = AltitudeAnnouncementSpeaker();
    addTearDown(speaker.dispose);

    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: const Scaffold(body: SizedBox.shrink()),
      ),
    );

    final entry = OverlayEntry(
      builder: (context) => AppTopOverlay(speaker: speaker),
    );
    navigatorKey.currentState!.overlay!.insert(entry);
    addTearDown(entry.remove);
    await tester.pumpAndSettle();

    final banner = tester.getRect(find.byType(AirspaceAlertBanner));
    expect(banner.top, lessThan(16));
    // The stack shrink-wraps to the strip it draws instead of stretching the
    // banner down the screen.
    final stack = tester.getRect(
      find
          .descendant(
            of: find.byType(AppTopOverlay),
            matching: find.byType(Column),
          )
          .first,
    );
    expect(
      stack.height,
      lessThan(banner.height + 40),
      reason: 'the top overlay must only claim the strip it draws',
    );
    expect(tester.takeException(), isNull);
  });
}
