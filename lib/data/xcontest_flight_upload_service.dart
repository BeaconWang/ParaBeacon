import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'aircraft_settings.dart';
import 'flight_export_service.dart';
import 'flight_recorder.dart';
import 'flight_store.dart';
import 'live_tracking_settings.dart';
import 'xcontest_live_tracking_service.dart';
import 'user_agent_settings.dart';
import 'xcontest_auth_service.dart';

/// Steps a tracklog upload goes through, reported so the UI can show which one
/// is currently running (the gate answers slowly, especially while it validates
/// the IGC and builds the claim form).
enum XContestUploadStage { preparing, authorising, uploading, claiming }

/// The upload currently in flight.
class XContestUploadProgress {
  const XContestUploadProgress({required this.trackId, required this.stage});

  final String trackId;
  final XContestUploadStage stage;
}

class XContestFlightUploadService extends ChangeNotifier {
  XContestFlightUploadService._() : _client = UserAgentHttpClient();

  static final XContestFlightUploadService instance =
      XContestFlightUploadService._();

  static const Duration _landingStability = Duration(seconds: 60);
  static const Duration _retryInterval = Duration(seconds: 30);
  static const String _apiHost = 'www.xcontest.org';
  static const String _apiPrefix = '/api/';
  static const String _clientKey =
      'B029106953E67CF0-CAAAB3D3145F4083-495A94CF718EB024';
  static const String _seedMaterial =
      'B029106953E67CF0-CAAAB3D3145F4083-495A94CF718EB024e91e3638935c01553e4730a4777963d7';

  /// XContest only accepts a claim within this window of the flight date, so a
  /// tracklog older than this can never be scored.
  static const Duration claimWindow = Duration(days: 14);

  /// Whether the flight that started at [flightStart] is still inside the
  /// [claimWindow]; [now] is injectable for tests.
  static bool isWithinClaimWindow(DateTime flightStart, {DateTime? now}) =>
      (now ?? DateTime.now()).toUtc().difference(flightStart.toUtc()) <=
      claimWindow;

  final http.Client _client;
  final Set<String> _activeUploads = <String>{};
  FlightRecorder? _recorder;
  StreamSubscription<FlightTransition>? _transitionSubscription;
  Timer? _retryTimer;
  bool _started = false;
  bool _retrying = false;
  String? _lastError;

  /// Stage of the upload in flight; `null` when nothing is running.
  ///
  /// Not disposed on [dispose] because a request that is still in progress may
  /// complete afterwards and clear it.
  final ValueNotifier<XContestUploadProgress?> progress =
      ValueNotifier<XContestUploadProgress?>(null);

  /// Server-provided reason for the most recent failed upload, if any.
  String? get lastUploadError => _lastError;

  static const _kTakeoffPreference = 'pb.xcontest.takeoff';

  /// Last takeoff site used for a claim, kept to prefill the upload dialog.
  Future<String?> savedTakeoffName() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final value = preferences.getString(_kTakeoffPreference)?.trim();
      return value == null || value.isEmpty ? null : value;
    } on Object {
      return null;
    }
  }

  Future<void> rememberTakeoffName(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(_kTakeoffPreference, trimmed);
    } on Object {
      // Best effort: the name is only a convenience default.
    }
  }

  void _report(FlightTrack track, XContestUploadStage stage) {
    progress.value = XContestUploadProgress(
      trackId: track.localId,
      stage: stage,
    );
  }

  bool isUploading(FlightTrack track) =>
      _activeUploads.contains(track.localId) ||
      track.xcontestUploadStatus == XContestFlightUploadStatus.uploading;

  Future<void> start(FlightRecorder recorder) async {
    if (_started) return;
    _started = true;
    _recorder = recorder;
    _transitionSubscription = recorder.transitions.listen(_onTransition);
    XContestLiveTrackingService.instance.addListener(_onLiveTrackingChanged);
    await Future.wait([
      LiveTrackingSettings.instance.load(),
      XContestAuthService.instance.load(),
    ]);
    await _recoverInterruptedUploads(recorder);
    _retryTimer = Timer.periodic(
      _retryInterval,
      (_) => unawaited(retryQueuedUploads()),
    );
    await retryQueuedUploads();
  }

  void onAppResumed() => unawaited(retryQueuedUploads());

  Future<void> _recoverInterruptedUploads(FlightRecorder recorder) async {
    final now = DateTime.now().toUtc();
    for (final track in recorder.tracks) {
      if (track.xcontestUploadStatus != XContestFlightUploadStatus.uploading) {
        continue;
      }
      track.xcontestUploadStatus = XContestFlightUploadStatus.failed;
      if (track.xcontestAutoUploadPending) {
        track.xcontestAutoUploadRetryAt = now;
      }
      await _persist(track);
    }
  }

  void _onLiveTrackingChanged() {
    final recorder = _recorder;
    if (recorder == null) return;
    final liveTracking = XContestLiveTrackingService.instance;
    for (final track in recorder.tracks) {
      if (isUploading(track) ||
          track.xcontestUploadStatus ==
              XContestFlightUploadStatus.uploadedPrivate ||
          track.xcontestUploadStatus ==
              XContestFlightUploadStatus.uploadedPublic ||
          track.xcontestUploadStatus ==
              XContestFlightUploadStatus.alreadyUploaded) {
        continue;
      }
      final visibility = liveTracking.liveClaimVisibilityFor(track.startTime);
      if (visibility == null) continue;
      unawaited(_markLiveClaimed(track, visibility));
    }
  }

  Future<void> _markLiveClaimed(FlightTrack track, bool isPublic) async {
    track
      ..xcontestUploadStatus = isPublic
          ? XContestFlightUploadStatus.uploadedPublic
          : XContestFlightUploadStatus.uploadedPrivate
      ..xcontestAutoUploadPending = false
      ..xcontestAutoUploadDueAt = null
      ..xcontestAutoUploadRetryAt = null
      ..xcontestAutoUploadAttempts = 0;
    await _deleteQueuedIgc(track);
    await _persist(track);
    notifyListeners();
  }

  void _onTransition(FlightTransition transition) {
    final track = transition.track;
    if (track == null) return;
    switch (transition.kind) {
      case FlightTransitionKind.landing:
        if (_automaticUploadEnabled &&
            _recorder?.tracks.contains(track) == true &&
            track.hasSamples &&
            track.samples.any((sample) => sample.data.hasFix) &&
            track.xcontestUploadStatus !=
                XContestFlightUploadStatus.uploadedPrivate &&
            track.xcontestUploadStatus !=
                XContestFlightUploadStatus.uploadedPublic &&
            track.xcontestUploadStatus !=
                XContestFlightUploadStatus.alreadyUploaded &&
            !track.xcontestAutoUploadPending) {
          unawaited(_queueAutomaticUpload(track));
        }
      case FlightTransitionKind.resumedTakeoff:
        if (track.xcontestAutoUploadPending && !isUploading(track)) {
          track
            ..xcontestAutoUploadPending = false
            ..xcontestAutoUploadDueAt = null
            ..xcontestAutoUploadRetryAt = null
            ..xcontestAutoUploadAttempts = 0;
          if (track.xcontestUploadStatus == XContestFlightUploadStatus.failed) {
            track.xcontestUploadStatus = XContestFlightUploadStatus.notUploaded;
          }
          unawaited(_persist(track));
          unawaited(_deleteQueuedIgc(track));
        }
      case FlightTransitionKind.takeoff:
        break;
    }
  }

  bool get _automaticUploadEnabled =>
      LiveTrackingSettings.instance.xcontestEnabled &&
      LiveTrackingSettings.instance.autoUploadFlights &&
      XContestAuthService.instance.isSignedIn &&
      XContestAuthService.instance.canUploadTracklogs;

  Future<void> _queueAutomaticUpload(FlightTrack track) async {
    try {
      await _writeQueuedIgc(
        track,
        FlightExportService.instance.buildIgc(track),
      );
      track
        ..xcontestUploadStatus = XContestFlightUploadStatus.notUploaded
        ..xcontestAutoUploadPending = true
        ..xcontestAutoUploadDueAt = DateTime.now().toUtc().add(
          _landingStability,
        )
        ..xcontestAutoUploadRetryAt = null
        ..xcontestAutoUploadAttempts = 0;
      await _persist(track);
    } on Object {
      track
        ..xcontestUploadStatus = XContestFlightUploadStatus.failed
        ..xcontestAutoUploadPending = false;
      await _persist(track);
    }
  }

  Future<void> retryQueuedUploads() async {
    if (_retrying || !_automaticUploadEnabled) return;
    final recorder = _recorder;
    if (recorder == null) return;
    _retrying = true;
    try {
      final now = DateTime.now().toUtc();
      for (final track in recorder.tracks) {
        if (!track.xcontestAutoUploadPending || isUploading(track)) continue;
        final dueAt =
            track.xcontestAutoUploadRetryAt ?? track.xcontestAutoUploadDueAt;
        if (dueAt != null && dueAt.isAfter(now)) continue;
        // The list restores summaries only; the upload needs the track points.
        await recorder.ensureSamples(track);
        await _upload(track, isPublic: false, automatic: true);
      }
    } finally {
      _retrying = false;
    }
  }

  Future<bool> uploadManually(
    FlightTrack track, {
    required String gliderName,
    required bool isPublic,
    required String comment,
    required String takeoffName,
  }) => _upload(
    track,
    isPublic: isPublic,
    automatic: false,
    gliderName: gliderName,
    comment: comment,
    takeoffName: takeoffName,
  );

  Future<bool> _upload(
    FlightTrack track, {
    required bool isPublic,
    required bool automatic,
    String? gliderName,
    String comment = '',
    String? takeoffName,
  }) async {
    final auth = XContestAuthService.instance;
    if (!auth.isSignedIn || !auth.canUploadTracklogs) {
      debugPrint(
        'xcontest upload skipped: isSignedIn=${auth.isSignedIn}, '
        'hasUsername=${auth.username?.isNotEmpty == true}, '
        'hasUploadPassword=${auth.uploadPassword?.isNotEmpty == true}',
      );
      return false;
    }
    if (!track.hasSamples ||
        !track.samples.any((sample) => sample.data.hasFix) ||
        isUploading(track)) {
      debugPrint(
        'xcontest upload skipped: hasSamples=${track.hasSamples}, '
        'alreadyUploading=${isUploading(track)}',
      );
      return false;
    }
    final liveClaimVisibility = XContestLiveTrackingService.instance
        .liveClaimVisibilityFor(track.startTime);
    if (liveClaimVisibility != null) {
      await _markLiveClaimed(track, liveClaimVisibility);
      return true;
    }

    // XContest refuses to complete a claim without the takeoff site, and it only
    // offers suggestions after a name is typed, so a name has to come from the
    // pilot (dialog) or from the reverse-geocoded launch of the flight.
    final takeoff =
        (takeoffName ?? track.takeoffSite ?? await savedTakeoffName())
            ?.trim() ??
        '';
    if (takeoff.isEmpty) {
      debugPrint('xcontest upload skipped: no takeoff site name');
      if (automatic && track.xcontestAutoUploadPending) {
        track
          ..xcontestAutoUploadPending = false
          ..xcontestAutoUploadDueAt = null
          ..xcontestAutoUploadRetryAt = null;
        await _persist(track);
      }
      return false;
    }

    final retryAutomatically = automatic || track.xcontestAutoUploadPending;
    _activeUploads.add(track.localId);
    _report(track, XContestUploadStage.preparing);
    track.xcontestUploadStatus = XContestFlightUploadStatus.uploading;
    await _persist(track);
    notifyListeners();
    try {
      final igc = automatic
          ? await _readQueuedIgc(track)
          : utf8.encode(FlightExportService.instance.buildIgc(track));
      await _uploadIgc(
        track,
        igc,
        username: auth.username!,
        password: auth.uploadPassword!,
        gliderName: gliderName?.trim().isNotEmpty == true
            ? gliderName!.trim()
            : (track.aircraftLabel ?? AircraftSettings.instance.displayName),
        isPublic: isPublic,
        comment: comment.trim(),
        takeoffName: takeoff,
      );
      track
        ..xcontestUploadStatus = isPublic
            ? XContestFlightUploadStatus.uploadedPublic
            : XContestFlightUploadStatus.uploadedPrivate
        ..xcontestAutoUploadPending = false
        ..xcontestAutoUploadDueAt = null
        ..xcontestAutoUploadRetryAt = null
        ..xcontestAutoUploadAttempts = 0;
      await _deleteQueuedIgc(track);
      await _persist(track);
      _lastError = null;
      return true;
    } on Object catch (error) {
      debugPrint('xcontest upload failed: $error');
      // `igcNotUnique` means XContest already holds this flight: retrying the
      // identical IGC can never succeed, so it becomes a terminal state.
      final duplicate = error is _XContestRejection && error.isDuplicate;
      _lastError = duplicate
          ? null
          : (error is _XContestRejection ? error.message : null);
      track.xcontestUploadStatus = duplicate
          ? XContestFlightUploadStatus.alreadyUploaded
          : XContestFlightUploadStatus.failed;
      if (duplicate) {
        track
          ..xcontestAutoUploadPending = false
          ..xcontestAutoUploadDueAt = null
          ..xcontestAutoUploadRetryAt = null
          ..xcontestAutoUploadAttempts = 0;
        await _deleteQueuedIgc(track);
      } else if (retryAutomatically) {
        track.xcontestAutoUploadAttempts++;
        track
          ..xcontestAutoUploadPending = true
          ..xcontestAutoUploadRetryAt = DateTime.now().toUtc().add(
            _retryDelay(track.xcontestAutoUploadAttempts),
          );
      } else {
        track
          ..xcontestAutoUploadPending = false
          ..xcontestAutoUploadDueAt = null
          ..xcontestAutoUploadRetryAt = null;
      }
      await _persist(track);
      return false;
    } finally {
      _activeUploads.remove(track.localId);
      if (progress.value?.trackId == track.localId) {
        progress.value = null;
      }
      notifyListeners();
    }
  }

  Duration _retryDelay(int attempts) {
    final seconds = 30 * (1 << attempts.clamp(0, 10).toInt());
    return Duration(seconds: seconds.clamp(30, 6 * 60 * 60).toInt());
  }

  Future<void> _uploadIgc(
    FlightTrack track,
    List<int> igc, {
    required String username,
    required String password,
    required String gliderName,
    required bool isPublic,
    required String comment,
    required String takeoffName,
  }) async {
    debugPrint('xcontest upload: claim flow v2');
    final initialHash = sha1.convert(utf8.encode(_seedMaterial)).toString();
    final ticketUri = Uri.https(_apiHost, '${_apiPrefix}gate/ticket/', {
      'key': _clientKey,
      'hash': initialHash,
    });
    _report(track, XContestUploadStage.authorising);
    final ticketResponse = await _client
        .get(ticketUri, headers: const {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 20));
    debugPrint(
      'xcontest ticket response: ${ticketResponse.statusCode} '
      '${_truncate(ticketResponse.body)}',
    );
    if (ticketResponse.statusCode < 200 || ticketResponse.statusCode >= 300) {
      throw FormatException(
        'xcontest_ticket_failed_${ticketResponse.statusCode}'
        '${_serverMessageSuffix(ticketResponse.body)}',
      );
    }
    final ticketJson = jsonDecode(ticketResponse.body);
    if (ticketJson is! Map<String, dynamic> ||
        ticketJson['ticket'] is! String) {
      throw FormatException(
        'xcontest_ticket_invalid: ${_truncate(ticketResponse.body, 200)}',
      );
    }
    final ticket = ticketJson['ticket'] as String;
    final uploadHash = sha1
        .convert(utf8.encode('$ticket$_seedMaterial'))
        .toString();
    final faiClass =
        track.aircraftFaiClass ?? AircraftSettings.instance.faiClass;
    final uploadUri = Uri.https(_apiHost, '${_apiPrefix}gate/request/', {
      'flight': '',
      'key': _clientKey,
      'ticket': ticket,
      'authticket': '',
      'hash': uploadHash,
      'lng': 'en',
      'autocomplete': 'N',
    });
    final request = http.MultipartRequest('POST', uploadUri)
      ..fields.addAll({
        'login[username]': username,
        'login[password]': password,
        'flight[comment]': comment,
        'flight[takeoff_name]': takeoffName,
        'flight[class]': faiClass,
        'flight[is_active]': isPublic ? 'Y' : 'N',
        'flight[glider_name]': gliderName,
        if (track.aircraftCategory?.isNotEmpty == true)
          'flight[glider_catg]': track.aircraftCategory!,
        if (track.aircraftEngineType?.isNotEmpty == true)
          'flight[engine_type]': track.aircraftEngineType!,
      })
      ..files.add(
        http.MultipartFile.fromBytes(
          'flight[tracklog]',
          igc,
          filename: '${_safeFileStem(track.localId)}.igc',
        ),
      );
    final redactedFields = <String, String>{
      for (final entry in request.fields.entries)
        entry.key: entry.key == 'login[password]' ? '***' : entry.value,
    };
    debugPrint(
      'xcontest upload request: ${igc.length} bytes, fields=$redactedFields',
    );
    _report(track, XContestUploadStage.uploading);
    final streamed = await _client
        .send(request)
        .timeout(const Duration(seconds: 90));
    final response = await http.Response.fromStream(streamed);
    debugPrint(
      'xcontest upload response: ${response.statusCode} '
      '${_truncate(response.body)}',
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw FormatException(
        'xcontest_upload_http_${response.statusCode}'
        '${_serverMessageSuffix(response.body)}',
      );
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw _rejectionFromBody(response.body);
    }
    if (decoded['success'] == true) return;

    // A first upload of a flight is answered with the validation form instead of
    // a finished claim: XContest has stored the IGC already and expects the
    // choice fields back (its "phase 2"). Warnings such as `igcValidity` are
    // claimable, while `errors` (e.g. `igcNotUnique`) are not.
    final form = decoded['form'];
    final formMap = form is Map<String, dynamic> ? form : null;
    if (formMap == null) {
      throw _rejectionFromBody(response.body);
    }
    final controlErrors = _controlErrorCodes(formMap);
    debugPrint('xcontest form control errors: $controlErrors');
    if (controlErrors.values.any((codes) => codes.contains('igcNotUnique'))) {
      throw _rejectionFromBody(response.body);
    }
    final claimFields = _claimFields(
      form: formMap,
      faiClass: faiClass,
      gliderName: gliderName,
      isPublic: isPublic,
      comment: comment,
      gliderCategory: track.aircraftCategory,
      engineType: track.aircraftEngineType,
      takeoffName: takeoffName,
    );
    final authTicket = decoded['authTicket'];
    debugPrint(
      'xcontest claim request: ${claimFields.length} fields '
      '${claimFields.map((field) => field.key).toList()}',
    );
    _report(track, XContestUploadStage.claiming);
    final claimResponse = await _client
        .post(
          Uri.https(_apiHost, '${_apiPrefix}gate/request/', {
            'flight': '',
            'key': _clientKey,
            'ticket': ticket,
            'authticket': authTicket is String ? authTicket : '',
            'hash': uploadHash,
            'lng': 'en',
          }),
          headers: const {'Content-Type': 'application/x-www-form-urlencoded'},
          body: claimFields
              .map(
                (field) =>
                    '${Uri.encodeQueryComponent(field.key)}='
                    '${Uri.encodeQueryComponent(field.value)}',
              )
              .join('&'),
        )
        .timeout(const Duration(seconds: 60));
    debugPrint(
      'xcontest claim response: ${claimResponse.statusCode} '
      '${_truncate(claimResponse.body)}',
    );
    if (claimResponse.statusCode < 200 || claimResponse.statusCode >= 300) {
      throw FormatException(
        'xcontest_claim_http_${claimResponse.statusCode}'
        '${_serverMessageSuffix(claimResponse.body)}',
      );
    }
    final claimDecoded = jsonDecode(claimResponse.body);
    if (claimDecoded is! Map<String, dynamic>) {
      throw _rejectionFromBody(claimResponse.body);
    }
    if (_isClaimAccepted(claimDecoded)) {
      debugPrint('xcontest claim accepted: success=${claimDecoded['success']}');
      return;
    }
    throw _rejectionFromBody(claimResponse.body);
  }

  /// The gate answers a completed claim either with `success:true` or with the
  /// submitted form marked valid and free of control errors.
  static bool _isClaimAccepted(Map<String, dynamic> decoded) {
    if (decoded['success'] == true) return true;
    final form = decoded['form'];
    if (form is! Map<String, dynamic>) return false;
    if (form['isValid'] != true) return false;
    return _controlErrorCodes(form).isEmpty;
  }

  /// Keeps a debug dump short enough for one console/logcat line.
  static String _truncate(String value, [int maxLength = 2000]) =>
      value.length <= maxLength ? value : '${value.substring(0, maxLength)}…';

  /// Extracts the API's `error.message` so a rejection stays diagnosable.
  static String _serverMessageSuffix(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final error = decoded['error'];
        final message = error is Map<String, dynamic>
            ? error['message']
            : decoded['message'];
        if (message is String && message.trim().isNotEmpty) {
          return ': ${message.trim()}';
        }
      }
    } on Object {
      // Non-JSON body: the raw response dump already carries the information.
    }
    return '';
  }

  /// Error codes reported per form control; empty when the form only carries
  /// claimable warnings such as an unvalidated IGC.
  static Map<String, List<String>> _controlErrorCodes(
    Map<String, dynamic> form,
  ) {
    final result = <String, List<String>>{};
    final controls = form['controls'];
    if (controls is! Map<String, dynamic>) return result;
    for (final control in controls.values) {
      if (control is! Map<String, dynamic>) continue;
      final errors = control['errors'];
      if (errors is! Map || errors.isEmpty) continue;
      final ident = control['ident'];
      result[ident is String ? ident : 'control'] = errors.keys
          .map((key) => key.toString())
          .toList();
    }
    return result;
  }

  /// Builds the phase-2 claim body: the pilot's own choices plus the contest
  /// and segment selections the gate proposed in its validation form.
  static List<MapEntry<String, String>> _claimFields({
    required Map<String, dynamic> form,
    required String faiClass,
    required String gliderName,
    required bool isPublic,
    required String comment,
    required String takeoffName,
    String? gliderCategory,
    String? engineType,
  }) {
    final fields = <MapEntry<String, String>>[
      MapEntry('flight[class]', faiClass),
      MapEntry('flight[is_active]', isPublic ? 'Y' : 'N'),
      MapEntry('flight[comment]', comment),
      MapEntry('flight[takeoff_name]', takeoffName),
      MapEntry('flight[glider_name]', gliderName),
      if (gliderCategory != null && gliderCategory.isNotEmpty)
        MapEntry('flight[glider_catg]', gliderCategory),
      if (engineType != null && engineType.isNotEmpty)
        MapEntry('flight[engine_type]', engineType),
    ];
    final controls = form['controls'];
    if (controls is! Map<String, dynamic>) return fields;
    for (final control in controls.values) {
      if (control is! Map<String, dynamic>) continue;
      final name = control['name'];
      if (name is! String) continue;
      if (name == 'flight[contests][]') {
        final options = control['options'];
        if (options is! List) continue;
        for (final option in options) {
          if (option is! Map<String, dynamic>) continue;
          if (option['selected'] != true) continue;
          final value = option['value'];
          if (value == null) continue;
          fields.add(MapEntry(name, value.toString()));
        }
      } else if (name == 'flight[segment]') {
        final value = control['value'];
        if (value == null) continue;
        fields.add(MapEntry(name, value.toString()));
      } else {
        // Controls the gate flagged as missing (e.g. `takeoff_name`) are filled
        // from its own suggestions so a claim can complete without extra UI.
        final errors = control['errors'];
        if (errors is! Map || errors.isEmpty) continue;
        if (fields.any((field) => field.key == name)) continue;
        final fallback = _controlDefaultValue(control);
        if (fallback == null) continue;
        fields.add(MapEntry(name, fallback));
        debugPrint(
          'xcontest claim auto-fill: $name=$fallback from '
          '${_truncate(jsonEncode(control), 700)}',
        );
      }
    }
    return fields;
  }

  /// Picks the value the gate suggests for a control: its current value, then a
  /// selected option, then the first option/alternative it offers.
  static String? _controlDefaultValue(Map<String, dynamic> control) {
    final value = control['value'];
    if (value is String && value.isNotEmpty) return value;
    if (value is num) return value.toString();
    for (final key in const ['options', 'alternatives']) {
      final list = control[key];
      if (list is! List) continue;
      Map<String, dynamic>? first;
      for (final option in list) {
        if (option is! Map<String, dynamic>) continue;
        if (option['selected'] == true) {
          final selected = option['value'] ?? option['text'] ?? option['id'];
          if (selected != null) return selected.toString();
        }
        first ??= option;
      }
      if (first != null) {
        final fallback = first['value'] ?? first['text'] ?? first['id'];
        if (fallback != null) return fallback.toString();
      }
    }
    return null;
  }

  Future<List<int>> _readQueuedIgc(FlightTrack track) async {
    final file = await _queueFile(track);
    if (await file.exists()) return file.readAsBytes();
    final bytes = utf8.encode(FlightExportService.instance.buildIgc(track));
    await file.writeAsBytes(bytes, flush: true);
    return bytes;
  }

  Future<void> _writeQueuedIgc(FlightTrack track, String content) async {
    final file = await _queueFile(track);
    await file.writeAsString(content, encoding: utf8, flush: true);
  }

  Future<void> _deleteQueuedIgc(FlightTrack track) async {
    try {
      final file = await _queueFile(track);
      if (await file.exists()) await file.delete();
    } on Object {
      // The persisted track status remains authoritative; cleanup is best-effort.
    }
  }

  Future<File> _queueFile(FlightTrack track) async {
    final directory = await getApplicationSupportDirectory();
    final queueDirectory = Directory(
      p.join(directory.path, 'xcontest_uploads'),
    );
    await queueDirectory.create(recursive: true);
    final stem = _safeFileStem(track.localId);
    return File(p.join(queueDirectory.path, '$stem.igc'));
  }

  String _safeFileStem(String id) => sha256.convert(utf8.encode(id)).toString();

  Future<void> _persist(FlightTrack track) async {
    final recorder = _recorder;
    if (recorder == null) return;
    recorder.persistTrackMeta(track);
    await FlightStore.instance.flush(recorder.tracks);
    notifyListeners();
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    unawaited(_transitionSubscription?.cancel());
    XContestLiveTrackingService.instance.removeListener(_onLiveTrackingChanged);
    _client.close();
    super.dispose();
  }
}

/// A flight refused by the XContest gate, carrying the reason it replied with.
class _XContestRejection implements Exception {
  const _XContestRejection(this.message, {required this.isDuplicate});

  /// Server-provided explanation, e.g. a form control's `messages[].label`.
  final String message;

  /// `igcNotUnique`: XContest already holds an identical IGC for this flight.
  final bool isDuplicate;

  @override
  String toString() => 'xcontest_upload_rejected: $message';
}

/// Reads the `form.controls.*.messages` / `error` envelope XContest replies with
/// when it refuses a flight, so callers can react to individual error codes.
_XContestRejection _rejectionFromBody(String body) {
  final codes = <String>{};
  String? message;
  try {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      return _XContestRejection(body.trim(), isDuplicate: false);
    }
    final form = decoded['form'];
    final controls = form is Map<String, dynamic> ? form['controls'] : null;
    if (controls is Map<String, dynamic>) {
      for (final control in controls.values) {
        if (control is! Map<String, dynamic>) continue;
        final errors = control['errors'];
        if (errors is Map<String, dynamic>) codes.addAll(errors.keys);
        final messages = control['messages'];
        if (messages is List) {
          for (final entry in messages) {
            if (entry is! Map<String, dynamic>) continue;
            final code = entry['code'];
            if (code is String && code.isNotEmpty) codes.add(code);
            final label = entry['label'];
            if (message == null && label is String && label.trim().isNotEmpty) {
              message = label.trim();
            }
          }
        }
      }
    }
    final error = decoded['error'];
    if (error is Map<String, dynamic>) {
      final code = error['code'];
      if (code is String && code.isNotEmpty) codes.add(code);
      final errorMessage = error['message'];
      if (message == null &&
          errorMessage is String &&
          errorMessage.trim().isNotEmpty) {
        message = errorMessage.trim();
      }
    }
  } on Object {
    return _XContestRejection(body.trim(), isDuplicate: false);
  }
  return _XContestRejection(
    message ?? (codes.isEmpty ? 'unknown rejection' : codes.first),
    isDuplicate: codes.contains('igcNotUnique'),
  );
}
