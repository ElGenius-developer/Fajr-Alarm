/// Compares typed Adhkar against the prompt while ignoring differences that
/// keyboards introduce on their own: hamza forms on alef, alef maqsura,
/// taa marbuta, tashkeel, tatweel, invisible direction marks, punctuation,
/// letter case and extra spaces. The user still has to type every word.
abstract final class AdhkarTextMatcher {
  static final RegExp _tashkeelAndTatweel = RegExp(
    '[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]',
  );
  static final RegExp _invisibleMarks = RegExp(
    '[\u200B-\u200F\u202A-\u202E\u2066-\u2069\uFEFF]',
  );
  static final RegExp _punctuation = RegExp(
    '[\\.,;:!?\'"\\-\u060C\u061B\u061F\u06D4]',
  );
  static final RegExp _alefVariants = RegExp('[\u0622\u0623\u0625\u0671]');
  static final RegExp _whitespace = RegExp(r'\s+');
  static final RegExp _trailingWhitespace = RegExp(r'\s$');

  static String normalize(String text) {
    return text
        .replaceAll(_invisibleMarks, '')
        .replaceAll(_tashkeelAndTatweel, '')
        .replaceAll(_punctuation, ' ')
        .replaceAll(_alefVariants, '\u0627')
        .replaceAll('\u0649', '\u064A')
        .replaceAll('\u0629', '\u0647')
        .toLowerCase()
        .replaceAll(_whitespace, ' ')
        .trim();
  }

  static bool matches({required String typed, required String expected}) {
    return normalize(typed) == normalize(expected);
  }

  /// Zero-based index of the first typed word that cannot lead to [expected],
  /// or `null` while everything typed so far is correct. The last word may
  /// still be in progress, so it only has to be a prefix of the expected one.
  static int? firstWrongWordIndex({
    required String typed,
    required String expected,
  }) {
    final List<String> typedWords = _words(typed);
    final List<String> expectedWords = _words(expected);
    final bool lastWordInProgress =
        typed.isNotEmpty && !_trailingWhitespace.hasMatch(typed);

    for (int i = 0; i < typedWords.length; i++) {
      if (i >= expectedWords.length) return i;
      final bool isLast = i == typedWords.length - 1;
      final bool ok = isLast && lastWordInProgress
          ? expectedWords[i].startsWith(typedWords[i])
          : expectedWords[i] == typedWords[i];
      if (!ok) return i;
    }
    return null;
  }

  static List<String> _words(String text) {
    final String normalized = normalize(text);
    return normalized.isEmpty ? const <String>[] : normalized.split(' ');
  }
}
