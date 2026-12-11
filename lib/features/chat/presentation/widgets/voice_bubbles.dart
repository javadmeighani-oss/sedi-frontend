import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/copy/sedi_copy.dart';
import '../../../../core/locale/sedi_locale_controller.dart';
import '../../../../core/theme/sedi_glass.dart';
import '../../../../core/voice/voice_player_controller.dart';
import 'user_voice_bar.dart';

const Color _ink = SediGlass.ink;
const Color _barOn = Color(0xFF6F7F3A);
const Color _barOff = Color(0xFFD3D9B4);

/// R-184 am.6 (canvas «Voice bubbles»): a quiet waveform that fills with the playing progress. The shape is drawn from the key (the same message
/// always looks the same); it is decoration, the real loudness drives the resonance strip at the bottom of the chat.
class VoiceWaveform extends StatelessWidget {
  const VoiceWaveform({super.key, required this.seed, required this.progress, this.onColor = _barOn, this.offColor = _barOff});

  final String seed;
  final double progress;
  final Color onColor;
  final Color offColor;

  static const int bars = 30;

  static List<double> heights(String seed) {
    var h = 17;
    for (final c in seed.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    final rnd = math.Random(h);
    return [for (var i = 0; i < bars; i++) 8 + rnd.nextInt(22).toDouble()];
  }

  @override
  Widget build(BuildContext context) {
    final hs = heights(seed);
    final filled = (bars * progress.clamp(0.0, 1.0)).round();
    return SizedBox(
      height: 34,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (var i = 0; i < bars; i++)
            Container(width: 3, height: hs[i], decoration: BoxDecoration(color: i < filled ? onColor : offColor, borderRadius: BorderRadius.circular(2))),
        ],
      ),
    );
  }
}

Widget _roundButton({required IconData icon, required VoidCallback? onTap, required String label, bool loading = false, Color? fill}) {
  return Semantics(
    button: true,
    label: label,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: fill,
          gradient: fill == null ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFDCE9A0), Color(0xFFB9CF6A)]) : null,
        ),
        child: loading
            ? const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 3, color: _ink))
            : Icon(icon, color: _ink, size: 24),
      ),
    ),
  );
}

Widget _textChip({required String label, required bool open, required VoidCallback onTap, Color? fill}) {
  return Semantics(
    button: true,
    label: label,
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        constraints: const BoxConstraints(minHeight: 36),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fill ?? const Color(0xFFF7FAE8),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: const Color(0xFF9FB45A), width: 1.5),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(label, style: const TextStyle(color: _ink, fontSize: 12, fontWeight: FontWeight.w700)),
          const SizedBox(width: 4),
          Icon(open ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, size: 18, color: _ink),
        ]),
      ),
    ),
  );
}

Widget _speedChip(VoicePlayerController player) {
  return GestureDetector(
    onTap: player.cycleSpeed,
    child: Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999), border: Border.all(color: const Color(0xFF9FB45A), width: 1.5)),
      child: Text('${player.speed}×'.replaceAll('.0×', '×'), style: const TextStyle(color: _ink, fontSize: 11, fontWeight: FontWeight.w700)),
    ),
  );
}

const TextStyle _wordsStyle = TextStyle(color: Color(0xFF1B2208), fontSize: 15, height: 1.8, fontWeight: FontWeight.w600);

/// Sedi's reply as a VOICE bubble: player + waveform + «text» chip. The words stay closed until the user opens them; when her voice cannot be
/// prepared the words open by themselves with one polite line.
class SediVoiceBody extends StatefulWidget {
  const SediVoiceBody({super.key, required this.turnId, required this.message, required this.textDirection, VoicePlayerController? player})
      : _player = player;

  final int turnId;
  final String message;
  final TextDirection textDirection;
  final VoicePlayerController? _player;

  @override
  State<SediVoiceBody> createState() => _SediVoiceBodyState();
}

class _SediVoiceBodyState extends State<SediVoiceBody> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final player = widget._player ?? VoicePlayerController.instance;
    final lang = SediLocaleController.instance.languageCode;
    final key = VoicePlayerController.turnKey(widget.turnId);
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) {
        final state = player.stateOf(key);
        final failed = state == VoicePlayState.failed;
        final playing = state == VoicePlayState.playing;
        final loading = state == VoicePlayState.loading;
        final showText = _open || failed;
        final progress = state == VoicePlayState.playing || state == VoicePlayState.paused ? player.progress : 0.0;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(children: [
                _roundButton(
                  icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  label: SediCopy.t(playing ? 'voice.pause' : 'voice.listen', lang),
                  loading: loading,
                  onTap: loading ? null : () => player.toggleTurn(widget.turnId),
                ),
                const SizedBox(width: 10),
                Expanded(child: VoiceWaveform(seed: key, progress: progress)),
                const SizedBox(width: 8),
                _speedChip(player),
              ]),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: failed
                  ? Text(SediCopy.t('voice.failed', lang), style: const TextStyle(color: Color(0xFF4B5A1C), fontSize: 12, fontWeight: FontWeight.w700))
                  : _textChip(label: SediCopy.t(_open ? 'voice.text.hide' : 'voice.text', lang), open: _open, onTap: () => setState(() => _open = !_open)),
            ),
            if (showText) ...[
              const SizedBox(height: 8),
              Container(height: 1, color: const Color(0xFFE1E7C4)),
              const SizedBox(height: 8),
              Text(widget.message, textDirection: widget.textDirection, textAlign: TextAlign.justify, style: _wordsStyle),
            ],
          ],
        );
      },
    );
  }
}

/// The user's voice message in the chat: player + waveform + length, its words one tap away. While the words are being read it says so; if
/// they could not be read it offers one retry. Plays the recording from the phone, or the kept sound from the server (history).
class UserVoiceBody extends StatefulWidget {
  const UserVoiceBody({
    super.key,
    required this.localId,
    required this.text,
    required this.textDirection,
    this.localPath,
    this.attachmentId,
    this.label,
    this.transcribing = false,
    this.failed = false,
    this.onRetry,
    this.textStyle,
    VoicePlayerController? player,
  }) : _player = player;

  final String localId;
  final String text;
  final TextDirection textDirection;
  final String? localPath;
  final int? attachmentId;
  final String? label;
  final bool transcribing;
  final bool failed;
  final VoidCallback? onRetry;
  final TextStyle? textStyle;
  final VoicePlayerController? _player;

  @override
  State<UserVoiceBody> createState() => _UserVoiceBodyState();
}

class _UserVoiceBodyState extends State<UserVoiceBody> {
  bool _open = false;
  bool _kept = false; // history only: the server still keeps the sound

  bool get _hasLocal => widget.localPath != null;

  @override
  void initState() {
    super.initState();
    final id = widget.attachmentId;
    if (!_hasLocal && id != null) {
      UserVoiceBar.defaultKept(id).then((kept) {
        if (mounted && kept) setState(() => _kept = true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = SediLocaleController.instance.languageCode;
    final playable = _hasLocal || _kept;
    if (!playable && !widget.transcribing && !widget.failed) {
      // Only the words are left (the sound is gone): an ordinary text bubble.
      return Text(widget.text, textDirection: widget.textDirection, textAlign: TextAlign.justify, style: widget.textStyle ?? _wordsStyle);
    }
    final player = widget._player ?? VoicePlayerController.instance;
    final key = _hasLocal ? VoicePlayerController.fileKey(widget.localId) : VoicePlayerController.attachmentKey(widget.attachmentId ?? 0);
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) {
        final state = player.stateOf(key);
        final playing = state == VoicePlayState.playing;
        final loading = state == VoicePlayState.loading;
        final progress = state == VoicePlayState.playing || state == VoicePlayState.paused ? player.progress : 0.0;
        final canOpen = widget.text.trim().isNotEmpty;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(children: [
                _roundButton(
                  icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  label: SediCopy.t(playing ? 'voice.pause' : 'voice.listen', lang),
                  loading: loading,
                  fill: Colors.white,
                  onTap: loading || !playable
                      ? null
                      : () => _hasLocal ? player.toggleFile(widget.localId, widget.localPath!) : player.toggleAttachment(widget.attachmentId!),
                ),
                const SizedBox(width: 10),
                Expanded(child: VoiceWaveform(seed: key, progress: progress, onColor: _ink, offColor: const Color(0x8C33410F))),
                const SizedBox(width: 8),
                if (widget.label != null) Text(widget.label!, style: const TextStyle(color: _ink, fontSize: 12, fontWeight: FontWeight.w700)),
              ]),
            ),
            const SizedBox(height: 8),
            if (widget.transcribing)
              Row(mainAxisSize: MainAxisSize.min, children: [
                const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 3, color: _ink)),
                const SizedBox(width: 8),
                Flexible(child: Text(SediCopy.t('voice.converting', lang), style: const TextStyle(color: _ink, fontSize: 12, fontWeight: FontWeight.w700))),
              ])
            else if (widget.failed) ...[
              Text(SediCopy.t('voice.words.failed', lang), style: const TextStyle(color: _ink, fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: _textChip(label: SediCopy.t('voice.retry', lang), open: false, onTap: widget.onRetry ?? () {}, fill: const Color(0xB3FFFFFF)),
              ),
            ] else if (canOpen) ...[
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: _textChip(label: SediCopy.t(_open ? 'voice.text.hide' : 'voice.text', lang), open: _open, onTap: () => setState(() => _open = !_open), fill: const Color(0x8CFFFFFF)),
              ),
              if (_open) ...[
                const SizedBox(height: 8),
                Container(height: 1, color: const Color(0x4033410F)),
                const SizedBox(height: 8),
                Text(widget.text, textDirection: widget.textDirection, textAlign: TextAlign.justify, style: widget.textStyle ?? _wordsStyle),
              ],
            ],
          ],
        );
      },
    );
  }
}
