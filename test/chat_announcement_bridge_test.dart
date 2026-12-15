import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/audio/altitude_announcement_settings.dart';
import 'package:parabeacon/audio/altitude_announcement_speaker.dart';
import 'package:parabeacon/audio/announcement_template.dart';
import 'package:parabeacon/audio/chat_announcement_bridge.dart';
import 'package:parabeacon/data/chat_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingSpeaker extends AltitudeAnnouncementSpeaker {
  final List<String> phrases = <String>[];

  @override
  SpeechAvailability get availability => SpeechAvailability.available;

  @override
  Future<void> warmUp(AnnouncementLanguage preferred) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<bool> speak({
    required AnnouncementLanguage preferred,
    required String Function(AnnouncementLanguage language) phraseFor,
    bool waitIfBusy = false,
    Duration busyTimeout = const Duration(seconds: 45),
    double rate = 1.0,
    double volume = 1.0,
    Future<void> Function()? prelude,
    bool Function()? canSpeak,
  }) async {
    if (canSpeak != null && !canSpeak()) return false;
    if (prelude != null) await prelude();
    phrases.add(phraseFor(preferred));
    return true;
  }
}

ChatMessage _message({
  String scope = 'public',
  String sender = 'Alex',
  String text = 'Hello',
  String kind = 'text',
}) => ChatMessage(
  id: 'msg-1',
  scope: scope,
  senderPilotNumber: 100001,
  senderName: sender,
  text: text,
  createdAt: DateTime(2026, 1, 1, 12),
  kind: kind,
);

Future<void> _pump() => Future<void>.delayed(const Duration(milliseconds: 10));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final settings = AltitudeAnnouncementSettings.instance;
    await settings.load();
    settings.setAnnouncementsEnabled(true);
    settings.setChatAnnouncementsEnabled(false);
    settings.setChatDirectOnly(false);
  });

  test('speaks incoming chat only while enabled', () async {
    final settings = AltitudeAnnouncementSettings.instance;
    settings.setTemplateFor(AnnouncementEvent.chatMessage, 'From {sender}: {message}');
    addTearDown(
      () => settings.setTemplateFor(AnnouncementEvent.chatMessage, null),
    );
    final controller = StreamController<ChatMessage>();
    final speaker = _RecordingSpeaker();
    final bridge = ChatAnnouncementBridge(
      messages: controller.stream,
      speaker: speaker,
      settings: settings,
    )..attach();
    addTearDown(() async {
      bridge.dispose();
      await controller.close();
    });

    controller.add(_message());
    await _pump();
    expect(speaker.phrases, isEmpty);

    settings.setChatAnnouncementsEnabled(true);
    controller.add(_message(sender: 'Bea', text: 'Landing now'));
    await _pump();
    expect(speaker.phrases, hasLength(1));
    expect(speaker.phrases.single, 'From Bea: Landing now');

    settings.setChatAnnouncementsEnabled(false);
    controller.add(_message(sender: 'Bea', text: 'Second'));
    await _pump();
    expect(speaker.phrases, hasLength(1));
  });

  test('direct-only mode filters public and channel messages', () async {
    final settings = AltitudeAnnouncementSettings.instance;
    settings.setAnnouncementsEnabled(true);
    settings.setChatAnnouncementsEnabled(true);
    settings.setChatDirectOnly(true);
    final controller = StreamController<ChatMessage>();
    final speaker = _RecordingSpeaker();
    final bridge = ChatAnnouncementBridge(
      messages: controller.stream,
      speaker: speaker,
      settings: settings,
    )..attach();
    addTearDown(() async {
      bridge.dispose();
      await controller.close();
    });
    await _pump();

    controller.add(_message(scope: 'public', text: 'Public'));
    controller.add(_message(scope: 'channel', text: 'Channel'));
    await _pump();
    expect(speaker.phrases, isEmpty);

    controller.add(_message(scope: 'direct', sender: 'Bea', text: 'Direct'));
    await _pump();
    expect(speaker.phrases, hasLength(1));
    expect(speaker.phrases.single, contains('Direct'));

    settings.setChatDirectOnly(false);
    controller.add(_message(scope: 'public', text: 'Public again'));
    await _pump();
    expect(speaker.phrases, hasLength(2));
    expect(speaker.phrases.last, contains('Public again'));
  });

  test('shortens long chat messages and falls back for media content', () async {
    final settings = AltitudeAnnouncementSettings.instance;
    settings.setAnnouncementsEnabled(true);
    settings.setChatAnnouncementsEnabled(true);
    settings.setChatDirectOnly(false);
    final controller = StreamController<ChatMessage>();
    final speaker = _RecordingSpeaker();
    final bridge = ChatAnnouncementBridge(
      messages: controller.stream,
      speaker: speaker,
      settings: settings,
    )..attach();
    addTearDown(() async {
      bridge.dispose();
      await controller.close();
    });
    await _pump();

    final longText = 'a' * 150;
    controller.add(_message(text: longText));
    await _pump();
    expect(speaker.phrases, hasLength(1));
    expect(speaker.phrases.single, contains('a' * 120));
    expect(speaker.phrases.single.endsWith('…'), isTrue);
    expect(speaker.phrases.single, isNot(contains('a' * 121)));

    controller.add(_message(kind: 'image', text: ''));
    await _pump();
    expect(speaker.phrases, hasLength(2));
    expect(speaker.phrases.last, isNotEmpty);
  });
}
