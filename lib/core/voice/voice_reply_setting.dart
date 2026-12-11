import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'voice_service.dart';

/// The «Sedi replies with voice» switch of the chat box (R-184 am.3). Sending voice is always possible; this only decides whether Sedi's
/// next replies are also SPOKEN. Default OFF. The server keeps the value (so a new phone remembers it); without memory consent or without
/// a connection the app keeps its own copy.
class VoiceReplySetting extends ChangeNotifier {
  VoiceReplySetting({VoiceService? service}) : _service = service ?? VoiceService();

  static final VoiceReplySetting instance = VoiceReplySetting();

  static const String _pref = 'sedi_voice_reply_on';

  final VoiceService _service;
  bool _enabled = false;
  bool _speakAvailable = false;
  bool _loaded = false;

  bool get enabled => _enabled;

  /// False while the server's reader is off: the switch and the listen pill are then hidden (nothing to listen to yet).
  bool get speakAvailable => _speakAvailable;
  bool get loaded => _loaded;

  /// Reads the local copy at once, then the server's value. Safe to call again (e.g. after login).
  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _enabled = prefs.getBool(_pref) ?? _enabled;
    } catch (_) {}
    notifyListeners();
    final remote = await _service.getSettings();
    if (remote != null) {
      _enabled = remote.replyWithVoice;
      _speakAvailable = remote.speakAvailable;
      await _remember();
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> set(bool value) async {
    _enabled = value;
    notifyListeners();
    await _remember();
    final saved = await _service.saveSettings(value);
    if (saved != null) {
      _speakAvailable = saved.speakAvailable;
      notifyListeners();
    }
  }

  Future<void> _remember() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_pref, _enabled);
    } catch (_) {}
  }

  @visibleForTesting
  void debugSet({bool? enabled, bool? speakAvailable}) {
    _enabled = enabled ?? _enabled;
    _speakAvailable = speakAvailable ?? _speakAvailable;
    _loaded = true;
    notifyListeners();
  }
}
