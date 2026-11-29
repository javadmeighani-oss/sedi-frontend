import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sedi_app/core/copy/sedi_copy.dart';
import 'package:sedi_app/features/chat/presentation/widgets/sedi_waiting_bubble.dart';
import 'package:sedi_app/services/chat/chat_service.dart';

// R-123 (Javad 2026-11-29): while Sedi searches, her waiting bubble says so (text + blinking dots); D-559: the app waits long enough.
void main() {
  test('the text follows the time already waited', () {
    expect(SediWaitingBubble.labelKeyFor(const Duration(milliseconds: 500)), isNull);
    expect(SediWaitingBubble.labelKeyFor(const Duration(seconds: 3)), 'chat.waiting.checking');
    expect(SediWaitingBubble.labelKeyFor(const Duration(seconds: 9)), 'chat.waiting.searching');
    expect(SediWaitingBubble.labelKeyFor(const Duration(seconds: 26)), 'chat.waiting.long');
  });

  test('every waiting text exists in fa, ar and en', () {
    for (final key in ['chat.waiting.checking', 'chat.waiting.searching', 'chat.waiting.long']) {
      for (final lang in ['fa', 'ar', 'en']) {
        expect(SediCopy.t(key, lang).trim(), isNotEmpty, reason: '$key/$lang');
      }
    }
    expect(SediCopy.t('chat.waiting.searching', 'fa'), 'در حال جست‌وجو هستم');
  });

  test('the chat request waits as long as a search may take (no 15 s failure and re-send)', () {
    expect(ChatService.requestTimeout, const Duration(seconds: 90));
  });

  testWidgets('the waiting bubble shows the dots first, then the searching text with the dots', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SediWaitingBubble(language: 'fa'))));
    expect(find.textContaining('در حال بررسی هستم'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
    expect(find.textContaining('در حال بررسی هستم'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    expect(find.textContaining('در حال جست‌وجو هستم'), findsOneWidget);
    await tester.pump(const Duration(seconds: 17));
    expect(find.textContaining(SediCopy.t('chat.waiting.long', 'fa')), findsOneWidget);
    // D-563: the dots are the LAST piece of the same text flow (they follow the last word, also on a wrapped second line)
    final rich = tester.widget<Text>(find.byKey(const ValueKey('sedi-waiting-text')));
    final span = rich.textSpan! as TextSpan;
    expect(span.children!.last, isA<WidgetSpan>());
    expect((span.children!.first as TextSpan).text, startsWith(SediCopy.t('chat.waiting.long', 'fa')));
    await tester.pumpWidget(const SizedBox());
  });
}
