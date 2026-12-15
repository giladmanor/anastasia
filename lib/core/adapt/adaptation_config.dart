/// The values of the adaptation (brief, section 7.2). Pure Dart.
///
/// The values come from `curriculum/adaptation.yaml`. Do not put the
/// thresholds in code: edit the data file.
library;

import 'package:yaml/yaml.dart';

/// The rule of the level mix: the share of each level from its distance to
/// the position of the child.
class MixRule {
  const MixRule({
    required this.upReach,
    required this.downReach,
    required this.minShare,
  });

  /// A level above the position gets the weight 1 − distance / [upReach].
  final double upReach;

  /// A level below the position gets the weight 1 − distance / [downReach].
  final double downReach;

  /// A level with a smaller share is not in the grid.
  final double minShare;
}

/// The credit of each answer result.
class AnswerCredit {
  const AnswerCredit({
    required this.firstTry,
    required this.afterWrong,
    required this.afterHint,
  });

  final double firstTry;
  final double afterWrong;
  final double afterHint;
}

/// The rule that moves the position after each grid.
class PositionRule {
  const PositionRule({
    required this.credit,
    required this.target,
    required this.slope,
    required this.gain,
    required this.deadBand,
    required this.minAnswers,
    required this.maxUp,
    required this.maxDown,
    required this.earlyGrids,
    required this.earlyFactor,
  });

  final AnswerCredit credit;

  /// The expected credit of an equation at the level of the position.
  final double target;

  /// The change of the logit of the expected credit for each level of
  /// distance.
  final double slope;

  /// The move for each answer: [gain] × (credit − expected).
  final double gain;

  /// The position does not move if the mean of (credit − expected) is
  /// nearer to 0 than this value.
  final double deadBand;

  /// A grid with fewer answers does not move the position.
  final int minAnswers;

  /// The largest move up and down after one grid.
  final double maxUp;
  final double maxDown;

  /// In the first [earlyGrids] grids of a profile, the gain and the two
  /// limits are multiplied by [earlyFactor].
  final int earlyGrids;
  final double earlyFactor;
}

/// Multiplies the level weight of a skill with a first-try rate below
/// [below].
class SkillFactor {
  const SkillFactor(this.below, this.factor);

  final double below;
  final int factor;
}

/// The values of the adaptation.
class AdaptationConfig {
  const AdaptationConfig({
    required this.mix,
    required this.position,
    required this.skillWindow,
    required this.skillMinAnswers,
    required this.skillFactors,
  });

  /// The version of the file format.
  static const int version = 2;

  final MixRule mix;
  final PositionRule position;

  /// The number of last answers of a skill that the skill weights use.
  final int skillWindow;

  /// A skill with fewer answers keeps its level weight.
  final int skillMinAnswers;

  /// The factors, in order. The first factor that agrees applies.
  final List<SkillFactor> skillFactors;

  /// Parses and validates the YAML text of `curriculum/adaptation.yaml`.
  ///
  /// Throws a [FormatException] with all the errors that it finds.
  static AdaptationConfig parse(String text, {String name = 'adaptation'}) {
    final errors = <String>[];
    Object? root;
    try {
      root = loadYaml(text);
    } on YamlException catch (error) {
      throw FormatException('$name: YAML error: ${error.message}');
    }
    if (root is! Map) throw FormatException('$name: the file is not a map');

    Map<Object?, Object?> map(Map<Object?, Object?> parent, String key) {
      final value = parent[key];
      if (value is Map) return value;
      errors.add('"$key" must be a map');
      return const {};
    }

    int count(Map<Object?, Object?> parent, String key, String where) {
      final value = parent[key];
      if (value is int && value >= 1) return value;
      errors.add('"$where.$key" must be a whole number, 1 or more');
      return 1;
    }

    double rate(Map<Object?, Object?> parent, String key, String where) {
      final value = parent[key];
      if (value is num && value >= 0 && value <= 1) return value.toDouble();
      errors.add('"$where.$key" must be a number from 0 to 1');
      return 0;
    }

    double positive(Map<Object?, Object?> parent, String key, String where) {
      final value = parent[key];
      if (value is num && value > 0) return value.toDouble();
      errors.add('"$where.$key" must be a number more than 0');
      return 1;
    }

    if (root['version'] != version) {
      errors.add('"version" must be $version');
    }
    final mixMap = map(root, 'mix');
    final updateMap = map(root, 'update');
    final creditMap = map(updateMap, 'credit');
    final skills = map(root, 'skills');

    final mix = MixRule(
      upReach: positive(mixMap, 'up_reach', 'mix'),
      downReach: positive(mixMap, 'down_reach', 'mix'),
      minShare: rate(mixMap, 'min_share', 'mix'),
    );
    if (mix.minShare >= 0.5) {
      errors.add('"mix.min_share" must be less than 0.5');
    }
    final credit = AnswerCredit(
      firstTry: rate(creditMap, 'first_try', 'update.credit'),
      afterWrong: rate(creditMap, 'after_wrong', 'update.credit'),
      afterHint: rate(creditMap, 'after_hint', 'update.credit'),
    );
    if (!(credit.firstTry > credit.afterWrong &&
        credit.afterWrong >= credit.afterHint)) {
      errors.add(
        '"update.credit" must give first_try > after_wrong >= after_hint',
      );
    }
    final target = rate(updateMap, 'target', 'update');
    if (target <= 0 || target >= 1) {
      errors.add('"update.target" must be more than 0 and less than 1');
    }
    final position = PositionRule(
      credit: credit,
      target: target,
      slope: positive(updateMap, 'slope', 'update'),
      gain: positive(updateMap, 'gain', 'update'),
      deadBand: rate(updateMap, 'dead_band', 'update'),
      minAnswers: count(updateMap, 'min_answers', 'update'),
      maxUp: positive(updateMap, 'max_up', 'update'),
      maxDown: positive(updateMap, 'max_down', 'update'),
      earlyGrids:
          updateMap['early_grids'] is int &&
              (updateMap['early_grids'] as int) >= 0
          ? updateMap['early_grids'] as int
          : _error(errors, '"update.early_grids" must be 0 or more', 0),
      earlyFactor: positive(updateMap, 'early_factor', 'update'),
    );
    if (position.maxUp > 1 || position.maxDown > 1) {
      errors.add('"update.max_up" and "update.max_down" must be 1 or less');
    }

    final factors = <SkillFactor>[];
    final rawFactors = skills['factors'];
    if (rawFactors is! List) {
      errors.add('"skills.factors" must be a list');
    } else {
      for (final entry in rawFactors) {
        if (entry is! Map) {
          errors.add('each item of "skills.factors" must be a map');
          continue;
        }
        factors.add(
          SkillFactor(
            rate(entry, 'below', 'skills.factors'),
            count(entry, 'factor', 'skills.factors'),
          ),
        );
      }
    }

    final config = AdaptationConfig(
      mix: mix,
      position: position,
      skillWindow: count(skills, 'window', 'skills'),
      skillMinAnswers: count(skills, 'min_answers', 'skills'),
      skillFactors: factors,
    );
    if (config.skillMinAnswers > config.skillWindow) {
      errors.add('"skills.min_answers" must not be more than "skills.window"');
    }
    if (errors.isNotEmpty) {
      throw FormatException('$name:\n  ${errors.join('\n  ')}');
    }
    return config;
  }
}

T _error<T>(List<String> errors, String message, T fallback) {
  errors.add(message);
  return fallback;
}
