/// The thresholds of the adaptation (brief, section 7.2). Pure Dart.
///
/// The values come from `curriculum/adaptation.yaml`. Do not put the
/// thresholds in code: edit the data file.
library;

import 'package:yaml/yaml.dart';

/// The rule to go up one level.
class LevelUpRule {
  const LevelUpRule({
    required this.minGrids,
    required this.minAnswers,
    required this.firstTryRate,
    required this.maxHintRate,
  });

  /// The complete grids at the current level that a move needs.
  final int minGrids;

  /// The answers in the window that a move needs.
  final int minAnswers;

  /// Go up if this part of the window, or more, is correct at the first try.
  final double firstTryRate;

  /// ... and if this part of the window, or less, is correct after a hint.
  final double maxHintRate;
}

/// The rule to go down one level.
class LevelDownRule {
  const LevelDownRule({
    required this.minGrids,
    required this.minAnswers,
    required this.firstTryRate,
    required this.hintRate,
  });

  /// The complete grids at the current level that a move needs.
  final int minGrids;

  /// The answers in the window that a move needs.
  final int minAnswers;

  /// Go down if less than this part of the window is correct at the first
  /// try.
  final double firstTryRate;

  /// ... or if this part of the window, or more, is correct after a hint.
  final double hintRate;
}

/// Multiplies the level weight of a skill with a first-try rate below
/// [below].
class SkillFactor {
  const SkillFactor(this.below, this.factor);

  final double below;
  final int factor;
}

/// The thresholds of the adaptation.
class AdaptationConfig {
  const AdaptationConfig({
    required this.levelWindow,
    required this.up,
    required this.down,
    required this.skillWindow,
    required this.skillMinAnswers,
    required this.skillFactors,
  });

  /// The version of the file format.
  static const int version = 1;

  /// The number of last answers at the current level that the level rules
  /// use.
  final int levelWindow;
  final LevelUpRule up;
  final LevelDownRule down;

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

    if (root['version'] != version) {
      errors.add('"version" must be $version');
    }
    final level = map(root, 'level');
    final upMap = map(level, 'up');
    final downMap = map(level, 'down');
    final skills = map(root, 'skills');

    final up = LevelUpRule(
      minGrids: count(upMap, 'min_grids', 'level.up'),
      minAnswers: count(upMap, 'min_answers', 'level.up'),
      firstTryRate: rate(upMap, 'first_try_rate', 'level.up'),
      maxHintRate: rate(upMap, 'max_hint_rate', 'level.up'),
    );
    final down = LevelDownRule(
      minGrids: count(downMap, 'min_grids', 'level.down'),
      minAnswers: count(downMap, 'min_answers', 'level.down'),
      firstTryRate: rate(downMap, 'first_try_rate', 'level.down'),
      hintRate: rate(downMap, 'hint_rate', 'level.down'),
    );
    final levelWindow = count(level, 'window', 'level');
    if (up.minAnswers > levelWindow || down.minAnswers > levelWindow) {
      errors.add('"min_answers" must not be more than "level.window"');
    }
    // A gap between the two rates stops a move up and down again and again.
    if (up.firstTryRate <= down.firstTryRate) {
      errors.add(
        '"level.up.first_try_rate" must be more than '
        '"level.down.first_try_rate"',
      );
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
      levelWindow: levelWindow,
      up: up,
      down: down,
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
