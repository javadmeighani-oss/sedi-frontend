// R-162 (Javad 2026-12-08): the Fitness page is ONE «talk to Sedi» box with its explanation; the programmes built with Sedi are listed under it (a merged
// plan = ONE tile) and open into the moves / meals with how-to and the done / not-done tick.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sedi_app/core/copy/sedi_copy.dart';
import 'package:sedi_app/core/locale/sedi_locale_controller.dart';
import 'package:sedi_app/core/locale/sedi_locale_registry.dart';
import 'package:sedi_app/core/network/api_response.dart';
import 'package:sedi_app/data/dto/lifestyle/programme_dto.dart';
import 'package:sedi_app/features/gate3_interactive/presentation/gate3_user_message_bus.dart';
import 'package:sedi_app/features/lifestyle/presentation/pages/lifestyle_fitness_page.dart';
import 'package:sedi_app/services/lifestyle/lifestyle_energy_service.dart';

Map<String, dynamic> _card(String id, String domain, String title, {String group = '', String itemKey = 'a1', String itemName = 'پلانک', String how = ''}) => {
      'id': id,
      'domain': domain,
      'title': title,
      'status': 'active',
      if (group.isNotEmpty) 'group': group,
      'items': [
        {
          'key': itemKey,
          'name': itemName,
          'time': '07:00',
          'minutes': 10,
          'kcal': 40,
          'days': [1, 2, 3, 4, 5, 6, 7], // every day: the page lists only TODAY's moves, so a fixed weekday made this test pass or fail by the calendar (R-104)
          'how': how,
          'log': <Map<String, dynamic>>[],
        },
      ],
      'week': {'planned': 2, 'done': 1, 'percent': 50},
      'month': {'planned': 8, 'done': 4, 'percent': 50},
    };

class _Fake extends LifestyleEnergyService {
  final List<Map<String, dynamic>> cards;
  final List<String> calls = [];

  _Fake({this.cards = const []});

  @override
  Future<ApiResponse<ProgrammeList>> fetchProgrammes({String? domain}) async =>
      ApiResponse<ProgrammeList>(ok: true, data: ProgrammeList.fromJson({'programmes': cards}));

  @override
  Future<ApiResponse<ProgrammeNutrition>> fetchProgrammeNutrition(String id) async =>
      ApiResponse<ProgrammeNutrition>(ok: true, data: ProgrammeNutrition.fromJson({'status': 'none'}));

  @override
  Future<ApiResponse<Object>> sendProgrammeFeedback(String id, String rating) async {
    calls.add('feedback:$id:$rating');
    return ApiResponse<Object>(ok: true, data: true);
  }

  @override
  Future<ApiResponse<Object>> markProgrammeDone(String id, String item) async {
    calls.add('done:$id:$item');
    return ApiResponse<Object>(ok: true, data: true);
  }
}

String _fa(String k) => SediCopy.t(k, 'fa');

void main() {
  setUp(() => SediLocaleController.instance.debugResetForTest(to: SediLocaleRegistry.fa));

  test('DTO keeps how and group, odd data never throws', () {
    final p = ProgrammeCard.fromJson(_card('p1', 'exercise', 't', group: 'g1', how: 'آرام انجام بده.'));
    expect(p.group, 'g1');
    expect(p.items.single.how, 'آرام انجام بده.');
    expect(ProgrammeItem.fromJson({'key': 'a', 'how': 5}).how, '');
    expect(ProgrammeCard.fromJson({'id': 'x'}).group, '');
  });

  testWidgets('one talk box with the explanation; the old sub-fields are gone', (tester) async {
    final sent = <String>[];
    final sub = Gate3UserMessageBus.instance.stream.listen(sent.add);
    addTearDown(sub.cancel);
    await tester.pumpWidget(MaterialApp(home: LifestyleFitnessPage(service: _Fake())));
    await tester.pumpAndSettle();
    expect(find.text(_fa('fitness.talk.title')), findsOneWidget);
    expect(find.text(_fa('fitness.talk.hint')), findsOneWidget);
        expect(find.text(_fa('fitness.list.empty')), findsOneWidget);
    await tester.tap(find.text(_fa('fitness.talk.title')));
    await tester.pump();
    expect(sent.single, _fa('fitness.seed'));
  });

  testWidgets('a merged plan is ONE tile; singles keep their own tile', (tester) async {
    final svc = _Fake(cards: [
      _card('e1', 'exercise', 'برنامهٔ صبحگاهی', group: 'g1'),
      _card('n1', 'nutrition', 'تغذیهٔ همراه', group: 'g1', itemKey: 'm1', itemName: 'صبحانه'),
      _card('n2', 'nutrition', 'برنامهٔ غذایی مستقل', itemKey: 'm2', itemName: 'ناهار'),
    ]);
    await tester.pumpWidget(MaterialApp(home: LifestyleFitnessPage(service: svc)));
    await tester.pumpAndSettle();
    expect(find.text('برنامهٔ صبحگاهی'), findsOneWidget);
    expect(find.text('تغذیهٔ همراه'), findsNothing); // folded into the merged tile
    expect(find.text('برنامهٔ غذایی مستقل'), findsOneWidget);
    expect(find.textContaining(_fa('fitness.tile.merged')), findsOneWidget);
  });

  testWidgets('opening a merged plan shows the training AND the meals with how-to, and a meal tick reaches its own programme', (tester) async {
    final svc = _Fake(cards: [
      _card('e1', 'exercise', 'برنامهٔ صبحگاهی', group: 'g1', how: 'کمر را صاف نگه دار.'),
      _card('n1', 'nutrition', 'تغذیهٔ همراه', group: 'g1', itemKey: 'm1', itemName: 'صبحانه', how: 'آهسته بخور.'),
    ]);
    await tester.binding.setSurfaceSize(const Size(420, 3200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: LifestyleFitnessPage(service: svc)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('برنامهٔ صبحگاهی'));
    await tester.pumpAndSettle();
    expect(find.text('پلانک'), findsOneWidget);
    expect(find.text('صبحانه'), findsOneWidget);
    expect(find.text('کمر را صاف نگه دار.'), findsOneWidget);
    expect(find.text('آهسته بخور.'), findsOneWidget);
    expect(find.text(_fa('programme.chart')), findsNWidgets(2)); // one per programme of the plan
    // Two «done» buttons (training + meal); the second one belongs to the nutrition programme.
    final done = find.text(_fa('programme.done'));
    expect(done, findsNWidgets(2));
    await tester.ensureVisible(done.last);
    await tester.tap(done.last);
    await tester.pumpAndSettle();
    expect(svc.calls, contains('done:n1:m1'));
  });

  testWidgets('the folded nutrition programme keeps its own feedback and chart; the merged percent is done/planned, not an average', (tester) async {
    Map<String, dynamic> withWeek(Map<String, dynamic> c, int planned, int done) => {...c, 'week': {'planned': planned, 'done': done, 'percent': (done * 100 / planned).round()}};
    final svc = _Fake(cards: [
      withWeek(_card('e1', 'exercise', 'برنامهٔ صبحگاهی', group: 'g1'), 1, 1),
      withWeek(_card('n1', 'nutrition', 'تغذیهٔ همراه', group: 'g1', itemKey: 'm1', itemName: 'صبحانه'), 21, 0),
    ]);
    await tester.binding.setSurfaceSize(const Size(420, 4200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: LifestyleFitnessPage(service: svc)));
    await tester.pumpAndSettle();
    expect(find.textContaining(SediCopy.t('programme.week', 'fa').replaceAll('{n}', '۵')), findsOneWidget); // 1 of 22 = 5%, not 50%
    await tester.tap(find.text('برنامهٔ صبحگاهی'));
    await tester.pumpAndSettle();
    expect(find.text(_fa('programme.chart')), findsNWidgets(2));
    final easy = find.text(_fa('programme.rating.easy'));
    expect(easy, findsNWidgets(2));
    await tester.ensureVisible(easy.first); // the folded programme's controls come before the lead's
    await tester.tap(easy.first);
    await tester.pumpAndSettle();
    expect(svc.calls, contains('feedback:n1:easy'));
  });
}
