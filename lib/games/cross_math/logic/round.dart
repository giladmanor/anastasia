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

/// A hint that the game gave.
class GivenHint {
  const GivenHint(this.plan, this.step);

  final HintPlan plan;
  final HintStep step;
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
  final Map<Cell, HintStep> _hintSteps = {};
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
  bool hintedCell(Cell cell) => _hintSteps.containsKey(cell);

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
      if (tryNumber == 1 && !_hintSteps.containsKey(cell)) _firstTryCorrect++;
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
      afterHint: _hintSteps.containsKey(cell),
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

  /// Gives the next hint step. Returns null if there is no hint.
  ///
  /// The hint uses [selected] if an equation of [selected] has only one open
  /// cell. If not, it uses a different equation. Each call for the same cell
  /// gives the next step.
  GivenHint? nextHint({Cell? selected}) {
    final plan = planHint(puzzle, open, preferred: selected);
    if (plan == null) return null;
    final earlier = _hintSteps[plan.cell];
    final step = earlier == null ? HintStep.highlight : earlier.next;
    _hintSteps[plan.cell] = step;
    _hints++;
    return GivenHint(plan, step);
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
