import 'dart:convert';

import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:parabeacon/data/auto_flight_detector.dart';
import 'package:parabeacon/data/dashboard_layout_remote_service.dart';
import 'package:parabeacon/data/flight_data_provider.dart';
import 'package:parabeacon/data/flight_data_transformer.dart';
import 'package:parabeacon/data/flight_state.dart';
import 'package:parabeacon/data/raw_flight_data_source.dart';
import 'package:parabeacon/l10n/app_localizations.dart';
import 'package:parabeacon/main.dart';

const _blankPrompt =
    'This dashboard is empty. Load the most liked layout from the ParaBeacon Server?';

void main() {
  // Voice announcements are on by default and warm up the text-to-speech
  // engine at startup. Answer its channel immediately so no call is left
  // waiting on its timeout after the test ends. Mock preferences for each test
  // so startup layout state is isolated and deterministic.
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_tts'),
          (call) async => call.method == 'getEngines' ? <String>[] : 1,
        );
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_tts'), null);
  });

  /// Overrides the target platform to Windows for the duration of a test.
  ///
  /// flutter_test reports the target platform as "android", which makes the
  /// BLE init path run and throw (flutter_blue_plus has no test binding).
  /// The test host is really Windows, where BLE is a guarded no-op — mirror
  /// that so startup stays deterministic. Reset in a finally block because
  /// the test binding verifies debug-variable invariants before package
  /// tearDowns run.
  Future<void> runWithWindowsPlatform(Future<void> Function() body) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      await body();
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  }

  testWidgets('Empty dashboard bootstraps edit mode; menu carries the slider', (
    WidgetTester tester,
  ) async {
    await runWithWindowsPlatform(() async {
      await tester.pumpWidget(const ParaBeaconApp());

      await tester.pumpAndSettle();
      expect(find.text(_blankPrompt), findsOneWidget);
      await tester.tap(find.text('No'));
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is DashGridPainter,
        ),
        findsOneWidget,
      );

      // The grid-size slider lives in the swipe-down top menu.
      await tester.drag(
        find.byType(GestureDetector).first,
        const Offset(0, 600),
      );
      await tester.pump();
      expect(find.byType(Slider), findsOneWidget);
    });
  });

  testWidgets('Yes loads the most liked server layout on a blank dashboard', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(384, 832);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final requests = <Uri>[];
    final appliedRequests = <Uri>[];
    final remote = DashboardLayoutRemoteService(
      client: MockClient((request) async {
        requests.add(request.url);
        if (request.method == 'POST' && request.url.path.endsWith('/apply')) {
          appliedRequests.add(request.url);
          return http.Response(
            jsonEncode({
              'layout': {
                'id': 'layout_best',
                'name': 'Most liked',
                'owner': 'sky_rider',
                'grid_size': 32,
                'page_titles': ['Flight', 'Map'],
                'apply_count': 10,
              },
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/dashboard-layouts')) {
          return http.Response(
            jsonEncode({
              'layouts': [
                {
                  'id': 'layout_few',
                  'name': 'Few likes',
                  'grid_size': 32,
                  'page_titles': ['Few'],
                  'owner': 'cloud_nine',
                  'like_count': 2,
                },
                {
                  'id': 'layout_best',
                  'name': 'Most liked',
                  'grid_size': 32,
                  'page_titles': ['Flight', 'Map'],
                  'owner': 'sky_rider',
                  'like_count': 9,
                },
              ],
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/dashboard-layouts/layout_best')) {
          return http.Response(
            jsonEncode({
              'layout': {
                'id': 'layout_best',
                'name': 'Most liked',
                'owner': 'sky_rider',
                'grid_size': 32,
                'page_titles': ['Flight', 'Map'],
                'bundle': {
                  'format': 'parabeacon.dashboard',
                  'version': 1,
                  'gridSize': 32,
                  'currentPage': 0,
                  'pages': [
                    {
                      'id': 'page_0',
                      'title': 'Flight',
                      'controls': [
                        {
                          'instanceId': 'ctrl_0',
                          'typeId': 'vario',
                          'col': 2,
                          'row': 3,
                          'cols': 4,
                          'rows': 4,
                          'settings': <String, dynamic>{},
                        },
                      ],
                    },
                    {'id': 'page_1', 'title': 'Map', 'controls': <dynamic>[]},
                  ],
                },
              },
            }),
            200,
          );
        }
        return http.Response('not found', 404);
      }),
      endpoint: Uri.parse('https://example.com/api/v1/dashboard-layouts'),
      authorizationHeadersOverride: () async => const {},
    );

    final transformer = FlightDataTransformer(
      rawSource: SimulatedFlightDataSource(),
    );
    addTearDown(transformer.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: FlightDataProvider(
          transformer: transformer,
          child: DashGridPage(remoteService: remote),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(_blankPrompt), findsOneWidget);

    await tester.tap(find.text('Yes'));
    await tester.pumpAndSettle();

    expect(requests.first.queryParameters['scope'], 'all');
    expect(requests.any((uri) => uri.path.endsWith('/layout_best')), isTrue);
    expect(appliedRequests, hasLength(1));
    expect(
      appliedRequests.single.path,
      '/api/v1/dashboard-layouts/layout_best/apply',
    );
    expect(appliedRequests.single.queryParameters['owner'], 'sky_rider');
    final preferences = await SharedPreferences.getInstance();
    final saved =
        jsonDecode(preferences.getString('pb.layout.v1')!)
            as Map<String, dynamic>;
    final pages = (saved['pages'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    expect(pages, hasLength(2));
    expect(pages.map((page) => page['title']), ['Flight', 'Map']);
    final controls = pages.first['controls'] as List<dynamic>;
    expect(controls, hasLength(1));
    final control = controls.single as Map<String, dynamic>;
    expect(control['typeId'], 'vario');
    expect(control['col'], 0);
    expect(control['row'], 0);
    expect(control['cols'], 12);
    expect(control['rows'], 26);
  });

  testWidgets('a populated single page does not prompt for templates', (
    WidgetTester tester,
  ) async {
    final layout = jsonEncode({
      'version': 1,
      'gridSize': 32.0,
      'currentPage': 0,
      'pages': [
        {
          'id': 'page_0',
          'controls': [
            {
              'instanceId': 'ctrl_0',
              'typeId': 'vario',
              'col': 0,
              'row': 0,
              'cols': 2,
              'rows': 4,
              'settings': <String, dynamic>{},
            },
          ],
        },
      ],
    });
    SharedPreferences.setMockInitialValues({'pb.layout.v1': layout});

    await runWithWindowsPlatform(() async {
      await tester.pumpWidget(const ParaBeaconApp());
      await tester.pumpAndSettle();
      expect(find.text(_blankPrompt), findsNothing);
    });
  });

  testWidgets('multiple empty pages prompt for the optimal template', (
    WidgetTester tester,
  ) async {
    final layout = jsonEncode({
      'version': 1,
      'gridSize': 32.0,
      'currentPage': 0,
      'pages': [
        {'id': 'page_0', 'controls': <dynamic>[]},
        {'id': 'page_1', 'controls': <dynamic>[]},
      ],
    });
    SharedPreferences.setMockInitialValues({'pb.layout.v1': layout});

    await runWithWindowsPlatform(() async {
      await tester.pumpWidget(const ParaBeaconApp());
      await tester.pumpAndSettle();
      expect(find.text(_blankPrompt), findsOneWidget);
      await tester.tap(find.text('No'));
      await tester.pumpAndSettle();
    });
  });

  testWidgets('Preferences exposes shared automatic flight settings', (
    WidgetTester tester,
  ) async {
    await runWithWindowsPlatform(() async {
      await tester.pumpWidget(const ParaBeaconApp());
      await tester.pumpAndSettle();
      await _declineBlankPromptIfVisible(tester);

      await tester.drag(
        find.byType(GestureDetector).first,
        const Offset(0, 600),
      );
      await tester.pump();
      final preferences = find.text('Preferences');
      await tester.drag(find.byType(ListView).last, const Offset(0, -400));
      await tester.pump();
      await tester.ensureVisible(preferences);
      await tester.tap(preferences);
      await tester.pumpAndSettle();

      expect(find.text('LiveTracking'), findsNothing);

      final autoFlightSettings = find.text('Auto take-off / landing');
      await tester.ensureVisible(autoFlightSettings);
      await tester.tap(autoFlightSettings);
      await tester.pumpAndSettle();

      final parameterSliders = find.byWidgetPredicate(
        (widget) => widget is Slider && widget.onChangeEnd != null,
      );
      expect(parameterSliders, findsNWidgets(3));
      await tester.tap(find.text('Manual confirmation'));
      await tester.pump();
      expect(FlightState.instance.landingMode, LandingDetectionMode.manual);

      FlightState.instance.setAutoDetect(false);
      await tester.drag(parameterSliders.first, const Offset(120, 0));
      await tester.pumpAndSettle();
      expect(FlightState.instance.takeoffSpeedKph, greaterThan(6));

      await tester.tap(find.text('Reset'));
      await tester.pump();
      expect(FlightState.instance.autoDetect, isTrue);
      expect(FlightState.instance.landingMode, FlightState.defaultLandingMode);
      expect(
        FlightState.instance.takeoffSpeedKph,
        FlightState.defaultTakeoffSpeedKph,
      );
      expect(
        FlightState.instance.minimumLandingFlightSeconds,
        FlightState.defaultMinimumLandingFlightSeconds,
      );
      expect(
        FlightState.instance.landingSpeedSensitivity,
        FlightState.defaultLandingSpeedSensitivity,
      );
    });
  });

  testWidgets('Menu opens only after being pulled fully down', (
    WidgetTester tester,
  ) async {
    await runWithWindowsPlatform(() async {
      await tester.pumpWidget(const ParaBeaconApp());
      await tester.pumpAndSettle();
      await _declineBlankPromptIfVisible(tester);

      // A partial pull is released without opening the menu.
      final gestureTarget = find.byType(GestureDetector).first;
      final editModeMenuLabel = find.descendant(
        of: find.byType(SwitchListTile),
        matching: find.text('Edit Mode'),
      );
      await tester.drag(gestureTarget, const Offset(0, 100));
      await tester.pump();
      expect(tester.getTopLeft(editModeMenuLabel).dy, lessThan(0));

      // Pulling past the panel height clamps at the fully-open position and
      // keeps the menu open without a snap animation.
      await tester.drag(gestureTarget, const Offset(0, 600));
      await tester.pump();

      expect(tester.getTopLeft(editModeMenuLabel).dy, greaterThanOrEqualTo(0));
      expect(editModeMenuLabel, findsOneWidget);
      expect(find.byType(SwitchListTile), findsOneWidget);
    });
  });

  testWidgets(
    'Interface lock blocks swipes while black and reveals unlock on double-tap',
    (WidgetTester tester) async {
      FlightState.instance.stop();
      FlightState.instance.setAutoDetect(true);

      await runWithWindowsPlatform(() async {
        await tester.pumpWidget(const ParaBeaconApp());
        await tester.pumpAndSettle();
        await _declineBlankPromptIfVisible(tester);

        await tester.drag(
          find.byType(GestureDetector).first,
          const Offset(0, 600),
        );
        await tester.pump();
        expect(find.text('Lock interface'), findsOneWidget);

        FlightState.instance.setAutoDetect(false);
        await tester.pump();
        expect(find.text('Lock interface'), findsNothing);
        FlightState.instance.setAutoDetect(true);
        await tester.pump();
        expect(find.text('Lock interface'), findsOneWidget);
        await tester.ensureVisible(find.text('Lock interface'));
        await tester.tap(find.text('Lock interface'));
        await tester.pumpAndSettle();

        final pageView = find.byType(PageView);
        await tester.drag(pageView, const Offset(600, 0));
        await tester.pumpAndSettle();
        expect(find.text('Slide to unlock'), findsOneWidget);

        await tester.pump(const Duration(seconds: 10));
        await tester.pump();
        expect(find.text('Slide to unlock'), findsNothing);

        final lockScreen = find.byKey(const ValueKey('interfaceUnlockScreen'));
        await tester.drag(lockScreen, const Offset(-600, 0));
        await tester.pumpAndSettle();
        expect(lockScreen, findsOneWidget);
        expect(find.text('Slide to unlock'), findsNothing);

        final screenCenter = tester.getCenter(lockScreen);
        await tester.tapAt(screenCenter);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tapAt(screenCenter);
        await tester.pump();
        expect(find.text('Slide to unlock'), findsOneWidget);

        await tester.drag(
          find.byKey(const ValueKey('interfaceUnlockSlider')),
          const Offset(320, 0),
        );
        await tester.pumpAndSettle();
        expect(find.text('Slide to unlock'), findsNothing);

        await tester.drag(
          find.byType(GestureDetector).first,
          const Offset(0, 600),
        );
        await tester.pump();
        expect(find.text('Lock interface'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 500));
      });
    },
  );
}

Future<void> _declineBlankPromptIfVisible(WidgetTester tester) async {
  final prompt = find.text(_blankPrompt);
  if (prompt.evaluate().isEmpty) return;
  await tester.tap(find.text('No'));
  await tester.pumpAndSettle();
}
