/// The hint target of cross math (brief, section 5.7). Pure Dart.
///
/// A hint explains one equation that has only one open cell. The stages are
/// in `hint_flow.dart`, the scripts of the models in `hint_scripts.dart`.
library;

import 'hint_problem.dart';
import 'puzzle.dart';

export 'hint_flow.dart';
export 'hint_problem.dart';

/// A hint target: an equation with only one open cell, and that cell.
class HintPlan {
  HintPlan(this.equation, this.cell, this.answer);

  final Equation equation;
  final Cell cell;

  /// The correct value of [cell].
  final int answer;

  /// The position of [cell] in the equation (0, 1, or 2).
  int get position => equation.cells.indexOf(cell);

  /// The problem for the hint scripts. [solution] gives the values of all the
  /// cells of the equation.
  HintProblem problem(Map<Cell, int> solution) =>
      HintProblem.of(equation, position, solution);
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
