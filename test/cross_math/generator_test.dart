import 'dart:math';

import 'package:anastasia/core/adapt/adaptation_rules.dart';
import 'package:anastasia/core/adapt/level_mix.dart';
import 'package:anastasia/core/curriculum/curriculum.dart';
import 'package:anastasia/core/progress/profile_progress.dart';
import 'package:anastasia/games/cross_math/logic/cross_math_settings.dart';
import 'package:anastasia/games/cross_math/logic/generator.dart';
import 'package:anastasia/games/cross_math/logic/layout_generator.dart';
import 'package:anastasia/games/cross_math/logic/puzzle.dart';
import 'package:anastasia/games/cross_math/logic/solver.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/curriculum_files.dart';

/// The number of seeds for each level.
const int seedsPerLevel = 60;

/// The number of seeds for each level in the test of repeated equations.
const int extraSeedsPerLevel = 300;

/// Checks the rules of a valid layout (see `layout_generator.dart`), with an
/// implementation that is independent of the generator.
void expectValidLayout(Layout layout, {int maxRows = 8, int maxCols = 10}) {
  final lines = layout.lines;
  expect(layout.rows, lessThanOrEqualTo(maxRows));
  expect(layout.cols, lessThanOrEqualTo(maxCols));
  final cells = layout.cells;
  expect(cells.every((c) => c.row >= 0 && c.col >= 0), isTrue);
  Line? lineOf(Cell cell, LineAxis axis) {
    final found = lines.where((l) => l.axis == axis && l.cells.contains(cell));
    expect(found.length, lessThanOrEqualTo(1), reason: 'overlap at $cell');
    return found.firstOrNull;
  }

  for (final cell in cells) {
    final right = Cell(cell.row, cell.col + 1);
    if (cells.contains(right)) {
      final line = lineOf(cell, LineAxis.across);
      expect(line, isNotNull, reason: '$cell and $right touch\n$layout');
      expect(line!.cells, contains(right), reason: '$layout');
    }
    final below = Cell(cell.row + 1, cell.col);
    if (cells.contains(below)) {
      final line = lineOf(cell, LineAxis.down);
      expect(line, isNotNull, reason: '$cell and $below touch\n$layout');
      expect(line!.cells, contains(below), reason: '$layout');
    }
  }
  for (final line in lines) {
    final shared = line.cells.where((c) => layout.linesOf(c).length > 1).length;
    expect(shared, lessThanOrEqualTo(2), reason: '$line\n$layout');
  }
  // All the lines make one connected structure.
  final reached = {lines.first};
  var grew = true;
  while (grew) {
    grew = false;
    for (final line in lines) {
      if (reached.contains(line)) continue;
      if (line.cells.any((c) => reached.any((r) => r.cells.contains(c)))) {
        reached.add(line);
        grew = true;
      }
    }
  }
  expect(reached.length, lines.length, reason: 'not connected\n$layout');
}

/// The keys of the equations of [puzzle] that come two times or more (see
/// [equationKey]).
List<EquationKey> repeatedEquations(Puzzle puzzle) {
  final seen = <EquationKey>{};
  final repeated = <EquationKey>[];
  for (final equation in puzzle.equations) {
    final [a, b, r] = [for (final c in equation.cells) puzzle.solution[c]!];
    final key = equationKey(equation.operation, a, b, r);
    if (!seen.add(key)) repeated.add(key);
  }
  return repeated;
}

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

      test('each grid has the number of equations of the level', () {
        for (final puzzle in puzzles) {
          expect(
            puzzle.equations.length,
            inInclusiveRange(settings.equationsMin, settings.equationsMax),
          );
          expect(
            puzzle.equations.map((e) => e.line).toSet(),
            puzzle.layout.lines.toSet(),
          );
        }
      });

      test('each layout is a valid, connected crossword', () {
        for (final puzzle in puzzles) {
          expectValidLayout(puzzle.layout);
        }
      });

      test('each puzzle has exactly one solution, step by step', () {
        for (final puzzle in puzzles) {
          final solved = solvePuzzle(puzzle);
          expect(solved.complete, isTrue, reason: '$puzzle');
          for (final cell in puzzle.blanks) {
            expect(solved.values[cell], puzzle.solution[cell]);
          }
          expect(countSolutions(puzzle), 1, reason: '$puzzle');
        }
      });

      test('the removal of numbers is maximal', () {
        for (final puzzle in puzzles) {
          // Each blank needs its own equation, so there are not more blanks
          // than equations.
          expect(
            puzzle.blanks.length,
            lessThanOrEqualTo(puzzle.equations.length),
          );
          for (final cell in puzzle.givens.keys) {
            final more = {...puzzle.blanks, cell};
            final known = {
              for (final e in puzzle.solution.entries)
                if (!more.contains(e.key)) e.key: e.value,
            };
            expect(
              propagate(puzzle.equations, known, more).complete,
              isFalse,
              reason: 'the given $cell can also be blank\n$puzzle',
            );
          }
        }
      });

      test('each equation obeys its skill', () {
        for (final puzzle in puzzles) {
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

      test('no equation comes two times in one puzzle', () {
        for (var seed = 0; seed < extraSeedsPerLevel; seed++) {
          final puzzle = seed < puzzles.length
              ? puzzles[seed]
              : generator.generate(level, seed);
          expect(repeatedEquations(puzzle), isEmpty, reason: '$puzzle');
        }
      });

      test('a large skill weight still gives puzzles with no repeated '
          'equation, and more equations of that skill', () {
        // The adaptation factor (up to 3) times the practice factor of a
        // hint that showed the answer (3).
        for (final heavy in level.skills) {
          final weighted = level.withWeights({heavy.skillId: heavy.weight * 9});
          var plain = 0;
          var more = 0;
          for (var seed = 0; seed < 40; seed++) {
            final puzzle = generator.generate(weighted, seed);
            expect(repeatedEquations(puzzle), isEmpty, reason: '$puzzle');
            more += puzzle.equations
                .where((e) => e.skillId == heavy.skillId)
                .length;
            plain += puzzles[seed].equations
                .where((e) => e.skillId == heavy.skillId)
                .length;
          }
          expect(more, greaterThan(plain), reason: heavy.skillId);
        }
      });

      test('a grid mixes the operations if the level has more than one', () {
        final operations = {
          for (final s in level.skills) curriculum.skill(s.skillId).operation,
        };
        if (operations.length < 2) return;
        for (final puzzle in puzzles) {
          final used = {for (final e in puzzle.equations) e.operation};
          expect(used.length, greaterThan(1), reason: '$puzzle');
          expect(operations.containsAll(used), isTrue, reason: '$puzzle');
        }
      });

      test('the generation time stays small', () {
        final watch = Stopwatch()..start();
        for (var seed = 1000; seed < 1050; seed++) {
          generator.generate(level, seed);
        }
        // About 20 ms for each grid of the hardest level on a Mac. The limit
        // leaves room for a slow CI machine.
        expect(watch.elapsedMilliseconds / 50, lessThan(200));
      });
    });
  }

  group('Layout generator', () {
    test('makes valid layouts for each count from 2 to 15', () {
      const layouts = LayoutGenerator();
      for (var count = 2; count <= 15; count++) {
        var made = 0;
        for (var seed = 0; seed < 40; seed++) {
          final layout = layouts.generate(count, Random(seed));
          if (layout == null) continue;
          made++;
          expect(layout.lines, hasLength(count));
          expectValidLayout(layout);
        }
        // Some tries fail; the puzzle generator then tries a new layout.
        expect(made, greaterThan(2), reason: 'count $count');
      }
    });

    test('different seeds give different structures', () {
      const layouts = LayoutGenerator();
      final made = [
        for (var seed = 0; seed < 30; seed++)
          layouts.generate(12, Random(seed))?.toString(),
      ].whereType<String>().toList();
      expect(made.length, greaterThan(10));
      expect(made.toSet().length, made.length);
    });
  });

  group('Generator', () {
    test('the same seed gives the same puzzle', () {
      final level = curriculum.levels.last;
      final a = generator.generate(level, 42);
      final b = generator.generate(level, 42);
      expect(a.solution, b.solution);
      expect(a.blanks, b.blanks);
      expect(a.layout.lines, b.layout.lines);
      expect(
        a.equations.map((e) => e.skillId),
        b.equations.map((e) => e.skillId),
      );
    });

    test('the 3-digit levels use 3-digit numbers', () {
      final puzzle = generator.generate(curriculum.levels.last, 7);
      expect(puzzle.solution.values.any((v) => v >= 100), isTrue);
    });

    test('the equation key: a commuted addition is the same equation, a '
        'fact family is not', () {
      final key = equationKey(Operation.add, 25, 34, 59);
      expect(equationKey(Operation.add, 25, 34, 59), key);
      expect(equationKey(Operation.add, 34, 25, 59), key);
      expect(equationKey(Operation.sub, 59, 34, 25), isNot(key));
      expect(equationKey(Operation.sub, 59, 25, 34), isNot(key));
      expect(
        equationKey(Operation.sub, 59, 34, 25),
        isNot(equationKey(Operation.sub, 59, 25, 34)),
      );
      // A subtraction is not commutative.
      expect(
        equationKey(Operation.sub, 59, 34, 25),
        isNot(equationKey(Operation.sub, 34, 59, 25)),
      );
      expect(
        equationKey(Operation.add, 25, 34, 59),
        isNot(equationKey(Operation.add, 25, 35, 60)),
      );
    });

    test('maximal removal keeps one blank for each equation in a chain', () {
      // 25 + 13 = 38 across, 25 − 12 = 13 down: 5 cells, 2 equations.
      final equations = [
        const Equation(Line(LineAxis.across, 0, 0), Operation.add, 's'),
        const Equation(Line(LineAxis.down, 0, 0), Operation.sub, 's'),
      ];
      const a = Cell(0, 0), b = Cell(0, 1), c = Cell(0, 2);
      const d = Cell(1, 0), g = Cell(2, 0);
      final solution = {a: 25, b: 13, c: 38, d: 12, g: 13};
      for (var seed = 0; seed < 10; seed++) {
        final blanks = removeNumbers(equations, solution, Random(seed));
        expect(blanks, hasLength(2));
        expect(
          propagate(equations, {
            for (final e in solution.entries)
              if (!blanks.contains(e.key)) e.key: e.value,
          }, blanks).complete,
          isTrue,
        );
      }
    });

    test('a level with no valid equation fails clearly', () {
      final bad = Curriculum.parse(
        skillSources: [
          const CurriculumSource('a', '''
id: big
name_he: "x"
operation: add
operands: {digits: [2, 2]}
result: {min: 199, max: 199}
carry: allowed
grades: [3]
prerequisites: []
difficulty: 4
'''),
        ],
        levelSources: [
          const CurriculumSource('l', '''
id: bad
name_he: "x"
step: 0
grades: [2]
skills: [{id: big, weight: 1}]
cross_math: {equations: {min: 10, max: 10}}
'''),
        ],
      );
      expect(
        () => PuzzleGenerator(bad).generate(bad.levels.single, 1),
        throwsA(isA<GenerationException>()),
      );
    });
  });

  group('Multiplication and division', () {
    test('the equation key: a commuted product is the same equation, a '
        'division keeps its order', () {
      expect(
        equationKey(Operation.mul, 3, 4, 12),
        equationKey(Operation.mul, 4, 3, 12),
      );
      expect(
        equationKey(Operation.div, 12, 4, 3),
        isNot(equationKey(Operation.div, 12, 3, 4)),
      );
      expect(
        equationKey(Operation.mul, 3, 4, 12),
        isNot(equationKey(Operation.div, 12, 4, 3)),
      );
    });

    test('whole-number results only, and no division by 0', () {
      expect(Operation.div.apply(12, 5), isNull);
      expect(Operation.div.apply(12, 0), isNull);
      expect(Operation.div.apply(12, 4), 3);
      expect(solveFor(2, Operation.div, 12, 5, null), isNull);
      expect(solveFor(1, Operation.div, 12, null, 0), isNull);
      expect(solveFor(0, Operation.div, null, 4, 3), 12);
      expect(solveFor(1, Operation.div, 12, null, 3), 4);
      expect(solveFor(0, Operation.mul, null, 4, 12), 3);
      expect(solveFor(1, Operation.mul, 5, null, 12), isNull);
      // 0 × ? = 0 has more than one value: the solver does not fill it.
      expect(isUndetermined(1, Operation.mul, 0, null, 0), isTrue);
      expect(isUndetermined(1, Operation.mul, 3, null, 0), isFalse);
      expect(isUndetermined(1, Operation.div, 0, null, 0), isTrue);
    });

    test('the levels with × and : obey the table and the ranges', () {
      for (final id in ['level_06', 'level_07', 'level_08', 'level_11']) {
        final level = curriculum.level(id);
        var products = 0, quotients = 0;
        for (var seed = 0; seed < 40; seed++) {
          final puzzle = generator.generate(level, seed);
          expect(countSolutions(puzzle), 1, reason: '$puzzle');
          for (final e in puzzle.equations) {
            final [a, b, r] = [for (final c in e.cells) puzzle.solution[c]!];
            final skill = curriculum.skill(e.skillId);
            expect(skill.accepts(a, b, r), isTrue, reason: '$puzzle');
            if (e.operation == Operation.mul) {
              products++;
              expect(a * b, r);
              if (skill.factors.isNotEmpty) {
                expect(
                  skill.factors.contains(a) || skill.factors.contains(b),
                  isTrue,
                );
              }
            }
            if (e.operation == Operation.div) {
              quotients++;
              expect(b, greaterThan(0));
              expect(b * r, a);
              if (skill.factors.isNotEmpty) {
                expect(skill.factors, contains(b));
              }
            }
          }
        }
        expect(products, greaterThan(0), reason: id);
        if (id != 'level_06') expect(quotients, greaterThan(0), reason: id);
      }
    });

    test('a mix of three levels: many seeds, one solution, no repeat, each '
        'rule of the level of each equation', () {
      final mix = LevelMix([
        LevelShare(curriculum.level('level_07'), 0.5),
        LevelShare(curriculum.level('level_08'), 0.35),
        LevelShare(curriculum.level('level_06'), 0.15),
      ]);
      final levels = <String>{};
      for (var seed = 0; seed < 150; seed++) {
        final puzzle = generator.generate(
          curriculum.level('level_07'),
          seed,
          mix: mix,
        );
        expect(countSolutions(puzzle), 1, reason: '$puzzle');
        expect(repeatedEquations(puzzle), isEmpty, reason: '$puzzle');
        for (final e in puzzle.equations) {
          final level = curriculum.level(e.levelId!);
          levels.add(level.id);
          expect(
            level.skills.map((s) => s.skillId),
            contains(e.skillId),
            reason: '$puzzle',
          );
          final [a, b, r] = [for (final c in e.cells) puzzle.solution[c]!];
          expect(curriculum.skill(e.skillId).accepts(a, b, r), isTrue);
        }
      }
      expect(levels, {'level_06', 'level_07', 'level_08'});
    });

    test('a grid of the highest level with its mix is fast', () {
      final rules = AdaptationRules(loadAdaptationFile());
      final top = curriculum.levels.last;
      final mix = rules.mixAt(
        curriculum,
        top.step - 0.5,
        ProfileProgress(profileId: 'p'),
      );
      final watch = Stopwatch()..start();
      var worst = 0;
      for (var seed = 0; seed < 50; seed++) {
        final start = watch.elapsedMilliseconds;
        generator.generate(top, seed, mix: mix);
        worst = max(worst, watch.elapsedMilliseconds - start);
      }
      final mean = watch.elapsedMilliseconds / 50;
      // ignore: avoid_print
      print('grid time, highest level: mean $mean ms, worst $worst ms');
      // About 10 ms for each grid on a Mac. The limit leaves room for a
      // slow CI machine and the entry-level tablet.
      expect(mean, lessThan(200));
    });
  });

  group('Solver', () {
    // row0: 25 + 13 = 38, column0: 25 − 12 = 13.
    final row = Equation(const Line(LineAxis.across, 0, 0), Operation.add, 's');
    final column = Equation(
      const Line(LineAxis.down, 0, 0),
      Operation.sub,
      's',
    );
    const a = Cell(0, 0), b = Cell(0, 1), c = Cell(0, 2);
    const d = Cell(1, 0), g = Cell(2, 0);
    final solution = {a: 25, b: 13, c: 38, d: 12, g: 13};

    Puzzle puzzle(Set<Cell> blanks) => Puzzle(
      layout: Layout([row.line, column.line]),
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
        layout: Layout([row.line, column.line]),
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
