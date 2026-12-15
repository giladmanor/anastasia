/// The level model of the curriculum (brief, section 4.3). Pure Dart.
library;

/// A skill in a level, with its weight.
class LevelSkill {
  const LevelSkill(this.skillId, this.weight);

  final String skillId;

  /// The relative weight. A skill with weight 2 comes two times as often as a
  /// skill with weight 1.
  final int weight;
}

/// A level: a list of skills with weights, and the settings of each game.
///
/// The data comes from a YAML file in `curriculum/levels/`. The core does not
/// know the rules of a game, so [gameSettings] holds the raw data of each
/// game section (for example `cross_math`). The game parses its own section.
class Level {
  const Level({
    required this.id,
    required this.nameHe,
    required this.step,
    required this.grades,
    required this.skills,
    required this.gameSettings,
    this.legacyIds = const [],
  });

  final String id;
  final String nameHe;

  /// The order of the level. The adaptation moves up or down one step.
  final int step;
  final List<int> grades;
  final List<LevelSkill> skills;

  /// The raw settings of each game, by game ID.
  final Map<String, Map<String, Object?>> gameSettings;

  /// The level IDs of an older curriculum that this level replaces. The
  /// migration of an old progress record (format 4 or older) uses them.
  final List<String> legacyIds;

  /// Returns a copy of this level with new skill weights.
  ///
  /// The adaptation uses this to give more equations of a skill that is hard
  /// for the child. A skill that is not in [weights] keeps its weight.
  Level withWeights(Map<String, int> weights) => Level(
    id: id,
    nameHe: nameHe,
    step: step,
    grades: grades,
    skills: [
      for (final s in skills)
        LevelSkill(s.skillId, weights[s.skillId] ?? s.weight),
    ],
    gameSettings: gameSettings,
    legacyIds: legacyIds,
  );

  @override
  String toString() => 'Level($id, step $step)';
}
