/// The cross-math generator (brief, section 5.2). Pure Dart.
///
/// The steps:
///
/// 1. Make a crossword layout with the number of equations of the level
///    ([LayoutGenerator]).
/// 2. Fill the full solution, one equation after the other. The order goes
///    out from the first equation, so each next equation has a known cell.
///    Each equation samples its level from the [LevelMix] (brief, section
///    7.2). The generator then selects a skill of that level and values that
///    obey the skill (ranges, carry or borrow, the table of `×` and `:`, no
///    negative numbers, whole-number results). If no skill of the sampled
///    level fits, the other levels of the mix can fill the equation. A search goes back if an equation has no valid value.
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

import '../../../core/adapt/level_mix.dart';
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
  /// [level] gives the settings of the grid (the number of equations, the
  /// hints) and the ID of the puzzle. [mix] gives the levels of the
  /// equations. If [mix] is null, all the equations come from [level].
  ///
  /// Throws a [GenerationException] if the level data does not allow a
  /// puzzle (for example, skills that cannot share a cell).
  Puzzle generate(
    Level level,
    int seed, {
    CrossMathSettings? settings,
    LevelMix? mix,
  }) {
    final config = settings ?? CrossMathSettings.of(level);
    final random = Random(seed);
    final levels = (mix ?? LevelMix.single(level)).shares
        .where((s) => s.share > 0)
        .toList();
    final options = <_WeightedSkill>[];
    for (final entry in levels) {
      final total = entry.level.skills.fold(0, (sum, s) => sum + s.weight);
      for (final s in entry.level.skills) {
        options.add((
          skill: curriculum.skill(s.skillId),
          levelId: entry.level.id,
          weight: entry.share * s.weight / total,
        ));
      }
    }
    final operations = {for (final s in options) s.skill.operation};

    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final count =
          config.equationsMin +
          random.nextInt(config.equationsMax - config.equationsMin + 1);
      final layout = layouts.generate(count, random);
      if (layout == null) continue;
      // The level of each equation, sampled from the mix.
      final planned = [
        for (var i = 0; i < count; i++) _sampleLevel(levels, random),
      ];
      final filled = _Filler(
        layout,
        options,
        planned,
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

  static String _sampleLevel(List<LevelShare> levels, Random random) {
    final total = levels.fold(0.0, (sum, s) => sum + s.share);
    var x = random.nextDouble() * total;
    for (final s in levels) {
      x -= s.share;
      if (x < 0) return s.level.id;
    }
    return levels.last.level.id;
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

typedef _WeightedSkill = ({Skill skill, String levelId, double weight});

/// Fills the values of a layout with a depth-first search.
class _Filler {
  _Filler(this.layout, this.skills, this.planned, this.random);

  final Layout layout;
  final List<_WeightedSkill> skills;

  /// The sampled level of each equation, in the order of the search.
  final List<String> planned;
  final Random random;
  final Map<Cell, int> values = {};
  final List<_WeightedSkill?> chosen = [];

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
        Equation(
          order[i],
          chosen[i]!.skill.operation,
          chosen[i]!.skill.id,
          levelId: chosen[i]!.levelId,
        ),
    ];
    return (equations, Map.of(values));
  }

  bool _search(int index, bool mixed) {
    if (index == order.length) {
      return !mixed || {for (final s in chosen) s!.skill.operation}.length > 1;
    }
    if (--budget < 0) return false;
    final cells = order[index].cells;
    for (final (option, triple) in _options(cells, planned[index])) {
      final key = equationKey(
        option.skill.operation,
        triple[0],
        triple[1],
        triple[2],
      );
      // Refuse an equation that is already in the puzzle.
      if (!used.add(key)) continue;
      final added = [
        for (var p = 0; p < 3; p++)
          if (!values.containsKey(cells[p])) cells[p],
      ];
      for (var p = 0; p < 3; p++) {
        values[cells[p]] = triple[p];
      }
      chosen[index] = option;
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
  List<_WeightedSkill> _skillOrder(Iterable<_WeightedSkill> list) {
    final keyed = [
      for (final s in list)
        if (s.weight > 0) (s, -log(1 - random.nextDouble()) / s.weight),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    return [for (final k in keyed) k.$1];
  }

  /// The valid (skill, values) options for an equation, in a random order.
  /// The skills of the [planned] level come first. The skills of the other
  /// levels of the mix come next. The dull options (see [_dull]) come last.
  List<(_WeightedSkill, List<int>)> _options(List<Cell> cells, String planned) {
    final known = [for (final c in cells) values[c]];
    final good = <(_WeightedSkill, List<int>)>[];
    final otherGood = <(_WeightedSkill, List<int>)>[];
    final dull = <(_WeightedSkill, List<int>)>[];
    final otherDull = <(_WeightedSkill, List<int>)>[];
    final order = [
      ..._skillOrder(skills.where((s) => s.levelId == planned)),
      ..._skillOrder(skills.where((s) => s.levelId != planned)),
    ];
    final tried = <String>{};
    for (final option in order) {
      final inPlan = option.levelId == planned;
      // The same skill in two levels gives the same values: try it one time
      // for each group.
      if (!tried.add('${option.skill.id}/$inPlan')) continue;
      final candidates = _candidates(option.skill, known)..shuffle(random);
      for (final triple in candidates.take(PuzzleGenerator.samplesPerSkill)) {
        final isDull = _dull(triple);
        (inPlan ? (isDull ? dull : good) : (isDull ? otherDull : otherGood))
            .add((option, triple));
      }
    }
    return [...good, ...otherGood, ...dull, ...otherDull];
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
      if (value == null) return;
      if (known[2] != null && known[2] != value) return;
      if (skill.accepts(left, right, value)) result.add([left, right, value]);
    }

    final (a, b, c) = (known[0], known[1], known[2]);
    final isDiv = op == Operation.div;
    if (a != null && b != null) {
      tryPair(a, b);
    } else if (a != null || b != null) {
      final position = a != null ? 1 : 0;
      if (c != null) {
        if (isUndetermined(position, op, a, b, c)) return result;
        final other = solveFor(position, op, a, b, c);
        if (other != null) {
          position == 0 ? tryPair(other, b!) : tryPair(a!, other);
        }
      } else if (isDiv && position == 0) {
        // The divisor is known: each quotient gives one dividend. This is
        // faster than a test of each dividend.
        for (final q in skill.result.values) {
          tryPair(b! * q, b);
        }
      } else {
        for (final v in skill.operandRange(position).values) {
          position == 0 ? tryPair(v, b!) : tryPair(a!, v);
        }
      }
    } else if (c != null) {
      if (isDiv) {
        for (final d in skill.operandRange(1).values) {
          tryPair(d * c, d);
        }
      } else {
        for (final left in skill.operandRange(0).values) {
          if (isUndetermined(1, op, left, null, c)) continue;
          final right = solveFor(1, op, left, null, c);
          if (right != null) tryPair(left, right);
        }
      }
    } else {
      // Nothing is known (the first equation). Select a few first operands
      // at random (for a division: a few divisors).
      final position = isDiv ? 1 : 0;
      final range = skill.operandRange(position);
      final count = (range.max - range.min) ~/ range.step + 1;
      for (var t = 0; t < 4; t++) {
        final pick = range.min + range.step * random.nextInt(count);
        if (isDiv) {
          for (final q in skill.result.values) {
            tryPair(pick * q, pick);
          }
        } else {
          for (final right in skill.operandRange(1).values) {
            tryPair(pick, right);
          }
        }
      }
    }
    return result;
  }
}
