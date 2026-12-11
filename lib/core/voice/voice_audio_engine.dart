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

  @override
  Stream<double> get progress => _progress.stream;

  @override
  Future<bool> play(Uint8List bytes, {required String name, required double speed}) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/sedi_voice_$name.mp3');
    await file.writeAsBytes(bytes, flush: true);
    await _positionSub?.cancel();
    final total = await _player.setFilePath(file.path);
    await _player.setSpeed(speed);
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
  Future<void> pause() => _player.pause();

  @override
  Future<bool> resume() => _playToEnd();

  @override
  Future<void> stop() async {
    await _player.stop();
    _progress.add(0);
  }

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);
}
