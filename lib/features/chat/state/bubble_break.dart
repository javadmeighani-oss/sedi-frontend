/// R-166 / D-763 item 9 (Javad 2026-12-08): one reply of Sedi may be several bubbles. The backend puts an invisible separator (U+2063) ALONE on a line
/// between two paragraphs; the app shows what follows it as the NEXT bubble, after the first has been spoken. An older backend never sends it.
class BubbleBreak {
  const BubbleBreak._();

  static const String marker = '⁣';
  static final RegExp _line = RegExp(r'\n[ \t]*⁣[ \t]*\n');

  /// While a reply is streamed: what may be shown in the CURRENT bubble - the text before the first separator (the rest arrives as its own bubble at the end).
  /// Without a separator the text is returned as it is.
  static String beforeBreak(String text) {
    final at = text.indexOf(marker);
    return at < 0 ? text : text.substring(0, at).trimRight();
  }

  /// The bubbles of one reply (trimmed, never empty); the whole text when there is no separator.
  static List<String> parts(String text) {
    if (!text.contains(marker)) return <String>[text]; // no separator: the text is untouched (not even trimmed)
    final pieces = text.split(_line).map((p) => p.trim().replaceAll(marker, '').trim()).where((p) => p.isNotEmpty).toList();
    return pieces.isEmpty ? <String>[text.replaceAll(marker, '')] : pieces;
  }
}
