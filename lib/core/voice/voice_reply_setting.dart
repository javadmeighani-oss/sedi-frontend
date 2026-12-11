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
  static const String _dirtyPref = 'sedi_voice_reply_dirty';

  final VoiceService _service;
  bool _enabled = false;
  bool _speakAvailable = false;
  bool _loaded = false;
  int _session = 0; // bumped when the login session ends: answers that belong to an ended session are dropped
  bool _dirty = false; // the user's choice could not be stored on the server yet (no consent / offline): it must not be overwritten

  bool get enabled => _enabled;

  /// False while the server's reader is off: the switch and the listen pill are then hidden (nothing to listen to yet).
  bool get speakAvailable => _speakAvailable;
  bool get loaded => _loaded;

  /// Reads the local copy at once, then the server's value. Safe to call again (e.g. after login).
  Future<void> load() async {
    final session = _session;
    try {
      final prefs = await SharedPreferences.getInstance();
      _enabled = prefs.getBool(_pref) ?? _enabled;
      _dirty = prefs.getBool(_dirtyPref) ?? _dirty;
    } catch (_) {}
    if (session != _session) return;
    notifyListeners();
    final remote = await _service.getSettings();
    if (session != _session) return; // logout while the request was away: it belongs to the previous account
    if (remote != null) {
      _speakAvailable = remote.speakAvailable;
      if (_dirty && remote.replyWithVoice != _enabled) {
        final saved = await _service.saveSettings(_enabled); // try again; the local choice wins until the server has it
        if (session != _session) return;
        if (saved != null) await _setDirty(false);
      } else {
        _enabled = remote.replyWithVoice;
        await _setDirty(false);
      }
      if (session != _session) return;
      await _remember();
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> set(bool value) async {
    final session = _session;
    _enabled = value;
    notifyListeners();
    await _remember();
    await _setDirty(true);
    final saved = await _service.saveSettings(value);
    if (session != _session) return;
    if (saved != null) {
      _speakAvailable = saved.speakAvailable;
      await _setDirty(false);
      notifyListeners();
    }
  }

  Future<void> _setDirty(bool value) async {
    _dirty = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_dirtyPref, value);
    } catch (_) {}
  }

  /// The login session ended: the next account starts from the default (OFF) and loads its own value.
  Future<void> resetForNewSession() async {
    _session++;
    _enabled = false;
    _speakAvailable = false;
    _loaded = false;
    _dirty = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_pref);
      await prefs.remove(_dirtyPref);
    } catch (_) {}
    notifyListeners();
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
