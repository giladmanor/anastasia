import 'package:anastasia/core/tts/hebrew_numbers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('hebrewNumberWords, feminine (the default for math)', () {
    const cases = <int, String>{
      0: 'אפס',
      1: 'אחת',
      2: 'שתיים',
      3: 'שלוש',
      4: 'ארבע',
      5: 'חמש',
      6: 'שש',
      7: 'שבע',
      8: 'שמונה',
      9: 'תשע',
      10: 'עשר',
      11: 'אחת עשרה',
      12: 'שתים עשרה',
      13: 'שלוש עשרה',
      15: 'חמש עשרה',
      19: 'תשע עשרה',
      20: 'עשרים',
      21: 'עשרים ואחת',
      22: 'עשרים ושתיים',
      25: 'עשרים וחמש',
      30: 'שלושים',
      37: 'שלושים ושבע',
      38: 'שלושים ושמונה',
      40: 'ארבעים',
      50: 'חמישים',
      62: 'שישים ושתיים',
      70: 'שבעים',
      88: 'שמונים ושמונה',
      99: 'תשעים ותשע',
      100: 'מאה',
      101: 'מאה ואחת',
      102: 'מאה ושתיים',
      110: 'מאה ועשר',
      111: 'מאה ואחת עשרה',
      115: 'מאה וחמש עשרה',
      120: 'מאה ועשרים',
      121: 'מאה עשרים ואחת',
      200: 'מאתיים',
      205: 'מאתיים וחמש',
      300: 'שלוש מאות',
      345: 'שלוש מאות ארבעים וחמש',
      400: 'ארבע מאות',
      512: 'חמש מאות ושתים עשרה',
      600: 'שש מאות',
      700: 'שבע מאות',
      800: 'שמונה מאות',
      900: 'תשע מאות',
      999: 'תשע מאות תשעים ותשע',
      1000: 'אלף',
      1001: 'אלף ואחת',
      1010: 'אלף ועשר',
      1100: 'אלף ומאה',
      1234: 'אלף מאתיים שלושים וארבע',
      1500: 'אלף וחמש מאות',
      2000: 'אלפיים',
      2005: 'אלפיים וחמש',
      3000: 'שלושת אלפים',
      5300: 'חמשת אלפים ושלוש מאות',
      10000: 'עשרת אלפים',
      11000: 'אחד עשר אלף',
      21000: 'עשרים ואחד אלף',
      100000: 'מאה אלף',
      999999: 'תשע מאות תשעים ותשעה אלף תשע מאות תשעים ותשע',
    };
    cases.forEach((n, words) {
      test('$n is "$words"', () {
        expect(hebrewNumberWords(n), words);
      });
    });
  });

  group('hebrewNumberWords, masculine (a number with a masculine noun)', () {
    const cases = <int, String>{
      0: 'אפס',
      1: 'אחד',
      2: 'שניים',
      3: 'שלושה',
      4: 'ארבעה',
      5: 'חמישה',
      6: 'שישה',
      7: 'שבעה',
      8: 'שמונה',
      9: 'תשעה',
      10: 'עשרה',
      11: 'אחד עשר',
      12: 'שנים עשר',
      14: 'ארבעה עשר',
      19: 'תשעה עשר',
      20: 'עשרים',
      21: 'עשרים ואחד',
      33: 'שלושים ושלושה',
      100: 'מאה',
      101: 'מאה ואחד',
      112: 'מאה ושנים עשר',
      200: 'מאתיים',
      345: 'שלוש מאות ארבעים וחמישה',
      999: 'תשע מאות תשעים ותשעה',
      1000: 'אלף',
      1002: 'אלף ושניים',
    };
    cases.forEach((n, words) {
      test('$n is "$words"', () {
        expect(hebrewNumberWords(n, gender: NumberGender.masculine), words);
      });
    });
  });

  test('A negative number starts with "מינוס"', () {
    expect(hebrewNumberWords(-5), 'מינוס חמש');
    expect(hebrewNumberWords(-12), 'מינוס שתים עשרה');
  });

  test('A number above the maximum is read one digit at a time', () {
    expect(hebrewNumberWords(1000000), 'אחת אפס אפס אפס אפס אפס אפס');
  });

  test('Each number from 0 to 1000 gives words without digits', () {
    final digit = RegExp(r'\d');
    for (var n = 0; n <= 1000; n++) {
      for (final gender in NumberGender.values) {
        final words = hebrewNumberWords(n, gender: gender);
        expect(words, isNotEmpty, reason: '$n');
        expect(words.contains(digit), isFalse, reason: '$n: $words');
        expect(words.contains('  '), isFalse, reason: '$n: $words');
        expect(words, isNot(startsWith('ו')), reason: '$n: $words');
      }
    }
  });
}
