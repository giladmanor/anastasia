import 'package:anastasia/core/curriculum/curriculum.dart';
import 'package:anastasia/games/cross_math/logic/cross_math_settings.dart';
import 'package:anastasia/games/cross_math/logic/generator.dart';
import 'package:anastasia/games/cross_math/logic/puzzle.dart';
import 'package:anastasia/games/cross_math/logic/solver.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/curriculum_files.dart';

/// The number of seeds for each level.
const int seedsPerLevel = 150;

void main() {
  final curriculum = loadCurriculumFiles();
  final generator = PuzzleGenerator(curriculum);

  for (final level in curriculum.levels) {
    group('Level ${level.id}', () {
      final settings = CrossMathSettings.of(level);
      final puzzles = [
        for (var seed = 0; seed < seedsPerLevel; seed++)
          generator.generate(level, seed),
      ];
      final levelSkills = {for (final s in level.skills) s.skillId};

      test('each puzzle has exactly one solution', () {
        for (final puzzle in puzzles) {
          final solved = solvePuzzle(puzzle);
          expect(solved.complete, isTrue, reason: '$puzzle');
          for (final cell in puzzle.blanks) {
            expect(solved.values[cell], puzzle.solution[cell]);
          }
          // The full search finds no second solution.
          expect(countSolutions(puzzle), 1, reason: '$puzzle');
        }
      });

      test('each equation obeys its skill', () {
        for (final puzzle in puzzles) {
          expect(puzzle.shape, settings.shape);
          expect(puzzle.equations, hasLength(settings.shape.lines.length));
          for (final equation in puzzle.equations) {
            expect(levelSkills, contains(equation.skillId));
            final skill = curriculum.skill(equation.skillId);
            expect(equation.operation, skill.operation);
            final [a, b, r] = [
              for (final c in equation.cells) puzzle.solution[c]!,
            ];
            expect(skill.accepts(a, b, r), isTrue, reason: '$puzzle');
            final regroup = skill.operation == Operation.add
                ? hasCarry(a, b)
                : hasBorrow(a, b);
            if (skill.carry == CarryRule.required) {
              expect(regroup, isTrue, reason: '$puzzle');
            }
            if (skill.carry == CarryRule.none) {
              expect(regroup, isFalse, reason: '$puzzle');
            }
          }
          for (final value in puzzle.solution.values) {
            expect(value, inInclusiveRange(0, maxCellValue));
          }
        }
      });

      test('the blanks obey the level settings', () {
        for (final puzzle in puzzles) {
          expect(
            puzzle.blanks.length,
            inInclusiveRange(settings.blanksMin, settings.blanksMax),
          );
          if (settings.blankCells == BlankCells.results) {
            final results = {for (final e in puzzle.equations) e.result};
            expect(results, containsAll(puzzle.blanks));
          }
          if (settings.chain) {
            expect(solvePuzzle(puzzle).rounds, greaterThanOrEqualTo(2));
          }
        }
      });

      test('a grid mixes + and − if the level has the two', () {
        final operations = {
          for (final s in level.skills) curriculum.skill(s.skillId).operation,
        };
        if (operations.length < 2) return;
        for (final puzzle in puzzles) {
          expect(
            {for (final e in puzzle.equations) e.operation},
            operations,
            reason: '$puzzle',
          );
        }
      });

      test('the generation time stays small', () {
        final watch = Stopwatch()..start();
        for (var seed = 1000; seed < 1100; seed++) {
          generator.generate(level, seed);
        }
        // About 10 ms for each grid6 puzzle on a Mac. The limit leaves room
        // for a slow CI machine.
        expect(watch.elapsedMilliseconds / 100, lessThan(100));
      });
    });
  }

  group('Generator', () {
    test('the same seed gives the same puzzle', () {
      final level = curriculum.levels.last;
      final a = generator.generate(level, 42);
      final b = generator.generate(level, 42);
      expect(a.solution, b.solution);
      expect(a.blanks, b.blanks);
      expect(
        a.equations.map((e) => e.skillId),
        b.equations.map((e) => e.skillId),
      );
    });

    test('different seeds give different puzzles', () {
      final level = curriculum.levels[2];
      final shown = {
        for (var seed = 0; seed < 50; seed++)
          generator.generate(level, seed).toString(),
      };
      expect(shown.length, greaterThan(45));
    });

    test('the 3-digit levels use 3-digit numbers', () {
      final level = curriculum.levels.last;
      final puzzle = generator.generate(level, 7);
      expect(puzzle.solution.values.any((v) => v >= 100), isTrue);
    });

    test('a level with skills that cannot share a cell fails clearly', () {
      final bad = Curriculum.parse(
        skillSources: [
          const CurriculumSource('a', '''
id: big
name_he: "x"
operation: add
operands: {digits: [3, 3]}
result: {min: 900, max: 999}
carry: allowed
grades: [3]
prerequisites: []
difficulty: 4
'''),
          const CurriculumSource('b', '''
id: small
name_he: "x"
operation: sub
operands: {digits: [2, 2]}
result: {min: 0, max: 89}
carry: none
grades: [2]
prerequisites: []
difficulty: 1
'''),
        ],
        levelSources: [
          const CurriculumSource('l', '''
id: bad
name_he: "x"
step: 1
grades: [2]
skills: [{id: big, weight: 1}, {id: small, weight: 1}]
cross_math: {shape: grid6, blanks: {min: 4, max: 5}, blank_cells: any}
'''),
        ],
      );
      expect(
        () => PuzzleGenerator(bad).generate(bad.levels.single, 1),
        throwsA(isA<GenerationException>()),
      );
    });
  });

  group('Solver', () {
    // row0: 25 + 13 = 38, column0: 25 − 12 = 13.
    final row = Equation(const Line(LineAxis.row, 0), Operation.add, 's');
    final column = Equation(const Line(LineAxis.column, 0), Operation.sub, 's');
    const a = Cell(0, 0), b = Cell(0, 1), c = Cell(0, 2);
    const d = Cell(1, 0), g = Cell(2, 0);
    final solution = {a: 25, b: 13, c: 38, d: 12, g: 13};

    Puzzle puzzle(Set<Cell> blanks) => Puzzle(
      shape: GridShape.byId('l2'),
      equations: [row, column],
      solution: solution,
      blanks: blanks,
      levelId: 'test',
      seed: 0,
    );

    test('fills a chain in two rounds', () {
      // a needs column 0. Then b needs a.
      final result = solvePuzzle(puzzle({a, b}));
      expect(result.complete, isTrue);
      expect(result.rounds, 2);
      expect(result.steps.map((s) => s.cell), [a, b]);
      expect(result.values[b], 13);
    });

    test('stops if an equation has two blanks, and the search finds more '
        'than one solution', () {
      final p = puzzle({b, c});
      expect(solvePuzzle(p).complete, isFalse);
      expect(countSolutions(p), 2);
      expect(countSolutions(p, limit: 5), 5);
    });

    test('finds a contradiction', () {
      final wrong = Puzzle(
        shape: GridShape.byId('l2'),
        equations: [row, column],
        solution: {...solution, g: 14},
        blanks: {b},
        levelId: 'test',
        seed: 0,
      );
      expect(solvePuzzle(wrong).contradiction, isTrue);
      expect(countSolutions(wrong), 0);
    });

    test('refuses a negative value', () {
      // 25 − ? = 30 has no whole number from 0 to 999.
      expect(solveFor(1, Operation.sub, 25, null, 30), isNull);
      expect(solveFor(0, Operation.sub, null, 13, 25), 38);
      expect(solveFor(1, Operation.add, 25, null, 38), 13);
      expect(solveFor(2, Operation.sub, 25, 13, null), 12);
    });
  });
}
