/// Targeted nudges for common errors (docs/pedagogy/hints.md, section 4.4).
/// Pure Dart.
///
/// The game computes the value of each common error. If the wrong value of
/// the child is equal to that value, a short targeted nudge is better than
/// the next general hint stage.
library;

import 'hint_lines.dart';
import 'hint_problem.dart';

/// The common errors that the game knows.
enum CommonError {
  /// `47 + 38 → 75`: the new ten is not added.
  noCarry,

  /// `47 + 38 → 715`: the sums of the columns are written together.
  columnsTogether,

  /// `85 − 38 → 53`: the smaller digit is taken from the larger digit.
  smallerFromLarger,

  /// `47 + ? = 85 → 132`, `85 − ? = 47 → 132`, `? − 38 = 47 → 9`: the wrong
  /// operation.
  wrongOperation,

  /// `4 × 6 → 10`: an addition in place of the multiplication.
  addForMul,

  /// `24 : 6 → 18`: a subtraction in place of the division.
  subForDiv,
}

/// The value of each common error for [p]. A value that is equal to the
/// answer, negative, or larger than 999 is not in the map.
Map<CommonError, int> commonErrorValues(HintProblem p) {
  final values = <CommonError, int>{};
  void add(CommonError error, int value) {
    if (value != p.answer && value >= 0 && value <= 999) values[error] = value;
  }

  final a = p.a, b = p.b, c = p.c;
  switch (p.kind) {
    case EquationKind.sumUnknown:
      if (!p.regroup) break;
      var noCarry = 0;
      final columns = StringBuffer();
      for (var q = p.places - 1; q >= 0; q--) {
        final sum = digitAt(a, q) + digitAt(b, q);
        noCarry += sum % 10 * placeValues[q];
        if (q < digitCount(a) || q < digitCount(b)) columns.write(sum);
      }
      add(CommonError.noCarry, noCarry);
      final together = int.tryParse(columns.toString());
      if (together != null) add(CommonError.columnsTogether, together);
    case EquationKind.differenceUnknown:
      if (!needsBorrow(a, b)) break;
      var value = 0;
      for (var q = 0; q < digitCount(a); q++) {
        value += (digitAt(a, q) - digitAt(b, q)).abs() * placeValues[q];
      }
      add(CommonError.smallerFromLarger, value);
    case EquationKind.addendUnknown:
      add(CommonError.wrongOperation, p.knownAddend + c);
    case EquationKind.subtrahendUnknown:
      add(CommonError.wrongOperation, a + c);
    case EquationKind.startUnknown:
      add(CommonError.wrongOperation, c - b);
    case EquationKind.productUnknown:
      add(CommonError.addForMul, a + b);
    case EquationKind.quotientUnknown:
      add(CommonError.subForDiv, a - b);
    case EquationKind.factorUnknown:
    case EquationKind.divisorUnknown:
    case EquationKind.dividendUnknown:
      break;
  }
  return values;
}

/// The common error of the wrong [value], or null.
CommonError? commonErrorOf(HintProblem p, int value) {
  for (final entry in commonErrorValues(p).entries) {
    if (entry.value == value) return entry.key;
  }
  return null;
}

/// The targeted nudge for the wrong [value], or null if the value is not a
/// known error.
HintLine? targetedNudge(HintProblem p, int value) {
  final error = commonErrorOf(p, value);
  if (error == null) return null;
  final a = p.a, b = p.b, c = p.c;
  switch (error) {
    case CommonError.noCarry:
    case CommonError.columnsTogether:
      for (var q = 0; q < p.places; q++) {
        final x = digitAt(a, q), y = digitAt(b, q);
        if (x + y >= 10) return HintLine(HintLineKey.errNoCarry, [x, y]);
      }
      return null;
    case CommonError.smallerFromLarger:
      for (var q = 0; q < digitCount(a); q++) {
        final have = digitAt(a, q), need = digitAt(b, q);
        if (have < need) {
          return HintLine(
            q == 0
                ? HintLineKey.errSmallerFromLargerUnits
                : HintLineKey.errSmallerFromLargerTens,
            [need, have],
          );
        }
      }
      return null;
    case CommonError.addForMul:
      return HintLine(HintLineKey.errMulAdd, [a, b]);
    case CommonError.subForDiv:
      return HintLine(HintLineKey.errDivSub, [b, a]);
    case CommonError.wrongOperation:
      return switch (p.kind) {
        EquationKind.addendUnknown => HintLine(HintLineKey.errWrongOpAdd, [
          p.knownAddend,
          value,
          c,
        ]),
        EquationKind.subtrahendUnknown => HintLine(HintLineKey.errWrongOpSub, [
          a,
          value,
          c,
        ]),
        _ => HintLine(HintLineKey.errWrongOpStart, [value, b]),
      };
  }
}
