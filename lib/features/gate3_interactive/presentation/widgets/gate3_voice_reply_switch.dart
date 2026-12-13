import 'package:flutter/material.dart';

import '../../../../core/copy/sedi_copy.dart';
import '../../../../core/locale/sedi_locale_controller.dart';
import '../../../../core/theme/sedi_glass.dart';
import '../../../../core/voice/voice_player_controller.dart';
import '../../../../core/voice/voice_reply_setting.dart';
import 'gate3_composer_action_button.dart';

/// R-184 am.3 / am.8 (canvas «Sedi replies with voice»): the speaker. Javad moved it OUT of the chat box (that is the user's place) to the page's
/// top-right corner, on the row of the collapse pill. Crossed speaker = Sedi answers in text only (default);
/// a tap opens ONE short sheet with the switch. Sending voice is always possible - this only decides whether Sedi's next replies are spoken.
/// Hidden while the server's reader is still off.
class Gate3VoiceReplySwitch extends StatelessWidget {
  const Gate3VoiceReplySwitch({super.key, VoiceReplySetting? setting, this.size = 32}) : _setting = setting;

  final VoiceReplySetting? _setting;

  final double size;

  @override
  Widget build(BuildContext context) {
    final setting = _setting ?? VoiceReplySetting.instance;
    return ListenableBuilder(
      listenable: setting,
      builder: (context, _) {
        if (!setting.speakAvailable) return const SizedBox.shrink();
        final lang = SediLocaleController.instance.languageCode;
        final on = setting.enabled;
        return Semantics(
          button: true,
          toggled: on,
          label: SediCopy.t(on ? 'voice.setting.on' : 'voice.setting.off', lang),
          child: Gate3ComposerActionButton(
            icon: on ? Icons.volume_up_rounded : Icons.volume_off_rounded,
            size: size,
            iconSize: 19,
            iconColor: on ? SediGlass.ink : const Color(0xFF7B8650),
            sphere: on,
            onTap: () => show(context, setting),
          ),
        );
      },
    );
  }

  static Future<void> show(BuildContext context, VoiceReplySetting setting) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _VoiceReplySheet(setting: setting),
    );
  }
}

class _VoiceReplySheet extends StatelessWidget {
  const _VoiceReplySheet({required this.setting});

  final VoiceReplySetting setting;

  @override
  Widget build(BuildContext context) {
    final lang = SediLocaleController.instance.languageCode;
    final rtl = SediLocaleController.instance.isRtl;
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: SafeArea(
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFFBFCF8),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFD3D9B4), width: 1.5),
          ),
          child: ListenableBuilder(
            listenable: setting,
            builder: (context, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(SediCopy.t('voice.setting.title', lang), style: const TextStyle(color: Color(0xFF243008), fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFD3D9B4), width: 1.5)),
                  child: Row(children: [
                    Expanded(
                      child: Text(SediCopy.t('voice.setting.body', lang), style: const TextStyle(color: Color(0xFF33410F), fontSize: 13, height: 1.6, fontWeight: FontWeight.w600)),
                    ),
                    const SizedBox(width: 12),
                    Switch(
                      value: setting.enabled,
                      activeColor: const Color(0xFF6F7F3A),
                      onChanged: (value) {
                        setting.set(value);
                        if (!value) VoicePlayerController.instance.stop();
                      },
                    ),
                  ]),
                ),
                const SizedBox(height: 10),
                Text(SediCopy.t('voice.setting.note', lang), style: const TextStyle(color: Color(0xFF5E6B2C), fontSize: 12, height: 1.6)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
