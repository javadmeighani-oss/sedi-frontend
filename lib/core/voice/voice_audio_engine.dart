import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

/// The one thing the voice player needs from an audio library, so tests can use a fake.
abstract class VoiceAudioEngine {
  /// Loads [bytes] (mp3) under [name], applies [speed] (pitch preserved) and starts playing. Completes when playback ENDS or is paused /
  /// stopped; the result is true only when the whole file was played.
  Future<bool> play(Uint8List bytes, {required String name, required double speed});

  Future<void> pause();

  /// Continues after [pause]; completes like [play].
  Future<bool> resume();
  Future<void> stop();
  Future<void> setSpeed(double speed);

  /// 0..1 while something is loaded.
  Stream<double> get progress;
}

/// just_audio engine: the bytes are written to a temp file (the endpoint needs the login header, so a URL source cannot be used).
class JustAudioEngine implements VoiceAudioEngine {
  final AudioPlayer _player = AudioPlayer();
  final StreamController<double> _progress = StreamController<double>.broadcast();
  StreamSubscription<Duration>? _positionSub;
  int _gen = 0; // every play / pause / stop bumps it: a loading that is no longer wanted never starts (Codex P2)
  bool _ready = false;
  Uint8List? _lastBytes;
  String _lastName = '';
  double _lastSpeed = 1.0;

  @override
  Stream<double> get progress => _progress.stream;

  @override
  Future<bool> play(Uint8List bytes, {required String name, required double speed}) async {
    final mine = ++_gen;
    _ready = false;
    _lastBytes = bytes;
    _lastName = name;
    _lastSpeed = speed;
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/sedi_voice_$name.mp3');
    await file.writeAsBytes(bytes, flush: true);
    if (mine != _gen) return false; // paused / stopped / replaced while the file was written
    await _positionSub?.cancel();
    final total = await _player.setFilePath(file.path);
    if (mine != _gen) return false;
    await _player.setSpeed(speed);
    if (mine != _gen) return false;
    _ready = true;
    _positionSub = _player.positionStream.listen((pos) {
      final t = total ?? _player.duration;
      if (t != null && t.inMilliseconds > 0) {
        _progress.add((pos.inMilliseconds / t.inMilliseconds).clamp(0.0, 1.0));
      }
    });
    return _playToEnd();
  }

  Future<bool> _playToEnd() async {
    await _player.play(); // completes at the end of the file (or on pause / stop)
    final done = _player.processingState == ProcessingState.completed;
    if (done) _progress.add(1);
    return done;
  }

  @override
  Future<void> pause() async {
    _gen++;
    await _player.pause();
  }

  @override
  Future<bool> resume() {
    final bytes = _lastBytes;
    if (!_ready && bytes != null) return play(bytes, name: _lastName, speed: _lastSpeed); // paused before the sound was loaded
    return _playToEnd();
  }

  @override
  Future<void> stop() async {
    _gen++;
    _ready = false;
    await _player.stop();
    _progress.add(0);
  }

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);
}
