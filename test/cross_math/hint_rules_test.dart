import 'package:anastasia/games/cross_math/logic/hint_errors.dart';
import 'package:anastasia/games/cross_math/logic/hint_flow.dart';
import 'package:anastasia/games/cross_math/logic/hint_models.dart';
import 'package:anastasia/games/cross_math/logic/hint_problem.dart';
import 'package:anastasia/games/cross_math/logic/hint_progress.dart';
import 'package:anastasia/games/cross_math/logic/puzzle.dart';
import 'package:flutter_test/flutter_test.dart';

HintProblem add(int a, int b, {int missing = 2}) =>
    HintProblem(op: Operation.add, missing: missing, a: a, b: b, c: a + b);

HintProblem sub(int a, int b, {int missing = 2}) =>
    HintProblem(op: Operation.sub, missing: missing, a: a, b: b, c: a - b);

void main() {
  group('Targeted nudges', () {
    test('the values of the common errors (hints.md, 4.4)', () {
      expect(commonErrorValues(add(47, 38)), {
        CommonError.noCarry: 75,
        CommonError.columnsTogether: 715,
      });
      expect(commonErrorValues(sub(85, 38)), {
        CommonError.smallerFromLarger: 53,
      });
      expect(commonErrorValues(add(47, 38, missing: 1)), {
        CommonError.wrongOperation: 132,
      });
      expect(commonErrorValues(sub(85, 38, missing: 1)), {
        CommonError.wrongOperation: 132,
      });
      expect(commonErrorValues(sub(85, 38, missing: 0)), {
        CommonError.wrongOperation: 9,
      });
      // No regroup: no error value for the regroup errors.
      expect(commonErrorValues(add(42, 35)), isEmpty);
      expect(commonErrorValues(sub(87, 35)), isEmpty);
    });

    test('85 − 38 → 53 gives the nudge about the units', () {
      expect(
        targetedNudge(sub(85, 38), 53),
        const HintLine(HintLineKey.errSmallerFromLargerUnits, [8, 5]),
      );
      expect(targetedNudge(sub(85, 38), 52), isNull);
    });

    test('47 + 38 → 75 or 715 gives the nudge about the new ten', () {
      const nudge = HintLine(HintLineKey.errNoCarry, [7, 8]);
      expect(targetedNudge(add(47, 38), 75), nudge);
      expect(targetedNudge(add(47, 38), 715), nudge);
    });

    test('the wrong operation in types C, D, and E', () {
      expect(
        targetedNudge(add(47, 38, missing: 1), 132),
        const HintLine(HintLineKey.errWrongOpAdd, [47, 132, 85]),
      );
      expect(
        targetedNudge(sub(85, 38, missing: 1), 132),
        const HintLine(HintLineKey.errWrongOpSub, [85, 132, 47]),
      );
      expect(
        targetedNudge(sub(85, 38, missing: 0), 9),
        const HintLine(HintLineKey.errWrongOpStart, [9, 38]),
      );
    });
  });

  group('Fading', () {
    late InMemoryHintProgressStore store;
    late DateTime now;
    late HintFading fading;
    const family = 'blocks.A.regroup.2d';

    setUp(() {
      store = InMemoryHintProgressStore();
      now = DateTime(2026, 12, 1);
      fading = HintFading(store, 'p1', clock: () => now);
    });

    test('a new family starts at L3', () {
      expect(fading.levelOf(family), HintLevel.l3);
    });

    test('three correct answers in a row without a hint: one level down', () {
      fading.correctWithoutHint(family);
      fading.correctWithoutHint(family);
      expect(fading.levelOf(family), HintLevel.l3);
      fading.correctWithoutHint(family);
      expect(fading.levelOf(family), HintLevel.l2);
      expect(store.read('p1', family)!.streak, 0);
    });

    test('a hint starts the streak again', () {
      fading.correctWithoutHint(family);
      fading.correctWithoutHint(family);
      fading.hintUsed(family);
      fading.correctWithoutHint(family);
      expect(fading.levelOf(family), HintLevel.l3);
    });

    test('a struggle takes the level up, to L3 at most', () {
      for (var i = 0; i < 9; i++) {
        fading.correctWithoutHint(family);
      }
      expect(fading.levelOf(family), HintLevel.l0);
      fading.struggled(family);
      expect(fading.levelOf(family), HintLevel.l1);
      for (var i = 0; i < 5; i++) {
        fading.struggled(family);
      }
      expect(fading.levelOf(family), HintLevel.l3);
    });

    test('an independent family starts at L1 after a long break', () {
      for (var i = 0; i < 12; i++) {
        fading.correctWithoutHint(family);
      }
      expect(fading.levelOf(family), HintLevel.l0);
      now = now.add(const Duration(days: 15));
      expect(fading.levelOf(family), HintLevel.l1);
    });

    test('the families and the profiles are separate', () {
      fading.struggled(family);
      for (var i = 0; i < 3; i++) {
        fading.correctWithoutHint('barAdd.E.2d');
      }
      expect(fading.levelOf('barAdd.E.2d'), HintLevel.l2);
      expect(HintFading(store, 'p2').levelOf('barAdd.E.2d'), HintLevel.l3);
    });

    test('a record goes to JSON and back', () {
      final record = HintFamilyRecord(
        level: HintLevel.l1,
        streak: 2,
        lastSeen: DateTime(2026, 12, 1, 10),
      );
      final back = HintFamilyRecord.fromJson(record.toJson());
      expect(back.level, HintLevel.l1);
      expect(back.streak, 2);
      expect(back.lastSeen, DateTime(2026, 12, 1, 10));
    });

    test('the intro flag', () {
      expect(store.introSeen('p1'), isFalse);
      store.markIntroSeen('p1');
      expect(store.introSeen('p1'), isTrue);
      expect(store.introSeen('p2'), isFalse);
    });
  });

  group('Stages', () {
    final t0 = DateTime(2026, 12, 1, 10);

    test('L3 starts with the model; two more wrong tries give the answer', () {
      final flow = HintFlow(HintLevel.l3);
      final first = flow.request(t0) as GiveStage;
      expect(first.stage, HintStage.model);
      flow.give(HintStage.model, t0);
      flow.reachGuided();
      expect(flow.stage, HintStage.guided);
      expect(flow.wrongTry(), isNull);
      expect(flow.wrongTry(), HintStage.answer);
      expect(flow.wrongAfterModel, 2);
    });

    test('L2: the nudge, then the model on the next wrong try', () {
      final flow = HintFlow(HintLevel.l2);
      expect((flow.request(t0) as GiveStage).stage, HintStage.nudge);
      flow.give(HintStage.nudge, t0);
      expect(flow.wrongTry(), HintStage.model);
    });

    test('L1: a wrong try after the nudge does not give the model', () {
      final flow = HintFlow(HintLevel.l1);
      flow.give(HintStage.nudge, t0);
      expect(flow.wrongTry(), isNull);
      // The hint button gives the model after the try.
      expect(
        (flow.request(t0.add(const Duration(seconds: 1))) as GiveStage).stage,
        HintStage.model,
      );
    });

    test('no tap-through: the next stage needs a try or 5 seconds', () {
      final flow = HintFlow(HintLevel.l2);
      flow.give(HintStage.nudge, t0);
      final soon = flow.request(t0.add(const Duration(seconds: 2)));
      expect(soon, isA<RepeatStage>());
      final later = flow.request(t0.add(const Duration(seconds: 5)));
      expect((later as GiveStage).stage, HintStage.model);
    });

    test('the hint button does not give the answer before two wrong tries', () {
      final flow = HintFlow(HintLevel.l3);
      flow.give(HintStage.model, t0);
      flow.reachGuided();
      final late = t0.add(const Duration(minutes: 1));
      expect(flow.request(late), isA<RepeatStage>());
      flow.wrongTry();
      expect(flow.request(late), isA<RepeatStage>());
      flow.wrongTry();
      expect((flow.request(late) as GiveStage).stage, HintStage.answer);
    });

    test('L0 does not offer a hint at the second wrong try', () {
      expect(HintFlow(HintLevel.l0).offersAtSecondTry, isFalse);
      expect(HintFlow(HintLevel.l1).offersAtSecondTry, isTrue);
    });

    test('a targeted nudge comes one time for each value', () {
      final flow = HintFlow(HintLevel.l3);
      expect(flow.firstNudgeFor(53), isTrue);
      expect(flow.firstNudgeFor(53), isFalse);
      expect(flow.firstNudgeFor(52), isTrue);
    });
  });
}
