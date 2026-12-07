// R-159 / R-160 (Javad 2026-12-06): the exercise page is ONE «start your exercises» box + a named tile per programme; the tile opens the detail with the
// weekdays, done / not-done + reason, the foods before / after, feedback, chart and export. No daily / professional sections.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sedi_app/core/copy/sedi_copy.dart';
import 'package:sedi_app/core/locale/sedi_locale_controller.dart';
import 'package:sedi_app/core/locale/sedi_locale_registry.dart';
import 'package:sedi_app/core/network/api_response.dart';
import 'package:sedi_app/data/dto/lifestyle/programme_dto.dart';
import 'package:sedi_app/features/gate3_interactive/presentation/gate3_user_message_bus.dart';
import 'package:sedi_app/features/lifestyle/presentation/pages/lifestyle_exercise_page.dart';
import 'package:sedi_app/features/lifestyle/presentation/pages/lifestyle_programme_detail_page.dart';
import 'package:sedi_app/services/lifestyle/lifestyle_energy_service.dart';

String _today() {
  final d = DateTime.now();
  return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

Map<String, dynamic> _card(String id, String title, {String todayState = 'today'}) => {
      'id': id,
      'domain': 'exercise',
      'kind': 'home',
      'title': title,
      'status': 'active',
      'items': [
        {
          'key': 'a1',
          'name': 'پلانک',
          'time': '07:00',
          'minutes': 10,
          'kcal': 40,
          'days': [6, 1, 3],
          'log': [
            {'day': '2026-12-01', 'state': 'done'},
            {'day': '2026-12-03', 'state': 'skipped', 'reason': 'tired'},
            {'day': '2026-12-05', 'state': 'missed'},
            {'day': _today(), 'state': todayState, if (todayState == 'skipped') 'reason': 'pain'},
          ],
        },
      ],
      'week': {'planned': 3, 'done': 1, 'percent': 33},
      'month': {'planned': 9, 'done': 3, 'percent': 33},
    };

class _Fake extends LifestyleEnergyService {
  final List<Map<String, dynamic>> cards;
  final Map<String, dynamic> nutrition;
  final List<String> calls = [];

  _Fake({this.cards = const [], Map<String, dynamic>? nutrition}) : nutrition = nutrition ?? {'status': 'none'};

  @override
  Future<ApiResponse<ProgrammeList>> fetchProgrammes({String? domain}) async {
    calls.add('list:$domain');
    return ApiResponse<ProgrammeList>(ok: true, data: ProgrammeList.fromJson({'programmes': cards}));
  }

  @override
  Future<ApiResponse<ProgrammeNutrition>> fetchProgrammeNutrition(String id) async =>
      ApiResponse<ProgrammeNutrition>(ok: true, data: ProgrammeNutrition.fromJson(nutrition));

  @override
  Future<ApiResponse<Object>> markProgrammeDone(String id, String item) async {
    calls.add('done:$id:$item');
    return ApiResponse<Object>(ok: true, data: true);
  }

  @override
  Future<ApiResponse<Object>> skipProgramme(String id, String item, String reason) async {
    calls.add('skip:$id:$item:$reason');
    return ApiResponse<Object>(ok: true, data: true);
  }

  @override
  Future<ApiResponse<Object>> sendProgrammeFeedback(String id, String rating) async {
    calls.add('feedback:$id:$rating');
    return ApiResponse<Object>(ok: true, data: true);
  }
}

String _fa(String k) => SediCopy.t(k, 'fa');

void main() {
  setUp(() => SediLocaleController.instance.debugResetForTest(to: SediLocaleRegistry.fa));

  group('DTO', () {
    test('items carry the weekdays and the week log; today is read from the log', () {
      final p = ProgrammeCard.fromJson(_card('p1', 'تمرینات صبحگاهی', todayState: 'done'));
      final it = p.items.single;
      expect(it.days, [6, 1, 3]);
      expect(it.log.length, 4);
      expect(it.log[1].state, 'skipped');
      expect(it.log[1].reason, 'tired');
      expect(it.stateOn(), 'done');
      expect(ProgrammeCard.fromJson(_card('p1', 't')).items.single.stateOn(), 'open');
      expect(ProgrammeCard.fromJson(_card('p1', 't', todayState: 'skipped')).items.single.stateOn(), 'skipped');
    });

    test('odd data never throws', () {
      expect(ProgrammeItem.fromJson({'key': 'a', 'days': 'x', 'log': 5}).days, isEmpty);
      expect(ProgrammeNutrition.fromJson(null).hasFoods, isFalse);
      expect(ProgrammeNutrition.fromJson({'status': 'ok', 'before': {'items': []}}).hasFoods, isFalse);
    });
  });

  group('exercise page', () {
    testWidgets('one start box, no daily / professional sections, a named tile per programme', (tester) async {
      final sent = <String>[];
      final sub = Gate3UserMessageBus.instance.stream.listen(sent.add);
      addTearDown(sub.cancel);
      await tester.pumpWidget(MaterialApp(home: LifestyleExercisePage(service: _Fake(cards: [_card('p1', 'تمرینات صبحگاهی'), _card('p2', 'تمرینات خانگی فیزیوتراپی')]))));
      await tester.pumpAndSettle();
      expect(find.text(_fa('exercise.start.title')), findsOneWidget);
      expect(find.text(_fa('exercise.daily.title')), findsNothing);
      expect(find.text(_fa('exercise.proBox.title')), findsNothing);
      expect(find.text('تمرینات صبحگاهی'), findsOneWidget);
      expect(find.text('تمرینات خانگی فیزیوتراپی'), findsOneWidget);
      await tester.tap(find.text(_fa('exercise.proBox.talk')));
      await tester.pump();
      expect(sent.single, _fa('exercise.seed.pro'));
    });

    testWidgets('no programme yet: only the start box and one calm line', (tester) async {
      await tester.pumpWidget(MaterialApp(home: LifestyleExercisePage(service: _Fake())));
      await tester.pumpAndSettle();
      expect(find.text(_fa('exercise.start.title')), findsOneWidget);
      expect(find.text(_fa('exercise.list.empty')), findsOneWidget);
    });

    testWidgets('a tile opens the detail page', (tester) async {
      final svc = _Fake(cards: [_card('p1', 'تمرینات صبحگاهی')]);
      await tester.pumpWidget(MaterialApp(home: LifestyleExercisePage(service: svc)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تمرینات صبحگاهی'));
      await tester.pumpAndSettle();
      expect(find.text('پلانک'), findsOneWidget);
      expect(find.text(_fa('programme.days.title')), findsOneWidget);
    });
  });

  group('programme detail', () {
    Future<_Fake> open(WidgetTester tester, {Map<String, dynamic>? nutrition, String todayState = 'today'}) async {
      final svc = _Fake(cards: [_card('p1', 'تمرینات صبحگاهی', todayState: todayState)], nutrition: nutrition);
      await tester.binding.setSurfaceSize(const Size(420, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MaterialApp(home: LifestyleProgrammeDetailPage(programmeId: 'p1', title: 'تمرینات صبحگاهی', service: svc)));
      await tester.pumpAndSettle();
      return svc;
    }

    testWidgets('shows the weekdays, the week log with the reason and the export', (tester) async {
      await open(tester);
      for (final d in ['programme.day.6', 'programme.day.1', 'programme.day.3']) {
        expect(find.text(_fa(d)), findsWidgets);
      }
      expect(find.textContaining(_fa('programme.skipreason.tired')), findsOneWidget);
      expect(find.textContaining(_fa('programme.log.missed')), findsOneWidget);
      expect(find.text(_fa('programme.export')), findsOneWidget);
      expect(find.text(_fa('programme.chart')), findsOneWidget);
      await tester.tap(find.text(_fa('programme.export')));
      await tester.pump();
      expect(find.text(_fa('programme.export.soon')), findsOneWidget);
    });

    testWidgets('done goes to the programme ledger', (tester) async {
      final svc = await open(tester);
      await tester.tap(find.text(_fa('programme.done')));
      await tester.pumpAndSettle();
      expect(svc.calls, contains('done:p1:a1'));
    });

    testWidgets('not done asks WHY with five bounded reasons and sends the chosen one', (tester) async {
      final svc = await open(tester);
      await tester.tap(find.text(_fa('programme.notdone')));
      await tester.pumpAndSettle();
      expect(find.text(_fa('programme.notdone.title')), findsOneWidget);
      for (final r in ['no_time', 'tired', 'pain', 'too_hard', 'other']) {
        expect(find.text(_fa('programme.skipopt.$r')), findsWidgets);
      }
      await tester.tap(find.text(_fa('programme.skipopt.too_hard')));
      await tester.pumpAndSettle();
      expect(svc.calls, contains('skip:p1:a1:too_hard'));
    });

    testWidgets('the reason sheet scrolls on a short (landscape) screen so every reason can be chosen', (tester) async {
      final svc = await open(tester);
      await tester.tap(find.text(_fa('programme.notdone')));
      await tester.pumpAndSettle();
      await tester.binding.setSurfaceSize(const Size(700, 260)); // landscape phone: the sheet is shorter than its content
      await tester.pumpAndSettle();
      final sheet = find.ancestor(of: find.text(_fa('programme.notdone.title')), matching: find.byType(SingleChildScrollView)).first;
      await tester.dragUntilVisible(find.text(_fa('programme.skipopt.other')), sheet, const Offset(0, -80));
      await tester.tap(find.text(_fa('programme.skipopt.other')));
      await tester.pumpAndSettle();
      expect(svc.calls, contains('skip:p1:a1:other'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('an item answered today shows the answer instead of the buttons', (tester) async {
      await open(tester, todayState: 'skipped');
      expect(find.text(_fa('programme.today.skipped')), findsOneWidget);
      expect(find.text(_fa('programme.notdone')), findsNothing);
    });

    testWidgets('the foods before and after the session are shown with their tip and a talk button', (tester) async {
      final sent = <String>[];
      final sub = Gate3UserMessageBus.instance.stream.listen(sent.add);
      addTearDown(sub.cancel);
      await open(tester, nutrition: {
        'status': 'ok',
        'before': {'kcal': 160, 'tip': 'میان‌وعدهٔ سبک', 'items': [{'name': 'موز', 'unit': 'عدد', 'qty': 1, 'kcal': 100}]},
        'after': {'kcal': 280, 'tip': 'پروتئین بخور', 'items': [{'name': 'ماست', 'unit': 'کاسه', 'qty': 1.0, 'kcal': 150}]},
      });
      expect(find.text(_fa('programme.nutrition.title')), findsOneWidget);
      expect(find.textContaining(_fa('programme.nutrition.before')), findsOneWidget);
      expect(find.textContaining(_fa('programme.nutrition.after')), findsOneWidget);
      expect(find.textContaining('موز'), findsOneWidget);
      expect(find.textContaining('ماست'), findsOneWidget);
      await tester.tap(find.text(_fa('programme.nutrition.talk')));
      await tester.pump();
      expect(sent.single, _fa('programme.nutrition.seed').replaceAll('{title}', 'تمرینات صبحگاهی'));
    });

    testWidgets('no allergy answer yet: Sedi asks first, no foods', (tester) async {
      await open(tester, nutrition: {'status': 'ask_allergy', 'message': 'آلرژی داری؟'});
      expect(find.text('آلرژی داری؟'), findsOneWidget);
      expect(find.textContaining(_fa('programme.nutrition.before')), findsNothing);
    });

    testWidgets('no nutrition for this programme (physio): the box is absent', (tester) async {
      await open(tester);
      expect(find.text(_fa('programme.nutrition.title')), findsNothing);
    });
  });

  test('every new key exists in three languages with the same placeholders', () {
    final keys = <String>[
      'exercise.start.title', 'exercise.start.hint', 'exercise.list.title', 'exercise.list.empty', 'exercise.list.error', 'programme.days.title',
      for (var d = 1; d <= 7; d++) 'programme.day.$d',
      'programme.log.title', 'programme.log.empty', 'programme.log.done', 'programme.log.missed', 'programme.log.today', 'programme.notdone',
      'programme.notdone.title', 'programme.today.done', 'programme.today.skipped',
      for (final r in ['no_time', 'tired', 'pain', 'too_hard', 'other']) ...['programme.skipopt.$r', 'programme.skipreason.$r'],
      'programme.nutrition.title', 'programme.nutrition.before', 'programme.nutrition.after', 'programme.nutrition.kcal', 'programme.nutrition.talk', 'programme.nutrition.seed',
    ];
    final ph = RegExp(r'\{\w+\}');
    for (final k in keys) {
      final sets = ['fa', 'ar', 'en'].map((l) => ph.allMatches(SediCopy.t(k, l)).map((m) => m.group(0)).toSet()).toList();
      for (final l in ['fa', 'ar', 'en']) {
        expect(SediCopy.t(k, l).isNotEmpty, isTrue, reason: '$k/$l');
      }
      expect(sets[0], sets[1], reason: k);
      expect(sets[0], sets[2], reason: k);
    }
  });
}
