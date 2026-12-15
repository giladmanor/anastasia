/// Text preparation before the TTS engine speaks a text (brief, section 3.4).
library;

import 'hebrew_numbers.dart';

/// The Hebrew geresh (U+05F3).
const String geresh = '\u05F3';

/// The minus sign (U+2212) that the app shows in a math expression.
const String minusSign = '\u2212';

// An apostrophe-like sign after a Hebrew letter (א to ת).
final RegExp _apostropheAfterHebrew = RegExp(
  "(?<=[\u05D0-\u05EA])['\u2019`\u05F3]",
);

/// Replaces an apostrophe after a Hebrew letter with the geresh (U+05F3).
///
/// A text can contain ג'ירפה with an ASCII apostrophe. The Carmit voice then
/// reads the bytes of the sign aloud. With the geresh it reads ג׳, ז׳, and צ׳
/// correctly. This is the rule of `for_speech()` in
/// `reference/hebrew_tts/macos/macos_say.py`.
String fixGeresh(String text) =>
    text.replaceAll(_apostropheAfterHebrew, geresh);

/// The spoken words of the math signs.
const String plusWord = 'ועוד';
const String minusWord = 'פחות';
const String timesWord = 'כפול';
const String divideWord = 'חלקי';

/// The multiplication sign (U+00D7) and the division signs. The game shows
/// the colon for division, as in the Israeli schoolbooks. The speech also
/// reads ÷ (U+00F7) and the slash.
const String timesSign = '\u00D7';
const String divideSign = ':';
const String equalsWord = 'שווה';

/// The spoken word for a blank cell ("how much").
const String blankWord = 'כמה';

/// The tokens that mark a blank cell in an expression string.
const Set<String> blankTokens = {'_', '?', '\u25A1', '\u2610'};

// A number, a math sign, or a blank, in an expression string.
final RegExp _expressionToken = RegExp(
  '\\d+|[+=\u2212\u2013\u00D7\u00F7:/*-]|[_?\u25A1\u2610]',
);

/// Returns the spoken text of a math expression.
///
/// The words come in the order that the child sees on the screen: from left
/// to right. Numbers use the feminine form. A blank is "כמה", and the text
/// then ends with a question mark.
///
/// Example: `25 + _ = 38` gives "עשרים וחמש ועוד כמה שווה שלושים ושמונה?".
String mathExpressionToSpeech(String expression) {
  final words = <String>[];
  var hasBlank = false;
  for (final match in _expressionToken.allMatches(expression)) {
    final token = match.group(0)!;
    if (blankTokens.contains(token)) {
      words.add(blankWord);
      hasBlank = true;
    } else if (token == '+') {
      words.add(plusWord);
    } else if (token == '=') {
      words.add(equalsWord);
    } else if (token == '-' || token == minusSign || token == '\u2013') {
      words.add(minusWord);
    } else if (token == timesSign || token == '*') {
      words.add(timesWord);
    } else if (token == divideSign || token == '\u00F7' || token == '/') {
      words.add(divideWord);
    } else {
      words.add(_numberWords(token));
    }
  }
  final text = words.join(' ');
  return hasBlank ? '$text?' : text;
}

/// Returns the spoken text of a list of expression cells.
///
/// Each cell is a number, a sign (`+`, `−`, `-`, `×`, `:`, `=`), or null for
/// a blank.
/// This form is for the game grid, where a cell can be empty.
String mathCellsToSpeech(List<String?> cells) =>
    mathExpressionToSpeech(cells.map((cell) => cell ?? '_').join(' '));

// A run of digits in a text.
final RegExp _digits = RegExp(r'\d+');

// A math sign between two spaces or digits, for example "3 + 4" or "3+4".
// The colon is not in the list: in a sentence it is punctuation. The text of
// a division uses ÷ (U+00F7) or the expression functions above.
final RegExp _mathSign = RegExp(
  '(?<=[\\d\\s])([+=\u2212\u00D7\u00F7]|(?<=\\s)[-\u2013](?=\\s))(?=[\\d\\s])',
);

// A one-letter Hebrew prefix (ב, ה, ו, כ, ל, מ, ש) with a maqaf before a
// number, for example "ל־85". The prefix is a separate word only before
// digits.
final RegExp _prefixedNumber = RegExp(
  '(?<![\u05D0-\u05EA])([\u05D1\u05D4\u05D5\u05DB\u05DC\u05DE\u05E9])'
  '[\u05BE-](\\d+)',
);

/// Prepares a text for the TTS engine.
///
/// 1. Applies the geresh fix ([fixGeresh]).
/// 2. Joins a one-letter prefix to a number: "ל־85" gives "לשמונים וחמש".
/// 3. Changes the math signs between numbers to words.
/// 4. Changes each number to Hebrew words in the feminine form.
String prepareForSpeech(String text) {
  var result = fixGeresh(text);
  result = result.replaceAllMapped(
    _prefixedNumber,
    (match) => '${match.group(1)}${_numberWords(match.group(2)!)}',
  );
  result = result.replaceAllMapped(_mathSign, (match) {
    final sign = match.group(1)!;
    final word = switch (sign) {
      '+' => plusWord,
      '=' => equalsWord,
      '\u00D7' => timesWord,
      '\u00F7' => divideWord,
      _ => minusWord,
    };
    return ' $word ';
  });
  result = result.replaceAllMapped(
    _digits,
    (match) => _numberWords(match.group(0)!),
  );
  return result.replaceAll(RegExp(r' {2,}'), ' ').trim();
}

/// The Hebrew words for a run of digits. A run that is too long for an `int`
/// is read one digit at a time.
String _numberWords(String digits) {
  final value = int.tryParse(digits);
  if (value != null) return hebrewNumberWords(value);
  return digits
      .split('')
      .map((digit) => hebrewNumberWords(int.parse(digit)))
      .join(' ');
}
