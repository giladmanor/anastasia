import 'package:anastasia/games/cross_math/logic/hint_errors.dart';
import 'package:anastasia/games/cross_math/logic/hint_models.dart';
import 'package:anastasia/games/cross_math/logic/hint_problem.dart';
import 'package:anastasia/games/cross_math/logic/hint_scripts.dart';
import 'package:anastasia/games/cross_math/logic/puzzle.dart';
import 'package:flutter_test/flutter_test.dart';

HintProblem add(int a, int b, {int missing = 2}) =>
    HintProblem(op: Operation.add, missing: missing, a: a, b: b, c: a + b);

HintProblem sub(int a, int b, {int missing = 2}) =>
    HintProblem(op: Operation.sub, missing: missing, a: a, b: b, c: a - b);

HintProblem mul(int a, int b, {int missing = 2}) =>
    HintProblem(op: Operation.mul, missing: missing, a: a, b: b, c: a * b);

HintProblem div(int a, int b, {int missing = 2}) =>
    HintProblem(op: Operation.div, missing: missing, a: a, b: b, c: a ~/ b);

List<HintLineKey> keys(HintScript s) => [for (final b in s.beats) b.line.key];

/// All the numbers that the voice says in the beats of the model.
Set<int> spokenNumbers(HintScript s) => {
  for (final b in s.beats) ...b.line.args,
};

void main() {
  group('Problem analysis', () {
    test('the equation types and methods of hints.md, section 2.2', () {
      expect(add(47, 38).kind, EquationKind.sumUnknown);
      expect(add(47, 38).method, HintMethod.blocks);
      expect(sub(85, 38).kind, EquationKind.differenceUnknown);
      expect(sub(85, 38).method, HintMethod.blocks);
      expect(sub(302, 184).method, HintMethod.countUp);
      expect(sub(61, 58).method, HintMethod.countUp);
      expect(add(47, 38, missing: 1).kind, EquationKind.addendUnknown);
      expect(add(47, 38, missing: 1).method, HintMethod.barCountUp);
      expect(add(47, 38, missing: 0).method, HintMethod.barCountUp);
      expect(sub(85, 38, missing: 1).kind, EquationKind.subtrahendUnknown);
      expect(sub(85, 38, missing: 1).method, HintMethod.barCountUp);
      expect(sub(85, 38, missing: 0).kind, EquationKind.startUnknown);
      expect(sub(85, 38, missing: 0).method, HintMethod.barAdd);
    });

    test('the hint family has the method, the type, and the size', () {
      expect(add(47, 38).family, 'blocks.A.regroup.2d');
      expect(add(42, 35).family, 'blocks.A.plain.2d');
      expect(sub(85, 38).family, 'blocks.B.regroup.2d');
      expect(add(47, 38, missing: 1).family, 'barCountUp.C.2d');
      expect(sub(85, 38, missing: 0).family, 'barAdd.E.2d');
      expect(add(456, 167).family, 'blocks.A.regroup.3d');
      expect(sub(302, 184).family, 'countUp.B.3d');
    });

    test('a borrow across a zero', () {
      expect(needsBorrowAcrossZero(302, 184), isTrue);
      expect(needsBorrowAcrossZero(300, 7), isTrue);
      expect(needsBorrowAcrossZero(452, 167), isFalse);
      expect(needsBorrowAcrossZero(85, 38), isFalse);
    });

    test('count-up jumps go to the whole ten first', () {
      expect(countUpJumps(47, 85).map((j) => j.size), [3, 30, 5]);
      expect(countUpJumps(184, 302).map((j) => j.size), [6, 10, 100, 2]);
      expect(countUpJumps(40, 85).map((j) => j.size), [40, 5]);
      expect(countUpJumps(58, 61).map((j) => j.size), [2, 1]);
      expect(countUpJumps(47, 49).map((j) => j.size), [2]);
      expect(countUpJumps(47, 47), isEmpty);
    });

    test('the jumps always add up to the distance', () {
      for (final (from, to) in [(47, 85), (184, 302), (9, 999), (120, 845)]) {
        final jumps = countUpJumps(from, to);
        expect(jumps.fold(0, (s, j) => s + j.size), to - from);
        for (var i = 1; i < jumps.length; i++) {
          expect(jumps[i].from, jumps[i - 1].to);
        }
      }
    });

    test('add-on jumps: tens first, then the units through the whole ten', () {
      expect(addOnJumps(47, 38).map((j) => j.size), [30, 3, 5]);
      expect(addOnJumps(41, 35).map((j) => j.size), [30, 5]);
      expect(addOnJumps(450, 167).map((j) => j.size), [100, 60, 7]);
      expect(addOnJumps(47, 38).last.to, 85);
    });
  });

  group('Blocks, type A', () {
    test('47 + 38: units first, the new ten, then the tens', () {
      final s = buildHintScript(add(47, 38));
      expect(keys(s), [
        HintLineKey.blocksBuild,
        HintLineKey.unitsSum,
        HintLineKey.joinTen,
        HintLineKey.tensSumNew,
        HintLineKey.stopTens,
      ]);
      expect(s.beats[1].line.args, [7, 8]);
      expect(s.beats[2].line.args, [5]);
      expect(s.beats[3].line.args, [4, 3]);
      final first = s.beats.first.model as BlocksModel;
      expect(first.countIn(Place.tens), 7);
      expect(first.countIn(Place.units), 15);
      // The join: ten units become one ten. The value does not change.
      final joined = s.beats[2].model as BlocksModel;
      expect(joined.countIn(Place.units), 5);
      expect(joined.countIn(Place.tens), 8);
      expect(joined.value, 85);
      expect(joined.group('n1')!.bornFrom.fold(0, (n, x) => n + x.count), 10);
      expect(joined.digits, {0: 5});
    });

    test('the model stops before the last step and hides the answer', () {
      for (final p in [add(47, 38), add(42, 35), add(456, 167)]) {
        final s = buildHintScript(p);
        expect(s.beats.last.stop, isTrue);
        expect(s.beats.where((b) => b.stop), hasLength(1));
        expect(s.beats.any((b) => b.showsAnswer), isFalse);
        final last = s.beats.last.model as BlocksModel;
        final top = p.places - 1;
        expect(last.digits.containsKey(top), isFalse);
        expect(spokenNumbers(s), isNot(contains(p.answer)));
        expect(s.answerBeat.showsAnswer, isTrue);
        expect(s.answerBeat.line, HintLine(HintLineKey.answerIs, [p.answer]));
        final answer = s.answerBeat.model as BlocksModel;
        expect(answer.digits[top], digitAt(p.answer, top));
      }
    });

    test('42 + 35 has no join beat', () {
      final s = buildHintScript(add(42, 35));
      expect(keys(s), [
        HintLineKey.blocksBuild,
        HintLineKey.unitsSum,
        HintLineKey.tensSum,
        HintLineKey.stopTens,
      ]);
      expect((s.beats[1].model as BlocksModel).digits, {0: 7});
    });

    test('456 + 167: two joins in three columns', () {
      final s = buildHintScript(add(456, 167));
      expect(keys(s), [
        HintLineKey.blocksBuild3,
        HintLineKey.unitsSum,
        HintLineKey.joinTen,
        HintLineKey.tensSumNew,
        HintLineKey.joinHundred,
        HintLineKey.hundredsSumNew,
        HintLineKey.stopHundreds,
      ]);
      expect(s.beats[2].line.args, [3]);
      expect(s.beats[4].line.args, [2]);
      final m = s.beats.last.model as BlocksModel;
      expect(m.countIn(Place.hundreds), 6);
      expect(m.countIn(Place.tens), 2);
      expect(m.countIn(Place.units), 3);
      expect(m.value, 623);
    });

    test('456 + 67: the hundreds have one number and the new hundred', () {
      final s = buildHintScript(add(456, 67));
      expect(
        s.beats[s.beats.length - 2].line,
        const HintLine(HintLineKey.hundredsOneNew, [4]),
      );
    });

    test('L2: only the units column, then the child adds the tens', () {
      final s = buildHintScript(add(47, 38), level: HintLevel.l2);
      expect(keys(s), [
        HintLineKey.unitsSum,
        HintLineKey.joinTen,
        HintLineKey.yourTurnAddTens,
      ]);
      expect(s.beats.last.stop, isTrue);
    });

    test('L1: the column form with the small mark for the new ten', () {
      final s = buildHintScript(add(47, 38), level: HintLevel.l1);
      expect(keys(s), [
        HintLineKey.columnWrite,
        HintLineKey.columnCarryTen,
        HintLineKey.yourTurn,
      ]);
      expect(s.beats[1].line.args, [7, 8, 15, 5]);
      final m = s.beats.last.model as ColumnModel;
      expect(m.carries, {1: 1});
      expect(m.result, {0: 5});
      final answer = s.answerBeat.model as ColumnModel;
      expect(answer.result, {0: 5, 1: 8});
    });
  });

  group('Blocks, type B', () {
    test('85 − 38: the check, the break, take away, then the tens', () {
      final s = buildHintScript(sub(85, 38));
      expect(keys(s), [
        HintLineKey.subBuild,
        HintLineKey.checkUnitsShort,
        HintLineKey.breakTen,
        HintLineKey.takeAway,
        HintLineKey.subStopTens,
      ]);
      expect(s.beats[0].line.args, [85]);
      expect(s.beats[1].line.args, [8, 5]);
      expect(s.beats[2].line.args, [15]);
      expect(s.beats[3].line.args, [15, 8, 7]);
      expect(s.beats[4].line.args, [3]);
      final check = s.beats[1].model as BlocksModel;
      expect(check.inPlace(Place.units).last.outlines, 3);
      final broken = s.beats[2].model as BlocksModel;
      expect(broken.countIn(Place.tens), 7);
      expect(broken.countIn(Place.units), 15);
      expect(broken.value, 85);
      final taken = s.beats[3].model as BlocksModel;
      expect(taken.countIn(Place.units), 7);
      expect(taken.digits, {0: 7});
      expect(s.beats.last.stop, isTrue);
      expect(spokenNumbers(s), isNot(contains(47)));
      final answer = s.answerBeat.model as BlocksModel;
      expect(answer.value, 47);
    });

    test('87 − 35 keeps the check, with no break', () {
      final s = buildHintScript(sub(87, 35));
      expect(keys(s), [
        HintLineKey.subBuild,
        HintLineKey.checkUnitsOk,
        HintLineKey.takeAway,
        HintLineKey.subStopTens,
      ]);
      expect(s.beats[1].line.args, [5, 7]);
    });

    test('452 − 167: two breaks with hundreds blocks', () {
      final s = buildHintScript(sub(452, 167));
      expect(keys(s), [
        HintLineKey.subBuild3,
        HintLineKey.checkUnitsShort,
        HintLineKey.breakTen,
        HintLineKey.takeAway,
        HintLineKey.checkTensShort,
        HintLineKey.breakHundred,
        HintLineKey.takeAway,
        HintLineKey.subStopHundreds,
      ]);
      expect(s.beats[4].line.args, [6, 4]);
      expect(s.beats[6].line.args, [14, 6, 8]);
      expect((s.answerBeat.model as BlocksModel).value, 285);
    });

    test('L2: the check and the break, then the child', () {
      final s = buildHintScript(sub(85, 38), level: HintLevel.l2);
      expect(keys(s), [
        HintLineKey.checkUnitsShort,
        HintLineKey.breakTen,
        HintLineKey.yourTurnSub,
      ]);
    });

    test('L1: the column form crosses the digit of the tens', () {
      final s = buildHintScript(sub(85, 38), level: HintLevel.l1);
      expect(keys(s), [
        HintLineKey.columnWrite,
        HintLineKey.columnBorrow,
        HintLineKey.takeAway,
        HintLineKey.yourTurn,
      ]);
      final m = s.beats.last.model as ColumnModel;
      expect(m.newTop, {1: 7, 0: 15});
      expect(m.result, {0: 7});
    });
  });

  group('Number line', () {
    test('47 + ? = 85: bar, then jumps 47 → 50 → 80 → 85', () {
      final s = buildHintScript(add(47, 38, missing: 1));
      expect(keys(s), [
        HintLineKey.barHave,
        HintLineKey.countUpFrom,
        HintLineKey.jumpToTen,
        HintLineKey.jumpBy,
        HintLineKey.jumpLast,
        HintLineKey.sumJumpsStop,
      ]);
      expect(s.beats[0].model, isA<BarModel>());
      expect(s.beats[2].line.args, [3, 50]);
      expect(s.beats[3].line.args, [30, 80]);
      expect(s.beats[4].line.args, [5, 85]);
      final last = s.beats.last.model as NumberLineModel;
      expect(last.jumps.fold(0, (n, j) => n + j.to - j.from), 38);
      expect(last.sum, isNull);
      expect(last.bar!.right.unknown, isTrue);
      expect(spokenNumbers(s), isNot(contains(38)));
      expect((s.answerBeat.model as NumberLineModel).sum, 38);
    });

    test('? + 38 = 85 counts up from 38', () {
      final s = buildHintScript(add(47, 38, missing: 0));
      expect(
        s.beats[1].line,
        const HintLine(HintLineKey.countUpFrom, [38, 85]),
      );
      final bar = s.beats.first.model as BarModel;
      expect(bar.left.unknown, isTrue);
    });

    test('85 − ? = 47: the bar says what was removed', () {
      final s = buildHintScript(sub(85, 38, missing: 1));
      expect(
        s.beats.first.line,
        const HintLine(HintLineKey.barRemovedSome, [85, 47]),
      );
      expect(s.beats.last.line.key, HintLineKey.sumJumpsRemovedStop);
      final bar = s.beats.first.model as BarModel;
      expect(bar.right.caption, BarCaption.removed);
      expect(bar.left.caption, BarCaption.left);
    });

    test('302 − 184 counts up with no bar', () {
      final s = buildHintScript(sub(302, 184));
      expect(keys(s), [
        HintLineKey.lineHowMuch,
        HintLineKey.jumpToTen,
        HintLineKey.jumpToHundred,
        HintLineKey.jumpBy,
        HintLineKey.jumpLast,
        HintLineKey.sumJumpsStop,
      ]);
      expect(s.beats.first.line.args, [184, 302]);
      expect(
        [for (final b in s.beats.skip(1).take(4)) b.line.args.first],
        [6, 10, 100, 2],
      );
      expect((s.beats.last.model as NumberLineModel).bar, isNull);
    });

    test('L2: only the jump to the whole ten', () {
      final s = buildHintScript(add(47, 38, missing: 1), level: HintLevel.l2);
      expect(keys(s), [
        HintLineKey.countUpFrom,
        HintLineKey.jumpToTen,
        HintLineKey.countUpYourTurn,
      ]);
      expect(s.beats.last.line.args, [85]);
    });
  });

  group('Bar model, type E', () {
    test('? − 38 = 47: the parts join, then 47 + 38 on the line', () {
      final s = buildHintScript(sub(85, 38, missing: 0));
      expect(keys(s), [
        HintLineKey.barRemovedLeft,
        HintLineKey.barJoin,
        HintLineKey.addJump,
        HintLineKey.addJumpTen,
        HintLineKey.addLastUnknown,
      ]);
      expect(s.beats[0].line.args, [38, 47]);
      expect(s.beats[2].line.args, [47, 30, 77]);
      expect(s.beats[3].line.args, [3, 80]);
      expect(s.beats[4].line.args, [5]);
      expect((s.beats[1].model as BarModel).joined, isTrue);
      final last = s.beats.last.model as NumberLineModel;
      expect(last.jumps.last.dashed, isTrue);
      expect(last.jumps.last.unknownEnd, isTrue);
      expect(last.marks, isNot(contains(85)));
      expect(s.beats.last.stop, isTrue);
      expect(spokenNumbers(s), isNot(contains(85)));
      final answer = s.answerBeat.model as NumberLineModel;
      expect(answer.marks, contains(85));
      expect(answer.bar!.whole.unknown, isFalse);
    });

    test('L2: the bar only, then the child adds', () {
      final s = buildHintScript(sub(85, 38, missing: 0), level: HintLevel.l2);
      expect(keys(s), [
        HintLineKey.barRemovedLeft,
        HintLineKey.barJoin,
        HintLineKey.addYourTurn,
      ]);
      expect(s.beats.last.line.args, [47, 38]);
    });
  });

  group('All scripts', () {
    final problems = [
      add(47, 38),
      add(42, 35),
      add(456, 167),
      add(347, 125),
      add(56, 67),
      add(456, 67),
      sub(85, 38),
      sub(87, 35),
      sub(452, 167),
      sub(452, 37),
      sub(302, 184),
      sub(61, 58),
      add(47, 38, missing: 1),
      add(47, 38, missing: 0),
      add(40, 45, missing: 1),
      sub(85, 38, missing: 1),
      sub(85, 38, missing: 0),
      sub(623, 167, missing: 0),
      sub(50, 0, missing: 0),
    ];
    for (final p in problems) {
      for (final level in HintLevel.values) {
        test('$p at ${level.name}: one stop at the end, no answer', () {
          final s = buildHintScript(p, level: level);
          expect(s.beats, isNotEmpty);
          expect(s.beats.last.stop, isTrue);
          expect(s.beats.where((b) => b.stop), hasLength(1));
          expect(s.beats.any((b) => b.showsAnswer), isFalse);
          expect(s.answerBeat.line.args, [p.answer]);
        });
      }
    }
  });

  test('the nudge of each type has the numbers of hints.md, 5.8', () {
    expect(
      nudgeLine(add(47, 38)),
      const HintLine(HintLineKey.nudgeAddUnits, [7, 8]),
    );
    expect(nudgeLine(add(42, 35)).key, HintLineKey.nudgeAddPlain);
    expect(
      nudgeLine(sub(85, 38)),
      const HintLine(HintLineKey.nudgeSubCheck, [8]),
    );
    expect(
      nudgeLine(sub(302, 184)),
      const HintLine(HintLineKey.lineHowMuch, [184, 302]),
    );
    expect(
      nudgeLine(add(47, 38, missing: 1)),
      const HintLine(HintLineKey.nudgeMissingAdd, [47, 85]),
    );
    expect(
      nudgeLine(sub(85, 38, missing: 1)),
      const HintLine(HintLineKey.nudgeMissingSub, [85, 47]),
    );
    expect(
      nudgeLine(sub(85, 38, missing: 0)),
      const HintLine(HintLineKey.nudgeStart, [38, 47]),
    );
  });

  group('Equal jumps for × and : (hints.md, section 5.9)', () {
    test('the types, the methods, and the families', () {
      expect(mul(4, 6).kind, EquationKind.productUnknown);
      expect(mul(4, 6).method, HintMethod.skipCount);
      expect(mul(4, 6, missing: 1).kind, EquationKind.factorUnknown);
      expect(mul(4, 6, missing: 1).method, HintMethod.countJumps);
      expect(div(24, 6).kind, EquationKind.quotientUnknown);
      expect(div(24, 6, missing: 1).kind, EquationKind.divisorUnknown);
      expect(div(24, 6, missing: 0).kind, EquationKind.dividendUnknown);
      expect(div(24, 6, missing: 0).method, HintMethod.skipCount);
      expect(mul(4, 6).family, 'skipCount.F.2d');
      expect(div(24, 6).family, 'countJumps.H.2d');
    });

    test('the jump is the easy factor, and the total is right', () {
      expect(mul(7, 5).equalJumps, (step: 5, count: 7));
      expect(mul(10, 3).equalJumps, (step: 10, count: 3));
      expect(mul(4, 6).equalJumps, (step: 6, count: 4));
      expect(mul(23, 4).equalJumps, (step: 23, count: 4));
      expect(div(24, 6).equalJumps, (step: 6, count: 4));
      expect(div(24, 6, missing: 1).equalJumps, (step: 4, count: 6));
      expect(div(92, 4, missing: 0).equalJumps, (step: 23, count: 4));
      for (final p in [
        mul(4, 6),
        mul(4, 6, missing: 0),
        mul(4, 6, missing: 1),
        div(24, 6),
        div(24, 6, missing: 0),
        div(24, 6, missing: 1),
        div(92, 4),
        mul(23, 4),
      ]) {
        final j = p.equalJumps;
        final total = j.step * j.count;
        final answer = p.method == HintMethod.skipCount ? total : j.count;
        expect(answer, p.answer, reason: '$p');
      }
    });

    test('10 or more jumps come as large jumps of 10 first', () {
      final jumps = equalJumps(4, 23);
      expect(jumps.map((j) => j.size), [40, 40, 4, 4, 4]);
      expect(jumps.last.to, 92);
      expect(equalJumps(6, 4).map((j) => j.to), [6, 12, 18, 24]);
      expect(equalJumps(5, 10).map((j) => j.size), everyElement(5));
    });

    test('skip counting stops before the last jump', () {
      final script = buildHintScript(mul(4, 6));
      expect(
        script.beats.first.line,
        const HintLine(HintLineKey.skipIntro, [4, 6]),
      );
      expect(keys(script).where((k) => k == HintLineKey.skipJump).length, 3);
      final stop = script.beats.last;
      expect(stop.stop, isTrue);
      expect(stop.line, const HintLine(HintLineKey.skipLastStop, [6]));
      final line = stop.model as NumberLineModel;
      expect(line.jumps.last.dashed, isTrue);
      expect(line.jumps.last.unknownEnd, isTrue);
      expect(line.target, isNull);
      // No beat before the answer says 24.
      expect(spokenNumbers(script), isNot(contains(24)));
      expect(
        script.answerBeat.line,
        const HintLine(HintLineKey.answerIs, [24]),
      );
      expect((script.answerBeat.model as NumberLineModel).sum, 24);
    });

    test('counting the jumps shows all jumps and asks for the count', () {
      final script = buildHintScript(div(24, 6));
      expect(
        script.beats.first.line,
        const HintLine(HintLineKey.countIntro, [6, 24]),
      );
      expect(keys(script).where((k) => k == HintLineKey.skipJump).length, 4);
      expect(script.beats.last.line.key, HintLineKey.countJumpsStop);
      expect(spokenNumbers(script), isNot(contains(4)));
      expect(script.answerBeat.line.args, [4]);
    });

    test('the short form has one jump and the turn of the child', () {
      final script = buildHintScript(mul(4, 6), level: HintLevel.l2);
      expect(keys(script), [
        HintLineKey.skipIntro,
        HintLineKey.skipJump,
        HintLineKey.skipYourTurn,
      ]);
      final count = buildHintScript(
        div(24, 6, missing: 1),
        level: HintLevel.l1,
      );
      expect(
        count.beats.last.line,
        const HintLine(HintLineKey.countYourTurn, [4, 24]),
      );
    });

    test('the nudges and the targeted errors', () {
      expect(
        nudgeLine(mul(4, 6)),
        const HintLine(HintLineKey.nudgeMul, [4, 6]),
      );
      expect(
        nudgeLine(div(24, 6)),
        const HintLine(HintLineKey.nudgeDiv, [6, 24]),
      );
      expect(
        targetedNudge(mul(4, 6), 10),
        const HintLine(HintLineKey.errMulAdd, [4, 6]),
      );
      expect(
        targetedNudge(div(24, 6), 18),
        const HintLine(HintLineKey.errDivSub, [6, 24]),
      );
      expect(targetedNudge(mul(4, 6), 11), isNull);
    });
  });
}
