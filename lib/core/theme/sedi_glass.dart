import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Pilot V1 "liquid glass" language (R-034, Javad 2026-10-29): see-through layers lifted off the page by a blur,
/// a light edge and a soft shadow; one pistachio 3D sphere control per screen; thin-line icons.
///
/// Presentation only: no logic. Colours are the pistachio / sage family of [SediPalette]; white is only light.
class SediGlass {
  /// Frosted white page-bar fill (R-143): opaque enough that the page never looks hazy under it.
  static const Color frostedBar = Color(0xEBFFFFFF);

  SediGlass._();

  /// R-139 (Javad 2026-12-05): every page is WHITE - a vertical gradient from pure white to a barely tinted
  /// white (replaces the pistachio page of R-034). Glass layers lift off it by their soft shadow and a hairline ring.
  static const List<Color> pageGradient = [
    Color(0xFFFFFFFF),
    Color(0xFFFFFFFF),
    Color(0xFFFFFFFF),
  ];
  static const List<double> pageStops = [0.0, 0.52, 1.0];

  /// Deep olive used for thin icon strokes and labels on glass.
  static const Color ink = Color(0xFF33410F);
  static const Color inkDeep = Color(0xFF243008);

  /// Soft olive shadow tint (72,85,31).
  static const Color _shadow = Color(0xFF48551F);

  /// R-140: a 1-dp pistachio-grey ring so glass edges stay readable on the white page.
  static const BoxShadow _ring = BoxShadow(
    color: Color(0x4DC8D0AA),
    blurRadius: 0,
    spreadRadius: 1,
  );

  static Color _white(double opacity) => Colors.white.withOpacity(opacity);

  /// Blurs what is behind [child] inside [radius] (the glass effect).
  static Widget blur({
    required BorderRadius radius,
    required Widget child,
    double sigma = 14,
  }) {
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: child,
      ),
    );
  }

  /// Sedi's message panel: almost fully transparent, separated from the page by its light edge and shadow.
  static BoxDecoration messagePanel(BorderRadius radius) {
    return BoxDecoration(
      borderRadius: radius,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: const [Color(0xFFFFFFFF), Color(0xFFFBFCF8)],
      ),
      border: Border.all(color: _white(0.62)),
      boxShadow: [
        _ring,
        BoxShadow(
          color: _shadow.withOpacity(0.08),
          blurRadius: 22,
          offset: const Offset(0, 8),
        ),
      ],
    );
  }

  /// R-120 am.4 (Javad 2026-11-28): the bubble of ONE introduced doctor - a very light blue glass, so the doctors stand apart from Sedi's
  /// (clear) and the user's (pistachio) bubbles; the link inside stays the same blue.
  static const Color doctorTintTop = Color(0xFFE6F0FF);
  static const Color doctorTintBottom = Color(0xFFF2F7FF);

  static BoxDecoration doctorPanel(BorderRadius radius) {
    return BoxDecoration(
      borderRadius: radius,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [doctorTintTop.withOpacity(0.86), doctorTintBottom.withOpacity(0.62)],
      ),
      border: Border.all(color: const Color(0xFFC9DCFA)),
      boxShadow: [
        BoxShadow(
          color: _shadow.withOpacity(0.11),
          blurRadius: 20,
          offset: const Offset(0, 7),
        ),
      ],
    );
  }

  /// A soft glass card (profile cards, the memory row, the logout pill). [strong] is the identity card.
  static BoxDecoration card(BorderRadius radius, {bool strong = false}) {
    return BoxDecoration(
      borderRadius: radius,
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFFFFFF), Color(0xF2F6F8EE)],
      ),
      border: Border.all(color: _white(0.95)),
      boxShadow: [
        _ring,
        BoxShadow(
          color: _shadow.withOpacity(strong ? 0.09 : 0.07),
          blurRadius: 34,
          offset: const Offset(0, 14),
        ),
        BoxShadow(
          color: _shadow.withOpacity(0.06),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
      ],
    );
  }

  /// Javad 2026-12-05 (phone test): the notification-inbox card - the same glass card but a deeper pistachio tint
  /// so the cards read clearly on the pure white page. [strong] = unread / needs attention.
  static BoxDecoration cardGreen(BorderRadius radius, {bool strong = false}) {
    return BoxDecoration(
      borderRadius: radius,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: strong
            ? const [Color(0xFFF1F7D2), Color(0xFFDCE9A0)]
            : const [Color(0xFFF6FAE3), Color(0xFFE6EFBC)],
      ),
      border: Border.all(color: _white(0.9)),
      boxShadow: [
        const BoxShadow(color: Color(0x66B5C77A), blurRadius: 0, spreadRadius: 1),
        BoxShadow(color: _shadow.withOpacity(0.12), blurRadius: 26, offset: const Offset(0, 10)),
        BoxShadow(color: _shadow.withOpacity(0.06), blurRadius: 5, offset: const Offset(0, 2)),
      ],
    );
  }

  /// The composer capsule and other large floating glass surfaces.
  static BoxDecoration capsule(BorderRadius radius) {
    return BoxDecoration(
      borderRadius: radius,
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [Color(0xFFFFFFFF), Color(0xFFF8FAF3)],
      ),
      border: Border.all(color: _white(0.78)),
      boxShadow: [
        _ring,
        BoxShadow(
          color: _shadow.withOpacity(0.12),
          blurRadius: 34,
          offset: const Offset(0, 14),
        ),
      ],
    );
  }

  /// The top tray panel (drops from the top edge).
  static BoxDecoration trayPanel(BorderRadius radius) {
    return BoxDecoration(
      borderRadius: radius,
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [Color(0xFFFFFFFF), Color(0xFFF8FAF3)],
      ),
      border: Border(
        left: BorderSide(color: _white(0.82)),
        right: BorderSide(color: _white(0.82)),
        bottom: BorderSide(color: _white(0.82)),
      ),
      boxShadow: [
        _ring,
        BoxShadow(
          color: _shadow.withOpacity(0.13),
          blurRadius: 38,
          offset: const Offset(0, 16),
        ),
      ],
    );
  }

  /// The small pill that holds the tray chevron.
  static BoxDecoration pill({bool strong = false}) {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [Color(0xFFFFFFFF), Color(0xFFF6F8F0)],
      ),
      border: Border.all(color: _white(0.85)),
      boxShadow: [
        _ring,
        BoxShadow(
          color: _shadow.withOpacity(0.09),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ],
    );
  }

  /// One destination tile of the top tray.
  static BoxDecoration tile() {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: const [Color(0xFFFFFFFF), Color(0xFFF5F8EE)],
      ),
      border: Border.all(color: _white(0.9)),
      boxShadow: [
        _ring,
        BoxShadow(
          color: _shadow.withOpacity(0.09),
          blurRadius: 16,
          offset: const Offset(0, 8),
        ),
      ],
    );
  }

  /// A round pistachio 3D glass control (the mic / send button): light from the top left, deeper rim, soft glow.
  static BoxDecoration pistachioSphere() {
    return const BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(
        center: Alignment(-0.32, -0.48),
        radius: 1.0,
        colors: [
          Color(0xFFF6FBD6),
          Color(0xFFCFE27C),
          Color(0xFFA9C648),
          Color(0xFF7F9E32),
        ],
        stops: [0.0, 0.36, 0.78, 1.0],
      ),
      boxShadow: [
        BoxShadow(
          color: Color(0x57608022),
          blurRadius: 16,
          offset: Offset(0, 8),
        ),
      ],
    );
  }

  /// A hairline light ring with no fill of its own: the bare-icon look of the attach buttons.
  static BoxDecoration lightRing() {
    return BoxDecoration(
      shape: BoxShape.circle,
      color: _white(0.12),
      border: Border.all(color: _white(0.9), width: 1.2),
      boxShadow: [
        BoxShadow(
          color: _shadow.withOpacity(0.09),
          spreadRadius: 1,
        ),
      ],
    );
  }
}
