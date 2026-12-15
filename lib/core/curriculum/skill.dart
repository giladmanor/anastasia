/// The skill model of the curriculum (brief, section 4.2). Pure Dart.
library;

/// The operation of a skill.
enum Operation {
  add('+'),
  sub('−'),
  mul('×'),
  div(':');

  const Operation(this.sign);

  /// The sign on screen. The sign of [sub] is the minus sign U+2212. The
  /// sign of [div] is the colon, as in the Israeli schoolbooks.
  final String sign;

  /// Applies the operation. The result of [sub] can be negative. The result
  /// of [div] is null if it is not a whole number or if [right] is 0.
  int? apply(int left, int right) => switch (this) {
    add => left + right,
    sub => left - right,
    mul => left * right,
    div => right == 0 || left % right != 0 ? null : left ~/ right,
  };

  /// True if `left op right = result` is true.
  bool holds(int left, int right, int result) => apply(left, right) == result;

  /// True if the two operands can change places: `+` and `×`.
  bool get commutative => this == add || this == mul;

  /// True for `+` and `−`. The carry and the borrow rules apply only to
  /// these operations.
  bool get additive => this == add || this == sub;

  static Operation parse(String value) => switch (value) {
    'add' => add,
    'sub' => sub,
    'mul' => mul,
    'div' => div,
    _ => throw FormatException('unknown operation "$value"'),
  };
}

/// The carry rule of a skill. For subtraction, it is the borrow rule.
enum CarryRule {
  none,
  allowed,
  required;

  static CarryRule parse(String value) => switch (value) {
    'none' => none,
    'allowed' => allowed,
    'required' => required,
    _ => throw FormatException('unknown carry rule "$value"'),
  };
}

/// An inclusive range of whole numbers. With a [step] of more than 1, the
/// range has only [min], [min] + [step], [min] + 2 × [step], ... (for
/// example the whole tens 10, 20, ..., 90).
class NumberRange {
  const NumberRange(this.min, this.max, {this.step = 1});

  final int min;
  final int max;
  final int step;

  bool contains(int value) =>
      value >= min && value <= max && (value - min) % step == 0;

  /// The values of the range, from [min] to [max].
  Iterable<int> get values sync* {
    for (var v = min; v <= max; v += step) {
      yield v;
    }
  }

  /// Returns the range of the numbers with [digits] digits. One digit gives
  /// 0 to 9.
  static NumberRange ofDigits(int digits) {
    var low = 1;
    for (var i = 1; i < digits; i++) {
      low *= 10;
    }
    return NumberRange(digits == 1 ? 0 : low, low * 10 - 1);
  }

  /// Returns the part of this range that is also in [other], or null.
  NumberRange? intersect(NumberRange other) {
    final low = min > other.min ? min : other.min;
    final high = max < other.max ? max : other.max;
    return low <= high ? NumberRange(low, high) : null;
  }

  @override
  bool operator ==(Object other) =>
      other is NumberRange &&
      other.min == min &&
      other.max == max &&
      other.step == step;

  @override
  int get hashCode => Object.hash(min, max, step);

  @override
  String toString() => step == 1 ? '$min..$max' : '$min..$max/$step';
}

/// Returns true if the column addition of [a] and [b] has a carry.
///
/// A carry occurs if the digits of one column give 10 or more. The lowest such
/// column always has no carry in, so this check is sufficient.
bool hasCarry(int a, int b) {
  while (a > 0 || b > 0) {
    if (a % 10 + b % 10 >= 10) return true;
    a ~/= 10;
    b ~/= 10;
  }
  return false;
}

/// Returns true if the column subtraction [a] − [b] has a borrow.
///
/// A borrow occurs if a digit of [a] is less than the digit of [b] in the same
/// column. [a] must be [b] or more.
bool hasBorrow(int a, int b) {
  while (b > 0) {
    if (a % 10 < b % 10) return true;
    a ~/= 10;
    b ~/= 10;
  }
  return false;
}

/// A skill: one type of equation, for example "2-digit + 2-digit, with carry".
///
/// The skill data comes from a YAML file in `curriculum/skills/`. The game
/// code uses [accepts] and [operandRange]. It does not have its own skill
/// rules.
///
/// The rules that apply to each skill: no negative numbers (the ranges start
/// at 0 or more), whole-number results only, and no division by 0.
class Skill {
  const Skill({
    required this.id,
    required this.nameHe,
    required this.operation,
    required this.operands,
    required this.result,
    required this.carry,
    required this.grades,
    required this.prerequisites,
    required this.difficulty,
    this.factors = const [],
  });

  final String id;
  final String nameHe;
  final Operation operation;

  /// The range of the first and the second operand. For `:`, the first
  /// operand is the dividend and the second operand is the divisor.
  final List<NumberRange> operands;

  /// The range of the result.
  final NumberRange result;

  /// The carry rule (the borrow rule for subtraction). For `×` and `:`, it
  /// is always [CarryRule.allowed].
  final CarryRule carry;
  final List<int> grades;
  final List<String> prerequisites;

  /// The difficulty, from 1 to 5.
  final int difficulty;

  /// The table of the skill. If not empty: for `×`, one of the two factors
  /// is in this list (for example the table of 2, 5, and 10). For `:`, the
  /// divisor is in this list.
  final List<int> factors;

  /// For addition and multiplication, the operands can be in the two orders
  /// (3-digit + 2-digit or 2-digit + 3-digit). For subtraction and division,
  /// the order is fixed.
  bool get commutative => operation.commutative;

  /// The range of the operand at [position] (0 or 1). For a commutative skill,
  /// the range covers the two operand ranges.
  NumberRange operandRange(int position) {
    if (!commutative) return operands[position];
    final a = operands[0];
    final b = operands[1];
    if (a == b) return a;
    // The two ranges together. The check of [accepts] is exact.
    return NumberRange(
      a.min < b.min ? a.min : b.min,
      a.max > b.max ? a.max : b.max,
    );
  }

  /// Returns true if `left op right = result` obeys this skill.
  bool accepts(int left, int right, int result) {
    if (!operation.holds(left, right, result)) return false;
    if (!this.result.contains(result)) return false;
    bool inRange(int first, int second) =>
        operands[0].contains(first) &&
        operands[1].contains(second) &&
        _inTable(first, second);
    if (!inRange(left, right) && !(commutative && inRange(right, left))) {
      return false;
    }
    if (!operation.additive) return true;
    final regroup = operation == Operation.add
        ? hasCarry(left, right)
        : hasBorrow(left, right);
    return switch (carry) {
      CarryRule.none => !regroup,
      CarryRule.allowed => true,
      CarryRule.required => regroup,
    };
  }

  // The table rule of [factors] for the operands in the order of the skill.
  bool _inTable(int first, int second) {
    if (factors.isEmpty) return true;
    return switch (operation) {
      Operation.mul => factors.contains(first) || factors.contains(second),
      Operation.div => factors.contains(second),
      _ => true,
    };
  }

  @override
  String toString() => 'Skill($id)';
}
