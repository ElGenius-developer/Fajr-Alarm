/// Rewrites the ASCII digits in [text] with the digits of [languageCode]:
/// Arabic-Indic for `ar`, unchanged otherwise.
String localizeDigits(String text, String languageCode) {
  if (languageCode != 'ar') return text;
  const int arabicIndicZero = 0x0660;
  return String.fromCharCodes(
    text.codeUnits.map(
      (int unit) =>
          unit >= 0x30 && unit <= 0x39 ? arabicIndicZero + (unit - 0x30) : unit,
    ),
  );
}
