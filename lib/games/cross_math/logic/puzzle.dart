/// The cross-math puzzle model. Pure Dart.
library;

import '../../../core/curriculum/skill.dart';
import 'layout.dart';

export '../../../core/curriculum/skill.dart' show Operation;
export 'layout.dart';

/// One equation of a puzzle: a line, an operation, and its skill.
class Equation {
  const Equation(this.line, this.operation, this.skillId);

  final Line line;
  final Operation operation;
  final String skillId;

  /// The first operand, the second operand, the result.
  List<Cell> get cells => line.cells;

  Cell get result => line.cells[2];

  /// Returns the expression tokens with the values in [values]. A cell that
  /// has no value gives null (a blank).
  ///
  /// Example: `['25', '+', null, '=', '38']`.
  List<String?> tokens(Map<Cell, int> values) {
    String? v(Cell cell) => values[cell]?.toString();
    return [v(cells[0]), operation.sign, v(cells[1]), '=', v(cells[2])];
  }

  @override
  String toString() => 'Equation(${line.id} ${operation.name} $skillId)';
}

/// The value of the unknown cell at [position] (0, 1, or 2) of an equation
/// with the operation [op], when the two other values are known.
///
/// Returns null if the value is not a whole number from 0 to [maxValue].
int? solveFor(
  int position,
  Operation op,
  int? left,
  int? right,
  int? result, {
  int maxValue = 999,
}) {
  final int value;
  switch (position) {
    case 0:
      value = op == Operation.add ? result! - right! : result! + right!;
    case 1:
      value = op == Operation.add ? result! - left! : left! - result!;
    default:
      value = op.apply(left!, right!);
  }
  return value >= 0 && value <= maxValue ? value : null;
}

/// The key of an equation for the rule "no equation two times in one
/// puzzle". Two equations with the same key are the same equation.
typedef EquationKey = (Operation, int, int, int);

/// The key of the equation `left op right = result`.
///
/// Addition is commutative, so `25 + 34 = 59` and `34 + 25 = 59` get the
/// same key. Equations of the same fact family with a different operation
/// (`59 − 34 = 25`) get a different key.
EquationKey equationKey(Operation op, int left, int right, int result) =>
    op == Operation.add && right < left
    ? (op, right, left, result)
    : (op, left, right, result);

/// A cross-math puzzle: the equations, the full solution, and the blanks.
class Puzzle {
  Puzzle({
    required this.layout,
    required this.equations,
    required this.solution,
    required this.blanks,
    required this.levelId,
    required this.seed,
  });

  final Layout layout;
  final List<Equation> equations;

  /// The value of each cell.
  final Map<Cell, int> solution;

  /// The cells that the child fills.
  final Set<Cell> blanks;
  final String levelId;

  /// The seed of the generator. The same seed gives the same puzzle.
  final int seed;

  /// A short ID for the game events.
  String get id => '$levelId-$seed';

  /// The values that the child sees at the start.
  Map<Cell, int> get givens => {
    for (final entry in solution.entries)
      if (!blanks.contains(entry.key)) entry.key: entry.value,
  };

  /// The equations that contain [cell].
  List<Equation> equationsOf(Cell cell) =>
      equations.where((e) => e.cells.contains(cell)).toList();

  /// The equation of [line], or null.
  Equation? equationOf(Line line) {
    for (final equation in equations) {
      if (equation.line == line) return equation;
    }
    return null;
  }

  @override
  String toString() {
    final buffer = StringBuffer('Puzzle($id, ${equations.length} equations)\n');
    for (final equation in equations) {
      final shown = equation
          .tokens(solution)
          .asMap()
          .entries
          .map((e) {
            final isCell = e.key.isEven;
            final cell = isCell ? equation.cells[e.key ~/ 2] : null;
            final text = e.value ?? '?';
            return cell != null && blanks.contains(cell) ? '[$text]' : text;
          })
          .join(' ');
      buffer.writeln('  ${equation.line.id}: $shown (${equation.skillId})');
    }
    return buffer.toString();
  }
}
