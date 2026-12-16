import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:parabeacon/controls/control_catalog.dart';
import 'package:parabeacon/controls/dash_page.dart';
import 'package:parabeacon/controls/placed_control.dart';
import 'package:parabeacon/data/dashboard_layout_remote_service.dart';
import 'package:parabeacon/data/layout_config_io.dart';
import 'package:parabeacon/data/layout_store.dart';
import 'package:parabeacon/data/live_tracking_proxy_auth_service.dart';

final _endpoint = Uri.parse('https://example.com/api/v1/dashboard-layouts');

SavedLayout _sampleLayout() {
  final altitude = ControlCatalog.byId('altitude')!;
  return SavedLayout(
    pages: [
      DashPage(
        id: 'page_0',
        title: 'Flight',
        controls: [
          PlacedControl(
            instanceId: 'ctrl_0',
            type: altitude,
            col: 1,
            row: 2,
            cols: 3,
            rows: 4,
          ),
        ],
      ),
    ],
    gridSize: 32,
    currentPage: 0,
  );
}

Map<String, dynamic> _summary(String id, {String name = 'Saved'}) => {
  'id': id,
  'name': name,
  'grid_size': 32,
  'page_count': 1,
  'page_titles': ['Flight'],
  'created_at': '2026-01-01T00:00:00Z',
  'updated_at': '2026-01-02T03:04:05Z',
};

DashboardLayoutRemoteService _service(MockClient client) =>
    DashboardLayoutRemoteService(
      client: client,
      endpoint: _endpoint,
      authorizationHeadersOverride: () async => {'Authorization': 'Bearer t'},
    );

void main() {
  test('lists server layouts and parses page titles', () async {
    late http.Request seen;
    final service = _service(
      MockClient((request) async {
        seen = request;
        return http.Response(
          jsonEncode({
            'layouts': [
              {..._summary('layout_1', name: 'XC machine'), 'apply_count': 12},
              _summary('layout_2'),
            ],
          }),
          200,
        );
      }),
    );

    final layouts = await service.list();
    expect(seen.method, 'GET');
    expect(seen.url.toString(), _endpoint.toString());
    expect(seen.headers['Authorization'], 'Bearer t');
    expect(layouts, hasLength(2));
    expect(layouts.first.id, 'layout_1');
    expect(layouts.first.name, 'XC machine');
    expect(layouts.first.pageTitles, ['Flight']);
    expect(layouts.first.applyCount, 12);
    expect(layouts.last.applyCount, 0);
    expect(layouts.first.updatedAt, isNotNull);
  });

  test('lists every pilot with owner details and a search term', () async {
    late http.Request seen;
    final service = _service(
      MockClient((request) async {
        seen = request;
        return http.Response(
          jsonEncode({
            'layouts': [
              {
                ..._summary('layout_1', name: 'Mine'),
                'owner': 'sky_rider',
                'is_mine': true,
              },
              {
                ..._summary('layout_1', name: 'Shared'),
                'owner': 'cloud_nine',
                'owner_name': 'Cloud Nine',
              },
            ],
          }),
          200,
        );
      }),
    );

    final layouts = await service.list(allUsers: true, query: ' climb ');
    expect(seen.url.queryParameters['scope'], 'all');
    expect(seen.url.queryParameters['q'], 'climb');
    expect(layouts, hasLength(2));
    expect(layouts.first.owner, 'sky_rider');
    expect(layouts.first.isMine, isTrue);
    expect(layouts.last.owner, 'cloud_nine');
    expect(layouts.last.ownerName, 'Cloud Nine');
    expect(layouts.last.isMine, isFalse);
  });

  test('addresses another pilot layout by owner when downloading', () async {
    final bundle = LayoutConfigIO.instance.buildBundleMap(_sampleLayout());
    late http.Request seen;
    final service = _service(
      MockClient((request) async {
        seen = request;
        return http.Response(
          jsonEncode({
            'layout': {..._summary('layout_1'), 'bundle': bundle},
          }),
          200,
        );
      }),
    );

    await service.download('layout_1', owner: 'cloud_nine');
    expect(seen.url.queryParameters['owner'], 'cloud_nine');
  });

  test('likes and unlikes a layout and reads the new count', () async {
    late http.Request seen;
    var likedByMe = true;
    final service = _service(
      MockClient((request) async {
        seen = request;
        return http.Response(
          jsonEncode({
            'layout': {
              ..._summary('layout_1'),
              'like_count': 7,
              'liked_by_me': likedByMe,
              'apply_count': 3,
            },
          }),
          200,
        );
      }),
    );

    final liked = await service.setLike(
      'layout_1',
      owner: 'cloud_nine',
      liked: true,
    );
    expect(seen.method, 'POST');
    expect(seen.url.toString(), '$_endpoint/layout_1/like?owner=cloud_nine');
    expect(liked.likeCount, 7);
    expect(liked.likedByMe, isTrue);
    expect(liked.applyCount, 3);

    likedByMe = false;
    final unliked = await service.setLike(
      'layout_1',
      owner: 'cloud_nine',
      liked: false,
    );
    expect(seen.method, 'DELETE');
    expect(unliked.likeCount, 7);
    expect(unliked.likedByMe, isFalse);
    expect(unliked.applyCount, 3);
  });

  test('records an apply on a layout and reads the new count', () async {
    late http.Request seen;
    final service = _service(
      MockClient((request) async {
        seen = request;
        return http.Response(
          jsonEncode({
            'layout': {
              ..._summary('layout_1'),
              'owner': 'cloud_nine',
              'apply_count': 8,
            },
          }),
          200,
        );
      }),
    );

    final applied = await service.incrementApply(
      'layout_1',
      owner: 'cloud_nine',
    );
    expect(seen.method, 'POST');
    expect(seen.url.toString(), '$_endpoint/layout_1/apply?owner=cloud_nine');
    expect(applied.applyCount, 8);
  });

  test('records an apply without an account session', () async {
    late http.Request seen;
    final service = DashboardLayoutRemoteService(
      client: MockClient((request) async {
        seen = request;
        return http.Response(
          jsonEncode({
            'layout': {
              ..._summary('layout_1'),
              'owner': 'cloud_nine',
              'apply_count': 4,
            },
          }),
          200,
        );
      }),
      endpoint: _endpoint,
      authorizationHeadersOverride: () async =>
          throw const LiveTrackingProxyAuthException(
            'parabeacon_account_required',
          ),
    );

    final applied = await service.incrementApply(
      'layout_1',
      owner: 'cloud_nine',
    );
    expect(applied.applyCount, 4);
    expect(seen.url.toString(), '$_endpoint/layout_1/apply?owner=cloud_nine');
    expect(seen.headers.containsKey('Authorization'), isFalse);
  });

  test('rejects malformed server payloads', () async {
    final service = _service(
      MockClient(
        (request) async => http.Response(
          jsonEncode({
            'layouts': [
              {
                'id': '../etc',
                'name': 'Bad',
                'page_titles': ['x'],
              },
            ],
          }),
          200,
        ),
      ),
    );

    await expectLater(
      service.list(),
      throwsA(
        isA<DashboardLayoutRemoteException>().having(
          (error) => error.failure,
          'failure',
          DashboardLayoutRemoteFailure.server,
        ),
      ),
    );
  });

  test('uploads a layout with a client-owned id and name', () async {
    late Map<String, dynamic> body;
    final service = _service(
      MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url, _endpoint);
        body = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'layout': _summary(
              body['id'] as String,
              name: body['name'] as String,
            ),
          }),
          201,
        );
      }),
    );

    final uploaded = await service.upload(
      id: 'layout_abc123',
      name: ' XC machine ',
      layout: _sampleLayout(),
    );
    expect(body['id'], 'layout_abc123');
    expect(body['name'], 'XC machine');
    expect(uploaded.id, 'layout_abc123');
    expect(uploaded.name, 'XC machine');

    final bundle = body['bundle'] as Map<String, dynamic>;
    expect(bundle['format'], 'parabeacon.dashboard');
    expect(bundle['version'], 1);
    expect(
      LayoutConfigIO.instance
          .parseBundle(utf8.encode(jsonEncode(bundle)))
          .pages,
      hasLength(1),
    );
  });

  test('renames and deletes server layouts', () async {
    var deleted = false;
    final service = _service(
      MockClient((request) async {
        if (request.method == 'PATCH') {
          expect(request.url.toString(), '$_endpoint/layout_1');
          expect(jsonDecode(request.body), {'name': 'Renamed'});
          return http.Response(
            jsonEncode({'layout': _summary('layout_1', name: 'Renamed')}),
            200,
          );
        }
        expect(request.method, 'DELETE');
        expect(request.url.toString(), '$_endpoint/layout_1');
        deleted = true;
        return http.Response('', 204);
      }),
    );

    final renamed = await service.rename('layout_1', 'Renamed');
    expect(renamed.name, 'Renamed');

    await service.delete('layout_1');
    expect(deleted, isTrue);
  });

  test('downloads and validates a stored bundle', () async {
    final bundle = LayoutConfigIO.instance.buildBundleMap(_sampleLayout());
    final service = _service(
      MockClient((request) async {
        expect(request.url.toString(), '$_endpoint/layout_1');
        return http.Response(
          jsonEncode({
            'layout': {..._summary('layout_1'), 'bundle': bundle},
          }),
          200,
        );
      }),
    );

    final layout = await service.download('layout_1');
    expect(layout.pages, hasLength(1));
    expect(layout.pages.single.title, 'Flight');
    expect(layout.pages.single.controls.single.instanceId, 'ctrl_0');
    expect(layout.gridSize, 32);
  });

  test('maps HTTP failures to typed exceptions', () async {
    Future<DashboardLayoutRemoteFailure> failureFor(int status) async {
      final service = _service(
        MockClient((request) async => http.Response('{}', status)),
      );
      try {
        await service.list();
      } on DashboardLayoutRemoteException catch (error) {
        return error.failure;
      }
      fail('expected a DashboardLayoutRemoteException for HTTP $status');
    }

    expect(await failureFor(401), DashboardLayoutRemoteFailure.signInRequired);
    expect(await failureFor(409), DashboardLayoutRemoteFailure.limitReached);
    expect(await failureFor(413), DashboardLayoutRemoteFailure.tooLarge);
    expect(await failureFor(500), DashboardLayoutRemoteFailure.server);
  });

  test('rejects unsafe layout ids before sending a request', () async {
    var requests = 0;
    final service = _service(
      MockClient((request) async {
        requests++;
        return http.Response('{}', 404);
      }),
    );

    await expectLater(
      service.delete('../admin'),
      throwsA(isA<DashboardLayoutRemoteException>()),
    );
    expect(requests, 0);
  });

  test('lists published layouts without an account session', () async {
    late http.Request seen;
    final service = DashboardLayoutRemoteService(
      client: MockClient((request) async {
        seen = request;
        return http.Response(
          jsonEncode({
            'layouts': [_summary('layout_1', name: 'Shared')],
          }),
          200,
        );
      }),
      endpoint: _endpoint,
      authorizationHeadersOverride: () async =>
          throw const LiveTrackingProxyAuthException(
            'parabeacon_account_required',
          ),
    );

    final layouts = await service.list(allUsers: true);
    expect(layouts, hasLength(1));
    expect(layouts.single.name, 'Shared');
    // Public reads are sent without credentials when signed out.
    expect(seen.headers.containsKey('Authorization'), isFalse);
  });

  test('downloads a published layout without an account session', () async {
    late http.Request seen;
    final service = DashboardLayoutRemoteService(
      client: MockClient((request) async {
        seen = request;
        return http.Response(
          jsonEncode({
            'layout': {
              ..._summary('layout_1'),
              'owner': 'cloud_nine',
              'bundle': {
                'format': 'parabeacon.dashboard',
                'version': 1,
                'gridSize': 32,
                'currentPage': 0,
                'pages': [
                  {'id': 'page_0', 'title': 'Flight', 'controls': []},
                ],
              },
            },
          }),
          200,
        );
      }),
      endpoint: _endpoint,
      authorizationHeadersOverride: () async =>
          throw const LiveTrackingProxyAuthException(
            'parabeacon_account_required',
          ),
    );

    final layout = await service.download('layout_1', owner: 'cloud_nine');
    expect(layout.pages, hasLength(1));
    expect(seen.url.toString(), '$_endpoint/layout_1?owner=cloud_nine');
    expect(seen.headers.containsKey('Authorization'), isFalse);
  });

  test('requires a ParaBeacon account session to write', () async {
    final service = DashboardLayoutRemoteService(
      client: MockClient((request) async => http.Response('{}', 200)),
      endpoint: _endpoint,
      authorizationHeadersOverride: () async =>
          throw const LiveTrackingProxyAuthException(
            'parabeacon_account_required',
          ),
    );
    await expectLater(
      service.delete('layout_1'),
      throwsA(
        isA<DashboardLayoutRemoteException>().having(
          (error) => error.failure,
          'failure',
          DashboardLayoutRemoteFailure.signInRequired,
        ),
      ),
    );
  });
}
