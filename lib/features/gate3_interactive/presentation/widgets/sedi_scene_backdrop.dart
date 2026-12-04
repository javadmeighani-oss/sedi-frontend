import 'package:flutter/material.dart';

import '../../../../core/theme/sedi_glass.dart';

/// A3 / A2 scene background. R-139 (Javad 2026-12-05, phone test): pure WHITE page - exactly the white of the
/// approved design boards, no tinted gradient and no coloured lights. Glass layers lift off it by their own
/// hairline ring and soft shadow. Presentation only.
class SediSceneBackdrop extends StatelessWidget {
  const SediSceneBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: SediGlass.pageGradient,
          stops: SediGlass.pageStops,
        ),
      ),
      child: SizedBox.expand(),
    );
  }
}
