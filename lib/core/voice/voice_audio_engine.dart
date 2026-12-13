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

  /// Plays a file that is already on the phone (the user's own recording), like [play].
  Future<bool> playFile(String path, {required String name, required double speed});

  /// 0..1 while something is loaded.
  Stream<double> get progress;

  /// The playback position (R-184 am.5: the resonance strip reads the loudness at this moment).
  Stream<Duration> get position;
}

/// just_audio engine: the bytes are written to a temp file (the endpoint needs the login header, so a URL source cannot be used).
class JustAudioEngine implements VoiceAudioEngine {
  final AudioPlayer _player = AudioPlayer();
  final StreamController<double> _progress = StreamController<double>.broadcast();
  final StreamController<Duration> _position = StreamController<Duration>.broadcast();
  StreamSubscription<Duration>? _positionSub;
  int _gen = 0; // every play / pause / stop bumps it: a loading that is no longer wanted never starts (Codex P2)
  bool _ready = false;
  Uint8List? _lastBytes;
  String? _lastPath;
  String _lastName = '';
  double _lastSpeed = 1.0;

  @override
  Stream<double> get progress => _progress.stream;

  @override
  Stream<Duration> get position => _position.stream;

  /// The file extension of [bytes] by their first bytes (the player sniffs the container, a matching name only helps it).
  static String extensionFor(Uint8List bytes) {
    if (bytes.length >= 12 && bytes[0] == 0x52 && bytes[1] == 0x49 && bytes[2] == 0x46 && bytes[3] == 0x46) return 'wav'; // RIFF
    return 'mp3';
  }

  @override
  Future<bool> play(Uint8List bytes, {required String name, required double speed}) async {
    final mine = ++_gen;
    _ready = false;
    _lastBytes = bytes;
    _lastName = name;
    _lastSpeed = speed;
    _lastPath = null;
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/sedi_voice_$name.${extensionFor(bytes)}');
    await file.writeAsBytes(bytes, flush: true);
    if (mine != _gen) return false; // paused / stopped / replaced while the file was written
    return _load(file.path, mine, speed);
  }

  @override
  Future<bool> playFile(String path, {required String name, required double speed}) async {
    final mine = ++_gen;
    _ready = false;
    _lastBytes = null;
    _lastName = name;
    _lastSpeed = speed;
    _lastPath = path;
    return _load(path, mine, speed);
  }

  Future<bool> _load(String path, int mine, double speed) async {
    await _positionSub?.cancel();
    // R-184 am.8: after a sound has played to its end just_audio still says `playing`, and then play() returns at once without waiting, so a
    // replay looked stuck (several taps needed). Pause first: the player is really not playing when the next sound is loaded.
    await _player.pause();
    if (mine != _gen) return false;
    final total = await _player.setFilePath(path);
    if (mine != _gen) return false;
    await _player.setSpeed(speed);
    if (mine != _gen) return false;
    _ready = true;
    // 16-40 ms steps (the default is 200 ms): the resonance strip follows the voice smoothly (R-184 am.7).
    _positionSub = _player.createPositionStream(minPeriod: const Duration(milliseconds: 16), maxPeriod: const Duration(milliseconds: 40)).listen((pos) {
      _position.add(pos);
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
    final path = _lastPath;
    if (!_ready && bytes != null) return play(bytes, name: _lastName, speed: _lastSpeed); // paused before the sound was loaded
    if (!_ready && path != null) return playFile(path, name: _lastName, speed: _lastSpeed);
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
