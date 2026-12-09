// R-168 (Javad 2026-12-09): the programme page = TOP box (chart, PDF export, talk, menu) + ONLY today's steps with their explanations + the past days as small
// ticked / not-ticked boxes; the menu renames, deletes (confirm, soft on the server) and edits the programme with Sedi.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sedi_app/core/copy/sedi_copy.dart';
import 'package:sedi_app/core/locale/sedi_locale_controller.dart';
import 'package:sedi_app/core/locale/sedi_locale_registry.dart';
import 'package:sedi_app/core/network/api_response.dart';
import 'package:sedi_app/data/dto/lifestyle/programme_dto.dart';
import 'package:sedi_app/features/gate3_interactive/presentation/gate3_user_message_bus.dart';
import 'package:sedi_app/features/lifestyle/presentation/pages/lifestyle_programme_detail_page.dart';
import 'package:sedi_app/services/lifestyle/lifestyle_energy_service.dart';

final _wednesday = DateTime(2026, 12, 9); // weekday 3

Map<String, dynamic> _card() => {
      'id': 'p1',
      'domain': 'exercise',
      'kind': 'home',
      'title': 'تمرینات صبحگاهی',
      'status': 'active',
      'note': 'توضیح برنامهٔ امروز',
      'items': [
        {
          'key': 'a1',
          'name': 'پلانک',
          'minutes': 10,
          'kcal': 40,
          'days': [1, 3, 5],
          'how': 'شکم را سفت نگه دار',
          'log': [
            {'day': '2026-12-02', 'state': 'done'},
            {'day': '2026-12-04', 'state': 'skipped', 'reason': 'tired'},
            {'day': '2026-12-07', 'state': 'missed'},
            {'day': '2026-12-09', 'state': 'today'},
          ],
        },
        {
          'key': 'a2',
          'name': 'اسکات شنبه',
          'minutes': 12,
          'kcal': 50,
          'days': [6],
          'how': 'زانوها را از پنجه جلوتر نبر',
          'log': [
            {'day': '2026-12-05', 'state': 'done'},
          ],
        },
      ],
      'week': {'planned': 3, 'done': 1, 'percent': 33},
      'month': {'planned': 9, 'done': 3, 'percent': 33},
    };

class _Fake extends LifestyleEnergyService {
  final List<String> calls = [];
  bool renameOk = true;
  bool deleteOk = true;

  @override
  Future<ApiResponse<ProgrammeList>> fetchProgrammes({String? domain}) async =>
      ApiResponse<ProgrammeList>(ok: true, data: ProgrammeList.fromJson({'programmes': [_card()]}));

  @override
  Future<ApiResponse<ProgrammeNutrition>> fetchProgrammeNutrition(String id) async =>
      ApiResponse<ProgrammeNutrition>(ok: true, data: ProgrammeNutrition.fromJson({'status': 'none'}));

  @override
  Future<ApiResponse<Object>> renameProgramme(String id, String title) async {
    calls.add('rename:$id:$title');
    return renameOk ? ApiResponse<Object>(ok: true, data: true) : ApiResponse<Object>(ok: false, data: null);
  }

  @override
  Future<ApiResponse<Object>> deleteProgramme(String id) async {
    calls.add('delete:$id');
    return deleteOk ? ApiResponse<Object>(ok: true, data: true) : ApiResponse<Object>(ok: false, data: null);
  }
}

String _fa(String k) => SediCopy.t(k, 'fa');

void main() {
  setUp(() => SediLocaleController.instance.debugResetForTest(to: SediLocaleRegistry.fa));

  Future<_Fake> open(WidgetTester tester) async {
    final svc = _Fake();
    await tester.binding.setSurfaceSize(const Size(420, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: LifestyleProgrammeDetailPage(programmeId: 'p1', title: 'تمرینات صبحگاهی', service: svc, today: _wednesday),
    ));
    await tester.pumpAndSettle();
    return svc;
  }

  testWidgets('only today\'s step is shown, with its explanation; the other weekday\'s step is not', (tester) async {
    await open(tester);
    expect(find.text('پلانک'), findsOneWidget);
    expect(find.text('شکم را سفت نگه دار'), findsOneWidget);
    expect(find.text('توضیح برنامهٔ امروز'), findsOneWidget);
    expect(find.text('اسکات شنبه'), findsNothing); // planned on Saturday only
    expect(find.text('زانوها را از پنجه جلوتر نبر'), findsNothing);
    expect(find.text(_fa('programme.done')), findsOneWidget);
  });

  testWidgets('the top box (chart, export, talk) is above today; the past days are ticked / not ticked boxes', (tester) async {
    await open(tester);
    final chart = tester.getTopLeft(find.text(_fa('programme.chart'))).dy;
    final export = tester.getTopLeft(find.text(_fa('programme.export'))).dy;
    final talk = tester.getTopLeft(find.text(_fa('programme.talk'))).dy;
    final today = tester.getTopLeft(find.text(_fa('programme.today.title'))).dy;
    final past = tester.getTopLeft(find.text(_fa('programme.past.title'))).dy;
    expect(chart < today && export < today && talk < today && today < past, isTrue);
    for (final key in ['past-2026-12-02-done', 'past-2026-12-04-notdone', 'past-2026-12-05-done', 'past-2026-12-07-notdone']) {
      expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
    }
    expect(find.byKey(const ValueKey('past-2026-12-09-notdone')), findsNothing); // today is not a past day
    expect(find.textContaining(_fa('programme.log.missed')), findsNothing); // no word chips any more
  });

  testWidgets('a day with nothing planned says so kindly', (tester) async {
    final svc = _Fake();
    await tester.binding.setSurfaceSize(const Size(420, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: LifestyleProgrammeDetailPage(programmeId: 'p1', title: 't', service: svc, today: DateTime(2026, 12, 8)), // Tuesday: nothing planned
    ));
    await tester.pumpAndSettle();
    expect(find.text(_fa('programme.today.none')), findsOneWidget);
    expect(find.text('پلانک'), findsNothing);
  });

  Future<void> openMenu(WidgetTester tester, String key) async {
    await tester.tap(find.byIcon(Icons.more_horiz_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_fa(key)));
    await tester.pumpAndSettle();
  }

  testWidgets('rename: the dialog sends the new name and the page shows it', (tester) async {
    final svc = await open(tester);
    await openMenu(tester, 'programme.menu.rename');
    await tester.enterText(find.byType(TextField), 'ورزش صبح');
    await tester.tap(find.text(_fa('programme.rename.save')));
    await tester.pumpAndSettle();
    expect(svc.calls, contains('rename:p1:ورزش صبح'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('rename: cancel or an unchanged name sends nothing; a refusal says so', (tester) async {
    final svc = await open(tester);
    await openMenu(tester, 'programme.menu.rename');
    await tester.tap(find.text(_fa('programme.rename.cancel')));
    await tester.pumpAndSettle();
    await openMenu(tester, 'programme.menu.rename');
    await tester.tap(find.text(_fa('programme.rename.save'))); // the name was not changed
    await tester.pumpAndSettle();
    expect(svc.calls, isEmpty);
    svc.renameOk = false;
    await openMenu(tester, 'programme.menu.rename');
    await tester.enterText(find.byType(TextField), 'نام تازه');
    await tester.tap(find.text(_fa('programme.rename.save')));
    await tester.pumpAndSettle();
    expect(find.text(_fa('programme.rename.failed')), findsOneWidget);
  });

  testWidgets('delete: asks first, then deletes and leaves the page with a true result', (tester) async {
    final svc = _Fake();
    bool? result;
    await tester.binding.setSurfaceSize(const Size(420, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (ctx) => TextButton(
          onPressed: () async => result = await Navigator.of(ctx).push<bool>(MaterialPageRoute<bool>(
            builder: (_) => LifestyleProgrammeDetailPage(programmeId: 'p1', title: 'تمرینات صبحگاهی', service: svc, today: _wednesday),
          )),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await openMenu(tester, 'programme.menu.delete');
    expect(find.text(_fa('programme.delete.title')), findsOneWidget);
    expect(svc.calls, isEmpty); // nothing yet: the user must confirm
    await tester.tap(find.text(_fa('programme.delete.confirm')));
    await tester.pumpAndSettle();
    expect(svc.calls, ['delete:p1']);
    expect(result, isTrue);
    expect(find.text('open'), findsOneWidget); // back on the list behind
  });

  testWidgets('delete: «cancel» deletes nothing and a failed delete keeps the page', (tester) async {
    final svc = await open(tester);
    await openMenu(tester, 'programme.menu.delete');
    await tester.tap(find.text(_fa('programme.rename.cancel')));
    await tester.pumpAndSettle();
    expect(svc.calls, isEmpty);
    svc.deleteOk = false;
    await openMenu(tester, 'programme.menu.delete');
    await tester.tap(find.text(_fa('programme.delete.confirm')));
    await tester.pumpAndSettle();
    expect(svc.calls, ['delete:p1']);
    expect(find.text(_fa('programme.delete.failed')), findsOneWidget);
    expect(find.text('پلانک'), findsOneWidget); // still here
  });

  testWidgets('edit with Sedi opens the chat with the programme name', (tester) async {
    await open(tester);
    final sent = <String>[];
    final sub = Gate3UserMessageBus.instance.stream.listen(sent.add);
    addTearDown(sub.cancel);
    await openMenu(tester, 'programme.menu.edit');
    await tester.pump();
    expect(sent, [_fa('programme.edit.seed').replaceAll('{title}', 'تمرینات صبحگاهی')]);
  });

  test('every new key exists in three languages with the same placeholders', () {
    const keys = [
      'programme.today.title', 'programme.today.none', 'programme.past.title', 'programme.past.done', 'programme.past.notdone',
      'programme.menu.rename', 'programme.menu.delete', 'programme.menu.edit', 'programme.menu.tooltip', 'programme.rename.title', 'programme.rename.save',
      'programme.rename.cancel', 'programme.rename.failed', 'programme.delete.title', 'programme.delete.body', 'programme.delete.confirm',
      'programme.delete.done', 'programme.delete.failed', 'programme.edit.seed',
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
