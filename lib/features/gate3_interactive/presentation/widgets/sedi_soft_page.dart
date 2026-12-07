import 'package:flutter/material.dart';

import '../../../../core/locale/sedi_locale_controller.dart';
import '../../../../core/theme/sedi_glass.dart';
import '../../models/gate3_interaction_state.dart';
import 'a3_destination_surface.dart';
import 'a3_page_app_bar.dart';
import 'sedi_hologram_orb.dart';
import 'sedi_scene_backdrop.dart';

/// R-140: the shared frame of a redesigned icon page - white page, back arrow, the small Sedi sphere on the START
/// side of the title (R-035), then a scrolling column of frosted cards. Presentation only.
class SediSoftPage extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  final EdgeInsetsGeometry padding;

  const SediSoftPage({
    super.key,
    required this.title,
    required this.children,
    this.onRefresh,
    this.padding = const EdgeInsets.fromLTRB(24, 8, 24, 28),
  });

  static bool isRtlLanguage(String lang) => lang == 'fa' || lang == 'ar';

  @override
  Widget build(BuildContext context) {
    final lang = SediLocaleController.instance.languageCode;
    final top = MediaQuery.of(context).padding.top + kToolbarHeight + 8;
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          children[i],
        ],
      ],
    );
    final scroll = SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: (padding as EdgeInsets).copyWith(top: top),
      child: column,
    );
    return Directionality(
      textDirection: isRtlLanguage(lang) ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: A3DestinationSurface.canvas,
        extendBodyBehindAppBar: true,
        appBar: A3PageAppBar(
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SediHologramOrb(
                state: Gate3InteractionState.idle,
                diameter: 38,
                showRings: false,
                animate: false,
                keyedLogo: false,
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: SediGlass.inkDeep,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: Colors.transparent,
        ),
        body: Stack(
          fit: StackFit.expand,
          children: [
            const SediSceneBackdrop(),
            if (onRefresh != null)
              RefreshIndicator(onRefresh: onRefresh!, child: scroll)
            else
              scroll,
          ],
        ),
      ),
    );
  }
}
