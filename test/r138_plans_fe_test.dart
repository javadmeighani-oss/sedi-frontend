import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sedi_app/core/copy/sedi_copy.dart';
import 'package:sedi_app/core/locale/sedi_locale_controller.dart';
import 'package:sedi_app/core/locale/sedi_locale_registry.dart';
import 'package:sedi_app/core/network/api_response.dart';
import 'package:sedi_app/core/plans/plan_limit_box.dart';
import 'package:sedi_app/core/theme/sedi_soft.dart';
import 'package:sedi_app/data/dto/plans/plans_dto.dart';
import 'package:sedi_app/features/plans/presentation/pages/pay_page.dart';
import 'package:sedi_app/features/plans/presentation/pages/plans_page.dart';
import 'package:sedi_app/features/plans/presentation/pages/usage_page.dart';
import 'package:sedi_app/services/plans/plans_service.dart';

class _FakePlans extends PlansService {
  final PlansCatalog catalog;
  final UsageView usage;

  _FakePlans(this.catalog, this.usage);

  @override
  Future<ApiResponse<PlansCatalog>> fetchCatalog(String language) async =>
      ApiResponse<PlansCatalog>(ok: true, data: catalog);

  @override
  Future<ApiResponse<UsageView>> fetchUsage(String language) async =>
      ApiResponse<UsageView>(ok: true, data: usage);
}

final _catalogJson = {
  'plans': [
    {'id': 'free', 'name': 'رایگان', 'daily_limit': 3, 'unlimited': false, 'price_rial': {}},
    {'id': 'plus', 'name': 'پلن پلاس', 'daily_limit': 10, 'unlimited': false, 'price_rial': {}},
    {'id': 'pro', 'name': 'پلن پرو', 'daily_limit': null, 'unlimited': true, 'price_rial': {}},
  ],
  'free_kinds': ['chat', 'voice_message'],
};

final _usageJson = {
  'plan': 'free',
  'plan_name': 'رایگان',
  'daily_limit': 3,
  'unlimited': false,
  'used_today': 2,
  'remaining_today': 1,
  'used_this_month': 14,
  'metering_on': false,
  'enforcement_on': false,
};

void main() {
  setUp(() => SediLocaleController.instance.debugResetForTest(to: SediLocaleRegistry.fa));

  group('DTOs', () {
    test('catalog parsing keeps the three plans and blank prices', () {
      final c = PlansCatalog.fromJson(_catalogJson);
      expect(c.plans.map((p) => p.id), ['free', 'plus', 'pro']);
      expect(c.byId('pro')!.unlimited, isTrue);
      expect(c.byId('pro')!.dailyLimit, isNull);
      expect(c.byId('plus')!.dailyLimit, 10);
      expect(c.plans.every((p) => !p.hasPrice), isTrue);
      expect(c.freeKinds, contains('chat'));
    });

    test('odd or missing fields never throw', () {
      expect(PlansCatalog.fromJson(null).plans, isEmpty);
      expect(PlansCatalog.fromJson('x').plans, isEmpty);
      final u = UsageView.fromJson(<String, dynamic>{});
      expect(u.plan, 'free');
      expect(u.usedToday, 0);
      expect(u.unlimited, isTrue);
      expect(u.usedFraction, 0);
    });

    test('usage fraction is bounded 0..1', () {
      final u = UsageView.fromJson(_usageJson);
      expect(u.usedFraction, closeTo(2 / 3, 1e-9));
      final over = UsageView.fromJson({..._usageJson, 'used_today': 9});
      expect(over.usedFraction, 1.0);
    });
  });

  group('limit box (429)', () {
    final body = <String, dynamic>{
      'detail': 'PLAN_LIMIT_REACHED',
      'plan': 'free',
      'message_key': 'plans.limit.free',
      'messages': {'fa': 'پیام فارسی', 'ar': 'رسالة', 'en': 'English message'},
      'cta': {
        'upgrade': {'fa': 'ارتقای پلن', 'ar': 'ترقية', 'en': 'Upgrade plan'},
        'later': {'fa': 'بعداً', 'ar': 'لاحقًا', 'en': 'Maybe later'},
      },
    };

    test('only HTTP 429 with the two stable codes is a limit body', () {
      expect(PlanLimitBox.isLimitBody(429, body), isTrue);
      expect(PlanLimitBox.isLimitBody(429, {'detail': 'FAIR_USE_LIMIT'}), isTrue);
      expect(PlanLimitBox.isLimitBody(429, {'detail': 'RATE_LIMITED'}), isFalse);
      expect(PlanLimitBox.isLimitBody(500, body), isFalse);
      expect(PlanLimitBox.isLimitBody(null, body), isFalse);
    });

    test('message comes from the backend body in the right language, else the catalog', () {
      expect(PlanLimitBox.messageFor(body, 'fa'), 'پیام فارسی');
      expect(PlanLimitBox.messageFor(body, 'en-US'), 'English message');
      expect(PlanLimitBox.messageFor({'message_key': 'plans.limit.plus'}, 'fa'), SediCopy.t('plans.limit.plus', 'fa'));
      expect(PlanLimitBox.messageFor(<String, dynamic>{}, 'en'), SediCopy.t('plans.limit.free', 'en'));
    });

    test('fair use carries no call to action', () {
      expect(PlanLimitBox.ctaFor(body, 'upgrade', 'fa'), 'ارتقای پلن');
      expect(PlanLimitBox.ctaFor({'detail': 'FAIR_USE_LIMIT', 'cta': null}, 'upgrade', 'fa'), isNull);
    });

    testWidgets('report opens ONE box and never throws without a navigator', (tester) async {
      PlanLimitBox.report(body); // no navigator yet: silently ignored
      expect(tester.takeException(), isNull);
    });
  });

  group('pages', () {
    testWidgets('plans page shows the three plans and a blank price (Persian)', (tester) async {
      final service = _FakePlans(PlansCatalog.fromJson(_catalogJson), UsageView.fromJson(_usageJson));
      await tester.pumpWidget(MaterialApp(home: PlansPage(service: service)));
      await tester.pumpAndSettle();
      expect(find.text('رایگان'), findsWidgets);
      expect(find.text('پلن پلاس'), findsOneWidget);
      expect(find.text('پلن پرو'), findsOneWidget);
      expect(find.text(SediCopy.t('plans.price.pending', 'fa')), findsNWidgets(2));
      expect(find.text(SediCopy.t('plans.current', 'fa')), findsOneWidget);
      expect(find.text(SediCopy.t('plans.upgrade.plus', 'fa')), findsOneWidget);
    });

    testWidgets('usage page shows today / limit and the free-note', (tester) async {
      final service = _FakePlans(PlansCatalog.fromJson(_catalogJson), UsageView.fromJson(_usageJson));
      await tester.pumpWidget(MaterialApp(home: UsagePage(service: service)));
      await tester.pumpAndSettle();
      expect(find.text('امروز ۲ از ۳ کار تخصصی'), findsOneWidget);
      expect(find.text(SediCopy.t('usage.freeNote', 'fa')), findsOneWidget);
    });

    testWidgets('payment page is built but switched off: the pay button is disabled', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: PayPage(planId: 'plus', planName: 'پلن پلاس')));
      await tester.pumpAndSettle();
      expect(find.text(SediCopy.t('pay.notActive.title', 'fa')), findsOneWidget);
      final disabled = find.widgetWithText(SediCapsuleButton, SediCopy.t('pay.button.disabled', 'fa'));
      expect(disabled, findsOneWidget);
      expect(tester.widget<SediCapsuleButton>(disabled).onTap, isNull);
    });
  });
}
