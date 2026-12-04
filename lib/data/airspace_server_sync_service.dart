import 'dart:convert';

import 'package:http/http.dart' as http;

import 'airspace_editor_formats.dart';
import 'airspace_editor_store.dart';
import 'parabeacon_server_config.dart';
import 'user_agent_settings.dart';

/// Airspaces parsed from the file ParaBeacon Server currently publishes.
class AirspaceServerLibrary {
  const AirspaceServerLibrary({required this.entries, required this.skipped});

  final List<AirspaceEntry> entries;

  /// Records the OpenAir parser could not turn into a usable volume.
  final int skipped;

  bool get isEmpty => entries.isEmpty;
}

/// Downloads the *current* airspace file published by ParaBeacon Server.
///
/// The endpoint is public: any client can fetch `GET /api/v1/airspace`, which
/// serves the administrator-selected OpenAir (or plain text) dataset as an
/// attachment. There is no per-account library and no authentication, so the
/// editor treats it as a dataset the pilot may *apply* — never as a backup of
/// their own annotations.
class AirspaceServerSyncService {
  AirspaceServerSyncService({http.Client? client, Uri? endpoint})
    : _client = UserAgentHttpClient(innerClient: client),
      _endpointOverride = endpoint;

  static final AirspaceServerSyncService instance = AirspaceServerSyncService();
  static const _requestTimeout = Duration(seconds: 30);

  final http.Client _client;
  final Uri? _endpointOverride;

  Uri get _endpoint =>
      _endpointOverride ??
      ParaBeaconServerConfig.apiBaseUri.resolve('/api/v1/airspace');

  /// The parsed library, or null when the server has not published a file yet
  /// (the handler answers 404 in that case).
  Future<AirspaceServerLibrary?> fetchCurrentLibrary() async {
    final response = await _client
        .get(
          _endpoint,
          headers: const {'Accept': 'text/plain, application/octet-stream'},
        )
        .timeout(_requestTimeout);
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw http.ClientException(
        'ParaBeacon Server returned HTTP ${response.statusCode}.',
        _endpoint,
      );
    }
    final content = _decodeText(response.bodyBytes);
    final parsed = AirspaceEditorFormats.parseOpenAir(content);
    return AirspaceServerLibrary(
      entries: List<AirspaceEntry>.unmodifiable(parsed.entries),
      skipped: parsed.skipped,
    );
  }

  /// UTF-8 (the server validates uploads as UTF-8) with a lenient fallback so a
  /// stray byte cannot fail the whole download.
  String _decodeText(List<int> bytes) {
    var content = const Utf8Decoder(allowMalformed: true).convert(bytes);
    if (content.startsWith('\uFEFF')) content = content.substring(1);
    return content;
  }
}
