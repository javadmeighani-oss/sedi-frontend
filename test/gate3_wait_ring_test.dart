import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sedi_app/features/gate3_interactive/presentation/widgets/gate3_wait_ring.dart';

void main() {
  testWidgets('R-176: the wait is an animated ring with no background, ~20% bigger, one short line under it, and it goes away', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(builder: (c) {
          ctx = c;
          return const SizedBox.expand();
        }),
      ),
    ));
    final ring = Gate3WaitRing.show(ctx, semanticsLabel: 'Sedi is reading it…', caption: 'Sedi is checking it');
    expect(ring, isNotNull);
    await tester.pump();
    expect(find.byKey(const Key('gate3WaitRing')), findsOneWidget);
    expect(tester.getSize(find.byKey(const Key('gate3WaitRing'))), const Size(82, 82)); // 68 * 1.2
    expect(find.descendant(of: find.byKey(const Key('gate3WaitRing')), matching: find.byType(CustomPaint)), findsOneWidget);
    expect(find.byType(DecoratedBox), findsNothing); // no white disc, no border, no shadow behind the ring
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Sedi is checking it'), findsOneWidget); // one short line, not a box
    expect(tester.widget<Text>(find.byKey(const Key('gate3WaitCaption'))).style?.decoration, TextDecoration.none); // overlay has no Material: no default underline
    expect(find.bySemanticsLabel('Sedi is reading it…'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 700)); // it keeps turning without errors
    ring!.hide();
    ring.hide(); // idempotent
    await tester.pump();
    expect(find.byKey(const Key('gate3WaitRing')), findsNothing);
    expect(find.text('Sedi is checking it'), findsNothing);
  });

  testWidgets('the ring never blocks touches (the chat stays usable)', (tester) async {
    var taps = 0;
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(builder: (c) {
          ctx = c;
          return Center(child: ElevatedButton(onPressed: () => taps++, child: const Text('x')));
        }),
      ),
    ));
    final ring = Gate3WaitRing.show(ctx);
    await tester.pump();
    await tester.tap(find.text('x'));
    expect(taps, 1);
    ring!.hide();
  });
}
