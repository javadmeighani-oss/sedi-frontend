import 'dart:convert';
import 'dart:typed_data';

import '../network/api_client.dart';

/// Why Sedi's voice could not be fetched (the chat text is never affected).
enum VoiceFailure { unavailable, notAllowed, notFound, limit, network }

class VoiceBytes {
  const VoiceBytes.ok(this.bytes) : failure = null;
  const VoiceBytes.fail(this.failure) : bytes = null;

  final Uint8List? bytes;
  final VoiceFailure? failure;
  bool get ok => bytes != null;
}

class VoiceSettings {
  const VoiceSettings({required this.replyWithVoice, required this.speakAvailable});

  final bool replyWithVoice;

  /// False while the server's reader is still switched off (the app then hides the listen pill).
  final bool speakAvailable;
}

/// Client of Sedi's voice endpoints (R-184 / R-185). Plain JSON / audio bytes, not the ApiResponse envelope.
///
/// POST /voice/speak {turn_id}         -> audio/mpeg bytes of Sedi's stored reply (404 FEATURE_DISABLED until the server flag is on)
/// GET  /voice/settings                -> {reply_with_voice, speak_available}
/// PUT  /voice/settings                -> same; 403 MEMORY_WRITE_NOT_GRANTED without memory consent (the app keeps its own copy)
class VoiceService {
  VoiceService({ApiClient? apiClient}) : _api = apiClient ?? ApiClient();

  final ApiClient _api;

  static VoiceFailure failureOf(int status, String body) {
    if (status == 404 && body.contains('FEATURE_DISABLED')) return VoiceFailure.unavailable;
    if (status == 403) return VoiceFailure.notAllowed;
    if (status == 404) return VoiceFailure.notFound;
    if (status == 429) return VoiceFailure.limit;
    return VoiceFailure.network;
  }

  /// Sedi's reply of the stored chat turn [turnId], spoken (a long text takes a few seconds).
  Future<VoiceBytes> speak(int turnId) async {
    try {
      final res = await _api.postHttpResponse(
        '/voice/speak',
        body: {'turn_id': turnId},
        requestTimeout: const Duration(seconds: 70),
      );
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) return VoiceBytes.ok(res.bodyBytes);
      return VoiceBytes.fail(failureOf(res.statusCode, utf8.decode(res.bodyBytes, allowMalformed: true)));
    } catch (_) {
      return const VoiceBytes.fail(VoiceFailure.network);
    }
  }

  /// A kept voice message of the user (R-185 V1a); 404 / 410 when the audio is gone (the words stay in the chat).
  Future<VoiceBytes> attachmentAudio(int attachmentId) async {
    try {
      final res = await _api.getHttpResponse('/memory/attachments/$attachmentId/audio');
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) return VoiceBytes.ok(res.bodyBytes);
      return VoiceBytes.fail(failureOf(res.statusCode, utf8.decode(res.bodyBytes, allowMalformed: true)));
    } catch (_) {
      return const VoiceBytes.fail(VoiceFailure.network);
    }
  }

  Future<VoiceSettings?> getSettings() async {
    try {
      final res = await _api.getHttpResponse('/voice/settings');
      if (res.statusCode != 200) return null;
      return _parse(res.body);
    } catch (_) {
      return null;
    }
  }

  /// Returns the stored settings, or null when the server could not store them (no consent / offline): the caller keeps its local copy.
  Future<VoiceSettings?> saveSettings(bool replyWithVoice) async {
    try {
      final res = await _api.putHttpResponse('/voice/settings', body: {'reply_with_voice': replyWithVoice});
      if (res.statusCode != 200) return null;
      return _parse(res.body);
    } catch (_) {
      return null;
    }
  }

  static VoiceSettings? _parse(String body) {
    try {
      final map = jsonDecode(body);
      if (map is! Map) return null;
      return VoiceSettings(
        replyWithVoice: map['reply_with_voice'] == true,
        speakAvailable: map['speak_available'] == true,
      );
    } catch (_) {
      return null;
    }
  }
}
