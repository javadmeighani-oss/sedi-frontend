import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sedi_app/core/copy/sedi_copy.dart';
import 'package:sedi_app/core/locale/sedi_locale_controller.dart';
import 'package:sedi_app/core/profile/profile_snapshot_cache.dart';
import 'package:sedi_app/features/gate3_interactive/presentation/gate3_localization.dart';
import 'package:sedi_app/features/gate3_interactive/presentation/pages/gate3_profile_page.dart';
import 'package:sedi_app/features/gate3_interactive/presentation/widgets/profile_tile_grid.dart';

/// R-150 (Javad): the profile is a MOSAIC of tiles; every section opens its own page; a new section is one new registry entry.
void main() {
  Future<void> open(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    await tester.pumpWidget(const MaterialApp(home: Gate3ProfilePage()));
    await tester.pump(const Duration(milliseconds: 200));
  }

  testWidgets('the profile home is a tile mosaic (one tile per section)', (tester) async {
    await open(tester);
    for (final id in ['details', 'plan', 'summary', 'memory', 'places', 'privacy']) {
      expect(find.byKey(Key('profile_tile_$id')), findsOneWidget, reason: id);
    }
    // the long cards of the old single page are no longer on the home page
    expect(find.text(SediCopy.t('profile.tile.places.sub', SediLocaleController.instance.languageCode)), findsOneWidget);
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
