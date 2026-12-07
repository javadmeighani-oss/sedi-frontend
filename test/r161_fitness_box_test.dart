import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sedi_app/core/copy/sedi_copy.dart';
import 'package:sedi_app/features/lifestyle/presentation/lifestyle_l10n.dart';
import 'package:sedi_app/features/lifestyle/presentation/pages/lifestyle_exercise_page.dart';
import 'package:sedi_app/features/lifestyle/presentation/pages/lifestyle_fitness_page.dart';
import 'package:sedi_app/features/lifestyle/presentation/pages/lifestyle_nutrition_page.dart';
import 'package:sedi_app/features/lifestyle/presentation/pages/lifestyle_page.dart';

/// R-161 (Javad 2026-12-06): the Lifestyle hub has ONE «Fitness» box; the nutrition programmes and the exercise training are its sub-fields.
void main() {
  String fa(String k) => SediCopy.t(k, 'fa');

  testWidgets('the hub has the Fitness box and no separate nutrition / exercise cards', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LifestylePage()));
    await tester.pump();
    final l = LifestyleL10n('en');
    expect(find.text(l.fitness), findsOneWidget);
    expect(find.text(l.nutritionPlan), findsNothing);
    expect(find.text(l.exercisePlan), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the Fitness box is full width', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LifestylePage()));
    await tester.pump();
    final w = tester.getSize(find.byType(Scaffold)).width;
    final card = tester.getSize(find.ancestor(of: find.text(LifestyleL10n('en').fitness), matching: find.byType(LayoutBuilder)).first);
    expect(card.width, greaterThan(w * 0.8));
  });

  testWidgets('the Fitness page shows both sub-fields and each opens its own page', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: LifestyleFitnessPage()));
    await tester.pump();
    expect(find.text(SediCopy.t('fitness.nutrition.title', 'en')), findsOneWidget);
    expect(find.text(SediCopy.t('fitness.exercise.title', 'en')), findsOneWidget);
    await tester.tap(find.text(SediCopy.t('fitness.exercise.title', 'en')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(LifestyleExercisePage), findsOneWidget);
  });

  testWidgets('the nutrition sub-field opens the nutrition page', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: LifestyleFitnessPage()));
    await tester.pump();
    await tester.tap(find.text(SediCopy.t('fitness.nutrition.title', 'en')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(LifestyleNutritionPage), findsOneWidget);
  });

  test('fitness copy exists in three languages', () {
    for (final k in ['fitness.title', 'fitness.nutrition.title', 'fitness.nutrition.hint', 'fitness.exercise.title', 'fitness.exercise.hint']) {
      for (final lang in ['fa', 'ar', 'en']) {
        expect(SediCopy.t(k, lang).trim().isNotEmpty, isTrue, reason: '$k/$lang');
      }
    }
    expect(fa('fitness.title'), 'تناسب اندام');
  });
}
