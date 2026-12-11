import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'voice_audio_engine.dart';
import 'voice_service.dart';

enum VoicePlayState { idle, loading, playing, paused, failed }

/// Plays Sedi's spoken replies (R-184 / R-185): ONE thing plays at a time, at 1.1x by default (R-184 am.2, pitch preserved).
/// The key of an item is its own string (`turn-<id>` for Sedi's reply, `att-<id>` for a kept voice message).
class VoicePlayerController extends ChangeNotifier {
  VoicePlayerController({VoiceService? service, VoiceAudioEngine? engine, bool persistSpeed = true})
      : _service = service ?? VoiceService(),
        _engineFactory = (() => engine ?? JustAudioEngine()),
        _persistSpeed = persistSpeed;

  static final VoicePlayerController instance = VoicePlayerController();

  /// The speeds the chip cycles through; the first launch uses [defaultSpeed] (R-184 am.2: Sedi's voice about 10 % faster).
  static const List<double> speeds = [1.0, 1.1, 1.25];
  static const double defaultSpeed = 1.1;
  static const String _speedPref = 'sedi_voice_speed';
  static const int _cacheLimit = 8;

  final VoiceService _service;
  final VoiceAudioEngine Function() _engineFactory;
  final bool _persistSpeed;
  VoiceAudioEngine? _engine;
  StreamSubscription<double>? _progressSub;

  final Map<String, Uint8List> _cache = <String, Uint8List>{};
  String? _activeKey;
  VoicePlayState _state = VoicePlayState.idle;
  VoiceFailure? _failure;
  double _progress = 0;
  double _speed = defaultSpeed;
  bool _speedLoaded = false;
  int _seq = 0; // one number per start: a slow request of an earlier tap never plays after a newer one (Codex P2)

  String? get activeKey => _activeKey;
  VoiceFailure? get lastFailure => _failure;
  double get speed => _speed;
  double get progress => _progress;

  VoicePlayState stateOf(String key) => key == _activeKey ? _state : VoicePlayState.idle;

  static String turnKey(int turnId) => 'turn-$turnId';
  static String attachmentKey(int attachmentId) => 'att-$attachmentId';

  VoiceAudioEngine get _eng {
    final existing = _engine;
    if (existing != null) return existing;
    final created = _engineFactory();
    _engine = created;
    _progressSub = created.progress.listen((p) {
      _progress = p;
      notifyListeners();
    });
    return created;
  }

  Future<void> _loadSpeed() async {
    if (_speedLoaded) return;
    _speedLoaded = true;
    if (!_persistSpeed) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getDouble(_speedPref);
      if (saved != null && speeds.contains(saved)) _speed = saved;
    } catch (_) {}
  }

  /// Sedi's reply of [turnId]: play / pause / resume (a tap on the pill).
  Future<void> toggleTurn(int turnId) => _toggle(turnKey(turnId), () => _service.speak(turnId));

  /// A kept voice message of the user.
  Future<void> toggleAttachment(int attachmentId) =>
      _toggle(attachmentKey(attachmentId), () => _service.attachmentAudio(attachmentId));

  /// Starts [turnId] from the beginning when nothing else is playing (the «Sedi replies with voice» switch). Never interrupts the user.
  Future<void> autoPlayTurn(int turnId) async {
    if (_state == VoicePlayState.playing || _state == VoicePlayState.loading) return;
    final key = turnKey(turnId);
    if (_activeKey == key && _state == VoicePlayState.paused) return;
    await _toggle(key, () => _service.speak(turnId));
  }

  Future<void> _toggle(String key, Future<VoiceBytes> Function() fetch) async {
    await _loadSpeed();
    if (key == _activeKey) {
      switch (_state) {
        case VoicePlayState.loading:
          return;
        case VoicePlayState.playing:
          _state = VoicePlayState.paused;
          notifyListeners();
          await _eng.pause();
          return;
        case VoicePlayState.paused:
          _state = VoicePlayState.playing;
          notifyListeners();
          unawaited(_finishWhenDone(key, _eng.resume()));
          return;
        case VoicePlayState.idle:
        case VoicePlayState.failed:
          break;
      }
    }
    if (_activeKey != null && _activeKey != key) {
      try {
        await _engine?.stop();
      } catch (_) {}
    }
    final mine = ++_seq;
    _activeKey = key;
    _state = VoicePlayState.loading;
    _failure = null;
    _progress = 0;
    notifyListeners();

    var bytes = _cache[key];
    if (bytes == null) {
      final got = await fetch();
      if (_activeKey != key || mine != _seq) return; // the user started something else (or the same reply again) while this was loading
      if (!got.ok) {
        _failure = got.failure;
        _state = VoicePlayState.failed;
        notifyListeners();
        return;
      }
      bytes = got.bytes!;
      _cache[key] = bytes;
      while (_cache.length > _cacheLimit) {
        _cache.remove(_cache.keys.first);
      }
    }
    _state = VoicePlayState.playing;
    notifyListeners();
    try {
      unawaited(_finishWhenDone(key, _eng.play(bytes, name: key, speed: _speed)));
    } catch (_) {
      _failure = VoiceFailure.network;
      _state = VoicePlayState.failed;
      notifyListeners();
    }
  }

  Future<void> _finishWhenDone(String key, Future<bool> playing) async {
    bool completed;
    try {
      completed = await playing;
    } catch (_) {
      if (_activeKey == key) {
        _failure = VoiceFailure.network;
        _state = VoicePlayState.failed;
        notifyListeners();
      }
      return;
    }
    if (_activeKey == key && completed) {
      _activeKey = null;
      _state = VoicePlayState.idle;
      _progress = 0;
      notifyListeners();
    }
  }

  /// The speed chip: 1.0x -> 1.1x -> 1.25x -> 1.0x, remembered.
  Future<void> cycleSpeed() async {
    await _loadSpeed();
    final i = speeds.indexOf(_speed);
    _speed = speeds[(i + 1) % speeds.length];
    notifyListeners();
    try {
      await _engine?.setSpeed(_speed);
    } catch (_) {}
    if (_persistSpeed) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setDouble(_speedPref, _speed);
      } catch (_) {}
    }
  }

  /// The login session ended: nothing of the previous account keeps playing and no audio of it stays in memory (Codex P2).
  static Future<void> endSession() async {
    await instance.stop();
    instance._cache.clear();
  }

  Future<void> stop() async {
    _seq++;
    final had = _activeKey != null;
    _activeKey = null;
    _state = VoicePlayState.idle;
    _progress = 0;
    if (had) notifyListeners();
    try {
      await _engine?.stop();
    } catch (_) {}
  }

  @override
  void dispose() {
    _progressSub?.cancel();
    super.dispose();
  }
}
