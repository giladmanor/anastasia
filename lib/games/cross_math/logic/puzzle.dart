/// The cross-math puzzle model. Pure Dart.
library;

import '../../../core/curriculum/skill.dart';
import 'layout.dart';

export '../../../core/curriculum/skill.dart' show Operation;
export 'layout.dart';

/// One equation of a puzzle: a line, an operation, its skill, and its
/// level.
class Equation {
  const Equation(this.line, this.operation, this.skillId, {this.levelId});

  final Line line;
  final Operation operation;
  final String skillId;

  /// The level that the equation came from (brief, section 7.2: one grid
  /// can mix equations of more than one level). Null if not known.
  final String? levelId;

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
  String toString() =>
      'Equation(${line.id} ${operation.name} $skillId ${levelId ?? '-'})';
}

/// True if the unknown cell at [position] of an equation with the operation
/// [op] can have more than one value, when the two other values are known.
///
/// This occurs only with a 0: `0 × ? = 0` and `0 : ? = 0`. The solver does
/// not fill such a cell from this equation.
bool isUndetermined(
  int position,
  Operation op,
  int? left,
  int? right,
  int? result,
) {
  switch (op) {
    case Operation.mul:
      final other = position == 0 ? right : (position == 1 ? left : null);
      return other == 0 && result == 0;
    case Operation.div:
      return position == 1 && left == 0 && result == 0;
    default:
      return false;
  }
}

/// The value of the unknown cell at [position] (0, 1, or 2) of an equation
/// with the operation [op], when the two other values are known.
///
/// Returns null if the value is not a whole number from 0 to [maxValue], or
/// if no value makes the equation true (for example a division by 0). Use
/// [isUndetermined] first: for a cell that can have more than one value,
/// the result is not defined.
int? solveFor(
  int position,
  Operation op,
  int? left,
  int? right,
  int? result, {
  int maxValue = 999,
}) {
  int? value;
  switch ((op, position)) {
    case (Operation.add, 0):
      value = result! - right!;
    case (Operation.add, 1):
      value = result! - left!;
    case (Operation.sub, 0):
      value = result! + right!;
    case (Operation.sub, 1):
      value = left! - result!;
    case (Operation.mul, 0):
      value = Operation.div.apply(result!, right!);
    case (Operation.mul, 1):
      value = Operation.div.apply(result!, left!);
    case (Operation.div, 0):
      // The dividend: divisor × quotient. The divisor must not be 0.
      value = right == 0 ? null : right! * result!;
    case (Operation.div, 1):
      // The divisor: dividend : quotient. It must not be 0.
      value = Operation.div.apply(left!, result!);
      if (value == 0) value = null;
    default:
      value = op.apply(left!, right!);
  }
  return value != null && value >= 0 && value <= maxValue ? value : null;
}

/// The key of an equation for the rule "no equation two times in one
/// puzzle". Two equations with the same key are the same equation.
typedef EquationKey = (Operation, int, int, int);

/// The key of the equation `left op right = result`.
///
/// Addition and multiplication are commutative, so `25 + 34 = 59` and
/// `34 + 25 = 59` get the same key, and `3 × 4 = 12` and `4 × 3 = 12` get
/// the same key. Equations of the same fact family with a different
/// operation (`59 − 34 = 25`, `12 : 4 = 3`) get a different key. A division
/// keeps its order: `12 : 4 = 3` and `12 : 3 = 4` are two equations.
EquationKey equationKey(Operation op, int left, int right, int result) =>
    op.commutative && right < left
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
      buffer.writeln(
        '  ${equation.line.id}: $shown '
        '(${equation.skillId}, ${equation.levelId ?? levelId})',
      );
    }
    return buffer.toString();
  }
}
