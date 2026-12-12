/// The cross-math generator (brief, section 5.2). Pure Dart.
///
/// The steps:
///
/// 1. Make a crossword layout with the number of equations of the level
///    ([LayoutGenerator]).
/// 2. Fill the full solution, one equation after the other. The order goes
///    out from the first equation, so each next equation has a known cell.
///    For each equation, the generator selects a skill of the level and
///    values that obey the skill (ranges, carry or borrow, no negative
///    numbers). A search goes back if an equation has no valid value.
///    No equation comes two times in one puzzle (see [equationKey]): the
///    search refuses values that repeat an earlier equation.
/// 3. Remove as many numbers as it can: try to blank each cell, in a random
///    order. Keep a blank only if the solver still fills all the blanks.
///    The solver fills, again and again, each equation with only one blank.
///    Thus the child can always solve the grid step by step, without a
///    guess, and the grid has exactly one solution.
///
/// The generator uses only the seed for the random choices. The same seed
/// and the same level give the same puzzle.
library;

import 'dart:math';

import '../../../core/curriculum/curriculum.dart';
import 'cross_math_settings.dart';
import 'layout_generator.dart';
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
  PuzzleGenerator(this.curriculum, {this.layouts = const LayoutGenerator()});

  final Curriculum curriculum;
  final LayoutGenerator layouts;

  /// The maximum number of layouts for one puzzle.
  static const int maxAttempts = 200;

  /// The maximum number of search steps to fill the values of one layout.
  static const int fillBudget = 3000;

  /// The number of values that the search tries for one equation and skill.
  static const int samplesPerSkill = 3;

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

    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final count =
          config.equationsMin +
          random.nextInt(config.equationsMax - config.equationsMin + 1);
      final layout = layouts.generate(count, random);
      if (layout == null) continue;
      final filled = _Filler(
        layout,
        skills,
        random,
      ).run(mixed: operations.length > 1 && count > 1);
      if (filled == null) continue;
      final (equations, solution) = filled;
      return Puzzle(
        layout: layout,
        equations: equations,
        solution: solution,
        blanks: removeNumbers(equations, solution, random),
        levelId: level.id,
        seed: seed,
      );
    }
    throw GenerationException(
      'no puzzle for level ${level.id} after $maxAttempts tries',
    );
  }
}

/// Removes as many numbers as possible: the maximal set of blanks.
///
/// The function tries each cell in a random order. It keeps the blank only
/// if [propagate] still fills all the blanks. It repeats the pass until a
/// pass removes nothing. (A blank that fails one time fails again later,
/// because more blanks never help the solver. Thus the second pass only
/// confirms that the set is maximal.)
Set<Cell> removeNumbers(
  List<Equation> equations,
  Map<Cell, int> solution,
  Random random,
) {
  final blanks = <Cell>{};
  var changed = true;
  while (changed) {
    changed = false;
    final order = solution.keys.where((c) => !blanks.contains(c)).toList()
      ..sort((a, b) => a.hashCode - b.hashCode)
      ..shuffle(random);
    for (final cell in order) {
      final trial = {...blanks, cell};
      final known = {
        for (final entry in solution.entries)
          if (!trial.contains(entry.key)) entry.key: entry.value,
      };
      if (propagate(equations, known, trial).complete) {
        blanks.add(cell);
        changed = true;
      }
    }
  }
  return blanks;
}

typedef _WeightedSkill = ({Skill skill, int weight});

/// Fills the values of a layout with a depth-first search.
class _Filler {
  _Filler(this.layout, this.skills, this.random);

  final Layout layout;
  final List<_WeightedSkill> skills;
  final Random random;
  final Map<Cell, int> values = {};
  final List<Skill?> chosen = [];

  /// The keys of the equations that the search filled (see [equationKey]).
  final Set<EquationKey> used = {};
  late final List<Line> order = _order();
  int budget = PuzzleGenerator.fillBudget;

  /// The lines in breadth-first order from the first line. Each line after
  /// the first has a cell of an earlier line.
  List<Line> _order() {
    final result = <Line>[layout.lines.first];
    final seen = {layout.lines.first};
    for (var i = 0; i < result.length; i++) {
      for (final cell in result[i].cells) {
        for (final next in layout.linesOf(cell)) {
          if (seen.add(next)) result.add(next);
        }
      }
    }
    return result;
  }

  (List<Equation>, Map<Cell, int>)? run({required bool mixed}) {
    chosen.addAll(List.filled(order.length, null));
    if (!_search(0, mixed)) return null;
    final equations = [
      for (var i = 0; i < order.length; i++)
        Equation(order[i], chosen[i]!.operation, chosen[i]!.id),
    ];
    return (equations, Map.of(values));
  }

  bool _search(int index, bool mixed) {
    if (index == order.length) {
      return !mixed || {for (final s in chosen) s!.operation}.length > 1;
    }
    if (--budget < 0) return false;
    final cells = order[index].cells;
    for (final (skill, triple) in _options(cells)) {
      final key = equationKey(skill.operation, triple[0], triple[1], triple[2]);
      // Refuse an equation that is already in the puzzle.
      if (!used.add(key)) continue;
      final added = [
        for (var p = 0; p < 3; p++)
          if (!values.containsKey(cells[p])) cells[p],
      ];
      for (var p = 0; p < 3; p++) {
        values[cells[p]] = triple[p];
      }
      chosen[index] = skill;
      if (_search(index + 1, mixed)) return true;
      for (final cell in added) {
        values.remove(cell);
      }
      used.remove(key);
      if (budget < 0) return false;
    }
    return false;
  }

  /// The skills in a random order by weight (a weighted shuffle).
  List<Skill> _skillOrder() {
    final keyed = [
      for (final s in skills)
        (s.skill, -log(1 - random.nextDouble()) / s.weight),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    return [for (final k in keyed) k.$1];
  }

  /// The valid (skill, values) options for an equation, in a random order.
  /// The dull options (see [_dull]) come last.
  List<(Skill, List<int>)> _options(List<Cell> cells) {
    final known = [for (final c in cells) values[c]];
    final good = <(Skill, List<int>)>[];
    final dull = <(Skill, List<int>)>[];
    for (final skill in _skillOrder()) {
      final candidates = _candidates(skill, known)..shuffle(random);
      for (final triple in candidates.take(PuzzleGenerator.samplesPerSkill)) {
        (_dull(triple) ? dull : good).add((skill, triple));
      }
    }
    return [...good, ...dull];
  }

  /// True for an equation that teaches little, for example `84 − 84 = 0` or
  /// `19 + 19 = 38`: a zero, or two equal numbers.
  static bool _dull(List<int> triple) =>
      triple.contains(0) ||
      triple[0] == triple[1] ||
      triple[1] == triple[2] ||
      triple[0] == triple[2];

  /// The value triples of [skill] that agree with the known values.
  List<List<int>> _candidates(Skill skill, List<int?> known) {
    final op = skill.operation;
    final result = <List<int>>[];
    void tryPair(int left, int right) {
      final value = op.apply(left, right);
      if (known[2] != null && known[2] != value) return;
      if (skill.accepts(left, right, value)) result.add([left, right, value]);
    }

    final (a, b, c) = (known[0], known[1], known[2]);
    if (a != null && b != null) {
      tryPair(a, b);
    } else if (a != null || b != null) {
      final position = a != null ? 1 : 0;
      if (c != null) {
        final other = solveFor(position, op, a, b, c);
        if (other != null) {
          position == 0 ? tryPair(other, b!) : tryPair(a!, other);
        }
      } else {
        for (final v in skill.operandRange(position).values) {
          position == 0 ? tryPair(v, b!) : tryPair(a!, v);
        }
      }
    } else if (c != null) {
      for (final left in skill.operandRange(0).values) {
        final right = solveFor(1, op, left, null, c);
        if (right != null) tryPair(left, right);
      }
    } else {
      // Nothing is known (the first equation). Select a few first operands
      // at random.
      final range = skill.operandRange(0);
      for (var t = 0; t < 4; t++) {
        final left = range.min + random.nextInt(range.max - range.min + 1);
        for (final right in skill.operandRange(1).values) {
          tryPair(left, right);
        }
      }
    }
    return result;
  }
}
