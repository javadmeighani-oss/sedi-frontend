import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sedi_app/core/copy/sedi_copy.dart';
import 'package:sedi_app/core/locale/sedi_locale_controller.dart';
import 'package:sedi_app/core/locale/sedi_locale_registry.dart';
import 'package:sedi_app/core/network/api_error.dart';
import 'package:sedi_app/core/network/api_response.dart';
import 'package:sedi_app/data/dto/lifestyle/energy_account_dto.dart';
import 'package:sedi_app/data/dto/lifestyle/programme_dto.dart';
import 'package:sedi_app/features/gate3_interactive/presentation/gate3_user_message_bus.dart';
import 'package:sedi_app/features/lifestyle/presentation/pages/lifestyle_exercise_page.dart';
import 'package:sedi_app/features/lifestyle/presentation/pages/lifestyle_progress_page.dart';
import 'package:sedi_app/services/lifestyle/lifestyle_energy_service.dart';

final _todayJson = {
  'energy': {'state': 'ok', 'goal_effective': 'lose', 'low': 1600, 'high': 2000},
  'account': {
    'intake': {'eaten_kcal': 900, 'left_to_low': 700, 'left_to_high': 1100, 'status': 'below'},
    'burn': {'target_kcal': 300, 'done_kcal': 100, 'left_kcal': 200},
    'burn_options': [
      {'activity': 'walking', 'name': 'پیاده‌روی', 'minutes': 40},
      {'activity': 'rope', 'name': 'طناب‌زدن', 'minutes': 15},
    ],
  },
  'energy_line': 'امروز یک حرکت کوچک کافی است',
  'coach': 'یک پیاده‌روی نرم بعد از شام',
  'week': {'percent': 40},
  'path_stage': 2,
};

final _progressJson = {
  'days': 30,
  'step': 1,
  'points': [
    {'day': '2026-12-01', 'burn_kcal': 120, 'minutes': 30, 'weight_known_kg': 82.0, 'energy_avg': 3},
    {'day': '2026-12-02', 'burn_kcal': 0, 'minutes': 0, 'weight_known_kg': 82.0},
    {'day': '2026-12-03', 'burn_kcal': 200, 'minutes': 45, 'weight_known_kg': 81.4, 'energy_avg': 4},
  ],
  'summary': {'burn_kcal': 320, 'active_days': 2, 'weight_change_kg': -0.6},
};

class _FakeService extends LifestyleEnergyService {
  final Map<String, dynamic> today;
  final List<String> calls = [];
  bool reportOk = true;

  _FakeService({Map<String, dynamic>? today}) : today = today ?? _todayJson;

  @override
  Future<ApiResponse<EnergyAccount>> fetchToday() async => ApiResponse<EnergyAccount>(ok: true, data: EnergyAccount.fromJson(today));

  @override
  Future<ApiResponse<ProgrammeList>> fetchProgrammes({String? domain}) async => ApiResponse<ProgrammeList>(ok: true, data: const ProgrammeList());

  @override
  Future<ApiResponse<ProgressView>> fetchProgress(int days) async {
    calls.add('progress:$days');
    return ApiResponse<ProgressView>(ok: true, data: ProgressView.fromJson(_progressJson));
  }

  @override
  Future<ApiResponse<Object>> report({String? activity, int? minutes, int? energyBefore, int? energyAfter}) async {
    calls.add('report:$activity:$minutes:$energyBefore');
    if (!reportOk) {
      return ApiResponse<Object>(ok: false, error: ApiError(code: 'X', message: 'x'), statusCode: 500);
    }
    return ApiResponse<Object>(ok: true, data: true);
  }
}

Widget _host(Widget page) => MaterialApp(home: page);

void main() {
  setUp(() => SediLocaleController.instance.debugResetForTest(to: SediLocaleRegistry.fa));

  group('progress DTO', () {
    test('reads points, summary and the mean energy level', () {
      final v = ProgressView.fromJson(_progressJson);
      expect(v.hasData, isTrue);
      expect(v.points.length, 3);
      expect(v.weightChangeKg, closeTo(-0.6, 1e-9));
      expect(v.activeDays, 2);
      expect(v.energyAvg, closeTo(3.5, 1e-9));
      expect(v.avgBurnPerDay, 11);
    });

    test('empty or odd data never throws and shows no chart', () {
      expect(ProgressView.fromJson(null).hasData, isFalse);
      expect(ProgressView.fromJson({'points': 'x'}).points, isEmpty);
    });
  });

  group('exercise page', () {
    testWidgets('shows the goal, real burn options and the programme slots', (tester) async {
      final svc = _FakeService();
      await tester.pumpWidget(_host(LifestyleExercisePage(service: svc)));
      await tester.pumpAndSettle();
      expect(find.text('پیاده‌روی'), findsOneWidget);
      expect(find.text('طناب‌زدن'), findsOneWidget);
      expect(find.text('یک پیاده‌روی نرم بعد از شام'), findsOneWidget);
    });

    testWidgets('two separate boxes; the professional box only invites to talk to Sedi, no cards, no manual setup (R-145)', (tester) async {
      final svc = _FakeService();
      final sent = <String>[];
      final sub = Gate3UserMessageBus.instance.stream.listen(sent.add);
      await tester.pumpWidget(_host(LifestyleExercisePage(service: svc)));
      await tester.pumpAndSettle();
      expect(find.text(SediCopy.t('exercise.daily.title', 'fa')), findsOneWidget);
      expect(find.text(SediCopy.t('exercise.proBox.title', 'fa')), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text(SediCopy.t('exercise.soon', 'fa')), findsNothing);
      expect(find.text(SediCopy.t('exercise.physio', 'fa')), findsNothing);
      expect(find.text(SediCopy.t('exercise.pro', 'fa')), findsNothing);
      expect(find.text(SediCopy.t('exercise.proBox.hint', 'fa')), findsOneWidget);
      await tester.ensureVisible(find.text(SediCopy.t('exercise.proBox.talk', 'fa')));
      await tester.tap(find.text(SediCopy.t('exercise.proBox.talk', 'fa')));
      await tester.pumpAndSettle();
      expect(sent.single, SediCopy.t('exercise.seed.pro', 'fa'));
      sub.cancel(); // not awaited: a real future inside a widget test would wait on the fake clock
    });

    testWidgets('the daily box always offers «talk to Sedi» (active and withheld states), not duplicated in needs', (tester) async {
      final sent = <String>[];
      final sub = Gate3UserMessageBus.instance.stream.listen(sent.add);
      await tester.pumpWidget(_host(LifestyleExercisePage(service: _FakeService())));
      await tester.pumpAndSettle();
      final talk = find.text(SediCopy.t('exercise.daily.talk', 'fa'));
      await tester.ensureVisible(talk);
      await tester.tap(talk);
      await tester.pumpAndSettle();
      expect(sent.single, SediCopy.t('exercise.seed.daily', 'fa'));
      sub.cancel(); // not awaited: a real future inside a widget test would wait on the fake clock
      await tester.pumpWidget(_host(LifestyleExercisePage(key: UniqueKey(), service: _FakeService(today: {'energy': {'state': 'needs'}, 'energy_line': 'x'}))));
      await tester.pumpAndSettle();
      expect(find.text(SediCopy.t('exercise.daily.talk', 'fa')), findsNothing);
      expect(find.text(SediCopy.t('exercise.needsBtn', 'fa')), findsOneWidget);
    });

    testWidgets('tap an option then «done» logs activity + minutes in the same ledger', (tester) async {
      final svc = _FakeService();
      await tester.pumpWidget(_host(LifestyleExercisePage(service: svc)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('پیاده‌روی'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(SediCopy.t('exercise.done', 'fa')).first);
      await tester.pumpAndSettle();
      expect(svc.calls, contains('report:walking:40:null'));
    });

    testWidgets('energy chip reports the energy before exercise', (tester) async {
      final svc = _FakeService();
      await tester.pumpWidget(_host(LifestyleExercisePage(service: svc)));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('۴'));
      await tester.tap(find.text('۴'));
      await tester.pumpAndSettle();
      expect(svc.calls, contains('report:null:null:4'));
    });

    testWidgets('withheld state shows no numbers and no options', (tester) async {
      final svc = _FakeService(today: {
        'energy': {'state': 'withheld'},
        'energy_line': 'امروز عدد نمی‌دهم',
        'account': {
          'burn_options': [
            {'name': 'پیاده‌روی', 'minutes': 40},
          ],
        },
      });
      await tester.pumpWidget(_host(LifestyleExercisePage(service: svc)));
      await tester.pumpAndSettle();
      expect(find.text('امروز عدد نمی‌دهم'), findsOneWidget);
      expect(find.text('پیاده‌روی'), findsNothing);
    });
  });

  group('progress page', () {
    testWidgets('draws the chart card with legend and three stat tiles', (tester) async {
      final svc = _FakeService();
      await tester.pumpWidget(_host(LifestyleProgressPage(service: svc)));
      await tester.pumpAndSettle();
      expect(svc.calls, contains('progress:30'));
      expect(find.text(SediCopy.t('progress.legend.burn', 'fa')), findsOneWidget);
      expect(find.text(SediCopy.t('progress.legend.weight', 'fa')), findsOneWidget);
      expect(find.text(SediCopy.t('progress.stat.weight', 'fa')), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);
    });

    testWidgets('changing the range reloads the ledger', (tester) async {
      final svc = _FakeService();
      await tester.pumpWidget(_host(LifestyleProgressPage(service: svc)));
      await tester.pumpAndSettle();
      await tester.tap(find.text(SediCopy.t('progress.range', 'fa').replaceAll('{n}', '۷')));
      await tester.pumpAndSettle();
      expect(svc.calls, contains('progress:7'));
    });
  });

  group('copy', () {
    test('every exercise/progress key exists in three languages', () {
      for (final k in const [
        'exercise.title', 'exercise.goal', 'exercise.left', 'exercise.reached', 'exercise.options.title', 'exercise.done',
        'exercise.notNow', 'exercise.energy.title', 'exercise.physio', 'exercise.pro', 'exercise.soon', 'exercise.progress',
        'exercise.daily.title', 'exercise.proBox.title', 'exercise.proBox.hint', 'exercise.proBox.talk', 'exercise.seed.pro', 'exercise.daily.talk', 'exercise.seed.daily',
        'progress.title', 'progress.chart.title', 'progress.legend.burn', 'progress.legend.weight', 'progress.see.empty',
      ]) {
        for (final l in const ['fa', 'ar', 'en']) {
          expect(SediCopy.t(k, l).isNotEmpty, isTrue, reason: '$k/$l');
        }
      }
    });
  });
}
