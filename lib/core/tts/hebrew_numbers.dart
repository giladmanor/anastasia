/// Hebrew words for numbers (brief, section 3.4).
///
/// The TTS engine does not get digits. The app changes each number to Hebrew
/// words before speech.
library;

/// The grammatical gender of a number.
///
/// Abstract numbers in math use the feminine form ("שלוש ועוד ארבע"). A number
/// with a noun agrees with the noun ("שלושה תפוחים").
enum NumberGender { feminine, masculine }

/// The largest number that [hebrewNumberWords] changes to words.
const int maxHebrewNumber = 999999;

const List<String> _unitsFeminine = [
  'אפס',
  'אחת',
  'שתיים',
  'שלוש',
  'ארבע',
  'חמש',
  'שש',
  'שבע',
  'שמונה',
  'תשע',
];

const List<String> _unitsMasculine = [
  'אפס',
  'אחד',
  'שניים',
  'שלושה',
  'ארבעה',
  'חמישה',
  'שישה',
  'שבעה',
  'שמונה',
  'תשעה',
];

// 10 to 19.
const List<String> _teensFeminine = [
  'עשר',
  'אחת עשרה',
  'שתים עשרה',
  'שלוש עשרה',
  'ארבע עשרה',
  'חמש עשרה',
  'שש עשרה',
  'שבע עשרה',
  'שמונה עשרה',
  'תשע עשרה',
];

const List<String> _teensMasculine = [
  'עשרה',
  'אחד עשר',
  'שנים עשר',
  'שלושה עשר',
  'ארבעה עשר',
  'חמישה עשר',
  'שישה עשר',
  'שבעה עשר',
  'שמונה עשר',
  'תשעה עשר',
];

// 20, 30, ... 90. The index is the tens digit.
const List<String> _tens = [
  '',
  '',
  'עשרים',
  'שלושים',
  'ארבעים',
  'חמישים',
  'שישים',
  'שבעים',
  'שמונים',
  'תשעים',
];

// 100, 200, ... 900. The index is the hundreds digit.
const List<String> _hundreds = [
  '',
  'מאה',
  'מאתיים',
  'שלוש מאות',
  'ארבע מאות',
  'חמש מאות',
  'שש מאות',
  'שבע מאות',
  'שמונה מאות',
  'תשע מאות',
];

// 1000 to 10000. The index is the number of thousands.
const List<String> _thousands = [
  '',
  'אלף',
  'אלפיים',
  'שלושת אלפים',
  'ארבעת אלפים',
  'חמשת אלפים',
  'ששת אלפים',
  'שבעת אלפים',
  'שמונת אלפים',
  'תשעת אלפים',
  'עשרת אלפים',
];

/// Returns the Hebrew words for [n].
///
/// The default gender is feminine, the form for abstract numbers in math.
/// A negative number starts with "מינוס". A number that is larger than
/// [maxHebrewNumber] is read one digit at a time.
///
/// Examples: 0 is "אפס", 21 is "עשרים ואחת", 345 is
/// "שלוש מאות ארבעים וחמש", 1000 is "אלף".
String hebrewNumberWords(int n, {NumberGender gender = NumberGender.feminine}) {
  if (n < 0) return 'מינוס ${hebrewNumberWords(-n, gender: gender)}';
  if (n == 0) return _unitsFeminine[0];
  if (n > maxHebrewNumber) {
    final units = gender == NumberGender.feminine
        ? _unitsFeminine
        : _unitsMasculine;
    return n
        .toString()
        .split('')
        .map((digit) => units[int.parse(digit)])
        .join(' ');
  }
  final parts = <String>[];
  final thousands = n ~/ 1000;
  if (thousands > 0) parts.add(_thousandsWords(thousands));
  parts.addAll(_belowThousand(n % 1000, gender));
  return _joinWithVav(parts);
}

/// The words for the thousands part. [count] is from 1 to 999.
String _thousandsWords(int count) {
  if (count <= 10) return _thousands[count];
  // From 11 thousand, the count uses the masculine form: "אחד עשר אלף".
  final words = _joinWithVav(_belowThousand(count, NumberGender.masculine));
  return '$words אלף';
}

/// The parts of a number from 0 to 999. 0 gives no parts.
///
/// Each part is one group of words: the hundreds, the tens, and the units.
/// A number from 10 to 19 is one part.
List<String> _belowThousand(int n, NumberGender gender) {
  final parts = <String>[];
  final hundreds = n ~/ 100;
  final rest = n % 100;
  if (hundreds > 0) parts.add(_hundreds[hundreds]);
  if (rest == 0) return parts;
  final feminine = gender == NumberGender.feminine;
  if (rest < 10) {
    parts.add((feminine ? _unitsFeminine : _unitsMasculine)[rest]);
  } else if (rest < 20) {
    parts.add((feminine ? _teensFeminine : _teensMasculine)[rest - 10]);
  } else {
    parts.add(_tens[rest ~/ 10]);
    final units = rest % 10;
    if (units > 0) {
      parts.add((feminine ? _unitsFeminine : _unitsMasculine)[units]);
    }
  }
  return parts;
}

/// Joins the parts with spaces. The last part gets the prefix "ו" ("and").
///
/// Example: ["שלוש מאות", "ארבעים", "חמש"] gives "שלוש מאות ארבעים וחמש".
String _joinWithVav(List<String> parts) {
  if (parts.length < 2) return parts.join(' ');
  final head = parts.sublist(0, parts.length - 1).join(' ');
  return '$head ו${parts.last}';
}
