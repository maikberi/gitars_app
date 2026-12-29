/// Chord symbols accepted in song sheets, including slash bass and voicings.
class ChordNotation {
  static final token = RegExp(
    r'^[A-H][#b♯♭]?(?:(?:maj|min|m|M|sus|dim|aug|add|no|ø|°|\+|-|Δ)\d*|\d+)*(?:\([#b♯♭]?\d+(?:,[#b♯♭]?\d+)*\)|\([IVXivx]+\))*(?:/[A-H][#b♯♭]?|/\d+)?$',
  );

  static final _section = RegExp(
    r'^\s*(\[[^\]\r\n]+\]\s*:?|(?:вступление|куплет|припев|проигрыш|бридж|финал|intro|verse|chorus|bridge|outro)(?:\s+\d+)?\s*:)',
    caseSensitive: false,
  );
  static final _comment = RegExp(r'/\*|\s+//');
  static final _separator =
      RegExp(r'^(?:\|:?|:\||\|\||[-–—]+|[xх×]\d+|\d+[xх×])$');

  static bool isChordRow(String text) {
    final words = text.trim().split(RegExp(r'\s+'));
    return words.any(token.hasMatch) &&
        words
            .every((word) => token.hasMatch(word) || _separator.hasMatch(word));
  }

  static ({String? heading, String body, String? comment}) splitRow(
      String text) {
    final heading = _section.firstMatch(text);
    final comment = _comment.allMatches(text, heading?.end ?? 0).firstOrNull;
    return (
      heading: heading?.group(0)?.trim(),
      body: text.substring(heading?.end ?? 0, comment?.start ?? text.length),
      comment: comment == null ? null : text.substring(comment.start).trim(),
    );
  }
}
