/// The stepped hints of cross math (brief, section 5.7). Pure Dart.
library;

import 'puzzle.dart';

/// The steps of a hint. Each step gives more help.
enum HintStep {
  /// Highlight an equation that has only one blank.
  highlight,

  /// Read the equation aloud.
  read,

  /// Show a helper: the calculation that gives the missing number.
  helper,

  /// Show the first digit of the answer.
  firstDigit;

  /// The step number, from 1.
  int get number => index + 1;

  HintStep get next =>
      index + 1 < HintStep.values.length ? HintStep.values[index + 1] : this;
}

/// A hint target: an equation with only one open cell, and that cell.
class HintPlan {
  HintPlan(this.equation, this.cell, this.answer);

  final Equation equation;
  final Cell cell;

  /// The correct value of [cell].
  final int answer;

  /// The position of [cell] in the equation (0, 1, or 2).
  int get position => equation.cells.indexOf(cell);

  /// The calculation that gives the answer, as expression tokens. The last
  /// token is null (the answer).
  ///
  /// - `25 + ? = 38` gives `38 − 25 = ?`.
  /// - `? − 13 = 25` gives `25 + 13 = ?`.
  /// - `38 − ? = 25` gives `38 − 25 = ?`.
  /// - `25 + 13 = ?` gives `25 + 13 = ?`.
  List<String?> helperTokens(Map<Cell, int> values) {
    final cells = equation.cells;
    String v(int p) => values[cells[p]].toString();
    final minus = Operation.sub.sign;
    final plus = Operation.add.sign;
    final add = equation.operation == Operation.add;
    return switch (position) {
      0 => add ? [v(2), minus, v(1), '=', null] : [v(2), plus, v(1), '=', null],
      1 =>
        add ? [v(2), minus, v(0), '=', null] : [v(0), minus, v(2), '=', null],
      _ => [v(0), equation.operation.sign, v(1), '=', null],
    };
  }

  /// The first digit of the answer, from the left.
  String get firstDigit => answer.toString()[0];
}

/// Finds a hint target.
///
/// [open] holds the cells that the child did not fill yet. The plan uses an
/// equation that has only one open cell. If [preferred] is in such an
/// equation, the plan uses [preferred]. Returns null if no equation has only
/// one open cell (this does not occur in a generated puzzle).
HintPlan? planHint(Puzzle puzzle, Set<Cell> open, {Cell? preferred}) {
  HintPlan? first;
  for (final equation in puzzle.equations) {
    final missing = equation.cells.where(open.contains).toList();
    if (missing.length != 1) continue;
    final cell = missing.single;
    final plan = HintPlan(equation, cell, puzzle.solution[cell]!);
    if (cell == preferred) return plan;
    first ??= plan;
  }
  return first;
}
