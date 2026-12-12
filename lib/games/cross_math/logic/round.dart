/// The state of one cross-math grid while the child plays. Pure Dart.
///
/// The round checks each value when the child enters it (brief, section 5.4)
/// and tells the UI what occurred. The UI gives the feedback (section 5.8).
library;

import '../../../core/adapt/grid_result.dart';
import 'hints.dart';
import 'puzzle.dart';

/// The streak lengths that get a special response (brief, section 5.8).
const List<int> streakMilestones = [3, 5, 10];

/// What occurred when the child entered a value.
class EntryOutcome {
  const EntryOutcome({
    required this.cell,
    required this.value,
    required this.expected,
    required this.correct,
    required this.tryNumber,
    required this.afterHint,
    required this.completedLines,
    required this.streak,
    required this.gridComplete,
    required this.expression,
  });

  final Cell cell;
  final int value;

  /// The correct value of the cell.
  final int expected;
  final bool correct;

  /// The try number for this cell, from 1.
  final int tryNumber;

  /// True if the child used a hint for this cell before.
  final bool afterHint;

  /// The equations that this value completed.
  final List<Equation> completedLines;

  /// The number of correct values in a row (0 after a wrong value).
  final int streak;
  final bool gridComplete;

  /// An equation of the cell with the value of the child, for example
  /// `"47 + 38 = 85"`. The other open cells show "?".
  final String expression;

  /// True if [streak] is a milestone (3, 5, or 10).
  bool get streakMilestone => correct && streakMilestones.contains(streak);

  /// True on the second (or a later) wrong try on the same cell. The game
  /// then offers a hint.
  bool get offerHint => !correct && tryNumber >= 2;
}

/// The state of one grid.
class CrossMathRound {
  CrossMathRound(this.puzzle, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    startedAt = _clock();
  }

  final Puzzle puzzle;
  final DateTime Function() _clock;
  late final DateTime startedAt;

  /// The blanks that the child filled correctly, with their values.
  final Map<Cell, int> filled = {};

  final Map<Cell, int> _tries = {};
  final Map<Cell, HintStage> _hintStages = {};
  final Set<Cell> _answerShown = {};
  int _streak = 0;
  int _firstTryCorrect = 0;
  int _wrong = 0;
  int _hints = 0;

  /// The values that the child sees: the givens and the correct values.
  Map<Cell, int> get values => {...puzzle.givens, ...filled};

  /// The blanks that are still open.
  Set<Cell> get open => puzzle.blanks.difference(filled.keys.toSet());

  bool get complete => open.isEmpty;
  int get streak => _streak;
  int get hintsUsed => _hints;

  /// The number of tries on [cell] so far.
  int triesOf(Cell cell) => _tries[cell] ?? 0;

  /// True if the child used a hint for [cell].
  bool hintedCell(Cell cell) => _hintStages.containsKey(cell);

  /// The highest hint stage that the child got for [cell], or null.
  HintStage? hintStageOf(Cell cell) => _hintStages[cell];

  /// The cells where the hint showed the answer (stage 4).
  Set<Cell> get answerShown => Set.unmodifiable(_answerShown);

  /// Checks [value] for the blank [cell].
  EntryOutcome enter(Cell cell, int value) {
    if (!open.contains(cell)) {
      throw ArgumentError.value(cell, 'cell', 'not an open blank');
    }
    final expected = puzzle.solution[cell]!;
    final tryNumber = (_tries[cell] ?? 0) + 1;
    _tries[cell] = tryNumber;
    final correct = value == expected;
    final completed = <Equation>[];
    if (correct) {
      filled[cell] = value;
      _streak++;
      // A value after a hint is not a correct value at the first try.
      if (tryNumber == 1 && !_hintStages.containsKey(cell)) _firstTryCorrect++;
      for (final equation in puzzle.equationsOf(cell)) {
        final hadBlank = equation.cells.any(puzzle.blanks.contains);
        if (hadBlank && !equation.cells.any(open.contains)) {
          completed.add(equation);
        }
      }
    } else {
      _streak = 0;
      _wrong++;
    }
    return EntryOutcome(
      cell: cell,
      value: value,
      expected: expected,
      correct: correct,
      tryNumber: tryNumber,
      afterHint: _hintStages.containsKey(cell),
      completedLines: completed,
      streak: _streak,
      gridComplete: complete,
      expression: _expression(cell, value),
    );
  }

  String _expression(Cell cell, int value) {
    final equation = puzzle.equationsOf(cell).first;
    final shown = {...values, cell: value};
    return equation.tokens(shown).map((t) => t ?? '?').join(' ');
  }

  /// Records that the game gave the hint [stage] for [cell]. The round keeps
  /// the highest stage of each cell (brief: "The game records the hints that
  /// the child used").
  void recordHint(Cell cell, HintStage stage) {
    if (!open.contains(cell)) return;
    final earlier = _hintStages[cell];
    if (earlier == null || stage.index > earlier.index) {
      _hintStages[cell] = stage;
    }
    if (stage == HintStage.answer) _answerShown.add(cell);
    _hints++;
  }

  /// The result of the grid, for the adaptation and the events.
  GridResult result() => GridResult(
    levelId: puzzle.levelId,
    blanks: puzzle.blanks.length,
    firstTryCorrect: _firstTryCorrect,
    wrongTries: _wrong,
    hints: _hints,
    time: _clock().difference(startedAt),
  );
}
