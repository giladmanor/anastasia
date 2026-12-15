import 'package:anastasia/core/tts/speech_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('fixGeresh', () {
    test('An ASCII apostrophe after a Hebrew letter becomes the geresh', () {
      expect(fixGeresh("ג'ירפה"), 'ג׳ירפה');
      expect(fixGeresh("ז'קט"), 'ז׳קט');
      expect(fixGeresh("צ'יפס"), 'צ׳יפס');
    });

    test('The right single quote and the backtick become the geresh', () {
      expect(fixGeresh('ג’ירפה'), 'ג׳ירפה');
      expect(fixGeresh('ג`ירפה'), 'ג׳ירפה');
    });

    test('The geresh stays the geresh', () {
      expect(fixGeresh('ג׳ירפה'), 'ג׳ירפה');
    });

    test('An apostrophe after a different letter does not change', () {
      expect(fixGeresh("it's"), "it's");
      expect(fixGeresh("'שלום'"), "'שלום׳");
      expect(fixGeresh("5'"), "5'");
    });

    test('A text without an apostrophe does not change', () {
      expect(fixGeresh('שלום עולם'), 'שלום עולם');
    });
  });

  group('mathExpressionToSpeech', () {
    test('An addition reads "ועוד" and "שווה"', () {
      expect(mathExpressionToSpeech('3 + 4 = 7'), 'שלוש ועוד ארבע שווה שבע');
    });

    test('A subtraction with the minus sign reads "פחות"', () {
      expect(
        mathExpressionToSpeech('62 − 25 = 37'),
        'שישים ושתיים פחות עשרים וחמש שווה שלושים ושבע',
      );
    });

    test('A subtraction with the ASCII hyphen reads "פחות"', () {
      expect(mathExpressionToSpeech('10 - 1 = 9'), 'עשר פחות אחת שווה תשע');
    });

    test('A blank reads "כמה" and the text ends with a question mark', () {
      expect(
        mathExpressionToSpeech('25 + _ = 38'),
        'עשרים וחמש ועוד כמה שווה שלושים ושמונה?',
      );
      expect(mathExpressionToSpeech('? − 2 = 10'), 'כמה פחות שתיים שווה עשר?');
      expect(mathExpressionToSpeech('7 + 5 = □'), 'שבע ועוד חמש שווה כמה?');
    });

    test('The spaces between the tokens are not necessary', () {
      expect(mathExpressionToSpeech('3+4=7'), 'שלוש ועוד ארבע שווה שבע');
    });

    test('Large numbers read as words', () {
      expect(
        mathExpressionToSpeech('345 + 655 = 1000'),
        'שלוש מאות ארבעים וחמש ועוד שש מאות חמישים וחמש שווה אלף',
      );
    });
  });

  group('mathCellsToSpeech', () {
    test('A null cell is a blank', () {
      expect(
        mathCellsToSpeech(['25', '+', null, '=', '38']),
        'עשרים וחמש ועוד כמה שווה שלושים ושמונה?',
      );
    });

    test('The cells read from left to right', () {
      expect(
        mathCellsToSpeech(['12', '−', '2', '=', '10']),
        'שתים עשרה פחות שתיים שווה עשר',
      );
    });
  });

  group('prepareForSpeech', () {
    test('Numbers in a text become words', () {
      expect(prepareForSpeech('יש לך 3 כוכבים'), 'יש לך שלוש כוכבים');
      expect(prepareForSpeech('שלב 12'), 'שלב שתים עשרה');
    });

    test('A one-letter prefix with a maqaf joins the number', () {
      expect(
        prepareForSpeech('נקפוץ מ־47 עד 85.'),
        'נקפוץ מארבעים ושבע עד שמונים וחמש.',
      );
      expect(prepareForSpeech('ואנחנו ב־50.'), 'ואנחנו בחמישים.');
      expect(prepareForSpeech('יותר מ־10.'), 'יותר מעשר.');
      // A word that ends with one of the letters is not a prefix.
      expect(prepareForSpeech('שלום־3'), 'שלום־שלוש');
    });

    test('Math signs between numbers become words', () {
      expect(prepareForSpeech('3 + 4 = 7'), 'שלוש ועוד ארבע שווה שבע');
      expect(
        prepareForSpeech('62 − 25 = 37'),
        'שישים ושתיים פחות עשרים וחמש שווה שלושים ושבע',
      );
      expect(prepareForSpeech('10 - 1'), 'עשר פחות אחת');
      expect(prepareForSpeech('3+4'), 'שלוש ועוד ארבע');
    });

    test('A hyphen inside a word does not change', () {
      expect(prepareForSpeech('he-IL'), 'he-IL');
    });

    test('The geresh fix applies', () {
      expect(prepareForSpeech("ג'ירפה אחת"), 'ג׳ירפה אחת');
    });

    test('The text has no digits after the preparation', () {
      final text = prepareForSpeech(
        'שלום! 1, 20, 300, 4000 ו-12345678901234567890',
      );
      expect(text.contains(RegExp(r'\d')), isFalse, reason: text);
    });

    test('A text without numbers does not change', () {
      expect(
        prepareForSpeech('שלום! בואי נפתור תשבץ מספרים.'),
        'שלום! בואי נפתור תשבץ מספרים.',
      );
    });
  });

  group('Multiplication and division', () {
    test('an expression with × and : is read with כפול and חלקי', () {
      expect(
        mathCellsToSpeech(['4', '×', '6', '=', null]),
        'ארבע כפול שש שווה כמה?',
      );
      expect(
        mathCellsToSpeech(['24', ':', '6', '=', '4']),
        'עשרים וארבע חלקי שש שווה ארבע',
      );
      expect(mathExpressionToSpeech('8 ÷ 2 = 4'), 'שמונה חלקי שתיים שווה ארבע');
    });

    test('a colon in a sentence stays punctuation', () {
      expect(prepareForSpeech('ועוד 5: 43.'), contains('חמש:'));
      expect(prepareForSpeech('3 × 4'), 'שלוש כפול ארבע');
    });
  });
}
