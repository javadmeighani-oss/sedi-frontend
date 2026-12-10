import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sedi_app/features/gate3_interactive/presentation/widgets/gate3_wait_ring.dart';

void main() {
  testWidgets('R-174: the wait is an animated ring, never a text box, and it goes away', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(builder: (c) {
          ctx = c;
          return const SizedBox.expand();
        }),
      ),
    ));
    final ring = Gate3WaitRing.show(ctx, semanticsLabel: 'Sedi is reading it…');
    expect(ring, isNotNull);
    await tester.pump();
    expect(find.byKey(const Key('gate3WaitRing')), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Sedi is reading it…'), findsNothing); // the words are for screen readers only
    expect(find.bySemanticsLabel('Sedi is reading it…'), findsOneWidget);
    ring!.hide();
    ring.hide(); // idempotent
    await tester.pump();
    expect(find.byKey(const Key('gate3WaitRing')), findsNothing);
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
