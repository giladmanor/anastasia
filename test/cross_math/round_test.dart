import 'package:anastasia/games/cross_math/logic/hints.dart';
import 'package:anastasia/games/cross_math/logic/puzzle.dart';
import 'package:anastasia/games/cross_math/logic/round.dart';
import 'package:anastasia/games/cross_math/logic/solver.dart';
import 'package:flutter_test/flutter_test.dart';

// Four equations in a 3 × 3 block (the example of the first brief draft):
//  25 + 13 = 38
//   +    −
//  14 +  6 = 20
//   =    =
//  39    7
const a = Cell(0, 0), b = Cell(0, 1), c = Cell(0, 2);
const d = Cell(1, 0), e = Cell(1, 1), f = Cell(1, 2);
const g = Cell(2, 0), h = Cell(2, 1);

Puzzle briefPuzzle(Set<Cell> blanks) => Puzzle(
  layout: Layout(const [
    Line(LineAxis.across, 0, 0),
    Line(LineAxis.across, 1, 0),
    Line(LineAxis.down, 0, 0),
    Line(LineAxis.down, 0, 1),
  ]),
  equations: const [
    Equation(Line(LineAxis.across, 0, 0), Operation.add, 'add'),
    Equation(Line(LineAxis.across, 1, 0), Operation.add, 'add'),
    Equation(Line(LineAxis.down, 0, 0), Operation.add, 'add'),
    Equation(Line(LineAxis.down, 0, 1), Operation.sub, 'sub'),
  ],
  solution: {a: 25, b: 13, c: 38, d: 14, e: 6, f: 20, g: 39, h: 7},
  blanks: blanks,
  levelId: 'test',
  seed: 0,
);

void main() {
  test('the brief puzzle with a chain has one solution', () {
    final puzzle = briefPuzzle({b, e, c});
    expect(solvePuzzle(puzzle).complete, isTrue);
    expect(countSolutions(puzzle), 1);
  });

  group('Round', () {
    test('a wrong value, then the correct value', () {
      final round = CrossMathRound(briefPuzzle({c, h}));
      final wrong = round.enter(c, 37);
      expect(wrong.correct, isFalse);
      expect(wrong.tryNumber, 1);
      expect(wrong.offerHint, isFalse);
      expect(wrong.expression, '25 + 13 = 37');
      expect(round.open, {c, h});

      final right = round.enter(c, 38);
      expect(right.correct, isTrue);
      expect(right.tryNumber, 2);
      expect(right.completedLines.map((e) => e.line.id), ['across_r0c0']);
      expect(right.gridComplete, isFalse);
      expect(round.open, {h});
    });

    test('the second wrong try offers a hint', () {
      final round = CrossMathRound(briefPuzzle({c}));
      round.enter(c, 1);
      expect(round.enter(c, 2).offerHint, isTrue);
    });

    test('the expression shows "?" for a different open cell', () {
      final round = CrossMathRound(briefPuzzle({a, b}));
      expect(round.enter(a, 24).expression, '24 + ? = 38');
    });

    test('a streak counts the correct values in a row', () {
      final round = CrossMathRound(briefPuzzle({c, f, g, h}));
      expect(round.enter(c, 38).streak, 1);
      expect(round.enter(f, 20).streak, 2);
      final third = round.enter(g, 39);
      expect(third.streak, 3);
      expect(third.streakMilestone, isTrue);
      expect(round.enter(h, 8).streak, 0);
      final last = round.enter(h, 7);
      expect(last.streak, 1);
      expect(last.gridComplete, isTrue);
      expect(last.completedLines.map((e) => e.line.id), ['down_r0c1']);
    });

    test('the result counts the first tries and the hints', () {
      var now = DateTime(2026, 1, 1, 10);
      final round = CrossMathRound(briefPuzzle({c, f, h}), clock: () => now);
      round.enter(c, 38);
      round.nextHint(selected: f);
      round.enter(f, 20); // After a hint: not a first-try value.
      round.enter(h, 9);
      round.enter(h, 7);
      now = now.add(const Duration(seconds: 75));
      final result = round.result();
      expect(result.blanks, 3);
      expect(result.firstTryCorrect, 1);
      expect(result.wrongTries, 1);
      expect(result.hints, 1);
      expect(result.time.inSeconds, 75);
      expect(result.toJson()['first_try_correct_pct'], 33);
    });

    test('an entry in a closed cell is an error', () {
      final round = CrossMathRound(briefPuzzle({c}));
      expect(() => round.enter(a, 25), throwsArgumentError);
    });
  });

  group('Hints', () {
    test('the steps go from highlight to the first digit, then stay', () {
      final round = CrossMathRound(briefPuzzle({c}));
      final steps = [
        for (var i = 0; i < 5; i++) round.nextHint(selected: c)!.step,
      ];
      expect(steps, [
        HintStep.highlight,
        HintStep.read,
        HintStep.helper,
        HintStep.firstDigit,
        HintStep.firstDigit,
      ]);
      expect(round.hintsUsed, 5);
    });

    test('a hint uses a different equation if the selected cell has no '
        'equation with one blank', () {
      // b is in row 0 (with c) and column 1 (with e): two blanks each.
      final puzzle = briefPuzzle({b, c, e});
      final plan = planHint(puzzle, puzzle.blanks, preferred: b)!;
      expect(plan.cell, isNot(b));
      expect(plan.equation.cells.where(puzzle.blanks.contains), [plan.cell]);
    });

    test('the helper gives the calculation of the missing number', () {
      final puzzle = briefPuzzle({a, b, h, c});
      final values = puzzle.solution;
      HintPlan plan(Cell cell, Line line) =>
          HintPlan(puzzle.equationOf(line)!, cell, values[cell]!);
      const row0 = Line(LineAxis.across, 0, 0);
      const column1 = Line(LineAxis.down, 0, 1);
      // 25 + ? = 38 gives 38 − 25 = ?.
      expect(plan(b, row0).helperTokens(values), ['38', '−', '25', '=', null]);
      // ? + 13 = 38 gives 38 − 13 = ?.
      expect(plan(a, row0).helperTokens(values), ['38', '−', '13', '=', null]);
      // 25 + 13 = ? stays.
      expect(plan(c, row0).helperTokens(values), ['25', '+', '13', '=', null]);
      // ? − 6 = 7 gives 7 + 6 = ?.
      expect(plan(b, column1).helperTokens(values), ['7', '+', '6', '=', null]);
      // 13 − ? = 7 gives 13 − 7 = ?.
      const e1 = Cell(1, 1);
      expect(plan(e1, column1).helperTokens(values), [
        '13',
        '−',
        '7',
        '=',
        null,
      ]);
      expect(plan(c, row0).firstDigit, '3');
    });
  });
}
