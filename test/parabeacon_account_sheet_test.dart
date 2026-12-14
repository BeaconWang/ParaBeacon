import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:parabeacon/controls/app_notice.dart';
import 'package:parabeacon/controls/parabeacon_account_sheet.dart';
import 'package:parabeacon/data/parabeacon_account_service.dart';
import 'package:parabeacon/l10n/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(AppNotice.clear);

  testWidgets('a signed-in pilot can sign out the other devices', (
    tester,
  ) async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      switch (request.url.path) {
        case '/api/v1/auth/login':
          return http.Response(
            jsonEncode({
              'access_token': 'sheet-access-token',
              'expires_at': DateTime.now()
                  .add(const Duration(minutes: 10))
                  .toUtc()
                  .toIso8601String(),
              'refresh_token': 'sheet-refresh-token-long-enough-value',
              'refresh_expires_at': null,
              'user': _userJson,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        case '/api/v1/user/profile':
          return http.Response(
            jsonEncode({'user': _userJson}),
            200,
            headers: {'content-type': 'application/json'},
          );
        case '/api/v1/auth/logout-others':
          return http.Response(
            jsonEncode({'revoked_sessions': 2}),
            200,
            headers: {'content-type': 'application/json'},
          );
      }
      fail('Unexpected request: ${request.method} ${request.url}');
    });
    final service = ParaBeaconAccountService(
      client: client,
      sessionStore: _MemorySessionStore(),
    );
    addTearDown(service.dispose);
    expect(
      await service.login(identifier: 'pilot_one', password: 'abc123'),
      isTrue,
    );

    await _openAccount(tester, service);

    expect(find.text('Sign out other devices'), findsOneWidget);
    await tester.tap(find.text('Sign out other devices'));
    await tester.pumpAndSettle();

    expect(find.text('Sign out other devices?'), findsOneWidget);
    await tester.tap(
      find.widgetWithText(FilledButton, 'Sign out other devices'),
    );
    await tester.pumpAndSettle();

    final signOutCalls = requests
        .where((request) => request.url.path == '/api/v1/auth/logout-others')
        .toList();
    expect(signOutCalls, hasLength(1));
    expect(signOutCalls.single.method, 'POST');
    expect(
      signOutCalls.single.headers['authorization'],
      'Bearer sheet-access-token',
    );
    expect(AppNotice.instance.current?.message, 'Other devices signed out.');
    expect(service.isSignedIn, isTrue);
    // Let the notice expire so no timer outlives the test.
    await tester.pump(AppNotice.defaultDuration + const Duration(seconds: 1));
  });

  testWidgets('cancelling the confirmation leaves the other devices alone', (
    tester,
  ) async {
    final requests = <http.Request>[];
    final service = ParaBeaconAccountService(
      client: MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/api/v1/auth/login') {
          return http.Response(
            jsonEncode({
              'access_token': 'cancel-access-token',
              'expires_at': DateTime.now()
                  .add(const Duration(minutes: 10))
                  .toUtc()
                  .toIso8601String(),
              'refresh_token': 'cancel-refresh-token-long-enough-value',
              'refresh_expires_at': null,
              'user': _userJson,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        fail('Unexpected request: ${request.method} ${request.url}');
      }),
      sessionStore: _MemorySessionStore(),
    );
    addTearDown(service.dispose);
    expect(
      await service.login(identifier: 'pilot_one', password: 'abc123'),
      isTrue,
    );

    await _openAccount(tester, service);
    await tester.tap(find.text('Sign out other devices'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(
      requests.where(
        (request) => request.url.path == '/api/v1/auth/logout-others',
      ),
      isEmpty,
    );
    expect(AppNotice.instance.current, isNull);
  });

  testWidgets('signed-out pilots are not offered the other-device action', (
    tester,
  ) async {
    final service = ParaBeaconAccountService(
      client: MockClient(
        (request) async => fail('Unexpected request: ${request.url}'),
      ),
      sessionStore: _MemorySessionStore(),
    );
    addTearDown(service.dispose);

    await _openAccount(tester, service);

    expect(find.text('Sign out other devices'), findsNothing);
    expect(find.text('Sign out other devices?'), findsNothing);
  });
}

Future<void> _openAccount(
  WidgetTester tester,
  ParaBeaconAccountService service,
) async {
  tester.view.physicalSize = const Size(600, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () =>
                  showParaBeaconAccountSheet(context, account: service),
              child: const Text('Open account'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open account'));
  await tester.pumpAndSettle();
}

const _userJson = {
  'id': 'user-123',
  'username': 'pilot_one',
  'display_name': 'Sky Rider',
  'introduction': '',
  'gender': '',
  'birthday': '',
  'pilot_number': 123456,
  'channel_number': 0,
  'avatar_id': 0,
  'email': 'pilot@example.com',
  'created_at': '2026-01-01T12:00:00Z',
};

class _MemorySessionStore implements AccountSessionStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}
