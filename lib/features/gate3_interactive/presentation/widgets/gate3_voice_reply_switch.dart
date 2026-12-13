import 'package:flutter/material.dart';

import '../../../../core/copy/sedi_copy.dart';
import '../../../../core/locale/sedi_locale_controller.dart';
import '../../../../core/theme/sedi_glass.dart';
import '../../../../core/voice/voice_player_controller.dart';
import '../../../../core/voice/voice_reply_setting.dart';

/// Sedi's controls open downwards like the attachment stack. The only item
/// today changes spoken replies, independently of the user's microphone.
class Gate3VoiceReplySwitch extends StatelessWidget {
  const Gate3VoiceReplySwitch({super.key, VoiceReplySetting? setting}) : _setting = setting;

  final VoiceReplySetting? _setting;

  @override
  Widget build(BuildContext context) {
    final setting = _setting ?? VoiceReplySetting.instance;
    return ListenableBuilder(
      listenable: setting,
      builder: (context, _) {
        if (!setting.speakAvailable) return const SizedBox.shrink();
        final lang = SediLocaleController.instance.languageCode;
        return MenuAnchor(
          consumeOutsideTap: true,
          alignmentOffset: const Offset(0, 4),
          style: const MenuStyle(
            padding: WidgetStatePropertyAll(EdgeInsets.zero),
            backgroundColor: WidgetStatePropertyAll(Colors.transparent),
            surfaceTintColor: WidgetStatePropertyAll(Colors.transparent),
            elevation: WidgetStatePropertyAll(0),
            alignment: AlignmentDirectional.bottomStart,
          ),
          menuChildren: [
            SediGlass.blur(
              radius: BorderRadius.circular(24),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xDBF7FAEA),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0x8097A95A)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListenableBuilder(
                      listenable: setting,
                      builder: (context, _) {
                        final on = setting.enabled;
                        return Semantics(
                          toggled: on,
                          child: IconButton(
                            tooltip: SediCopy.t(on ? 'voice.setting.on' : 'voice.setting.off', lang),
                            icon: Icon(on ? Icons.volume_up_rounded : Icons.volume_off_rounded),
                            color: on ? SediGlass.ink : const Color(0xFF68734C),
                            onPressed: () {
                              setting.set(!on);
                              if (on) VoicePlayerController.instance.stop();
                            },
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
          builder: (context, menu, _) => IconButton(
            tooltip: SediCopy.t('chat.sedi.settings', lang),
            onPressed: () => menu.isOpen ? menu.close() : menu.open(),
            padding: const EdgeInsets.all(6),
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            icon: Container(
              width: 36,
              height: 36,
              decoration: SediGlass.lightRing().copyWith(
                color: const Color(0xEDF7FAEA),
                border: Border.all(color: const Color(0x9997A95A)),
              ),
              child: const Icon(Icons.tune_rounded, size: 21, color: SediGlass.ink),
            ),
          ),
        );
      },
    );
  }
}
