import 'dart:async';

import '../data/chat_service.dart';
import 'altitude_announcement_bridge.dart'
    show preferredAnnouncementLanguage, speakAnnouncement;
import 'altitude_announcement_settings.dart';
import 'altitude_announcement_speaker.dart';
import 'announcement_template.dart';

/// Speaks incoming chat messages when the pilot enabled chat announcements.
///
/// The message text is passed through the shared announcement speaker so it
/// follows the configured volume, speech rate, language and vario ducking. Long
/// messages are shortened so a wall of text cannot monopolise the voice channel.
class ChatAnnouncementBridge {
  ChatAnnouncementBridge({
    Stream<ChatMessage>? messages,
    AltitudeAnnouncementSpeaker? speaker,
    AltitudeAnnouncementSettings? settings,
  }) : _messages = messages ?? ChatService.instance.incomingChatMessages,
       _speaker = speaker ?? AltitudeAnnouncementSpeaker.instance,
       _settings = settings ?? AltitudeAnnouncementSettings.instance;

  static const int maxSpokenCharacters = 120;

  final Stream<ChatMessage> _messages;
  final AltitudeAnnouncementSpeaker _speaker;
  final AltitudeAnnouncementSettings _settings;

  StreamSubscription<ChatMessage>? _subscription;
  Future<void> _settingsReady = Future<void>.value();
  bool _attached = false;

  void attach() {
    if (_attached) return;
    _attached = true;
    _settingsReady = _settings.load();
    _subscription = _messages.listen(_onMessage);
  }

  Future<void> _onMessage(ChatMessage message) async {
    await _settingsReady;
    if (!_maySpeak(message)) return;
    final text = _spokenText(message);
    final values = AnnouncementValues(
      altitudeMeters: double.nan,
      climbMetersPerSecond: double.nan,
      groundSpeedKmh: double.nan,
      chatSender: message.senderName,
      chatMessage: text,
    );
    await speakAnnouncement(
      AnnouncementEvent.chatMessage,
      values,
      speaker: _speaker,
      settings: _settings,
      waitIfBusy: true,
      busyTimeout: const Duration(seconds: 8),
      canSpeak: () => _maySpeak(message),
    );
  }

  bool _maySpeak(ChatMessage message) =>
      _attached &&
      _settings.announcementsEnabled &&
      _settings.chatAnnouncementsEnabled &&
      (!_settings.chatDirectOnly || message.scope == 'direct');

  String _spokenText(ChatMessage message) {
    final raw = message.text.trim().isNotEmpty
        ? message.text.trim()
        : switch (message.kind) {
            'image' => preferredAnnouncementLanguage() ==
                    AnnouncementLanguage.chinese
                ? '图片'
                : 'Image',
            'voice' => preferredAnnouncementLanguage() ==
                    AnnouncementLanguage.chinese
                ? '语音'
                : 'Voice message',
            'location' => preferredAnnouncementLanguage() ==
                    AnnouncementLanguage.chinese
                ? '位置'
                : 'Location',
            _ => '',
          };
    final runes = raw.runes.toList();
    if (runes.length <= maxSpokenCharacters) return raw;
    return '${String.fromCharCodes(runes.take(maxSpokenCharacters))}…';
  }

  void dispose() {
    if (!_attached) return;
    _attached = false;
    unawaited(_subscription?.cancel());
    _subscription = null;
  }
}
