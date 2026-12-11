import 'voice_local_recordings.dart';
import 'voice_player_controller.dart';
import 'voice_reply_setting.dart';

/// R-184 am.3 (Codex P2): when the login session ends, the previous account's voice stops and its voice switch / cached audio are dropped,
/// so the next account never hears (or inherits) them. Never throws.
class VoiceSession {
  VoiceSession._();

  static void end() {
    try {
      VoicePlayerController.endSession();
      VoiceReplySetting.instance.resetForNewSession();
      VoiceLocalRecordings.purge();
    } catch (_) {}
  }
}
