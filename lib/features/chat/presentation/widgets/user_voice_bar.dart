import 'package:flutter/material.dart';

import '../../../../core/copy/sedi_copy.dart';
import '../../../../core/locale/sedi_locale_controller.dart';
import '../../../../core/memory/memory_attachments_service.dart';
import '../../../../core/theme/sedi_glass.dart';
import '../../../../core/voice/voice_player_controller.dart';

/// R-185 V1d (canvas «Voice player in chat», state 1): the small player under the user's own voice message. It appears ONLY while the sound is
/// still kept (the words are always in the bubble); once the audio is gone nothing is shown. Plays at the same speed as Sedi's voice.
class UserVoiceBar extends StatefulWidget {
  const UserVoiceBar({super.key, required this.attachmentId, VoicePlayerController? player, Future<bool> Function(int id)? audioKept})
      : _player = player,
        _audioKept = audioKept;

  final int attachmentId;
  final VoicePlayerController? _player;
  final Future<bool> Function(int id)? _audioKept;

  static final Map<int, bool> _keptCache = <int, bool>{};

  static Future<bool> _defaultKept(int id) async {
    final cached = _keptCache[id];
    if (cached != null) return cached;
    try {
      final res = await MemoryAttachmentsService().get(id);
      final kept = res.ok && res.data?.audioAvailable == true;
      if (res.ok) _keptCache[id] = kept; // a failed read is not remembered
      return kept;
    } catch (_) {
      return false;
    }
  }

  @override
  State<UserVoiceBar> createState() => _UserVoiceBarState();
}

class _UserVoiceBarState extends State<UserVoiceBar> {
  bool _kept = false;

  @override
  void initState() {
    super.initState();
    (widget._audioKept ?? UserVoiceBar._defaultKept)(widget.attachmentId).then((kept) {
      if (mounted && kept) setState(() => _kept = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_kept) return const SizedBox.shrink();
    final player = widget._player ?? VoicePlayerController.instance;
    final lang = SediLocaleController.instance.languageCode;
    final key = VoicePlayerController.attachmentKey(widget.attachmentId);
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) {
        final state = player.stateOf(key);
        final playing = state == VoicePlayState.playing;
        final loading = state == VoicePlayState.loading;
        return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Container(
              padding: const EdgeInsets.fromLTRB(5, 5, 12, 5),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0xFFD3D9B4), width: 1.5),
              ),
              child: Row(children: [
                Semantics(
                  button: true,
                  label: SediCopy.t(playing ? 'voice.pause' : 'voice.listen', lang),
                  child: GestureDetector(
                    onTap: loading ? null : () => player.toggleAttachment(widget.attachmentId),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFDCE9A0), Color(0xFFB9CF6A)])),
                      child: loading
                          ? const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 3, color: SediGlass.ink))
                          : Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: SediGlass.ink, size: 24),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: state == VoicePlayState.idle || state == VoicePlayState.failed ? 0 : player.progress.clamp(0.0, 1.0),
                      minHeight: 6,
                      color: const Color(0xFF6F7F3A),
                      backgroundColor: const Color(0xFFE6EFBC),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        );
      },
    );
  }
}
