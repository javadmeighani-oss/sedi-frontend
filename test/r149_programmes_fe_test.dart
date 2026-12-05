import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sedi_app/core/copy/sedi_copy.dart';
import 'package:sedi_app/core/locale/sedi_locale_controller.dart';
import 'package:sedi_app/core/locale/sedi_locale_registry.dart';
import 'package:sedi_app/core/network/api_response.dart';
import 'package:sedi_app/data/dto/lifestyle/energy_account_dto.dart';
import 'package:sedi_app/data/dto/lifestyle/programme_dto.dart';
import 'package:sedi_app/features/gate3_interactive/presentation/gate3_user_message_bus.dart';
import 'package:sedi_app/core/theme/sedi_soft.dart';
import 'package:sedi_app/features/lifestyle/presentation/pages/lifestyle_exercise_page.dart';
import 'package:sedi_app/features/lifestyle/presentation/pages/lifestyle_nutrition_page.dart';
import 'package:sedi_app/features/lifestyle/presentation/pages/lifestyle_programme_progress_page.dart';
import 'package:sedi_app/services/lifestyle/lifestyle_energy_service.dart';

final _today = {
  'energy': {
    'state': 'ok',
    'goal_effective': 'maintain',
    'low': 1600,
    'high': 2000
  },
  'account': {
    'intake': {
      'eaten_kcal': 900,
      'left_to_low': 700,
      'left_to_high': 1100,
      'status': 'below'
    },
    'burn': {'target_kcal': 300, 'done_kcal': 100, 'left_kcal': 200},
    'burn_options': [
      {'activity': 'walking', 'name': 'پیاده‌روی', 'minutes': 40},
    ],
  },
};

Map<String, dynamic> _card(String domain, {String title = 'برنامهٔ صبح'}) => {
      'id': 'p1',
      'domain': domain,
      'kind': domain == 'nutrition' ? 'weight_loss' : 'walking',
      'title': title,
      'status': 'active',
      'items': [
        {
          'key': 'i1',
          'name': domain == 'nutrition' ? 'نان، پنیر' : 'پیاده‌روی',
          'time': '07:00',
          'minutes': 30,
          'kcal': 120,
          'slot': 'breakfast'
        },
      ],
      'week': {'planned': 7, 'done': 3, 'percent': 43},
      'month': {'planned': 30, 'done': 10, 'percent': 33},
      'last_feedback': null,
    };

final _progress = {
  'programme': {'id': 'p1', 'title': 'برنامهٔ صبح'},
  'days': 30,
  'step': 7,
  'points': [
    {'day': '2026-12-01', 'sessions': 2, 'planned': 7},
    {'day': '2026-12-08', 'sessions': 5, 'planned': 7},
  ],
  'summary': {
    'sessions_done': 7,
    'sessions_planned': 14,
    'percent': 50,
    'week': {'planned': 7, 'done': 5, 'percent': 71},
    'month': {'planned': 30, 'done': 7, 'percent': 23},
  },
};

class _Fake extends LifestyleEnergyService {
  final List<Map<String, dynamic>> cards;
  final List<String> calls = [];

  _Fake({this.cards = const []});

  @override
  Future<ApiResponse<EnergyAccount>> fetchToday() async =>
      ApiResponse<EnergyAccount>(
          ok: true, data: EnergyAccount.fromJson(_today));

  @override
  Future<ApiResponse<ProgrammeList>> fetchProgrammes({String? domain}) async {
    calls.add('list:$domain');
    return ApiResponse<ProgrammeList>(
        ok: true, data: ProgrammeList.fromJson({'programmes': cards}));
  }

  @override
  Future<ApiResponse<ProgrammeProgress>> fetchProgrammeProgress(String id,
      {int days = 30}) async {
    calls.add('progress:$id:$days');
    return ApiResponse<ProgrammeProgress>(
        ok: true, data: ProgrammeProgress.fromJson(_progress));
  }

  @override
  Future<ApiResponse<Object>> sendProgrammeFeedback(
      String id, String rating) async {
    calls.add('feedback:$id:$rating');
    return ApiResponse<Object>(ok: true, data: true);
  }

  @override
  Future<ApiResponse<Object>> markProgrammeDone(String id, String item) async {
    calls.add('done:$id:$item');
    return ApiResponse<Object>(ok: true, data: true);
  }
}

String _fa(String key) => SediCopy.t(key, 'fa');

void main() {
  setUp(() => SediLocaleController.instance
      .debugResetForTest(to: SediLocaleRegistry.fa));

  group('programme DTO', () {
    test('reads the card, its items and the weekly / monthly percent', () {
      final p = ProgrammeCard.fromJson(_card('exercise'));
      expect(p.title, 'برنامهٔ صبح');
      expect(p.items.single.name, 'پیاده‌روی');
      expect(p.items.single.minutes, 30);
      expect(p.week.percent, 43);
      expect(p.month.done, 10);
      expect(p.active, isTrue);
    });

    test('odd or missing data never throws', () {
      expect(ProgrammeList.fromJson(null).programmes, isEmpty);
      expect(
          ProgrammeList.fromJson({
            'programmes': [
              {'x': 1}
            ]
          }).programmes,
          isEmpty);
      expect(ProgrammeProgress.fromJson('x').hasData, isFalse);
    });

    test('progress reads the points and the percent', () {
      final v = ProgrammeProgress.fromJson(_progress);
      expect(v.hasData, isTrue);
      expect(v.points.length, 2);
      expect(v.percent, 50);
      expect(v.week.percent, 71);
    });
  });

  group('nutrition page (R-149)', () {
    testWidgets(
        'only the «prepare your programme» box: no account card, no food suggestion card',
        (tester) async {
      final svc = _Fake();
      await tester
          .pumpWidget(MaterialApp(home: LifestyleNutritionPage(service: svc)));
      await tester.pumpAndSettle();
      expect(find.text(_fa('nutrition.programs.title')), findsOneWidget);
      expect(find.text(_fa('nutrition.account.title')), findsNothing);
      expect(find.text(_fa('nutrition.suggest.title')), findsNothing);
      expect(find.text(_fa('exercise.progress')), findsNothing);
      expect(svc.calls, ['list:nutrition']);
    });

    testWidgets('the talk button seeds the chat with the interview request',
        (tester) async {
      final sent = <String>[];
      final sub = Gate3UserMessageBus.instance.stream.listen(sent.add);
      await tester.pumpWidget(
          MaterialApp(home: LifestyleNutritionPage(service: _Fake())));
      await tester.pumpAndSettle();
      await tester.tap(find.text(_fa('nutrition.programs.talk')));
      await tester.pumpAndSettle();
      expect(sent.single, _fa('nutrition.seed.program'));
      sub.cancel();
    });

    testWidgets(
        'a prepared programme shows in its own card: name, how to run it, feedback, talk, own chart',
        (tester) async {
      final svc = _Fake(cards: [_card('nutrition', title: 'کاهش وزن ملایم')]);
      final sent = <String>[];
      final sub = Gate3UserMessageBus.instance.stream.listen(sent.add);
      await tester
          .pumpWidget(MaterialApp(home: LifestyleNutritionPage(service: svc)));
      await tester.pumpAndSettle();
      expect(find.text('کاهش وزن ملایم'), findsOneWidget);
      expect(find.text(_fa('programme.items.title')), findsOneWidget);
      expect(find.text('نان، پنیر'), findsOneWidget);
      for (final r in ['easy', 'ok', 'hard', 'unsuitable', 'pain']) {
        expect(find.text(_fa('programme.rating.$r')), findsOneWidget);
      }
      expect(find.text(_fa('programme.chart')), findsOneWidget);
      await tester.ensureVisible(find.text(_fa('programme.rating.hard')));
      await tester.tap(find.text(_fa('programme.rating.hard')));
      await tester.pumpAndSettle();
      expect(svc.calls, contains('feedback:p1:hard'));
      await tester.ensureVisible(find.text(_fa('programme.done')));
      await tester.tap(find.text(_fa('programme.done')));
      await tester.pumpAndSettle();
      expect(svc.calls, contains('done:p1:i1'));
      await tester.ensureVisible(find.text(_fa('programme.talk')));
      await tester.tap(find.text(_fa('programme.talk')));
      await tester.pumpAndSettle();
      expect(sent.single,
          _fa('programme.seed').replaceAll('{title}', 'کاهش وزن ملایم'));
      sub.cancel();
    });
  });

  group('exercise page (R-149)', () {
    testWidgets(
        'the progress chart card sits INSIDE the professional box; nothing outside it',
        (tester) async {
      await tester.pumpWidget(
          MaterialApp(home: LifestyleExercisePage(service: _Fake())));
      await tester.pumpAndSettle();
      expect(find.text(_fa('exercise.progress')), findsOneWidget);
      final box = find.ancestor(
          of: find.text(_fa('exercise.proBox.title')),
          matching: find.byType(SediSoftCard));
      expect(
          find.descendant(
              of: box, matching: find.text(_fa('exercise.progress'))),
          findsOneWidget);
    });

    testWidgets(
        'a prepared exercise programme shows as its own card inside the professional box',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
          home: LifestyleExercisePage(
              service: _Fake(cards: [_card('exercise')]))));
      await tester.pumpAndSettle();
      final box = find.ancestor(
          of: find.text(_fa('exercise.proBox.title')),
          matching: find.byType(SediSoftCard));
      expect(find.descendant(of: box, matching: find.text('برنامهٔ صبح')),
          findsOneWidget);
    });
  });

  group('programme chart page (R-148 / R-149)', () {
    testWidgets(
        'the PDF export is INSIDE the chart card and says it is coming soon',
        (tester) async {
      final svc = _Fake();
      await tester.pumpWidget(MaterialApp(
          home: LifestyleProgrammeProgressPage(
              programmeId: 'p1', title: 'برنامهٔ صبح', service: svc)));
      await tester.pumpAndSettle();
      expect(svc.calls, ['progress:p1:30']);
      final chart = find.ancestor(
          of: find.text(_fa('programme.chart.title')),
          matching: find.byType(SediSoftCard));
      expect(
          find.descendant(
              of: chart, matching: find.text(_fa('programme.export'))),
          findsOneWidget);
      expect(
          find.text(_fa('programme.chart.sessions')
              .replaceAll('{done}', '۷')
              .replaceAll('{planned}', '۱۴')),
          findsOneWidget);
      await tester.tap(find.text(_fa('programme.export')));
      await tester.pump();
      expect(find.text(_fa('programme.export.soon')), findsOneWidget);
    });
  });

  test(
      'every programme key exists in three languages with the same placeholders',
      () {
    for (final k in [
      'programme.items.title',
      'programme.week',
      'programme.month',
      'programme.kcal',
      'programme.paused',
      'programme.done',
      'programme.feedback.title',
      'programme.rating.easy',
      'programme.rating.ok',
      'programme.rating.hard',
      'programme.rating.unsuitable',
      'programme.rating.pain',
      'programme.talk',
      'programme.seed',
      'programme.chart',
      'programme.chart.title',
      'programme.chart.sessions',
      'programme.export',
      'programme.export.soon',
    ]) {
      final fa = SediCopy.t(k, 'fa'),
          ar = SediCopy.t(k, 'ar'),
          en = SediCopy.t(k, 'en');
      expect([fa, ar, en].every((v) => v.isNotEmpty && v != k), isTrue,
          reason: k);
      final ph = RegExp(r'\{[a-z]+\}');
      expect(ph.allMatches(fa).map((m) => m.group(0)).toSet(),
          ph.allMatches(en).map((m) => m.group(0)).toSet(),
          reason: k);
      expect(ph.allMatches(ar).map((m) => m.group(0)).toSet(),
          ph.allMatches(en).map((m) => m.group(0)).toSet(),
          reason: k);
    }
  });

  // R-150 plain seed: the wish carries no instruction for Sedi and no kind of exercise - she gathers everything in the conversation.
  test('R-150 plain seed: programme wishes are one plain sentence in every language', () {
    for (final key in ['nutrition.seed.program', 'exercise.seed.pro']) {
      for (final lang in ['fa', 'ar', 'en']) {
        final text = SediCopy.t(key, lang);
        expect(text.length < 70, true, reason: '\$key[\$lang] must stay one short wish');
        for (final banned in ['فوراً', 'اول بپرس', 'مناسب خودم', 'فیزیوتراپی', 'باشگاه', 'physio', 'gym', 'first ask', 'at once', 'علاج طبيعي', 'نادٍ', 'فورًا']) {
          expect(text.contains(banned), false, reason: '\$key[\$lang] must not contain \$banned');
        }
      }
    }
  });
}
