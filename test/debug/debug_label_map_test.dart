import 'dart:convert';

import 'package:anastasia/core/debug/debug_label_map.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/label_map_files.dart';

void main() {
  final hebrew = jsonEncode({
    'title': 'מעבדת מוזיקה',
    'tryAgain':
        '{gender, select, male{נסה שוב!} female{נסי שוב!} other{נסו שוב!}}',
    'greet':
        '{gender, select, male{שלום {name}! בוא נשחק.} '
        'female{שלום {name}! בואי נשחק.} other{שלום {name}! בואו נשחק.}}',
    'active': 'הפרופיל הפעיל: {name}',
    'stars': '{count, plural, =1{כוכב אחד} other{# כוכבים}}',
    'onlyName': '{name}',
    '@title': {'description': 'Not a value.'},
  });
  final english = jsonEncode({
    'title': 'Music lab',
    'tryAgain':
        "{gender, select, male{Try again!} female{Try again!} other{Let's try "
        'again together, all of you!}}',
    'active': 'Active profile: {name}',
  });
  final map = DebugLabelMap.fromArb([hebrew, english], englishSource: english);

  test('A plain string gives its key and the English text', () {
    final label = map.lookup('מעבדת מוזיקה');
    expect(label?.source, 'title');
    expect(label?.english, 'Music lab');
    expect(map.lookup('Music lab')?.source, 'title');
  });

  test('A gender select matches the male and the female form', () {
    expect(map.lookup('נסה שוב!')?.source, 'tryAgain');
    expect(map.lookup('נסי שוב!')?.source, 'tryAgain');
    expect(map.lookup('נסו שוב!')?.source, 'tryAgain');
    // The English text is the `other` case.
    expect(
      map.lookup('נסי שוב!')?.english,
      "Let's try again together, all of you!",
    );
  });

  test('A placeholder matches any text', () {
    final label = map.lookup('הפרופיל הפעיל: נועה');
    expect(label?.source, 'active');
    expect(label?.english, 'Active profile: {name}');
    expect(map.lookup('שלום דן! בוא נשחק.')?.source, 'greet');
    expect(map.lookup('שלום נועה! בואי נשחק.')?.source, 'greet');
  });

  test('A plural matches its cases', () {
    expect(map.lookup('כוכב אחד')?.source, 'stars');
    expect(map.lookup('12 כוכבים')?.source, 'stars');
  });

  test('Other text gets no label', () {
    expect(map.lookup('37 + 25 = 62'), isNull);
    expect(map.lookup('נועה'), isNull);
    expect(map.lookup(''), isNull);
    // A value with no literal text (only a placeholder) is not in the map.
    expect(map.lookup('x'), isNull);
  });

  test('The map ignores bidirectional marks and line breaks', () {
    expect(map.lookup('\u2067מעבדת\nמוזיקה\u2069')?.source, 'title');
  });

  test('The ARB files of the repository give a map', () {
    final real = repositoryLabelMap();
    expect(real.lookup('מעבדת מוזיקה')?.source, 'musicLabName');
    expect(
      real.lookup('שלום דן! בוא נפתור תשבץ מספרים.')?.source,
      'greetingName',
    );
    expect(
      real.lookup('שלום נועה! בואי נפתור תשבץ מספרים.')?.source,
      'greetingName',
    );
  });

  test('A text that joins two ARB sentences gives the two keys', () {
    expect(
      map.lookup('נסי שוב! הפרופיל הפעיל: נועה')?.source,
      'tryAgain+active',
    );
  });

  test('A YAML text gives its file and path', () {
    final data = DebugLabelMap.fromArb(
      [hebrew],
      dataSources: {
        'modules.yaml':
            'modules:\n'
            '  - id: pitch\n'
            '    name: גובה הצליל\n'
            '    color: "#9CC5E8"\n',
        'instruments.yaml':
            'families:\n'
            '  - id: piano\n'
            '    name: פסנתרים\n'
            '    instruments:\n'
            '      - id: grand_piano\n'
            '        name: פסנתר\n',
        'list.yaml': 'lines:\n  - first line\n  - second line\n',
      },
    );
    expect(data.lookup('גובה הצליל')?.source, 'modules.yaml:pitch.name');
    expect(data.lookup('פסנתרים')?.source, 'instruments.yaml:piano.name');
    expect(
      data.lookup('פסנתר')?.source,
      'instruments.yaml:piano.grand_piano.name',
    );
    expect(data.lookup('second line')?.source, 'list.yaml:lines[1]');
    // An ID or a color is not a text.
    expect(data.lookup('pitch'), isNull);
    expect(data.lookup('#9CC5E8'), isNull);
    // An ARB value has priority.
    expect(data.lookup('מעבדת מוזיקה')?.source, 'title');
  });

  test('The YAML files of the repository give data texts', () {
    final real = repositoryLabelMap();
    expect(real.lookup('גובה הצליל')?.source, 'modules.yaml:pitch.name');
    expect(real.lookup('ורודון')?.source, 'characters.yaml:pinky.name');
  });
}
