/// The voice lines of the learning hints, as keys with numbers. Pure Dart.
///
/// The text of each key is in the ARB files, with the masculine and the
/// feminine form (`ui/hint_line_text.dart`). The script gives only the key
/// and the numbers, so the unit tests can check the numbers.
library;

/// The voice lines of the hints (docs/pedagogy/hints.md, section 5).
enum HintLineKey {
  // Base-ten blocks, addition.
  blocksBuild,
  blocksBuild3,
  unitsSum,
  tensSum,
  tensSumNew,
  tensOne,
  tensOneNew,
  tensOnlyNew,
  hundredsSum,
  hundredsSumNew,
  hundredsOne,
  hundredsOneNew,
  hundredsOnlyNew,
  sumFact,
  joinTen,
  joinTenNone,
  joinHundred,
  joinHundredNone,
  stopTens,
  stopHundreds,
  stopTotal,

  // Base-ten blocks, subtraction.
  subBuild,
  subBuild3,
  checkUnitsShort,
  checkUnitsOk,
  checkTensShort,
  checkTensOk,
  breakTen,
  breakHundred,
  takeAway,
  subStopTens,
  subStopHundreds,
  subStopTensNone,
  subStopHundredsNone,

  // Number line and bar model.
  barHave,
  barRemovedSome,
  barRemovedLeft,
  barJoin,
  countUpFrom,
  lineHowMuch,
  jumpToTen,
  jumpToHundred,
  jumpBy,
  jumpLast,
  sumJumpsStop,
  sumJumpsRemovedStop,
  countUpYourTurn,
  addJump,
  addJumpTen,
  addJumpMore,
  addLastUnknown,
  addYourTurn,

  // Equal jumps for `×` and `:` (hints.md, section 5.9).
  skipIntro,
  countIntro,
  skipJump,
  skipTen,
  skipLastStop,
  countJumpsStop,
  skipYourTurn,
  countYourTurn,

  // Column form.
  columnWrite,
  columnCarryTen,
  columnBorrow,

  // Backward fading and the guided step.
  yourTurnAddTens,
  yourTurnAddTensHundreds,
  yourTurnSub,
  yourTurn,

  // Stage 4.
  answerIs,

  // Stage 1 nudges.
  nudgeAddUnits,
  nudgeAddPlain,
  nudgeSubCheck,
  nudgeMissingAdd,
  nudgeMissingSub,
  nudgeStart,
  nudgeMul,
  nudgeDiv,

  // Targeted nudges for common errors (hints.md, section 4.4).
  errNoCarry,
  errSmallerFromLargerUnits,
  errSmallerFromLargerTens,
  errWrongOpAdd,
  errWrongOpSub,
  errWrongOpStart,
  errMulAdd,
  errDivSub,
}

/// One voice line: a key and its numbers, in the order of the placeholders.
class HintLine {
  const HintLine(this.key, [this.args = const []]);

  final HintLineKey key;
  final List<int> args;

  @override
  bool operator ==(Object other) =>
      other is HintLine &&
      other.key == key &&
      other.args.length == args.length &&
      [for (var i = 0; i < args.length; i++) other.args[i] == args[i]]
          .every((same) => same);

  @override
  int get hashCode => Object.hash(key, Object.hashAll(args));

  @override
  String toString() => 'HintLine(${key.name} $args)';
}
