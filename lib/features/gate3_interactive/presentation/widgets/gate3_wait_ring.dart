import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

/// R-174 / R-176 / R-179 (Javad, phone tests): while a photo / file / voice note is uploaded and read, the wait is an ANIMATED CIRCLE - no background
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

/// R-179 (Javad, phone test 5): the ring is two COMETS - a tapered arc that is fine and transparent at the tail and full at the head, ending in a soft
/// glowing head (no blunt cut, no round blob) - over a faint still track. Nothing behind it: no halo disc, no fill.
class _RingPainter extends CustomPainter {
  _RingPainter(this.t);

  final double t; // 0..1, one full cycle

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final breath = 0.5 + 0.5 * math.sin(t * 2 * math.pi);

    // the faint still track the comets run on
    canvas.drawCircle(
      c,
      r * 0.72,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = AppTheme.pistachioGreen.withOpacity(0.16),
    );

    _comet(canvas, c, r * 0.72, math.pi * 1.5, 6.4, t * 2 * math.pi,
        AppTheme.gate2ButtonOlive, breath);
    _comet(canvas, c, r * 0.46, math.pi * 0.9, 3.8, -t * 2 * math.pi * 2,
        AppTheme.pistachioGreen, breath); // a whole number of turns per cycle, so the loop restart never jumps
  }

  /// One tapered arc: width grows from 0 at the tail to [maxWidth] at the head as ONE filled shape (no segments, no seams), a sweep gradient fades the
  /// tail out, and the head is closed by a round cap plus a soft glow.
  void _comet(Canvas canvas, Offset c, double radius, double sweep, double maxWidth, double rotation, Color head, double breath) {
    const steps = 72;
    final outer = <Offset>[];
    final inner = <Offset>[];
    for (var i = 0; i <= steps; i++) {
      final f = i / steps;
      final a = sweep * f;
      final w = maxWidth * math.pow(f, 1.15).toDouble() / 2;
      outer.add(Offset(c.dx + (radius + w) * math.cos(a), c.dy + (radius + w) * math.sin(a)));
      inner.add(Offset(c.dx + (radius - w) * math.cos(a), c.dy + (radius - w) * math.sin(a)));
    }
    final path = Path()..moveTo(outer.first.dx, outer.first.dy);
    for (final p in outer.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    for (final p in inner.reversed) {
      path.lineTo(p.dx, p.dy);
    }
    path.close();
    final tip = Offset(c.dx + radius * math.cos(sweep), c.dy + radius * math.sin(sweep));
    path.addOval(Rect.fromCircle(center: tip, radius: maxWidth / 2));

    final rect = Rect.fromCircle(center: c, radius: radius + maxWidth);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(rotation);
    canvas.translate(-c.dx, -c.dy);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.fill
        ..isAntiAlias = true
        ..shader = SweepGradient(
          startAngle: 0,
          endAngle: sweep + 0.05,
          colors: [
            AppTheme.pistachioGreen.withOpacity(0.0),
            AppTheme.pistachioGreen.withOpacity(0.55),
            head,
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(rect),
    );
    canvas.drawCircle(
      tip,
      maxWidth * (0.85 + 0.25 * breath),
      Paint()
        ..color = head.withOpacity(0.20 + 0.16 * breath)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.t != t;
}
