import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'layout_config_io.dart';
import 'layout_store.dart';
import 'live_tracking_proxy_auth_service.dart';
import 'parabeacon_account_service.dart';
import 'parabeacon_server_config.dart';
import 'user_agent_settings.dart';

/// Why a ParaBeacon Server layout request failed. The UI maps each value to a
/// localized message instead of showing raw server text.
enum DashboardLayoutRemoteFailure {
  signInRequired,
  notFound,
  limitReached,
  tooLarge,
  network,
  server,
}

class DashboardLayoutRemoteException implements Exception {
  const DashboardLayoutRemoteException(this.failure);

  final DashboardLayoutRemoteFailure failure;

  @override
  String toString() => 'DashboardLayoutRemoteException($failure)';
}

/// A dashboard layout stored on the ParaBeacon Server, described by its page
/// list only — the (potentially large) page contents are fetched on demand by
/// [DashboardLayoutRemoteService.download].
@immutable
class RemoteDashboardLayout {
  const RemoteDashboardLayout({
    required this.id,
    required this.name,
    required this.gridSize,
    required this.pageTitles,
    this.updatedAt,
    this.owner = '',
    this.ownerName = '',
    this.isMine = false,
    this.likeCount = 0,
    this.likedByMe = false,
    this.applyCount = 0,
  });

  final String id;
  final String name;
  final double gridSize;

  /// Page titles in page order; null entries are untitled pages.
  final List<String?> pageTitles;

  final DateTime? updatedAt;

  /// Username of the pilot who uploaded the layout.
  final String owner;

  /// Optional display name of that pilot.
  final String ownerName;

  /// True when the layout belongs to the signed-in account.
  final bool isMine;

  /// How many pilots liked this layout.
  final int likeCount;

  /// True when the signed-in account already liked this layout.
  final bool likedByMe;

  /// How many times pilots applied this layout to their dashboard.
  final int applyCount;

  /// Ranking score used to order published layouts and pick the default
  /// template: `apply_count + like_count * 10`.
  int get score => applyCount + likeCount * 10;

  int get pageCount => pageTitles.length;

  /// A copy with the like state replaced, used for optimistic UI updates.
  RemoteDashboardLayout withLike({
    required int likeCount,
    required bool likedByMe,
  }) => RemoteDashboardLayout(
    id: id,
    name: name,
    gridSize: gridSize,
    pageTitles: pageTitles,
    updatedAt: updatedAt,
    owner: owner,
    ownerName: ownerName,
    isMine: isMine,
    likeCount: likeCount,
    likedByMe: likedByMe,
    applyCount: applyCount,
  );

  /// Parses a server summary, returning null when it is not structurally valid.
  static RemoteDashboardLayout? tryParse(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final id = value['id'];
    final name = value['name'];
    final gridSize = value['grid_size'];
    final titlesJson = value['page_titles'];
    final ownerValue = value['owner'];
    final ownerNameValue = value['owner_name'];
    final isMineValue = value['is_mine'];
    if (id is! String ||
        !DashboardLayoutRemoteService.isValidLayoutId(id) ||
        name is! String ||
        name.trim().isEmpty ||
        name.trim().runes.length > DashboardLayoutRemoteService.maxNameRunes ||
        name.contains(RegExp(r'[\x00-\x1f\x7f]')) ||
        gridSize is! num ||
        !gridSize.isFinite ||
        gridSize < 0 ||
        gridSize > 120 ||
        titlesJson is! List ||
        titlesJson.isEmpty ||
        titlesJson.length > DashboardLayoutRemoteService.maxPages ||
        (ownerValue != null &&
            (ownerValue is! String ||
                ownerValue.runes.length > 32 ||
                ownerValue.contains(RegExp(r'[\x00-\x1f\x7f]')))) ||
        (ownerNameValue != null &&
            (ownerNameValue is! String || ownerNameValue.runes.length > 64))) {
      return null;
    }

    final titles = <String?>[];
    for (final title in titlesJson) {
      if (title != null &&
          (title is! String ||
              title.runes.length > 256 ||
              title.contains(RegExp(r'[\x00-\x1f\x7f]')))) {
        return null;
      }
      titles.add(title is String && title.isNotEmpty ? title : null);
    }

    final likeCountValue = value['like_count'];
    final likeCount = likeCountValue is num ? likeCountValue.toInt() : 0;
    final applyCountValue = value['apply_count'];
    final applyCount = applyCountValue is num ? applyCountValue.toInt() : 0;
    final updatedAtValue = value['updated_at'];
    return RemoteDashboardLayout(
      id: id,
      name: name.trim(),
      gridSize: gridSize.toDouble(),
      pageTitles: List<String?>.unmodifiable(titles),
      updatedAt: updatedAtValue is String
          ? DateTime.tryParse(updatedAtValue)?.toLocal()
          : null,
      owner: ownerValue is String ? ownerValue.trim() : '',
      ownerName: ownerNameValue is String ? ownerNameValue.trim() : '',
      isMine: isMineValue == true,
      likeCount: likeCount < 0 ? 0 : likeCount,
      likedByMe: value['liked_by_me'] == true,
      applyCount: applyCount < 0 ? 0 : applyCount,
    );
  }
}

/// Reads, uploads, renames and deletes the dashboard layouts of the signed-in
/// ParaBeacon account on the ParaBeacon Server.
class DashboardLayoutRemoteService {
  DashboardLayoutRemoteService({
    ParaBeaconAccountService? accountService,
    Future<Map<String, String>> Function()? authorizationHeadersOverride,
    http.Client? client,
    Uri? endpoint,
  }) : _accountService = accountService ?? ParaBeaconAccountService.instance,
       _authorizationHeaders = authorizationHeadersOverride,
       _client = UserAgentHttpClient(innerClient: client),
       _endpointOverride = endpoint;

  static final DashboardLayoutRemoteService instance =
      DashboardLayoutRemoteService();

  static const Duration _requestTimeout = Duration(seconds: 30);
  static const int maxLayouts = 50;

  /// Cap for the cross-account listing (`scope=all`), which spans every pilot.
  static const int maxListedLayouts = 200;

  static const int maxPages = 100;
  static const int maxNameRunes = 60;
  static const int maxBundleBytes = 5 * 1024 * 1024;

  final ParaBeaconAccountService _accountService;
  final Future<Map<String, String>> Function()? _authorizationHeaders;
  final http.Client _client;
  final Uri? _endpointOverride;

  Uri get _endpoint =>
      _endpointOverride ??
      ParaBeaconServerConfig.apiV1BaseUri.resolve('dashboard-layouts');

  static bool isValidLayoutId(String value) =>
      value.length <= 64 && RegExp(r'^[A-Za-z0-9._-]+$').hasMatch(value);

  static bool isValidName(String value) {
    final trimmed = value.trim();
    return trimmed.isNotEmpty &&
        trimmed.runes.length <= maxNameRunes &&
        !trimmed.contains(RegExp(r'[\x00-\x1f\x7f]'));
  }

  /// Generates the id used for a newly uploaded layout. Re-uploading with the
  /// same id replaces the stored layout instead of adding a duplicate.
  static String newLayoutId() {
    final random = Random.secure();
    final buffer = StringBuffer('layout_');
    for (var i = 0; i < 16; i++) {
      buffer.write(random.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  /// Lists layouts stored on the server, newest first.
  ///
  /// With [allUsers] the server returns every pilot's layouts (the caller's own
  /// layouts first, each carrying its owner's username); [query] filters on
  /// owner, layout name and page text. The published listing is public, so this
  /// works signed out; anonymous calls always receive the `scope=all` listing.
  Future<List<RemoteDashboardLayout>> list({
    bool allUsers = false,
    String? query,
  }) async {
    final parameters = <String, String>{
      if (allUsers) 'scope': 'all',
      if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
    };
    final response = await _send(
      'GET',
      queryParameters: parameters,
      anonymous: true,
    );
    final payload = _decodeObject(response);
    final entries = payload['layouts'];
    final limit = allUsers ? maxListedLayouts : maxLayouts;
    if (entries is! List || entries.length > limit) {
      throw const DashboardLayoutRemoteException(
        DashboardLayoutRemoteFailure.server,
      );
    }
    final layouts = <RemoteDashboardLayout>[];
    for (final entry in entries) {
      final layout = RemoteDashboardLayout.tryParse(entry);
      if (layout == null) {
        throw const DashboardLayoutRemoteException(
          DashboardLayoutRemoteFailure.server,
        );
      }
      layouts.add(layout);
    }
    return layouts;
  }

  /// Downloads a stored layout and validates it before it can be applied.
  ///
  /// [owner] addresses a layout published by another pilot (ids are only unique
  /// per account) and is required when signed out. Downloads are public.
  Future<SavedLayout> download(String id, {String? owner}) async {
    final response = await _send(
      'GET',
      id: id,
      queryParameters: {
        if (owner != null && owner.trim().isNotEmpty) 'owner': owner.trim(),
      },
      anonymous: true,
    );
    final layout = _decodeObject(response)['layout'];
    if (layout is! Map<String, dynamic> || layout['id'] != id) {
      throw const DashboardLayoutRemoteException(
        DashboardLayoutRemoteFailure.server,
      );
    }
    final bundle = layout['bundle'];
    if (bundle is! Map<String, dynamic>) {
      throw const DashboardLayoutRemoteException(
        DashboardLayoutRemoteFailure.server,
      );
    }
    try {
      return LayoutConfigIO.instance.parseBundle(
        utf8.encode(jsonEncode(bundle)),
      );
    } on FormatException {
      throw const DashboardLayoutRemoteException(
        DashboardLayoutRemoteFailure.server,
      );
    }
  }

  /// Uploads a local layout. When [id] is omitted a fresh id is generated, so
  /// pass the id stored for a previous upload to update it in place.
  Future<RemoteDashboardLayout> upload({
    String? id,
    required String name,
    required SavedLayout layout,
  }) async {
    final layoutId = id ?? newLayoutId();
    if (!isValidLayoutId(layoutId)) {
      throw ArgumentError.value(id, 'id', 'Invalid layout id');
    }
    if (!isValidName(name)) {
      throw ArgumentError.value(name, 'name', 'Invalid layout name');
    }
    final bundle = LayoutConfigIO.instance.buildBundleMap(layout);
    final body = jsonEncode({
      'id': layoutId,
      'name': name.trim(),
      'bundle': bundle,
    });
    if (utf8.encode(body).length > maxBundleBytes) {
      throw const DashboardLayoutRemoteException(
        DashboardLayoutRemoteFailure.tooLarge,
      );
    }
    final response = await _send('POST', body: body, expectedStatus: 201);
    return _parseUploadedLayout(response, layoutId);
  }

  /// Renames a layout stored on the server.
  Future<RemoteDashboardLayout> rename(String id, String name) async {
    if (!isValidName(name)) {
      throw ArgumentError.value(name, 'name', 'Invalid layout name');
    }
    final response = await _send(
      'PATCH',
      id: id,
      body: jsonEncode({'name': name.trim()}),
    );
    return _parseUploadedLayout(response, id);
  }

  /// Deletes a layout stored on the server.
  Future<void> delete(String id) async {
    await _send('DELETE', id: id, expectedStatus: 204);
  }

  /// Likes ([liked] true) or unlikes a layout and returns its fresh counts.
  ///
  /// [owner] addresses a layout published by another pilot, because ids are
  /// only unique per account.
  Future<RemoteDashboardLayout> setLike(
    String id, {
    String? owner,
    required bool liked,
  }) async {
    final response = await _send(
      liked ? 'POST' : 'DELETE',
      id: id,
      action: 'like',
      queryParameters: {
        if (owner != null && owner.trim().isNotEmpty) 'owner': owner.trim(),
      },
    );
    return _parseUploadedLayout(response, id);
  }

  /// Records that the layout was applied to a dashboard and returns its fresh
  /// counts. [owner] addresses a layout published by another pilot, because ids
  /// are only unique per account.
  Future<RemoteDashboardLayout> incrementApply(
    String id, {
    String? owner,
  }) async {
    final response = await _send(
      'POST',
      id: id,
      action: 'apply',
      queryParameters: {
        if (owner != null && owner.trim().isNotEmpty) 'owner': owner.trim(),
      },
      anonymous: true,
    );
    return _parseUploadedLayout(response, id);
  }

  RemoteDashboardLayout _parseUploadedLayout(
    http.Response response,
    String id,
  ) {
    final value = _decodeObject(response)['layout'];
    final layout = RemoteDashboardLayout.tryParse(value);
    if (layout == null || layout.id != id) {
      throw const DashboardLayoutRemoteException(
        DashboardLayoutRemoteFailure.server,
      );
    }
    return layout;
  }

  Uri _uriFor(
    String? id,
    Map<String, String>? queryParameters, {
    String? action,
  }) {
    final Uri uri;
    if (id == null) {
      uri = _endpoint;
    } else {
      if (!isValidLayoutId(id)) {
        throw const DashboardLayoutRemoteException(
          DashboardLayoutRemoteFailure.notFound,
        );
      }
      final path = action == null
          ? '${_endpoint.path}/$id'
          : '${_endpoint.path}/$id/$action';
      uri = _endpoint.replace(path: path);
    }
    if (queryParameters == null || queryParameters.isEmpty) return uri;
    return uri.replace(
      queryParameters: {...uri.queryParameters, ...queryParameters},
    );
  }

  Future<http.Response> _send(
    String method, {
    String? id,
    String? body,
    String? action,
    Map<String, String>? queryParameters,
    int expectedStatus = 200,
    bool anonymous = false,
  }) async {
    final request =
        http.Request(method, _uriFor(id, queryParameters, action: action))
          ..followRedirects = false
          ..headers.addAll(await _headers(anonymous: anonymous));
    if (body != null) request.body = body;

    final http.Response response;
    try {
      response = await http.Response.fromStream(
        await _client.send(request).timeout(_requestTimeout),
      ).timeout(_requestTimeout);
    } on TimeoutException {
      throw const DashboardLayoutRemoteException(
        DashboardLayoutRemoteFailure.network,
      );
    } on http.ClientException {
      throw const DashboardLayoutRemoteException(
        DashboardLayoutRemoteFailure.network,
      );
    }

    if (response.statusCode == expectedStatus) return response;
    throw _exceptionForStatus(response.statusCode);
  }

  /// Builds the request headers. Public reads ([anonymous]) are sent without
  /// credentials when the pilot is signed out, so browsing server layouts does
  /// not require a ParaBeacon account.
  Future<Map<String, String>> _headers({bool anonymous = false}) async {
    final authorization = _authorizationHeaders;
    Map<String, String> authHeaders = const {};
    try {
      authHeaders = authorization == null
          ? await _accountService.authorizationHeaders()
          : await authorization();
    } on LiveTrackingProxyAuthException {
      if (!anonymous) {
        throw const DashboardLayoutRemoteException(
          DashboardLayoutRemoteFailure.signInRequired,
        );
      }
    }
    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      ...authHeaders,
    };
  }

  Map<String, dynamic> _decodeObject(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) return decoded;
    } on FormatException {
      // Reported as an invalid server response below.
    }
    throw const DashboardLayoutRemoteException(
      DashboardLayoutRemoteFailure.server,
    );
  }

  static DashboardLayoutRemoteException _exceptionForStatus(int statusCode) {
    if (statusCode == 401 || statusCode == 403) {
      return const DashboardLayoutRemoteException(
        DashboardLayoutRemoteFailure.signInRequired,
      );
    }
    if (statusCode == 404) {
      return const DashboardLayoutRemoteException(
        DashboardLayoutRemoteFailure.notFound,
      );
    }
    if (statusCode == 409) {
      return const DashboardLayoutRemoteException(
        DashboardLayoutRemoteFailure.limitReached,
      );
    }
    if (statusCode == 413) {
      return const DashboardLayoutRemoteException(
        DashboardLayoutRemoteFailure.tooLarge,
      );
    }
    return const DashboardLayoutRemoteException(
      DashboardLayoutRemoteFailure.server,
    );
  }
}
