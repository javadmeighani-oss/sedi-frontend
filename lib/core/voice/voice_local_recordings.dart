import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// R-184 am.6: the user's own recordings that stay on the phone so their bubble can play them in this session. They are deleted when the login
/// session ends (private speech never outlives the account that spoke it). Codex P2: the in-memory set is lost if the process is killed, so the
/// cleanup also sweeps the temp folder by the recorder's file-name pattern (at logout and once at startup).
class VoiceLocalRecordings {
  VoiceLocalRecordings._();

  static final Set<String> _paths = <String>{};

  /// The recorder names its files `sedi_voice_<millis>.m4a` (AudioRecorderService.start).
  static final RegExp recordingName = RegExp(r'^sedi_voice_\d+\.m4a$');

  static void keep(String path) => _paths.add(path);

  static Future<void> purge({Directory? tempDir}) async {
    final all = _paths.toList();
    _paths.clear();
    for (final p in all) {
      try {
        await File(p).delete();
      } catch (_) {}
    }
    await sweepLeftovers(tempDir: tempDir);
  }

  /// Deletes every recording file left in the temp folder by an earlier process. Never throws.
  static Future<void> sweepLeftovers({Directory? tempDir}) async {
    try {
      final dir = tempDir ?? await getTemporaryDirectory();
      if (!await dir.exists()) return;
      await for (final e in dir.list(followLinks: false)) {
        if (e is! File) continue;
        final name = e.uri.pathSegments.isEmpty ? '' : e.uri.pathSegments.last;
        if (!recordingName.hasMatch(name)) continue;
        try {
          await e.delete();
        } catch (_) {}
      }
    } catch (_) {}
  }
}
