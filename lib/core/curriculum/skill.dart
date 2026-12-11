/// The skill model of the curriculum (brief, section 4.2). Pure Dart.
library;

/// The operation of a skill.
enum Operation {
  add('+'),
  sub('−');

  const Operation(this.sign);

  /// The sign on screen. The sign of [sub] is the minus sign U+2212.
  final String sign;

  /// Applies the operation. The result can be negative.
  int apply(int left, int right) => this == add ? left + right : left - right;

  static Operation parse(String value) => switch (value) {
    'add' => add,
    'sub' => sub,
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

/// An inclusive range of whole numbers.
class NumberRange {
  const NumberRange(this.min, this.max);

  final int min;
  final int max;

  bool contains(int value) => value >= min && value <= max;

  /// The values of the range, from [min] to [max].
  Iterable<int> get values sync* {
    for (var v = min; v <= max; v++) {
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
      other is NumberRange && other.min == min && other.max == max;

  @override
  int get hashCode => Object.hash(min, max);

  @override
  String toString() => '$min..$max';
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
  });

  final String id;
  final String nameHe;
  final Operation operation;

  /// The range of the first and the second operand.
  final List<NumberRange> operands;

  /// The range of the result.
  final NumberRange result;

  /// The carry rule (the borrow rule for subtraction).
  final CarryRule carry;
  final List<int> grades;
  final List<String> prerequisites;

  /// The difficulty, from 1 to 5.
  final int difficulty;

  /// For addition, the operands can be in the two orders (3-digit + 2-digit
  /// or 2-digit + 3-digit). For subtraction, the order is fixed.
  bool get commutative => operation == Operation.add;

  /// The range of the operand at [position] (0 or 1). For a commutative skill,
  /// the range covers the two operand ranges.
  NumberRange operandRange(int position) {
    if (!commutative) return operands[position];
    final a = operands[0];
    final b = operands[1];
    return NumberRange(
      a.min < b.min ? a.min : b.min,
      a.max > b.max ? a.max : b.max,
    );
  }

  /// Returns true if `left op right = result` obeys this skill.
  bool accepts(int left, int right, int result) {
    if (operation.apply(left, right) != result) return false;
    if (!this.result.contains(result)) return false;
    final inOrder = operands[0].contains(left) && operands[1].contains(right);
    final swapped =
        commutative &&
        operands[0].contains(right) &&
        operands[1].contains(left);
    if (!inOrder && !swapped) return false;
    final regroup = operation == Operation.add
        ? hasCarry(left, right)
        : hasBorrow(left, right);
    return switch (carry) {
      CarryRule.none => !regroup,
      CarryRule.allowed => true,
      CarryRule.required => regroup,
    };
  }

  @override
  String toString() => 'Skill($id)';
}
