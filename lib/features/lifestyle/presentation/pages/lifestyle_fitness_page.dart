import 'package:flutter/material.dart';

import '../../../../core/copy/sedi_copy.dart';
import '../../../../core/locale/sedi_locale_controller.dart';
import '../../../../core/theme/sedi_glass.dart';
import '../../../../core/theme/sedi_soft.dart';
import '../../../gate3_interactive/presentation/widgets/sedi_soft_page.dart';
import 'lifestyle_exercise_page.dart';
import 'lifestyle_nutrition_page.dart';

/// R-161 (Javad 2026-12-06): the ONE «Fitness» box of the Lifestyle icon. The nutrition programmes and the exercise training are its two sub-fields; each opens
/// the page that already owns it (programme cards, progress chart, export, talk to Sedi), so nothing is built twice (R-005).
class LifestyleFitnessPage extends StatelessWidget {
  const LifestyleFitnessPage({super.key});

  @override
  Widget build(BuildContext context) {
    final lang = SediLocaleController.instance.languageCode;
    String t(String key) => SediCopy.t(key, lang);
    return SediSoftPage(
      title: t('fitness.title'),
      children: [
        _SubField(
          icon: Icons.restaurant_outlined,
          title: t('fitness.nutrition.title'),
          hint: t('fitness.nutrition.hint'),
          page: const LifestyleNutritionPage(),
        ),
        const SizedBox(height: 12),
        _SubField(
          icon: Icons.fitness_center_outlined,
          title: t('fitness.exercise.title'),
          hint: t('fitness.exercise.hint'),
          page: const LifestyleExercisePage(),
        ),
      ],
    );
  }
}

class _SubField extends StatelessWidget {
  final IconData icon;
  final String title;
  final String hint;
  final Widget page;

  const _SubField({required this.icon, required this.title, required this.hint, required this.page});

  @override
  Widget build(BuildContext context) {
    return SediSoftCard(
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page)),
      child: Row(
        children: [
          Icon(icon, size: 26, color: const Color(0xFF48551F)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: SediGlass.inkDeep)),
                const SizedBox(height: 4),
                Text(hint, style: const TextStyle(fontSize: 12.5, height: 1.8, color: SediSoft.muted)),
              ],
            ),
          ),
          const Icon(Icons.chevron_left_rounded, size: 22, color: Color(0xFF48551F)),
        ],
      ),
    );
  }
}
