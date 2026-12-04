import 'package:flutter/material.dart';

import 'sedi_glass.dart';

/// R-140 (Javad 2026-12-05): the soft white-glass controls of the redesigned icon pages - embossed capsule buttons,
/// frosted cards, an inset segmented switch and a glass toggle - drawn from the four reference images and the
/// approved design boards. Presentation only; reused by every icon page so the look stays one system.
class SediSoft {
  SediSoft._();

  static const Color accentTop = Color(0xFFD3E37E);
  static const Color accentBottom = Color(0xFFAFC441);
  static const Color accentDeep = Color(0xFF98AC3C);
  static const Color muted = Color(0xFF3A4026);
  static const Color danger = Color(0xFF7A3B2E);
  static const Color track = Color(0xFFE4E9D2);

  static const BoxShadow _ring = BoxShadow(color: Color(0x4DC8D0AA), spreadRadius: 1);

  /// The primary pistachio capsule.
  static BoxDecoration primary({double radius = 999}) => BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [accentTop, accentBottom],
        ),
        border: Border.all(color: const Color(0x8CFFFFFF)),
        boxShadow: const [
          BoxShadow(color: Color(0x4D869531), blurRadius: 18, offset: Offset(0, 8)),
        ],
      );

  /// The secondary frosted capsule (also used for circular icon buttons with [radius] large).
  static BoxDecoration secondary({double radius = 999}) => BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFFFF), Color(0xFFF1F4EA)],
        ),
        border: Border.all(color: const Color(0xF2FFFFFF)),
        boxShadow: const [
          _ring,
          BoxShadow(color: Color(0x143C481E), blurRadius: 14, offset: Offset(0, 6)),
        ],
      );

  /// A light pistachio chip (selected answer, status pill).
  static BoxDecoration chip() => BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFAF0F6D6), Color(0x9EDEE9AA)],
        ),
        border: Border.all(color: const Color(0xF2FFFFFF)),
      );

  /// A pressed-in field / segmented track.
  static BoxDecoration inset(double radius) => BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFECEFE4), Color(0xFFF8FAF4)],
        ),
        boxShadow: const [
          BoxShadow(color: Color(0x1F3C481E), blurRadius: 5, offset: Offset(0, 2), spreadRadius: -2),
        ],
      );

  /// A frosted card (same family as [SediGlass.card]).
  static BoxDecoration card([double radius = 30]) => SediGlass.card(BorderRadius.circular(radius));

  /// A dashed-outline hint box (blank price, add action).
  static BoxDecoration dashed() => BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accentDeep, width: 1.2),
      );
}

/// Frosted card with the standard 16 padding.
class SediSoftCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;

  const SediSoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 30,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final body = DecoratedBox(
      decoration: SediSoft.card(radius),
      child: Padding(padding: padding, child: child),
    );
    if (onTap == null) return body;
    return GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: body);
  }
}

/// An embossed capsule button. [primary] = pistachio; otherwise frosted white. A disabled button is flat grey.
class SediCapsuleButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool primary;
  final double height;
  final Color? labelColor;
  final IconData? icon;

  const SediCapsuleButton({
    super.key,
    required this.label,
    required this.onTap,
    this.primary = false,
    this.height = 48,
    this.labelColor,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final BoxDecoration deco = !enabled
        ? BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFEEF0E8), Color(0xFFE4E8DA)],
            ),
            border: Border.all(color: const Color(0xF2FFFFFF)),
          )
        : (primary ? SediSoft.primary() : SediSoft.secondary());
    final color = !enabled
        ? const Color(0xFF8A9072)
        : (labelColor ?? (primary ? SediGlass.inkDeep : SediGlass.ink));
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: height,
          decoration: deco,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: primary ? FontWeight.w700 : FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A pressed-in track with the selected item raised in pistachio (monthly / yearly, kam / mot'adel / fa'al).
class SediSegmented extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int>? onChanged;

  const SediSegmented({
    super.key,
    required this.labels,
    required this.selected,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: SediSoft.inset(999),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onChanged == null ? null : () => onChanged!(i),
                child: Container(
                  alignment: Alignment.center,
                  decoration: i == selected ? SediSoft.primary() : null,
                  child: Text(
                    labels[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: i == selected ? FontWeight.w700 : FontWeight.w600,
                      color: i == selected ? SediGlass.inkDeep : SediSoft.muted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A glass toggle switch.
class SediSoftToggle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;

  const SediSoftToggle({super.key, required this.value, this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 52,
          height: 30,
          padding: const EdgeInsets.all(3),
          alignment: value ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
          decoration: value
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFC6D866), SediSoft.accentBottom],
                  ),
                )
              : SediSoft.inset(999),
          child: Container(
            width: 24,
            height: 24,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              boxShadow: [BoxShadow(color: Color(0x473C481E), blurRadius: 8, offset: Offset(0, 3))],
            ),
          ),
        ),
      ),
    );
  }
}
