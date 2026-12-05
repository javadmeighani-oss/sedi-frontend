import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sedi_app/core/locale/sedi_locale_controller.dart';
import 'package:sedi_app/core/locale/sedi_locale_registry.dart';
import 'package:sedi_app/core/theme/sedi_glass.dart';
import 'package:sedi_app/data/dto/plans/plans_dto.dart';
import 'package:sedi_app/features/plans/presentation/pages/usage_page.dart';

/// R-144 (phone test round 2): bold outlines instead of haze, a contrasting tray toggle, a slim plan card.
void main() {
  setUp(() => SediLocaleController.instance.debugResetForTest(to: SediLocaleRegistry.fa));

  Border? edge(BoxDecoration d) => d.border as Border?;

  test('every card/panel carries the same bold olive outline and only a thin neutral lift', () {
    final r = BorderRadius.circular(20);
    for (final d in [SediGlass.card(r), SediGlass.capsule(r), SediGlass.messagePanel(r).copyWith(), SediGlass.tile()]) {
      final b = d.border as Border;
      expect(b.top.width, SediGlass.outlineWidth);
      expect(d.boxShadow!.every((s) => s.blurRadius <= 8), isTrue, reason: 'no big haze shadows on the white page');
    }
    expect(edge(SediGlass.card(r))!.top.color, SediGlass.outline);
    expect(edge(SediGlass.capsule(r))!.top.color, SediGlass.outline);
  });

  test('the tray toggle contrasts with the white page (pistachio fill, deep outline)', () {
    final t = SediGlass.toggle();
    final colors = (t.gradient as LinearGradient).colors;
    expect(colors.every((c) => c != const Color(0xFFFFFFFF)), isTrue);
    expect(edge(t)!.top.color, isNot(SediGlass.outline));
    final tray = File('lib/features/gate3_interactive/presentation/widgets/gate3_top_navigation_tray.dart').readAsStringSync();
    expect(tray.contains('SediGlass.toggle()'), isTrue);
  });

  test('profile: the user summary sits BELOW the plan card', () {
    final src = File('lib/features/gate3_interactive/presentation/pages/gate3_profile_page.dart').readAsStringSync();
    // R-150: the mosaic registry keeps the order - the plan tile comes before the summary tile.
    expect(src.indexOf("id: 'plan'") < src.indexOf("id: 'summary'"), isTrue);
  });

  testWidgets('the plan card of the profile page shows only title, plan name and its two buttons', (tester) async {
    final usage = UsageView.fromJson({'plan': 'free', 'plan_name': 'رایگان', 'used_today': 0, 'daily_limit': 3, 'used_this_month': 0});
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: PlanSummaryCard(usage: usage, lang: 'fa', compact: true, footer: const Text('FOOTER')),
      ),
    ));
    expect(find.text('FOOTER'), findsOneWidget);
    expect(find.textContaining('۰/۳'), findsNothing);
    expect(find.textContaining('۳'), findsNothing); // neither «۰ از ۳» nor the midnight-reset sentence
  });
}
