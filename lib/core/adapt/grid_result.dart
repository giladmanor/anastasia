/// The result of one grid (or one round of a different game). Pure Dart.
class GridResult {
  const GridResult({
    required this.levelId,
    required this.blanks,
    required this.firstTryCorrect,
    required this.wrongTries,
    required this.hints,
    required this.time,
  });

  final String levelId;

  /// The number of cells that the child filled.
  final int blanks;

  /// The cells that were correct at the first try, with no hint.
  final int firstTryCorrect;
  final int wrongTries;
  final int hints;
  final Duration time;

  /// The part of the cells that were correct at the first try, from 0 to 1.
  double get firstTryRate => blanks == 0 ? 1 : firstTryCorrect / blanks;

  Map<String, Object?> toJson() => {
    'level': levelId,
    'blanks': blanks,
    'first_try_correct_pct': (firstTryRate * 100).round(),
    'wrong_tries': wrongTries,
    'hints': hints,
    'seconds': time.inSeconds,
  };
}
