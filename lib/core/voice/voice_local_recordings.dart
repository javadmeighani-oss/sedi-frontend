import 'dart:io';

/// R-184 am.6: the user's own recordings that stay on the phone so their bubble can play them in this session. They are deleted when the login
/// session ends (private speech never outlives the account that spoke it).
class VoiceLocalRecordings {
  VoiceLocalRecordings._();

  static final Set<String> _paths = <String>{};

  static void keep(String path) => _paths.add(path);

  static Future<void> purge() async {
    final all = _paths.toList();
    _paths.clear();
    for (final p in all) {
      try {
        await File(p).delete();
      } catch (_) {}
    }
  }
}
