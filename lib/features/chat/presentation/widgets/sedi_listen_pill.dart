import 'package:flutter/material.dart';

import '../../../../core/copy/sedi_copy.dart';
import '../../../../core/locale/sedi_locale_controller.dart';
import '../../../../core/theme/sedi_glass.dart';
import '../../../../core/voice/voice_player_controller.dart';
import '../../../../core/voice/voice_reply_setting.dart';

/// R-184 am.2 / am.3 (canvas «Voice player in chat»): the quiet «Listen» pill under a Sedi reply. A tap prepares and plays her spoken reply
/// (1.1x), the same place then shows pause + progress + the speed chip. Nothing plays by itself unless the «Sedi replies with voice» switch is on.
/// Hidden while the server's reader is still off.
class SediListenPill extends StatelessWidget {
  const SediListenPill({super.key, required this.turnId, VoicePlayerController? player, VoiceReplySetting? setting})
      : _player = player,
        _setting = setting;

  final int turnId;
  final VoicePlayerController? _player;
  final VoiceReplySetting? _setting;

  static const Color _ink = SediGlass.ink;
  static const Color _line = Color(0xFF9FB45A);
  static const Color _track = Color(0xFFE6EFBC);
  static const Color _bar = Color(0xFF6F7F3A);

  @override
  Widget build(BuildContext context) {
    final player = _player ?? VoicePlayerController.instance;
    final setting = _setting ?? VoiceReplySetting.instance;
    final lang = SediLocaleController.instance.languageCode;
    final key = VoicePlayerController.turnKey(turnId);
    return ListenableBuilder(
      listenable: Listenable.merge([player, setting]),
      builder: (context, _) {
        if (!setting.speakAvailable) return const SizedBox.shrink();
        final state = player.stateOf(key);
        return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: switch (state) {
              VoicePlayState.idle => _pill(
                  label: SediCopy.t('voice.listen', lang),
                  icon: Icons.volume_up_rounded,
                  onTap: () => player.toggleTurn(turnId),
                ),
              VoicePlayState.loading => _loading(SediCopy.t('voice.preparing', lang)),
              VoicePlayState.failed => _failed(SediCopy.t('voice.failed', lang), () => player.toggleTurn(turnId)),
              VoicePlayState.playing || VoicePlayState.paused => _playing(
                  player: player,
                  playing: state == VoicePlayState.playing,
                  pauseLabel: SediCopy.t('voice.pause', lang),
                  playLabel: SediCopy.t('voice.listen', lang),
                ),
            },
          ),
        );
      },
    );
  }

  Widget _pill({required String label, required IconData icon, required VoidCallback onTap}) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 16, 0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: _line, width: 1.5),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF6FAE3), Color(0xFFE6EFBC)]),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 20, color: _ink),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(color: _ink, fontSize: 13, fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    );
  }

  Widget _loading(String label) {
    return Semantics(
      label: label,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(strokeWidth: 3, color: _bar, backgroundColor: _track),
        ),
        const SizedBox(width: 10),
        Text(label, style: const TextStyle(color: Color(0xFF4B5A1C), fontSize: 13, fontWeight: FontWeight.w700)),
      ]),
    );
  }

  Widget _failed(String text, VoidCallback retry) {
    return GestureDetector(
      onTap: retry,
      behavior: HitTestBehavior.opaque,
      child: Text(text, style: const TextStyle(color: Color(0xFF4B5A1C), fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }

  Widget _playing({required VoicePlayerController player, required bool playing, required String pauseLabel, required String playLabel}) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        width: 260,
        padding: const EdgeInsets.fromLTRB(5, 5, 12, 5),
        decoration: BoxDecoration(
          color: const Color(0xFFF7FAE8),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: const Color(0xFFD3D9B4), width: 1.5),
        ),
        child: Row(children: [
          Semantics(
            button: true,
            label: playing ? pauseLabel : playLabel,
            child: GestureDetector(
              onTap: () => player.toggleTurn(turnId),
              child: Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFDCE9A0), Color(0xFFB9CF6A)])),
                child: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: _ink, size: 24),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(value: player.progress.clamp(0.0, 1.0), minHeight: 6, color: _bar, backgroundColor: _track),
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: player.cycleSpeed,
            child: Container(
              height: 30,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999), border: Border.all(color: _line, width: 1.5)),
              child: Text('${player.speed}×'.replaceAll('.0×', '×'), style: const TextStyle(color: _ink, fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          ),
        ]),
      ),
    );
  }
}
