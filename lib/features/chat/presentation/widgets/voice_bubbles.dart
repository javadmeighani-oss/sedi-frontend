import 'package:flutter/material.dart';

import '../../../../core/copy/sedi_copy.dart';
import '../../../../core/locale/sedi_locale_controller.dart';
import '../../../../core/theme/sedi_glass.dart';
import '../../../../core/voice/voice_player_controller.dart';
import 'user_voice_bar.dart';

const Color _ink = SediGlass.ink;

/// Only the dock visualizes sound. Both bubbles use the player's elapsed fraction.
/// A fixed preferred size also works inside the chat's IntrinsicWidth.
class VoiceProgressLine extends StatelessWidget {
  const VoiceProgressLine({super.key, required this.progress});

  final double progress;
  static const blue = Color(0xFF1976D2);

  @override
  Widget build(BuildContext context) {
    final fraction = progress.clamp(0.0, 1.0).toDouble();
    const radius = BorderRadius.all(Radius.circular(3));
    return Semantics(
      value: '${(fraction * 100).round()}%',
      child: Container(
        width: 140,
        height: 5,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: radius,
          // Keep the white track legible on Sedi's glass panel.
          boxShadow: [
            BoxShadow(color: Color(0x40536170), spreadRadius: 0.8, blurRadius: 1.5),
          ],
        ),
        child: FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: fraction,
          child: const DecoratedBox(
            decoration: BoxDecoration(color: blue, borderRadius: radius),
          ),
        ),
      ),
    );
  }
}

String _clock(Duration d) {
  final total = (d.inMilliseconds / 1000).ceil();
  return '${(total ~/ 60).toString().padLeft(2, '0')}:${(total % 60).toString().padLeft(2, '0')}';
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
      // R-184 am.7: the chip is only as wide as its words (a Container with `alignment` would fill the whole bubble).
      child: Container(
        height: 30,
        padding: const EdgeInsetsDirectional.only(start: 14, end: 8),
        decoration: BoxDecoration(
          color: fill ?? const Color(0xFFF7FAE8),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: const Color(0xFF9FB45A), width: 1.2),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: [
          Text(label, style: const TextStyle(color: _ink, fontSize: 12, fontWeight: FontWeight.w700, height: 1.1)),
          const SizedBox(width: 2),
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
                Expanded(child: VoiceProgressLine(progress: progress)),
                const SizedBox(width: 8),
                if (player.durationOf(key) != null) ...[
                  Text(_clock(player.durationOf(key)!), style: const TextStyle(color: _ink, fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(width: 8),
                ],
                _speedChip(player),
              ]),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.center, // R-184 am.8: the text chip sits in the middle of the bubble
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
                Expanded(child: VoiceProgressLine(progress: progress)),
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
                alignment: Alignment.center, // R-184 am.8: the text chip sits in the middle of the bubble
                child: _textChip(label: SediCopy.t('voice.retry', lang), open: false, onTap: widget.onRetry ?? () {}, fill: const Color(0xB3FFFFFF)),
              ),
            ] else if (canOpen) ...[
              Align(
                alignment: Alignment.center, // R-184 am.8: the text chip sits in the middle of the bubble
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
