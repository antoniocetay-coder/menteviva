class ClozeSegment {
  final String text;
  final bool isBlank;
  final String? hint;

  const ClozeSegment({
    required this.text,
    this.isBlank = false,
    this.hint,
  });
}

class ClozeParser {
  static final RegExp _clozeRegex = RegExp(r'\{\{c\d+::([^}:]+)(?:::([^}]+))?\}\}');

  static bool hasCloze(String text) => _clozeRegex.hasMatch(text);

  static List<ClozeSegment> parse(String text) {
    final segments = <ClozeSegment>[];
    var cursor = 0;

    for (final match in _clozeRegex.allMatches(text)) {
      if (match.start > cursor) {
        segments.add(ClozeSegment(text: text.substring(cursor, match.start)));
      }
      segments.add(
        ClozeSegment(
          text: match.group(1)?.trim() ?? '',
          isBlank: true,
          hint: match.group(2)?.trim(),
        ),
      );
      cursor = match.end;
    }

    if (cursor < text.length) {
      segments.add(ClozeSegment(text: text.substring(cursor)));
    }

    return segments;
  }

  static String toQuestionText(String text) {
    return text.replaceAllMapped(_clozeRegex, (match) {
      final hint = match.group(2)?.trim();
      return hint != null && hint.isNotEmpty ? '[$hint]' : '[ ... ]';
    });
  }

  static String toAnswerText(String text) {
    return text.replaceAllMapped(_clozeRegex, (match) {
      return match.group(1)?.trim() ?? '';
    });
  }

  static List<String> extractAnswers(String text) {
    return _clozeRegex
        .allMatches(text)
        .map((m) => m.group(1)?.trim() ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
  }

  static String wrapSelection(String text, int start, int end, {int index = 1}) {
    if (start < 0 || end <= start || end > text.length) return text;
    final selected = text.substring(start, end);
    return '${text.substring(0, start)}{{c$index::$selected}}${text.substring(end)}';
  }

  /// Removes cloze markup and symbolic punctuation for clean TTS playback.
  static String sanitizeForTts(String raw) {
    return raw
        .replaceAllMapped(
          RegExp(r'\{\{c\d+::([^}:]+)(?:::[^}]+)?\}\}'),
          (m) => m.group(1) ?? '',
        )
        .replaceAll(RegExp(r'[→←•±×÷\[\]{}]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
