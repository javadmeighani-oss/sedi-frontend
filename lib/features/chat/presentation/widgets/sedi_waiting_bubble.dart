import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/copy/sedi_copy.dart';
import 'message_bubble.dart';

/// R-123 (Javad 2026-11-29): while Sedi is searching or preparing a long answer, her waiting bubble SAYS so - a short text followed by
/// three blinking dots - so the user never thinks the connection dropped or Sedi froze. The text follows the time that has passed:
/// dots only at first (quick replies need no words), then «checking», then «searching», then «it is taking a little longer, I am still
/// with you». Exact search wording from the backend comes later with the stream (DEBT-119).
class SediWaitingBubble extends StatefulWidget {
  const SediWaitingBubble({super.key, required this.language});

  final String language;

  static const Duration checkingAfter = Duration(seconds: 2);
  static const Duration searchingAfter = Duration(seconds: 8);
  static const Duration longAfter = Duration(seconds: 25);

  /// The catalog key for the time already waited; null = dots only.
  static String? labelKeyFor(Duration waited) {
    if (waited >= longAfter) return 'chat.waiting.long';
    if (waited >= searchingAfter) return 'chat.waiting.searching';
    if (waited >= checkingAfter) return 'chat.waiting.checking';
    return null;
  }

  @override
  State<SediWaitingBubble> createState() => _SediWaitingBubbleState();
}

class _SediWaitingBubbleState extends State<SediWaitingBubble> {
  final Stopwatch _watch = Stopwatch()..start();
  Timer? _tick;
  String? _key;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(milliseconds: 500), (_) {
      final next = SediWaitingBubble.labelKeyFor(_watch.elapsed);
      if (next != _key && mounted) setState(() => _key = next);
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final key = _key;
    return MessageBubble(
      message: '...',
      isSedi: true,
      showTyping: true,
      typingLabel: key == null ? null : SediCopy.t(key, widget.language),
    );
  }
}
