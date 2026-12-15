/// The cross-math solver. Pure Dart.
///
/// The solver works as a child does (brief, section 5.2, step 5): again and
/// again, it fills each equation that has only one blank. Each value that it
/// fills is the only possible value. Thus, if the solver fills all the
/// blanks, the puzzle has exactly one solution.
library;

import '../../../core/curriculum/curriculum.dart' show maxCellValue;
import 'puzzle.dart';

/// One value that the solver filled.
class SolveStep {
  const SolveStep(this.cell, this.value, this.equation, this.round);

  final Cell cell;
  final int value;

  /// The equation that gave the value.
  final Equation equation;

  /// The round of the solver. Round 1 uses only the given numbers. A higher
  /// round needs a value from an earlier round (a chain).
  final int round;
}

/// The result of [propagate].
class SolveResult {
  const SolveResult({
    required this.values,
    required this.steps,
    required this.unknown,
    required this.contradiction,
  });

  /// The known values: the givens and the values that the solver filled.
  final Map<Cell, int> values;
  final List<SolveStep> steps;

  /// The cells that stay unknown.
  final Set<Cell> unknown;

  /// True if an equation cannot be true with the known values.
  final bool contradiction;

  /// True if the solver filled each cell without a contradiction.
  bool get complete => unknown.isEmpty && !contradiction;

  /// The number of rounds. Two or more rounds mean a chain: a blank that
  /// needs a different blank first.
  int get rounds => steps.isEmpty ? 0 : steps.last.round;
}

/// Fills, again and again, each equation that has only one unknown cell.
///
/// [known] holds the known values. [unknown] holds the cells to find.
SolveResult propagate(
  List<Equation> equations,
  Map<Cell, int> known,
  Set<Cell> unknown,
) {
  final values = Map<Cell, int>.of(known);
  final open = Set<Cell>.of(unknown);
  final steps = <SolveStep>[];
  var round = 0;
  while (true) {
    round++;
    final found = <Cell, SolveStep>{};
    for (final equation in equations) {
      final cells = equation.cells;
      final missing = [
        for (var i = 0; i < 3; i++)
          if (open.contains(cells[i])) i,
      ];
      if (missing.isEmpty) {
        final ok = equation.operation.holds(
          values[cells[0]]!,
          values[cells[1]]!,
          values[cells[2]]!,
        );
        if (!ok) return _result(values, steps, open, contradiction: true);
        continue;
      }
      if (missing.length != 1) continue;
      final position = missing.single;
      final (left, right, result) = (
        values[cells[0]],
        values[cells[1]],
        values[cells[2]],
      );
      // `0 × ? = 0`: this equation does not give the value.
      if (isUndetermined(position, equation.operation, left, right, result)) {
        continue;
      }
      final value = solveFor(
        position,
        equation.operation,
        left,
        right,
        result,
        maxValue: maxCellValue,
      );
      if (value == null) {
        return _result(values, steps, open, contradiction: true);
      }
      final cell = cells[position];
      final earlier = found[cell];
      if (earlier != null && earlier.value != value) {
        return _result(values, steps, open, contradiction: true);
      }
      found[cell] ??= SolveStep(cell, value, equation, round);
    }
    if (found.isEmpty) break;
    for (final step in found.values) {
      values[step.cell] = step.value;
      open.remove(step.cell);
      steps.add(step);
    }
  }
  return _result(values, steps, open, contradiction: false);
}

SolveResult _result(
  Map<Cell, int> values,
  List<SolveStep> steps,
  Set<Cell> open, {
  required bool contradiction,
}) => SolveResult(
  values: values,
  steps: steps,
  unknown: open,
  contradiction: contradiction,
);

/// Solves [puzzle] from its givens with [propagate].
SolveResult solvePuzzle(Puzzle puzzle) =>
    propagate(puzzle.equations, puzzle.givens, puzzle.blanks);

/// Counts the solutions of [puzzle] for the blanks, up to [limit].
///
/// This is a full search. It does not need the propagation to fill all the
/// blanks: when the propagation stops, it tries each value from 0 to
/// [maxCellValue] in one unknown cell. The tests use it to check the
/// uniqueness of a puzzle independently of the generator.
int countSolutions(Puzzle puzzle, {int limit = 2}) =>
    _count(puzzle.equations, puzzle.givens, puzzle.blanks, limit);

int _count(
  List<Equation> equations,
  Map<Cell, int> known,
  Set<Cell> unknown,
  int limit,
) {
  final result = propagate(equations, known, unknown);
  if (result.contradiction) return 0;
  if (result.unknown.isEmpty) return 1;
  // Try each value in the unknown cell of the equation with the fewest
  // unknown cells.
  Cell? pick;
  var fewest = 4;
  for (final equation in equations) {
    final open = equation.cells.where(result.unknown.contains).toList();
    if (open.isNotEmpty && open.length < fewest) {
      fewest = open.length;
      pick = open.first;
    }
  }
  // A cell in no equation can have any value.
  pick ??= result.unknown.first;
  var total = 0;
  final rest = Set<Cell>.of(result.unknown)..remove(pick);
  for (var value = 0; value <= maxCellValue && total < limit; value++) {
    final next = Map<Cell, int>.of(result.values)..[pick] = value;
    total += _count(equations, next, rest, limit - total);
  }
  return total;
}
