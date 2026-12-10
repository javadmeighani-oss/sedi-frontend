import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

/// R-174 (Javad, phone test): while a photo / file / voice note is uploaded and read, the wait is shown as an ANIMATED CIRCLE
/// (a turning ring on a soft white disc), never as a text box. The words stay for screen readers only ([semanticsLabel]).
///
/// It lives in the root overlay, ignores touches (the chat stays usable) and is removed with [hide] - always call it in a `finally`.
class Gate3WaitRing {
  Gate3WaitRing._(this._entry);

  final OverlayEntry _entry;
  bool _gone = false;

  /// Shows the ring; returns null when there is no overlay (nothing breaks, the flow just runs without it).
  static Gate3WaitRing? show(BuildContext context, {String? semanticsLabel}) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return null;
    final entry = OverlayEntry(builder: (_) => Gate3WaitRingView(semanticsLabel: semanticsLabel));
    overlay.insert(entry);
    return Gate3WaitRing._(entry);
  }

  void hide() {
    if (_gone) return;
    _gone = true;
    _entry.remove();
  }
}

class Gate3WaitRingView extends StatelessWidget {
  const Gate3WaitRingView({super.key, this.semanticsLabel});

  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Align(
        alignment: const Alignment(0, 0.62),
        child: Semantics(
          liveRegion: true,
          label: semanticsLabel,
          child: Container(
            key: const Key('gate3WaitRing'),
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withOpacity(0.94),
              border: Border.all(color: AppTheme.pistachioGreen.withOpacity(0.35), width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.12),
                  blurRadius: 16,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: const SizedBox(
              width: 36,
              height: 36,
              child: CircularProgressIndicator(
                strokeWidth: 4.2,
                strokeCap: StrokeCap.round,
                valueColor: AlwaysStoppedAnimation<Color>(AppTheme.gate2ButtonOlive),
                backgroundColor: Color(0x1F8DB32B),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
