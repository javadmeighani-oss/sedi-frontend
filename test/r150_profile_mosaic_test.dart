import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sedi_app/core/copy/sedi_copy.dart';
import 'package:sedi_app/core/locale/sedi_locale_controller.dart';
import 'package:sedi_app/core/profile/profile_snapshot_cache.dart';
import 'package:sedi_app/features/gate3_interactive/presentation/gate3_localization.dart';
import 'package:sedi_app/features/gate3_interactive/presentation/pages/gate3_profile_page.dart';
import 'package:sedi_app/features/gate3_interactive/presentation/widgets/profile_tile_grid.dart';
import 'package:sedi_app/core/memory/memory_consent_status.dart';
import 'package:sedi_app/core/network/api_response.dart';
import 'package:sedi_app/data/dto/plans/plans_dto.dart';
import 'package:sedi_app/services/plans/plans_service.dart';

class _PlansNamed extends PlansService {
  final String name;
  _PlansNamed(this.name);

  @override
  Future<ApiResponse<UsageView>> fetchUsage(String language) async => ApiResponse<UsageView>(
        ok: true,
        data: UsageView(
          plan: 'plus',
          planName: name,
          dailyLimit: 10,
          unlimited: false,
          usedToday: 1,
          remainingToday: 9,
          usedThisMonth: 4,
          meteringOn: true,
          enforcementOn: false,
        ),
      );
}

/// R-150 (Javad): the profile is a MOSAIC of tiles; every section opens its own page; a new section is one new registry entry.
void main() {
  Future<void> open(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    await tester.pumpWidget(const MaterialApp(home: Gate3ProfilePage()));
    await tester.pump(const Duration(milliseconds: 200));
  }

  testWidgets('the profile home is a tile mosaic (one tile per section)', (tester) async {
    await open(tester);
    for (final id in ['details', 'privacy', 'plan', 'summary', 'memory', 'places']) {
      expect(find.byKey(Key('profile_tile_$id')), findsOneWidget, reason: id);
    }
    // the long cards of the old single page are no longer on the home page
    expect(find.text(SediCopy.t('profile.tile.places.sub', SediLocaleController.instance.languageCode)), findsOneWidget);
  });

  testWidgets('R-151: details and privacy are INLINE tiles in this order, then the plain tiles; no page opens', (tester) async {
    await open(tester);
    double top(String id) => tester.getTopLeft(find.byKey(Key('profile_tile_$id'))).dy;
    expect(top('details') < top('privacy'), isTrue);
    expect(top('privacy') < top('plan'), isTrue);
    expect(top('plan') <= top('summary'), isTrue);
    // the inline tiles carry their content (the memory title + switch), and tapping the card never pushes a section page
    final l10n = Gate3Localization(SediLocaleController.instance.languageCode);
    expect(find.text(SediCopy.t('profile.tile.privacy', SediLocaleController.instance.languageCode)), findsWidgets);
    expect(find.byType(Switch), findsOneWidget);
    expect(find.byIcon(Icons.cake_outlined), findsOneWidget);
    await tester.tap(find.byKey(const Key('profile_tile_details')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(ProfileSectionPage), findsNothing);
  });

  testWidgets('R-151 (Codex P2): the inline memory switch becomes usable after a refresh that reads the consent state', (tester) async {
    await open(tester);
    Switch sw() => tester.widget<Switch>(find.byType(Switch));
    expect(sw().onChanged, isNull); // nothing known yet: disabled, never faked
    ProfileSnapshotCache.putMemory(const MemoryConsentStatus(
        granted: true, status: 'granted', writeAllowed: true, readAllowed: true, forgetAllowed: true));
    // the profile rebuilds (what the end of a pull-to-refresh does after it cached the consent state)
    // ignore: invalid_use_of_protected_member
    tester.state<State<Gate3ProfilePage>>(find.byType(Gate3ProfilePage)).setState(() {});
    await tester.pump();
    expect(sw().onChanged, isNotNull);
    expect(sw().value, isTrue);
  });

  testWidgets('R-151: the plan tile names the plan type', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    await tester.pumpWidget(MaterialApp(home: Gate3ProfilePage(plansService: _PlansNamed('پلن پلاس'))));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('پلن پلاس'), findsOneWidget);
  });

  testWidgets('R-151: the logout box stays at the page bottom while the tiles scroll', (tester) async {
    await open(tester);
    final l10n = Gate3Localization(SediLocaleController.instance.languageCode);
    final logout = find.text(l10n.logoutApp);
    expect(logout, findsOneWidget);
    // outside the scroll view
    expect(find.ancestor(of: logout, matching: find.byType(SingleChildScrollView)), findsNothing);
    final bottom = tester.getBottomLeft(logout).dy;
    expect(bottom > 780, isTrue); // near the bottom of the 900 px surface
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -300));
    await tester.pump();
    expect(tester.getBottomLeft(logout).dy, bottom);
  });

  testWidgets('DEBT-156: a large accessibility font grows the tiles instead of overflowing', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    await tester.pumpWidget(MaterialApp(
      builder: (ctx, child) => MediaQuery(data: MediaQuery.of(ctx).copyWith(textScaler: const TextScaler.linear(2.0)), child: child!),
      home: Gate3ProfilePage(plansService: _PlansNamed('پلن پلاس')),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tile opens its own section page with the same back arrow', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('profile_tile_places')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(ProfileSectionPage), findsOneWidget);
    final l10n = Gate3Localization(SediLocaleController.instance.languageCode);
    expect(find.text(l10n.placesHint), findsOneWidget); // the short one-line hint
    expect(l10n.placesHint.length < 60, isTrue);
    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(ProfileSectionPage), findsNothing);
  });

  testWidgets('the summary page shows the whole text, nothing cut', (tester) async {
    final long = List.filled(30, 'یک جملهٔ بلند دربارهٔ وضعیت سلامت کاربر').join('، ');
    ProfileSnapshotCache.putSummary(long);
    await open(tester);
    await tester.tap(find.byKey(const Key('profile_tile_summary')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final text = tester.widget<Text>(find.text(long));
    expect(text.maxLines, isNull);
    expect(text.overflow, isNull);
  });

  testWidgets('the grid pairs normal tiles and gives a wide tile its own row; a new tile is one entry', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    ProfileTileSpec spec(String id, {bool wide = false}) =>
        ProfileTileSpec(id: id, icon: Icons.star, title: id, wide: wide, page: (_) => Text('page $id'));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: ProfileTileGrid(tiles: [spec('a', wide: true), spec('b'), spec('c'), spec('d')]),
        ),
      ),
    ));
    final a = tester.getRect(find.byKey(const Key('profile_tile_a')));
    final b = tester.getRect(find.byKey(const Key('profile_tile_b')));
    final c = tester.getRect(find.byKey(const Key('profile_tile_c')));
    final d = tester.getRect(find.byKey(const Key('profile_tile_d')));
    expect(a.width > b.width * 1.8, isTrue); // wide
    expect(b.top, c.top); // paired
    expect(d.top > c.top, isTrue); // the odd one starts a new row
    await tester.tap(find.byKey(const Key('profile_tile_d')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('page d'), findsOneWidget);
  });
}
