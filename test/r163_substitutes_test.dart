// R-163 (Javad 2026-12-08): a meal of a nutrition programme shows its substitutes (portion + food + energy) inside the programme page.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sedi_app/core/copy/sedi_copy.dart';
import 'package:sedi_app/core/locale/sedi_locale_controller.dart';
import 'package:sedi_app/core/locale/sedi_locale_registry.dart';
import 'package:sedi_app/core/network/api_response.dart';
import 'package:sedi_app/data/dto/lifestyle/programme_dto.dart';
import 'package:sedi_app/features/lifestyle/presentation/pages/lifestyle_fitness_page.dart';
import 'package:sedi_app/services/lifestyle/lifestyle_energy_service.dart';

Map<String, dynamic> _meal({List<Map<String, dynamic>>? alternatives}) => {
      'id': 'n1',
      'domain': 'nutrition',
      'title': 'صبحانهٔ پیشنهادی',
      'status': 'active',
      'items': [
        {
          'key': 'i1',
          'name': 'صبحانه',
          'time': '07:40',
          'kcal': 460,
          'days': [1, 2, 3, 4, 5, 6, 7],
          'log': <Map<String, dynamic>>[],
          if (alternatives != null) 'alternatives': alternatives,
        },
      ],
      'week': {'planned': 7, 'done': 0, 'percent': 0},
      'month': {'planned': 30, 'done': 0, 'percent': 0},
    };

class _Fake extends LifestyleEnergyService {
  final List<Map<String, dynamic>> cards;
  _Fake(this.cards);

  @override
  Future<ApiResponse<ProgrammeList>> fetchProgrammes({String? domain}) async =>
      ApiResponse<ProgrammeList>(ok: true, data: ProgrammeList.fromJson({'programmes': cards}));

  @override
  Future<ApiResponse<ProgrammeNutrition>> fetchProgrammeNutrition(String id) async =>
      ApiResponse<ProgrammeNutrition>(ok: true, data: ProgrammeNutrition.fromJson({'status': 'none'}));
}

void main() {
  setUp(() => SediLocaleController.instance.debugResetForTest(to: SediLocaleRegistry.fa));

  test('DTO keeps the substitutes and odd data never throws', () {
    final p = ProgrammeCard.fromJson(_meal(alternatives: [
      {'name': 'نان پنیر سبزی', 'qty': 2, 'unit': 'piece', 'unit_label': 'عدد', 'kcal': 210},
    ]));
    final alt = p.items.single.alternatives.single;
    expect(alt.name, 'نان پنیر سبزی');
    expect(alt.qty, 2);
    expect(alt.unitLabel, 'عدد');
    expect(alt.kcal, 210);
    expect(ProgrammeItem.fromJson({'key': 'a', 'alternatives': 5}).alternatives, isEmpty);
    expect(ProgrammeItem.fromJson({'key': 'a'}).alternatives, isEmpty);
  });

  testWidgets('the programme page lists the substitutes with portion and energy', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 3200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final withAlt = _Fake([
      _meal(alternatives: [
        {'name': 'نان پنیر سبزی', 'qty': 2, 'unit': 'piece', 'unit_label': 'عدد', 'kcal': 210},
        {'name': 'تخم مرغ و پنیر', 'qty': 1.5, 'unit': 'serving', 'unit_label': 'پرس', 'kcal': 330},
      ])
    ]);
    await tester.pumpWidget(MaterialApp(home: LifestyleFitnessPage(service: withAlt)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('صبحانهٔ پیشنهادی'));
    await tester.pumpAndSettle();
    expect(find.text(SediCopy.t('programme.alt.title', 'fa')), findsOneWidget);
    expect(find.textContaining('نان پنیر سبزی'), findsOneWidget);
    expect(find.textContaining('۱.۵ پرس تخم مرغ و پنیر'), findsOneWidget);
    expect(find.textContaining(SediCopy.t('programme.kcal', 'fa').replaceAll('{n}', '۲۱۰')), findsOneWidget);
  });

  testWidgets('a meal without substitutes shows no heading', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 3200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: LifestyleFitnessPage(service: _Fake([_meal()]))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('صبحانهٔ پیشنهادی'));
    await tester.pumpAndSettle();
    expect(find.text('صبحانه'), findsOneWidget);
    expect(find.text(SediCopy.t('programme.alt.title', 'fa')), findsNothing);
  });
}
