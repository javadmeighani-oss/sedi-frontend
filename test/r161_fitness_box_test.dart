import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sedi_app/core/copy/sedi_copy.dart';
import 'package:sedi_app/features/lifestyle/presentation/lifestyle_l10n.dart';
import 'package:sedi_app/features/lifestyle/presentation/pages/lifestyle_fitness_page.dart';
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

  testWidgets('R-162: the Fitness page is ONE talk box (no separate sub-fields any more)', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: LifestyleFitnessPage()));
    await tester.pump();
    expect(find.text(SediCopy.t('fitness.talk.title', 'en')), findsOneWidget);
    expect(find.text(SediCopy.t('fitness.talk.hint', 'en')), findsOneWidget);
  });

  test('fitness copy exists in three languages', () {
    for (final k in ['fitness.title', 'fitness.talk.title', 'fitness.talk.hint', 'fitness.seed', 'fitness.list.title', 'fitness.list.empty', 'fitness.tile.merged']) {
      for (final lang in ['fa', 'ar', 'en']) {
        expect(SediCopy.t(k, lang).trim().isNotEmpty, isTrue, reason: '$k/$lang');
      }
    }
    expect(fa('fitness.title'), 'تناسب اندام');
  });
}
