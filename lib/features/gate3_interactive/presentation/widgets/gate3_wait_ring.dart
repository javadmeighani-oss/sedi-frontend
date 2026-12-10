import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

/// R-174 / R-176 (Javad, phone tests): while a photo / file / voice note is uploaded and read, the wait is an ANIMATED CIRCLE - no background
/// disc, no box - with one short line under it («صدی در حال بررسی است») so the user clearly sees Sedi is analysing.
///
/// It lives in the root overlay, ignores touches (the chat stays usable) and is removed with [hide] - always call it in a `finally`.
class Gate3WaitRing {
  Gate3WaitRing._(this._entry);

  final OverlayEntry _entry;
  bool _gone = false;

  /// Shows the ring; returns null when there is no overlay (nothing breaks, the flow just runs without it).
  static Gate3WaitRing? show(BuildContext context,
      {String? semanticsLabel, String? caption}) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return null;
    final entry = OverlayEntry(
        builder: (_) => Gate3WaitRingView(
            semanticsLabel: semanticsLabel, caption: caption));
    overlay.insert(entry);
    return Gate3WaitRing._(entry);
  }

  void hide() {
    if (_gone) return;
    _gone = true;
    _entry.remove();
  }
}

class Gate3WaitRingView extends StatefulWidget {
  const Gate3WaitRingView({super.key, this.semanticsLabel, this.caption});

  final String? semanticsLabel;
  final String? caption;

  /// R-176: about 20% larger than the first ring (68 -> 82).
  static const double size = 82;

  @override
  State<Gate3WaitRingView> createState() => _Gate3WaitRingViewState();
}

class _Gate3WaitRingViewState extends State<Gate3WaitRingView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2400))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final caption = widget.caption;
    return IgnorePointer(
      child: Align(
        alignment: const Alignment(0, 0.58),
        child: Semantics(
          liveRegion: true,
          label: widget.semanticsLabel ?? caption,
          excludeSemantics: true,
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  key: const Key('gate3WaitRing'),
                  width: Gate3WaitRingView.size,
                  height: Gate3WaitRingView.size,
                  child: AnimatedBuilder(
                    animation: _c,
                    builder: (_, __) =>
                        CustomPaint(painter: _RingPainter(_c.value)),
                  ),
                ),
                if (caption != null && caption.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    caption,
                    key: const Key('gate3WaitCaption'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.gate2ButtonOlive,
                        decoration: TextDecoration
                            .none), // Codex P2, PR 64: an overlay has no Material, so the default style would underline the caption
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A breathing halo, a long gradient arc turning one way and a short light arc turning the other way - no background behind it.
class _RingPainter extends CustomPainter {
  _RingPainter(this.t);

  final double t; // 0..1, one full cycle

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final breath = 0.5 + 0.5 * math.sin(t * 2 * math.pi);

    final haloRadius = r * (0.86 + 0.10 * breath);
    canvas.drawCircle(
      c,
      haloRadius,
      Paint()
        ..shader = RadialGradient(colors: [
          AppTheme.pistachioGreen.withOpacity(0.0),
          AppTheme.pistachioGreen.withOpacity(0.10 + 0.14 * breath),
        ], stops: const [
          0.55,
          1.0
        ]).createShader(Rect.fromCircle(center: c, radius: haloRadius)),
    );

    final outer = Rect.fromCircle(center: c, radius: r * 0.72);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(t * 2 * math.pi);
    canvas.translate(-c.dx, -c.dy);
    canvas.drawArc(
      outer,
      0,
      math.pi * 1.55,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          startAngle: 0,
          endAngle: math.pi * 1.55,
          colors: [
            AppTheme.pistachioGreen.withOpacity(0.15),
            AppTheme.pistachioGreen,
            AppTheme.gate2ButtonOlive
          ],
        ).createShader(outer),
    );
    canvas.restore();

    final inner = Rect.fromCircle(center: c, radius: r * 0.46);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(-t *
        2 *
        math.pi *
        2); // Codex P3, PR 64: a whole number of turns per cycle, so the loop restart never jumps
    canvas.translate(-c.dx, -c.dy);
    canvas.drawArc(
      inner,
      0,
      math.pi * 0.85,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round
        ..color = AppTheme.pistachioGreen.withOpacity(0.55 + 0.35 * breath),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.t != t;
}
