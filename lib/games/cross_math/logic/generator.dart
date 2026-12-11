/// The cross-math generator (brief, section 5.2). Pure Dart.
///
/// The steps:
///
/// 1. Take the grid shape of the level.
/// 2. Select a skill for each equation, by the weights of the level. If the
///    level has addition and subtraction, the grid gets the two operations.
/// 3. Fill the equations one after the other. For each equation, list each
///    value that obeys the skill and the other equations of the cell, and
///    select one at random.
/// 4. Select the blank cells.
/// 5. Run the solver. It must fill each blank, so there is exactly one
///    solution. If the level asks for a chain, the solver must need two or
///    more rounds. If not, select different blanks (or start again).
///
/// The generator uses only the seed for the random choices. The same seed
/// and the same level give the same puzzle.
library;

import 'dart:math';

import '../../../core/curriculum/curriculum.dart';
import 'cross_math_settings.dart';
import 'puzzle.dart';
import 'solver.dart';

/// The generator did not find a puzzle for a level.
class GenerationException implements Exception {
  GenerationException(this.message);

  final String message;

  @override
  String toString() => 'GenerationException: $message';
}

/// Makes cross-math puzzles from the curriculum data.
class PuzzleGenerator {
  PuzzleGenerator(this.curriculum);

  final Curriculum curriculum;

  /// The maximum number of full tries (skills and values) for one puzzle.
  static const int maxAttempts = 3000;

  /// The maximum number of blank selections for one solution.
  static const int maxBlankTries = 60;

  /// Makes a puzzle for [level] with [seed].
  ///
  /// Throws a [GenerationException] if the level data does not allow a
  /// puzzle (for example, skills that cannot share a cell).
  Puzzle generate(Level level, int seed, {CrossMathSettings? settings}) {
    final config = settings ?? CrossMathSettings.of(level);
    final random = Random(seed);
    final skills = [
      for (final entry in level.skills)
        (skill: curriculum.skill(entry.skillId), weight: entry.weight),
    ];
    final operations = {for (final s in skills) s.skill.operation};
    final mixed = operations.length > 1 && config.shape.lines.length > 1;

    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final chosen = _chooseSkills(config.shape, skills, mixed, random);
      final equations = [
        for (var i = 0; i < config.shape.lines.length; i++)
          Equation(config.shape.lines[i], chosen[i].operation, chosen[i].id),
      ];
      if (!_rangesMeet(equations, chosen)) continue;
      if (!_operationsCanClose(equations, random)) continue;
      final solution = _fill(equations, chosen, random);
      if (solution == null) continue;
      final blanks = _chooseBlanks(equations, solution, config, random);
      if (blanks == null) continue;
      return Puzzle(
        shape: config.shape,
        equations: equations,
        solution: solution,
        blanks: blanks,
        levelId: level.id,
        seed: seed,
      );
    }
    throw GenerationException(
      'no puzzle for level ${level.id} after $maxAttempts tries',
    );
  }

  List<Skill> _chooseSkills(
    GridShape shape,
    List<({Skill skill, int weight})> skills,
    bool mixed,
    Random random,
  ) {
    final total = skills.fold<int>(0, (sum, s) => sum + s.weight);
    Skill pick() {
      var r = random.nextInt(total);
      for (final s in skills) {
        r -= s.weight;
        if (r < 0) return s.skill;
      }
      return skills.last.skill;
    }

    while (true) {
      final chosen = [for (final _ in shape.lines) pick()];
      if (!mixed) return chosen;
      final ops = {for (final s in chosen) s.operation};
      if (ops.length > 1) return chosen;
    }
  }

  /// Returns true if each shared cell has a value range that obeys each of
  /// its equations. For example, a 2-digit operand cannot be the result of
  /// "3-digit + 3-digit".
  bool _rangesMeet(List<Equation> equations, List<Skill> skills) {
    final ranges = <Cell, NumberRange>{};
    for (var i = 0; i < equations.length; i++) {
      for (final cell in equations[i].cells) {
        final range = _roleRange(equations[i], skills[i], cell);
        final earlier = ranges[cell];
        final both = earlier == null ? range : earlier.intersect(range);
        if (both == null) return false;
        ranges[cell] = both;
      }
    }
    return true;
  }

  /// Returns true if the operations of a grid with closed loops (for example
  /// `grid6`) can be true together.
  ///
  /// In `grid6`, the last cell is in a row and in a column. Some mixes of `+`
  /// and `−` give two different values for it. The check fills the grid with
  /// large random numbers, with no range limits. A wrong mix then gives two
  /// different values. This is much faster than a search of the values.
  bool _operationsCanClose(List<Equation> equations, Random random) {
    final values = <Cell, int>{};
    for (final equation in equations) {
      final cells = equation.cells;
      final op = equation.operation;
      final known = [for (final c in cells) values[c]];
      final missing = known.where((v) => v == null).length;
      if (missing == 0) {
        if (op.apply(known[0]!, known[1]!) != known[2]) return false;
        continue;
      }
      // Give a random value to each unknown operand, but leave one cell
      // for the equation to compute.
      for (var p = 0; p < 2 && known.where((v) => v == null).length > 1; p++) {
        known[p] ??= values[cells[p]] = 1000000 + random.nextInt(1000000);
      }
      if (known[2] == null) {
        values[cells[2]] = op.apply(known[0]!, known[1]!);
      } else if (known[0] == null) {
        values[cells[0]] = op == Operation.add
            ? known[2]! - known[1]!
            : known[2]! + known[1]!;
      } else {
        values[cells[1]] = op == Operation.add
            ? known[2]! - known[0]!
            : known[0]! - known[2]!;
      }
    }
    return true;
  }

  // The range that a value of [cell] must have in [equation] with [skill].
  NumberRange _roleRange(Equation equation, Skill skill, Cell cell) {
    final position = equation.cells.indexOf(cell);
    return position == 2 ? skill.result : skill.operandRange(position);
  }

  /// Fills each equation. Returns null if a choice has no valid value.
  Map<Cell, int>? _fill(
    List<Equation> equations,
    List<Skill> skills,
    Random random,
  ) {
    final values = <Cell, int>{};

    // True if [value] in [cell] fits each equation of the cell.
    bool fits(Cell cell, int value) {
      for (var i = 0; i < equations.length; i++) {
        if (!equations[i].cells.contains(cell)) continue;
        if (!_roleRange(equations[i], skills[i], cell).contains(value)) {
          return false;
        }
      }
      return true;
    }

    for (var i = 0; i < equations.length; i++) {
      final equation = equations[i];
      final skill = skills[i];
      final cells = equation.cells;
      final known = [for (final c in cells) values[c]];
      final unknown = [
        for (var p = 0; p < 3; p++)
          if (known[p] == null) p,
      ];

      // The candidate values of the three cells.
      final candidates = <List<int>>[];
      void tryTriple(int left, int right) {
        final result = skill.operation.apply(left, right);
        if (!skill.accepts(left, right, result)) return;
        final triple = [left, right, result];
        for (final p in unknown) {
          if (!fits(cells[p], triple[p])) return;
        }
        candidates.add(triple);
      }

      if (unknown.isEmpty) {
        if (!skill.accepts(known[0]!, known[1]!, known[2]!)) return null;
        continue;
      } else if (known[0] != null && known[1] != null) {
        tryTriple(known[0]!, known[1]!);
      } else if (known[0] != null || known[1] != null) {
        // One operand is known. List the other operand.
        final position = known[0] != null ? 1 : 0;
        for (final v in skill.operandRange(position).values) {
          final left = position == 0 ? v : known[0]!;
          final right = position == 1 ? v : known[1]!;
          if (known[2] != null &&
              skill.operation.apply(left, right) != known[2]) {
            continue;
          }
          tryTriple(left, right);
        }
      } else if (known[2] != null) {
        // Only the result is known. List the first operand.
        for (final left in skill.operandRange(0).values) {
          final right = solveFor(1, skill.operation, left, null, known[2]);
          if (right != null) tryTriple(left, right);
        }
      } else {
        // Nothing is known. Select the first operand at random, then list
        // the second operand.
        final range = skill.operandRange(0);
        for (var t = 0; t < 20 && candidates.isEmpty; t++) {
          final left = range.min + random.nextInt(range.max - range.min + 1);
          if (!fits(cells[0], left)) continue;
          for (final right in skill.operandRange(1).values) {
            tryTriple(left, right);
          }
        }
      }
      if (candidates.isEmpty) return null;
      final triple = candidates[random.nextInt(candidates.length)];
      for (var p = 0; p < 3; p++) {
        values[cells[p]] = triple[p];
      }
    }
    return values;
  }

  /// Selects the blank cells. Returns null if no selection has one solution.
  Set<Cell>? _chooseBlanks(
    List<Equation> equations,
    Map<Cell, int> solution,
    CrossMathSettings config,
    Random random,
  ) {
    final allowed = switch (config.blankCells) {
      BlankCells.results => {for (final e in equations) e.result},
      BlankCells.any => solution.keys.toSet(),
    }.toList()..sort((a, b) => a.hashCode - b.hashCode);
    for (var t = 0; t < maxBlankTries; t++) {
      final span = config.blanksMax - config.blanksMin + 1;
      final count = min(
        config.blanksMin + random.nextInt(span),
        allowed.length,
      );
      final blanks = (List.of(allowed)..shuffle(random)).take(count).toSet();
      final known = {
        for (final entry in solution.entries)
          if (!blanks.contains(entry.key)) entry.key: entry.value,
      };
      final result = propagate(equations, known, blanks);
      if (!result.complete) continue;
      if (config.chain && result.rounds < 2) continue;
      return blanks;
    }
    return null;
  }
}
