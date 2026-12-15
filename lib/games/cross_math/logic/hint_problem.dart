/// The analysis of one equation for a learning hint
/// (docs/pedagogy/hints.md, section 2). Pure Dart.
///
/// The analysis gives the equation type (A to E), the method of the hint,
/// and the hint family. The fading level of the child is kept for each hint
/// family.
library;

import 'puzzle.dart';

/// The equation types of cross math (hints.md, sections 2.2 and 5.9).
enum EquationKind {
  /// A. The result of an addition is missing: `47 + 38 = ?`.
  sumUnknown('A'),

  /// B. The result of a subtraction is missing: `85 − 38 = ?`.
  differenceUnknown('B'),

  /// C. An operand of an addition is missing: `47 + ? = 85`, `? + 38 = 85`.
  addendUnknown('C'),

  /// D. The second operand of a subtraction is missing: `85 − ? = 47`.
  subtrahendUnknown('D'),

  /// E. The first operand of a subtraction is missing: `? − 38 = 47`.
  startUnknown('E'),

  /// F. The result of a multiplication is missing: `4 × 6 = ?`.
  productUnknown('F'),

  /// G. A factor of a multiplication is missing: `4 × ? = 24`.
  factorUnknown('G'),

  /// H. The result of a division is missing: `24 : 6 = ?`.
  quotientUnknown('H'),

  /// I. The divisor is missing: `24 : ? = 4`.
  divisorUnknown('I'),

  /// J. The dividend is missing: `? : 6 = 4`.
  dividendUnknown('J');

  const EquationKind(this.code);

  /// The letter of the type in hints.md.
  final String code;
}

/// The model that a hint shows.
enum HintMethod {
  /// Base-ten blocks: units first, then tens (and hundreds).
  blocks,

  /// Counting up on an open number line, with no bar model.
  countUp,

  /// A bar model, then counting up on an open number line.
  barCountUp,

  /// A bar model, then the addition of the two parts on a number line.
  barAdd,

  /// Equal jumps on the number line from 0 (skip counting): the end of the
  /// jumps is the answer. For `×` and for `? : b = c`.
  skipCount,

  /// Equal jumps on the number line from 0 to a known number: the number of
  /// jumps is the answer. For a missing factor and for `:`.
  countJumps,
}

/// The powers of ten for the places: units, tens, hundreds, thousands.
const List<int> placeValues = [1, 10, 100, 1000];

/// The digit of [n] at [place] (0: units, 1: tens, 2: hundreds).
int digitAt(int n, int place) => (n ~/ placeValues[place]) % 10;

/// The number of digits of [n]. 0 has one digit.
int digitCount(int n) => n < 10 ? 1 : (n < 100 ? 2 : (n < 1000 ? 3 : 4));

/// True if `a + b` needs a new ten (or a new hundred) in a place.
bool needsCarry(int a, int b) {
  // The first place with a sum of 10 or more gives the answer, so the
  // carry into a place is always 0 here.
  for (var p = 0; p < 3; p++) {
    if (digitAt(a, p) + digitAt(b, p) >= 10) return true;
  }
  return false;
}

/// True if `a − b` needs to break a ten (or a hundred) in a place.
bool needsBorrow(int a, int b) {
  for (var p = 0; p < 3; p++) {
    if (digitAt(a, p) < digitAt(b, p)) return true;
  }
  return false;
}

/// True if `a − b` must break a ten across a zero, for example `302 − 184`:
/// the units need a ten, but the first number has no tens.
bool needsBorrowAcrossZero(int a, int b) {
  var borrow = 0;
  for (var p = 0; p < digitCount(a) - 1; p++) {
    final top = digitAt(a, p) - borrow;
    if (top < digitAt(b, p)) {
      if (digitAt(a, p + 1) == 0) return true;
      borrow = 1;
    } else {
      borrow = 0;
    }
  }
  return false;
}

/// One equation with one missing number, for a hint.
///
/// [a], [b], and [c] are the values of `a op b = c`. All three are known to
/// the game. [missing] is the position of the number that the child finds.
class HintProblem {
  const HintProblem({
    required this.op,
    required this.missing,
    required this.a,
    required this.b,
    required this.c,
  });

  /// The problem of [equation] with the full [values] of its cells, when the
  /// cell at [missing] is the open cell.
  factory HintProblem.of(
    Equation equation,
    int missing,
    Map<Cell, int> values,
  ) {
    final cells = equation.cells;
    return HintProblem(
      op: equation.operation,
      missing: missing,
      a: values[cells[0]]!,
      b: values[cells[1]]!,
      c: values[cells[2]]!,
    );
  }

  final Operation op;

  /// 0: the first operand, 1: the second operand, 2: the result.
  final int missing;
  final int a;
  final int b;
  final int c;

  /// The value that the child finds.
  int get answer => switch (missing) {
    0 => a,
    1 => b,
    _ => c,
  };

  bool get isAdd => op == Operation.add;

  bool get isSub => op == Operation.sub;

  EquationKind get kind => switch ((op, missing)) {
    (Operation.add, 2) => EquationKind.sumUnknown,
    (Operation.add, _) => EquationKind.addendUnknown,
    (Operation.sub, 2) => EquationKind.differenceUnknown,
    (Operation.sub, 1) => EquationKind.subtrahendUnknown,
    (Operation.sub, _) => EquationKind.startUnknown,
    (Operation.mul, 2) => EquationKind.productUnknown,
    (Operation.mul, _) => EquationKind.factorUnknown,
    (Operation.div, 2) => EquationKind.quotientUnknown,
    (Operation.div, 1) => EquationKind.divisorUnknown,
    (Operation.div, _) => EquationKind.dividendUnknown,
  };

  /// The number of places of the largest number (1, 2, or 3).
  int get places => digitCount([a, b, c].reduce((x, y) => x > y ? x : y));

  /// True if the first number of a subtraction has a zero, and the
  /// subtraction must break a ten across it.
  bool get borrowAcrossZero => isSub && needsBorrowAcrossZero(a, b);

  /// True if the numbers of a subtraction are close (the difference is less
  /// than 10) and the subtraction needs a borrow. Counting up is then easier.
  bool get closeNumbers => isSub && c < 10 && needsBorrow(a, b);

  /// The method of the hint (hints.md, section 2.2).
  HintMethod get method => switch (kind) {
    EquationKind.sumUnknown => HintMethod.blocks,
    EquationKind.differenceUnknown =>
      borrowAcrossZero || closeNumbers ? HintMethod.countUp : HintMethod.blocks,
    EquationKind.addendUnknown ||
    EquationKind.subtrahendUnknown => HintMethod.barCountUp,
    EquationKind.startUnknown => HintMethod.barAdd,
    EquationKind.productUnknown ||
    EquationKind.dividendUnknown => HintMethod.skipCount,
    EquationKind.factorUnknown ||
    EquationKind.quotientUnknown ||
    EquationKind.divisorUnknown => HintMethod.countJumps,
  };

  /// The equal jumps of a `×` or `:` hint (hints.md, section 5.9): the size
  /// of one jump and the number of jumps. The total is `step × count`.
  ///
  /// - `a × b = ?`: the jump is the factor that is easier to count by (10,
  ///   5, 2, then the larger factor). The count is the other factor.
  /// - `a × ? = c` and `? × b = c`: jumps of the known factor to c.
  /// - `a : b = ?`: jumps of b to a.
  /// - `a : ? = c`: jumps of c to a (the inverse: ? × c = a).
  /// - `? : b = c`: c jumps of b.
  ({int step, int count}) get equalJumps {
    switch (kind) {
      case EquationKind.productUnknown:
        for (final easy in const [10, 5, 2]) {
          if (b == easy && a <= 10) return (step: b, count: a);
          if (a == easy && b <= 10) return (step: a, count: b);
        }
        return a >= b ? (step: a, count: b) : (step: b, count: a);
      case EquationKind.factorUnknown:
        return missing == 0 ? (step: b, count: a) : (step: a, count: b);
      case EquationKind.quotientUnknown:
        return (step: b, count: c);
      case EquationKind.divisorUnknown:
        return (step: c, count: b);
      case EquationKind.dividendUnknown:
        // `? : 4 = 23`: 4 jumps of 23 are shorter than 23 jumps of 4.
        return c <= 10 ? (step: b, count: c) : (step: c, count: b);
      default:
        return (step: 0, count: 0);
    }
  }

  /// True if the block model needs a new ten or a broken ten.
  bool get regroup => switch (kind) {
    EquationKind.sumUnknown => needsCarry(a, b),
    EquationKind.differenceUnknown => needsBorrow(a, b),
    _ => false,
  };

  /// The hint family: the method and the equation type, with the regroup
  /// flag and the number of places. The fading level is kept for each family
  /// (hints.md, section 4.3).
  ///
  /// Example: `blocks.A.regroup.2d`.
  String get family {
    final regroupPart = method == HintMethod.blocks
        ? (regroup ? '.regroup' : '.plain')
        : '';
    final size = places >= 3 ? 3 : 2;
    return '${method.name}.${kind.code}$regroupPart.${size}d';
  }

  /// The known part and the whole of an addition with a missing operand
  /// (type C). The child counts up from the part to the whole.
  int get knownAddend => missing == 0 ? b : a;

  @override
  String toString() {
    String v(int position, int value) => position == missing ? '?' : '$value';
    return '${v(0, a)} ${op.sign} ${v(1, b)} = ${v(2, c)}';
  }
}

/// One jump on the open number line.
class Jump {
  const Jump(this.from, this.to);

  final int from;
  final int to;

  /// The size of the jump.
  int get size => to - from;

  @override
  bool operator ==(Object other) =>
      other is Jump && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(from, to);

  @override
  String toString() => '$from+$size→$to';
}

/// The jumps that count up from [from] to [to] (hints.md, sections 5.3 and
/// 5.7): first to the next whole ten, then tens to the next whole hundred,
/// then hundreds, then tens, then units.
///
/// Examples: 47 → 85 gives +3, +30, +5. 184 → 302 gives +6, +10, +100, +2.
List<Jump> countUpJumps(int from, int to) {
  final jumps = <Jump>[];
  var x = from;
  void jumpTo(int next) {
    if (next > x && next <= to) {
      jumps.add(Jump(x, next));
      x = next;
    }
  }

  int ceilTo(int n, int step) => (n + step - 1) ~/ step * step;
  if (x % 10 != 0) jumpTo(ceilTo(x, 10) > to ? to : ceilTo(x, 10));
  if (x % 100 != 0 && ceilTo(x, 100) <= to) jumpTo(ceilTo(x, 100));
  jumpTo(to ~/ 100 * 100);
  jumpTo(to ~/ 10 * 10);
  jumpTo(to);
  return jumps;
}

/// The jumps that add [amount] to [start] on the number line (hints.md,
/// section 5.5): first the hundreds and the tens of [amount], then the units
/// in two jumps through the next whole ten if necessary.
///
/// Example: 47 + 38 gives +30, +3, +5.
List<Jump> addOnJumps(int start, int amount) {
  final jumps = <Jump>[];
  var x = start;
  void jump(int size) {
    if (size <= 0) return;
    jumps.add(Jump(x, x + size));
    x += size;
  }

  jump(amount ~/ 100 * 100);
  jump(amount % 100 ~/ 10 * 10);
  final units = amount % 10;
  final toTen = (10 - x % 10) % 10;
  if (units > toTen && toTen > 0) {
    jump(toTen);
    jump(units - toTen);
  } else {
    jump(units);
  }
  return jumps;
}
