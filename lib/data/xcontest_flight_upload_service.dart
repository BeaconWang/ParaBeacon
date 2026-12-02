import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'aircraft_settings.dart';
import 'flight_export_service.dart';
import 'flight_recorder.dart';
import 'flight_store.dart';
import 'live_tracking_settings.dart';
import 'xcontest_live_tracking_service.dart';
import 'user_agent_settings.dart';
import 'xcontest_auth_service.dart';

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

  final http.Client _client;
  final Set<String> _activeUploads = <String>{};
  FlightRecorder? _recorder;
  StreamSubscription<FlightTransition>? _transitionSubscription;
  Timer? _retryTimer;
  bool _started = false;
  bool _retrying = false;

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
              XContestFlightUploadStatus.uploadedPublic) {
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
  }) => _upload(
    track,
    isPublic: isPublic,
    automatic: false,
    gliderName: gliderName,
    comment: comment,
  );

  Future<bool> _upload(
    FlightTrack track, {
    required bool isPublic,
    required bool automatic,
    String? gliderName,
    String comment = '',
  }) async {
    final auth = XContestAuthService.instance;
    if (!auth.isSignedIn || !auth.canUploadTracklogs) return false;
    if (!track.hasSamples ||
        !track.samples.any((sample) => sample.data.hasFix) ||
        isUploading(track)) {
      return false;
    }
    final liveClaimVisibility = XContestLiveTrackingService.instance
        .liveClaimVisibilityFor(track.startTime);
    if (liveClaimVisibility != null) {
      await _markLiveClaimed(track, liveClaimVisibility);
      return true;
    }

    final retryAutomatically = automatic || track.xcontestAutoUploadPending;
    _activeUploads.add(track.localId);
    track.xcontestUploadStatus = XContestFlightUploadStatus.uploading;
    await _persist(track);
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
      return true;
    } on Object {
      track.xcontestUploadStatus = XContestFlightUploadStatus.failed;
      if (retryAutomatically) {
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
  }) async {
    final initialHash = sha1.convert(utf8.encode(_seedMaterial)).toString();
    final ticketUri = Uri.https(_apiHost, '${_apiPrefix}gate/ticket/', {
      'key': _clientKey,
      'hash': initialHash,
    });
    final ticketResponse = await _client
        .get(ticketUri, headers: const {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 20));
    if (ticketResponse.statusCode < 200 || ticketResponse.statusCode >= 300) {
      throw const FormatException('xcontest_ticket_failed');
    }
    final ticketJson = jsonDecode(ticketResponse.body);
    if (ticketJson is! Map<String, dynamic> ||
        ticketJson['ticket'] is! String) {
      throw const FormatException('xcontest_ticket_invalid');
    }
    final ticket = ticketJson['ticket'] as String;
    final uploadHash = sha1
        .convert(utf8.encode('$ticket$_seedMaterial'))
        .toString();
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
        'flight[class]':
            track.aircraftFaiClass ?? AircraftSettings.instance.faiClass,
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
    final streamed = await _client
        .send(request)
        .timeout(const Duration(seconds: 90));
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw FormatException('xcontest_upload_http_${response.statusCode}');
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic> || decoded['success'] != true) {
      throw const FormatException('xcontest_upload_rejected');
    }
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
