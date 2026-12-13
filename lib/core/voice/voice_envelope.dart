import 'dart:math' as math;
import 'dart:typed_data';

/// R-184 am.5: the loudness of Sedi's spoken reply over time, read from the PCM of a WAV file (pure Dart, no plugin, no microphone). The
/// resonance strip at the bottom of the chat follows [levelAt] while the voice plays.
class VoiceEnvelope {
  const VoiceEnvelope._(this.stepMs, this.levels, this.durationMs);

  /// One level per [stepMs] milliseconds, each 0..1 (RMS, shaped so quiet speech still moves the bars).
  final int stepMs;
  final List<double> levels;
  final int durationMs;

  static const int defaultStepMs = 33;

  /// Null when [bytes] is not a readable 16-bit PCM WAV (the app then keeps the ordinary speaking motion).
  static VoiceEnvelope? fromWav(Uint8List bytes, {int stepMs = defaultStepMs}) {
    try {
      if (bytes.length < 44 || _tag(bytes, 0) != 'RIFF' || _tag(bytes, 8) != 'WAVE') return null;
      final data = ByteData.sublistView(bytes);
      var pos = 12;
      int channels = 1;
      int rate = 24000;
      int bits = 16;
      int format = 1;
      int? dataStart;
      int dataLen = 0;
      while (pos + 8 <= bytes.length) {
        final id = _tag(bytes, pos);
        var size = data.getUint32(pos + 4, Endian.little);
        final body = pos + 8;
        if (id == 'fmt ' && body + 16 <= bytes.length) {
          format = data.getUint16(body, Endian.little);
          channels = data.getUint16(body + 2, Endian.little);
          rate = data.getUint32(body + 4, Endian.little);
          bits = data.getUint16(body + 14, Endian.little);
        } else if (id == 'data') {
          // A streaming WAV may declare 0 or 0xFFFFFFFF: then the data runs to the end of the file.
          if (size == 0 || size == 0xFFFFFFFF || body + size > bytes.length) size = bytes.length - body;
          dataStart = body;
          dataLen = size;
          break;
        }
        pos = body + size + (size & 1);
      }
      if (dataStart == null || format != 1 || bits != 16 || channels < 1 || rate <= 0 || dataLen <= 0) return null;
      final frameBytes = 2 * channels;
      final totalFrames = dataLen ~/ frameBytes;
      final framesPerStep = math.max(1, (rate * stepMs) ~/ 1000);
      final levels = <double>[];
      for (var f = 0; f < totalFrames; f += framesPerStep) {
        final end = math.min(totalFrames, f + framesPerStep);
        var sum = 0.0;
        for (var i = f; i < end; i++) {
          final s = data.getInt16(dataStart + i * frameBytes, Endian.little) / 32768.0; // the first channel is enough for a level
          sum += s * s;
        }
        levels.add(math.sqrt(sum / (end - f)));
      }
      if (levels.isEmpty) return null;
      // Normalise to the loud part of THIS clip (the 95th percentile) so every voice and volume fills the strip the same way.
      final sorted = [...levels]..sort();
      final ref = math.max(0.02, sorted[(sorted.length * 0.95).floor().clamp(0, sorted.length - 1)]);
      final shaped = [for (final l in levels) math.pow((l / ref).clamp(0.0, 1.0), 0.7).toDouble()];
      return VoiceEnvelope._(stepMs, shaped, (totalFrames * 1000) ~/ rate);
    } catch (_) {
      return null;
    }
  }

  /// R-184 am.8: [bytes] (16-bit PCM WAV) with [ms] of silence in front, so the phone's audio output is awake before the first word and no
  /// word of the beginning is swallowed. Anything that is not a readable PCM16 WAV is returned unchanged.
  static Uint8List withLeadingSilence(Uint8List bytes, {int ms = 300}) {
    try {
      if (bytes.length < 44 || _tag(bytes, 0) != 'RIFF' || _tag(bytes, 8) != 'WAVE') return bytes;
      final data = ByteData.sublistView(bytes);
      var pos = 12;
      int channels = 1;
      int rate = 24000;
      int bits = 16;
      int format = 1;
      int? dataStart;
      int dataLen = 0;
      while (pos + 8 <= bytes.length) {
        final id = _tag(bytes, pos);
        var size = data.getUint32(pos + 4, Endian.little);
        final body = pos + 8;
        if (id == 'fmt ' && body + 16 <= bytes.length) {
          format = data.getUint16(body, Endian.little);
          channels = data.getUint16(body + 2, Endian.little);
          rate = data.getUint32(body + 4, Endian.little);
          bits = data.getUint16(body + 14, Endian.little);
        } else if (id == 'data') {
          if (size == 0 || size == 0xFFFFFFFF || body + size > bytes.length) size = bytes.length - body;
          dataStart = body;
          dataLen = size;
          break;
        }
        pos = body + size + (size & 1);
      }
      if (dataStart == null || format != 1 || bits != 16 || channels < 1 || rate <= 0 || ms <= 0) return bytes;
      final frameBytes = 2 * channels;
      final padBytes = ((rate * ms) ~/ 1000) * frameBytes;
      final head = dataStart - 8; // up to (not including) the 'data' tag
      final out = Uint8List(head + 8 + padBytes + dataLen);
      out.setRange(0, head, bytes);
      final w = ByteData.sublistView(out);
      for (var i = 0; i < 4; i++) {
        out[head + i] = 'data'.codeUnitAt(i);
      }
      w.setUint32(head + 4, padBytes + dataLen, Endian.little);
      out.setRange(head + 8 + padBytes, out.length, bytes, dataStart); // the padding stays zero = silence
      w.setUint32(4, out.length - 8, Endian.little);
      return out;
    } catch (_) {
      return bytes;
    }
  }

  /// [count] bars of the whole clip (0..1), for the waveform inside a voice bubble: each bar is the loudest part of its slice, so the picture
  /// is the real shape of the speech (words, pauses) at any width.
  List<double> downsample(int count) {
    if (count <= 0 || levels.isEmpty) return const <double>[];
    final out = List<double>.filled(count, 0);
    for (var b = 0; b < count; b++) {
      final from = (b * levels.length) ~/ count;
      final to = math.max(from + 1, ((b + 1) * levels.length) ~/ count);
      var peak = 0.0;
      var sum = 0.0;
      var n = 0;
      for (var i = from; i < to && i < levels.length; i++) {
        peak = math.max(peak, levels[i]);
        sum += levels[i];
        n++;
      }
      out[b] = n == 0 ? 0 : 0.5 * peak + 0.5 * (sum / n);
    }
    return out;
  }

  /// The level at [position] (0..1); 0 past the end.
  double levelAt(Duration position) {
    if (levels.isEmpty) return 0;
    final i = position.inMilliseconds ~/ stepMs;
    if (i < 0 || i >= levels.length) return 0;
    // A light smoothing with the next step keeps the bars from stepping.
    final next = i + 1 < levels.length ? levels[i + 1] : levels[i];
    final frac = (position.inMilliseconds % stepMs) / stepMs;
    return levels[i] * (1 - frac) + next * frac;
  }

  static String _tag(Uint8List b, int at) => String.fromCharCodes(b.sublist(at, at + 4));
}
