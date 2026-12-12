import 'dart:math';

import 'package:anastasia/games/cross_math/ui/feedback_lines.dart';
import 'package:anastasia/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final he = lookupAppLocalizations(const Locale('he'));

  test('the compliments are different short lines in the two genders', () {
    final male = [for (final c in FeedbackLines.compliments) c(he, 'male')];
    final female = [for (final c in FeedbackLines.compliments) c(he, 'female')];
    expect(male.length, greaterThanOrEqualTo(10));
    expect(male.toSet(), hasLength(male.length));
    expect(female.toSet(), hasLength(female.length));
    expect(male, containsAll(['מעולה!', 'נהדר!', 'כל הכבוד!', 'אלוף!']));
    expect(female, containsAll(['אלופה!', 'גאונה!', 'את תותחית!']));
    expect(male, isNot(contains('התרגיל מוכן!')));
  });

  test('the picker never gives the same compliment two times in a row', () {
    for (var seed = 0; seed < 20; seed++) {
      final picker = LinePicker(Random(seed));
      final seen = <String>{};
      String? last;
      for (var i = 0; i < 200; i++) {
        final line = picker.pick(FeedbackLines.compliments)(he, 'female');
        expect(line, isNot(last));
        seen.add(line);
        last = line;
      }
      // The choice is random: many different compliments come.
      expect(seen.length, greaterThan(FeedbackLines.compliments.length ~/ 2));
    }
  });
}
