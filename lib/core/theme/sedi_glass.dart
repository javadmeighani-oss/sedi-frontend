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

  /// R-144 (Javad 2026-12-05): every card/panel has the same BOLD olive outline (like the plan card) and only a thin,
  /// neutral lift - the big blurred olive shadows made the white page look hazy green.
  static const Color outline = Color(0xFFB4BC8A);
  static const double outlineWidth = 1.4;
  static const BoxShadow _lift = BoxShadow(color: Color(0x123C481E), blurRadius: 8, offset: Offset(0, 3));

  static Border _edge([Color color = outline]) => Border.all(color: color, width: outlineWidth);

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
      border: _edge(const Color(0xFFD3D9B4)),
      boxShadow: const [_lift],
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
      border: Border.all(color: const Color(0xFFA9C4F0), width: outlineWidth),
      boxShadow: const [_lift],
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
      border: _edge(),
      boxShadow: const [_lift],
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
      border: _edge(const Color(0xFF9FB45A)),
      boxShadow: const [_lift],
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
      border: _edge(),
      boxShadow: const [_lift],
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
      border: const Border(
        left: BorderSide(color: outline, width: outlineWidth),
        right: BorderSide(color: outline, width: outlineWidth),
        bottom: BorderSide(color: outline, width: outlineWidth),
      ),
      boxShadow: const [_lift],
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
      border: _edge(),
      boxShadow: const [_lift],
    );
  }

  /// R-144: the tray open/close button - a pistachio fill with a deep outline so it CONTRASTS with the white page.
  static BoxDecoration toggle() {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFDCE9A0), Color(0xFFC3D66A)],
      ),
      border: Border.all(color: const Color(0xFF7F9E32), width: outlineWidth),
      boxShadow: const [_lift],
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
      border: _edge(),
      boxShadow: const [_lift],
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
