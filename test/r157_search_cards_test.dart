// R-157 (Javad 2026-12-06): web-search results look like a doctor introduction - the opening in its bubble, EACH result in its OWN bubble
// (number, title, site + date, short finding) with the blue link right under it, then the closing in its own bubble. No raw URL in the text.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sedi_app/data/models/chat_link.dart';
import 'package:sedi_app/features/chat/presentation/widgets/message_bubble.dart';

const _open = 'این چیزی است که درباره دیابت پیدا کردم.';
const _body = 'پیاده‌روی منظم و غذای متعادل به ثبات قند خون کمک می‌کند.';
const _close = 'پیوند هر مطلب زیر همین پیام است.';
String _url(int i) => 'https://www.nhs.uk/conditions/a$i/';

void main() {
  late List<Uri> opened;
  late Future<bool> Function(Uri uri) original;
  setUp(() {
    opened = <Uri>[];
    original = MessageBubble.linkOpener;
    MessageBubble.linkOpener = (uri) async {
      opened.add(uri);
      return true;
    };
  });
  tearDown(() => MessageBubble.linkOpener = original);

  Widget host(Widget child) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child)));

  final cards = [
    for (var i = 1; i <= 3; i++)
      ChatLink(
        label: 'مطالعهٔ این مطلب در nhs.uk',
        url: _url(i),
        kind: 'article',
        title: 'مطلب شماره $i دربارهٔ دیابت',
        location: 'nhs.uk — 2025-03-0$i',
        note: 'یافتهٔ کوتاه $i',
        linkText: 'مطالعهٔ این مطلب در nhs.uk',
        index: i,
      ),
  ];
  const message = '$_open\n\n$_body\n\n$_close';

  test('an article with a title is drawn inside the bubble; one without stays a plain link below', () {
    expect(cards.first.inBubble, isTrue);
    expect(cards.first.isArticle, isTrue);
    expect(const ChatLink(label: 'x', url: 'https://a.ir/b', kind: 'article').inBubble, isFalse);
    final parsed = ChatLink.fromJson({'label': 'x', 'url': _url(1), 'kind': 'article', 'title': 't', 'index': 2, 'note': 'n'})!;
    expect(parsed.inBubble && parsed.index == 2 && parsed.note == 'n', isTrue);
  });

  test('R-158: an exercise video or picture is a result card too, with its title and blue link', () {
    for (final kind in ['video', 'image']) {
      final c = ChatLink.fromJson({'label': 'تماشای ویدیوی آموزش در youtube.com', 'url': 'https://www.youtube.com/watch?v=a', 'kind': kind, 'title': 'پلانک', 'index': 1})!;
      expect(c.inBubble && c.isArticle, isTrue, reason: kind);
    }
    expect(const ChatLink(label: 'x', url: 'https://a.ir/b', kind: 'video').inBubble, isFalse); // no title = a plain link below
  });

  test('the text splits into opening + answer and the closing paragraph', () {
    final s = DoctorListSplit.ofArticles(message);
    expect(s.head, '$_open\n\n$_body');
    expect(s.tail, _close);
    final one = DoctorListSplit.ofArticles(_open);
    expect(one.head, _open);
    expect(one.tail, '');
  });

  testWidgets('three results are three separate numbered bubbles, each with its link under it; the closing follows them', (tester) async {
    await tester.pumpWidget(host(MessageBubble(message: message, isSedi: true, links: cards)));
    final y = (Finder f) => tester.getTopLeft(f).dy;
    for (var i = 1; i <= 3; i++) {
      expect(find.byKey(ValueKey('chat-doctor-${_url(i)}')), findsOneWidget);
      expect(find.textContaining('مطلب شماره $i'), findsOneWidget);
      expect(find.text('یافتهٔ کوتاه $i'), findsOneWidget);
    }
    expect(find.text('مطالعهٔ این مطلب در nhs.uk'), findsNWidgets(3));
    expect(y(find.textContaining(_open)), lessThan(y(find.byKey(ValueKey('chat-doctor-${_url(1)}')))));
    expect(y(find.byKey(ValueKey('chat-doctor-${_url(3)}'))), lessThan(y(find.textContaining(_close))));
    // the closing is NOT inside the opening's text
    expect(find.textContaining('$_body\n\n$_close'), findsNothing);
  });

  testWidgets('tapping a result link opens that article', (tester) async {
    await tester.pumpWidget(host(MessageBubble(message: message, isSedi: true, links: cards)));
    await tester.tap(find.text('مطالعهٔ این مطلب در nhs.uk').first);
    await tester.pump();
    expect(opened, [Uri.parse(_url(1))]);
  });
}
