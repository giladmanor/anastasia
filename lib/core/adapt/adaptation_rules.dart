/// The rules engine of the adaptation (brief, section 7.2). Pure Dart.
///
/// The rules decide the level of the next grid from the answers at the
/// current level, and the skill weights inside a level from the answers of
/// each skill. The thresholds come from `curriculum/adaptation.yaml`
/// ([AdaptationConfig]).
///
/// The level moves slowly:
///
/// - Go up one level only after [LevelUpRule.minGrids] grids at the level,
///   with a high first-try rate and few hints in the window.
/// - Go down one level only after [LevelDownRule.minGrids] grids at the
///   level, with a low first-try rate or many hints in the window.
/// - After a move, the window and the grid count start again. The gap
///   between the two rates and this new start are the hysteresis: the level
///   does not jump up and down.
library;

import '../curriculum/curriculum.dart';
import '../progress/profile_progress.dart';
import 'adaptation_config.dart';

/// The decision for the next grid.
enum LevelMove {
  /// Go down one step.
  down(-1),

  /// Stay at the same level.
  stay(0),

  /// Go up one step.
  up(1);

  const LevelMove(this.direction);

  /// -1, 0, or 1.
  final int direction;
}

/// The rates of a list of answers.
class WindowStats {
  WindowStats(List<AnswerResult> answers)
    : count = answers.length,
      firstTryRate = _rate(answers, AnswerResult.firstTry),
      hintRate = _rate(answers, AnswerResult.afterHint);

  /// The number of answers.
  final int count;

  /// The part of the answers that were correct at the first try (0 to 1).
  final double firstTryRate;

  /// The part of the answers that were correct after a hint (0 to 1).
  final double hintRate;

  static double _rate(List<AnswerResult> answers, AnswerResult kind) =>
      answers.isEmpty
      ? 0
      : answers.where((a) => a == kind).length / answers.length;
}

/// A level decision: the move, and the level of the next grid.
class LevelDecision {
  const LevelDecision(this.move, this.level, this.stats);

  /// The move. It is [LevelMove.stay] at the two ends of the level list.
  final LevelMove move;

  /// The level of the next grid.
  final Level level;

  /// The rates of the window that gave the decision.
  final WindowStats stats;
}

/// The rules engine.
class AdaptationRules {
  const AdaptationRules(this.config);

  final AdaptationConfig config;

  /// Returns the last [n] items of [list].
  static List<T> _last<T>(List<T> list, int n) =>
      list.length <= n ? list : list.sublist(list.length - n);

  /// The rates of the level window of [progress].
  WindowStats levelStats(ProfileProgress progress) =>
      WindowStats(_last(progress.levelWindow, config.levelWindow));

  /// Decides the move from the progress at the current level.
  LevelMove decideMove(ProfileProgress progress) {
    final stats = levelStats(progress);
    final grids = progress.gridsAtLevel;
    final up = config.up;
    if (grids >= up.minGrids &&
        stats.count >= up.minAnswers &&
        stats.firstTryRate >= up.firstTryRate &&
        stats.hintRate <= up.maxHintRate) {
      return LevelMove.up;
    }
    final down = config.down;
    if (grids >= down.minGrids &&
        stats.count >= down.minAnswers &&
        (stats.firstTryRate < down.firstTryRate ||
            stats.hintRate >= down.hintRate)) {
      return LevelMove.down;
    }
    return LevelMove.stay;
  }

  /// Decides the level of the next grid after the child completed a grid at
  /// [current].
  ///
  /// The function does not change [progress]. The caller applies a move with
  /// [ProfileProgress.moveToLevel].
  LevelDecision decide(
    Curriculum curriculum,
    Level current,
    ProfileProgress progress,
  ) {
    final stats = levelStats(progress);
    final move = decideMove(progress);
    if (move == LevelMove.stay) return LevelDecision(move, current, stats);
    final next = curriculum.neighbour(current, move.direction);
    if (next.id == current.id) {
      return LevelDecision(LevelMove.stay, current, stats);
    }
    return LevelDecision(move, next, stats);
  }

  /// The factor of a skill weight. A skill that is hard for the child gets
  /// a larger factor. A skill with few answers gets 1.
  int skillFactor(SkillStats? stats) {
    if (stats == null) return 1;
    final recent = _last(stats.recent, config.skillWindow);
    if (recent.length < config.skillMinAnswers) return 1;
    final rate = WindowStats(recent).firstTryRate;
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

  /// The level of a profile in [curriculum]. A new profile, or a profile
  /// with a level that is not in the curriculum, starts at the first
  /// (simplest) level.
  static Level levelOf(Curriculum curriculum, ProfileProgress progress) {
    final id = progress.levelId;
    for (final level in curriculum.levels) {
      if (level.id == id) return level;
    }
    return curriculum.levels.first;
  }
}
