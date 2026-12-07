import 'package:fajr_alarm/features/challenge_verification/domain/services/adhkar_text_matcher.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const String arabicPrompt =
      'سبحان الله وبحمده سبحان الله العظيم أستغفر الله العظيم وأتوب إليه '
      'لا إله إلا الله وحده لا شريك له له الملك وله الحمد كله';

  group('AdhkarTextMatcher.matches', () {
    final Map<String, String> keyboardVariants = <String, String>{
      'alef without hamza': arabicPrompt
          .replaceAll('أ', 'ا')
          .replaceAll('إ', 'ا'),
      'tashkeel added': arabicPrompt.replaceFirst('سبحان', 'سُبْحَانَ'),
      'double and trailing spaces': '  ${arabicPrompt.replaceAll(' ', '  ')} ',
      'invisible RTL mark from the keyboard': '‏$arabicPrompt',
    };
    for (final MapEntry<String, String> variant in keyboardVariants.entries) {
      test('accepts the prompt typed with ${variant.key}', () {
        expect(
          AdhkarTextMatcher.matches(
            typed: variant.value,
            expected: arabicPrompt,
          ),
          isTrue,
        );
      });
    }

    test('accepts English typed without punctuation or capitals', () {
      expect(
        AdhkarTextMatcher.matches(
          typed: 'subhanallah wa bihamdihi subhanallahil azeem',
          expected: 'SubhanAllah wa bihamdihi, SubhanAllahil Azeem.',
        ),
        isTrue,
      );
    });

    test('rejects text with a missing word', () {
      expect(
        AdhkarTextMatcher.matches(
          typed: arabicPrompt.replaceFirst('العظيم ', ''),
          expected: arabicPrompt,
        ),
        isFalse,
      );
    });
  });

  group('AdhkarTextMatcher.firstWrongWordIndex', () {
    test('reports nothing while the last word is still being typed', () {
      expect(
        AdhkarTextMatcher.firstWrongWordIndex(
          typed: 'سبحان الله وبح',
          expected: arabicPrompt,
        ),
        isNull,
      );
    });

    test('points at the first finished word that is wrong', () {
      expect(
        AdhkarTextMatcher.firstWrongWordIndex(
          typed: 'سبحان اللة وبحمده سبحن الله ',
          expected: arabicPrompt,
        ),
        3,
        reason: 'word 1 uses taa marbuta for haa and still counts as correct',
      );
    });

    test('flags extra words typed after the prompt ends', () {
      expect(
        AdhkarTextMatcher.firstWrongWordIndex(
          typed: 'one two three',
          expected: 'one two',
        ),
        2,
      );
    });
  });
}
