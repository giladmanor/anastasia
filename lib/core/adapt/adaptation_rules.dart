/// The rules engine of the adaptation (brief, section 7.2). Pure Dart.
///
/// The child has a position: a number from 0 to the step of the last level.
/// For example, 3.4 is level 3, with some equations of level 4.
///
/// - [mixAt] gives the levels of the next grid and their shares from the
///   position ([MixRule]).
/// - [update] moves the position after each grid from the answers of the
///   grid ([PositionRule]). Each answer counts for the level of its
///   equation. A correct answer on a harder equation moves the position up
///   more. An error on an easier equation moves it down more.
/// - Inside a level, a skill that is hard for the child gets more weight
///   ([skillWeights]).
///
/// The values come from `curriculum/adaptation.yaml` ([AdaptationConfig]).
library;

import 'dart:math';

import '../curriculum/curriculum.dart';
import '../progress/profile_progress.dart';
import 'adaptation_config.dart';
import 'level_mix.dart';

/// The direction of a position change.
enum LevelMove {
  /// The position went down.
  down(-1),

  /// The position did not change.
  stay(0),

  /// The position went up.
  up(1);

  const LevelMove(this.direction);

  /// -1, 0, or 1.
  final int direction;
}

/// One answer of a grid, for the position rule.
class GridAnswer {
  const GridAnswer(this.levelStep, this.result);

  /// The step of the level of the equation.
  final int levelStep;
  final AnswerResult result;
}

/// The result of [AdaptationRules.update].
class PositionUpdate {
  const PositionUpdate({
    required this.from,
    required this.to,
    required this.reason,
    required this.answers,
    required this.meanCredit,
    required this.meanExpected,
  });

  /// The position before and after the grid.
  final double from;
  final double to;

  /// Why the position moved or did not move: `up`, `down`, `dead_band`,
  /// `few_answers`, or `bound` (the end of the level list).
  final String reason;

  /// The number of answers in the grid.
  final int answers;

  /// The mean credit of the answers, and the mean expected credit.
  final double meanCredit;
  final double meanExpected;

  double get delta => to - from;

  LevelMove get move => delta > 1e-9
      ? LevelMove.up
      : (delta < -1e-9 ? LevelMove.down : LevelMove.stay);

  Map<String, Object?> toJson() => {
    'from': _round(from),
    'to': _round(to),
    'delta': _round(delta),
    'reason': reason,
    'answers': answers,
    'credit_pct': (meanCredit * 100).round(),
    'expected_pct': (meanExpected * 100).round(),
  };
}

double _round(double value) => double.parse(value.toStringAsFixed(3));

/// The rules engine.
class AdaptationRules {
  const AdaptationRules(this.config);

  final AdaptationConfig config;

  /// Returns the last [n] items of [list].
  static List<T> _last<T>(List<T> list, int n) =>
      list.length <= n ? list : list.sublist(list.length - n);

  /// The position of a profile in [curriculum].
  ///
  /// - The stored position, if there is one.
  /// - For a record of format 4 or older: the step of the level that has
  ///   the old level ID in its `legacy_ids`.
  /// - For a level ID without a position: the step of that level.
  /// - Else (a new profile): the first level, 0.
  static double positionOf(Curriculum curriculum, ProfileProgress progress) {
    final max = curriculum.maxStep.toDouble();
    final stored = progress.position;
    if (stored != null) return stored.clamp(0, max);
    final legacy = progress.legacyLevelId;
    if (legacy != null) {
      final level = curriculum.levelForLegacyId(legacy);
      if (level != null) return level.step.toDouble();
    }
    final id = progress.levelId;
    for (final level in curriculum.levels) {
      if (level.id == id) return level.step.toDouble();
    }
    return 0;
  }

  /// The level of [position]: the level with the step that is the whole
  /// part of the position.
  static Level levelAt(Curriculum curriculum, double position) =>
      curriculum.levelAtStep(position.floor());

  /// The level of a profile in [curriculum] (see [positionOf]).
  static Level levelOf(Curriculum curriculum, ProfileProgress progress) =>
      levelAt(curriculum, positionOf(curriculum, progress));

  /// The shares of the levels at [position], without the skill weights.
  ///
  /// A level above the position gets the weight 1 − distance / `up_reach`.
  /// A level below it gets 1 − distance / `down_reach`. A weight below 0 is
  /// 0. A share below `min_share` is removed. The shares have a total of 1.
  Map<int, double> sharesAt(double position, int maxStep) {
    final rule = config.mix;
    final weights = <int, double>{};
    for (var step = 0; step <= maxStep; step++) {
      final distance = (step - position).abs();
      final reach = step >= position ? rule.upReach : rule.downReach;
      final weight = 1 - distance / reach;
      if (weight > 0) weights[step] = weight;
    }
    if (weights.isEmpty) weights[position.round().clamp(0, maxStep)] = 1;
    var total = weights.values.fold(0.0, (a, b) => a + b);
    weights.removeWhere((_, w) => w / total < rule.minShare);
    total = weights.values.fold(0.0, (a, b) => a + b);
    return {for (final e in weights.entries) e.key: e.value / total};
  }

  /// The level mix of the next grid at [position], with the skill weights
  /// of each level for the child ([weightedLevel]).
  LevelMix mixAt(
    Curriculum curriculum,
    double position,
    ProfileProgress progress,
  ) {
    final shares = sharesAt(position, curriculum.maxStep);
    return LevelMix([
      for (final e in shares.entries)
        LevelShare(
          weightedLevel(curriculum.levelAtStep(e.key), progress),
          e.value,
        ),
    ]);
  }

  /// The credit of one answer result.
  double creditOf(AnswerResult result) => switch (result) {
    AnswerResult.firstTry => config.position.credit.firstTry,
    AnswerResult.afterWrong => config.position.credit.afterWrong,
    AnswerResult.afterHint => config.position.credit.afterHint,
  };

  /// The expected credit of an equation at [levelStep] for a child at
  /// [position].
  double expectedCredit(double position, int levelStep) {
    final rule = config.position;
    final logit = log(rule.target / (1 - rule.target));
    return 1 / (1 + exp(-(logit + rule.slope * (position - levelStep))));
  }

  /// Moves the position after a grid with [answers].
  ///
  /// [gridsDone] is the number of grids of the profile before this grid. In
  /// the first `early_grids` grids, the position moves faster. The position
  /// stays from 0 to [maxStep].
  PositionUpdate update(
    double position,
    List<GridAnswer> answers, {
    required int maxStep,
    int gridsDone = 1 << 20,
  }) {
    final rule = config.position;
    var credit = 0.0, expected = 0.0;
    for (final a in answers) {
      credit += creditOf(a.result);
      expected += expectedCredit(position, a.levelStep);
    }
    final n = answers.length;
    final meanCredit = n == 0 ? 0.0 : credit / n;
    final meanExpected = n == 0 ? 0.0 : expected / n;
    PositionUpdate result(double to, String reason) => PositionUpdate(
      from: position,
      to: to,
      reason: reason,
      answers: n,
      meanCredit: meanCredit,
      meanExpected: meanExpected,
    );

    if (n < rule.minAnswers) return result(position, 'few_answers');
    final residual = credit - expected;
    if ((residual / n).abs() < rule.deadBand) {
      return result(position, 'dead_band');
    }
    final factor = gridsDone < rule.earlyGrids ? rule.earlyFactor : 1.0;
    final delta = (rule.gain * factor * residual).clamp(
      -rule.maxDown * factor,
      rule.maxUp * factor,
    );
    final to = (position + delta).clamp(0.0, maxStep.toDouble());
    if ((to - position).abs() < 1e-9) return result(position, 'bound');
    return result(to, delta > 0 ? 'up' : 'down');
  }

  /// The factor of a skill weight. A skill that is hard for the child gets
  /// a larger factor. A skill with few answers gets 1.
  int skillFactor(SkillStats? stats) {
    if (stats == null) return 1;
    final recent = _last(stats.recent, config.skillWindow);
    if (recent.length < config.skillMinAnswers) return 1;
    final rate =
        recent.where((r) => r == AnswerResult.firstTry).length / recent.length;
    for (final factor in config.skillFactors) {
      if (rate < factor.below) return factor.factor;
    }
    return 1;
  }

  /// The skill weights of [level] for the child: the weight of the level
  /// file multiplied by [skillFactor]. Each skill keeps at least its level
  /// weight, so a grid has more of the hard skills, but not only them.
  Map<String, int> skillWeights(Level level, ProfileProgress progress) => {
    for (final entry in level.skills)
      entry.skillId: entry.weight * skillFactor(progress.skills[entry.skillId]),
  };

  /// Returns [level] with the skill weights for the child.
  Level weightedLevel(Level level, ProfileProgress progress) =>
      level.withWeights(skillWeights(level, progress));
}
