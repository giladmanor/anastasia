import 'dart:math';

import '../../../core/ui/child_text.dart';
import '../../../l10n/app_localizations.dart';

/// The voice lines of cross math (brief, section 5.8). Each line has the
/// masculine and the feminine form in the ARB files.
abstract final class FeedbackLines {
  /// The compliments for a correct cell and for a complete equation. The
  /// game selects one at random, but never the same one two times in a row.
  static final List<GenderedString> compliments = [
    (l, g) => l.complimentGreat(g),
    (l, g) => l.complimentWonderful(g),
    (l, g) => l.complimentWellDone(g),
    (l, g) => l.complimentNice(g),
    (l, g) => l.complimentExcellent(g),
    (l, g) => l.complimentChampion(g),
    (l, g) => l.complimentWow(g),
    (l, g) => l.complimentHowNice(g),
    (l, g) => l.complimentExactly(g),
    (l, g) => l.complimentGenius(g),
    (l, g) => l.complimentReallyGood(g),
    (l, g) => l.complimentAce(g),
    (l, g) => l.complimentSuper(g),
    (l, g) => l.praiseRight(g),
    (l, g) => l.praiseVeryNice(g),
    (l, g) => l.correct(g),
    (l, g) => l.praiseGoodThinking(g),
    (l, g) => l.praiseChecked(g),
  ];

  static final List<GenderedString> wrong = [
    (l, g) => l.wrongLetsTry(g),
    (l, g) => l.tryAgain(g),
    (l, g) => l.wrongOnTheWay(g),
  ];

  static final List<GenderedString> gridComplete = [
    (l, g) => l.gridSolved(g),
    (l, g) => l.wellDone(g),
    (l, g) => l.gridFinished(g),
  ];

  static String praiseAfterHint(AppLocalizations l, String g) =>
      l.praiseAfterHint(g);
  static String offerHint(AppLocalizations l, String g) => l.offerHint(g);
  static String hintStartRow(AppLocalizations l, String g) => l.hintStartRow(g);
  static String hintStartColumn(AppLocalizations l, String g) =>
      l.hintStartColumn(g);
  static String hintListen(AppLocalizations l, String g) => l.hintListen(g);
  static String nextGridPrompt(AppLocalizations l, String g) =>
      l.nextGridPrompt(g);
  static String levelUp(AppLocalizations l, String g) => l.levelUp(g);
  static String newGrid(AppLocalizations l, String g) => l.newGrid(g);
  static String fillMissing(AppLocalizations l, String g) => l.fillMissing(g);

  /// The line for a streak of [length] correct cells.
  static GenderedString streak(int length) => switch (length) {
    >= 10 => (l, g) => l.streak10(g),
    >= 5 => (l, g) => l.streak5(g),
    _ => (l, g) => l.streak3(g),
  };
}

/// Selects a line from a list at random, but never the same line two times
/// in a row (brief, section 5.8).
class LinePicker {
  LinePicker(this._random);

  final Random _random;
  final Map<List<GenderedString>, int> _last = {};

  GenderedString pick(List<GenderedString> lines) {
    if (lines.length == 1) return lines.first;
    final last = _last[lines];
    var index = _random.nextInt(lines.length);
    if (index == last) index = (index + 1) % lines.length;
    _last[lines] = index;
    return lines[index];
  }
}
