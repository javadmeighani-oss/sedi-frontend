// R-166 / D-763 item 9 (Javad 2026-12-08): the offer after «programme saved» is its OWN bubble. The backend puts an invisible separator alone on a line;
// the app shows what follows as the NEXT bubble after the first one is spoken; the stored history keeps the same bubbles.
import 'package:flutter_test/flutter_test.dart';
import 'package:sedi_app/features/chat/state/bubble_break.dart';
import 'package:sedi_app/features/chat/state/chat_controller.dart';

const _saved = 'برنامهٔ «تمرینات صبحگاهی» ذخیره شد.';
const _offer = 'برای بعد از ورزش یک صبحانهٔ دلپذیر هم بسازم؟';
const _reply = '$_saved\n\n⁣\n\n$_offer';

void main() {
  _untouched();
  test('the separator splits one reply into bubbles; no separator keeps the whole text', () {
    expect(BubbleBreak.parts(_reply), [_saved, _offer]);
    expect(BubbleBreak.parts('سلام\n\nخوبی؟'), ['سلام\n\nخوبی؟']);
    expect(BubbleBreak.parts('a\n\n⁣\n\nb\n\n⁣\n\nc'), ['a', 'b', 'c']);
    expect(BubbleBreak.parts(''), ['']);
    expect(BubbleBreak.parts('x⁣y'), ['xy']); // a stray marker inside a line is never shown
  });

  testWidgets('the first bubble is spoken, then the offer follows as its own bubble', (tester) async {
    final controller = ChatController();
    controller.revealSediMessageForTest(_reply);
    for (var i = 0; i < 400 && controller.messages.where((m) => m.text.contains('صبحانه')).isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    for (var i = 0; i < 100; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final texts = controller.messages.map((m) => m.text).toList();
    expect(texts.length, 2);
    expect(texts.first, _saved);
    expect(texts.last, _offer);
    expect(texts.any((t) => t.contains('⁣')), isFalse);
    controller.dispose();
  });
}

void _untouched() {
  test('a text without the separator is returned exactly as it is (no trimming)', () {
    expect(BubbleBreak.parts('Sedi original\n'), ['Sedi original\n']);
    expect(BubbleBreak.parts('  سلام  '), ['  سلام  ']);
  });
}
