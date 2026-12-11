/// The curriculum: the skills and the levels, loaded from YAML. Pure Dart.
///
/// The data is in `curriculum/skills/` and `curriculum/levels/`. To add or
/// change a skill or a level, edit the data. [Curriculum.parse] validates the
/// data and gives all the errors in one [CurriculumException].
library;

import 'package:yaml/yaml.dart';

import 'level.dart';
import 'skill.dart';

export 'level.dart';
export 'skill.dart';

/// The largest value of a cell (brief, section 5.1).
const int maxCellValue = 999;

/// One or more errors in the curriculum data.
class CurriculumException implements Exception {
  CurriculumException(this.errors);

  final List<String> errors;

  @override
  String toString() => 'CurriculumException:\n  ${errors.join('\n  ')}';
}

/// One source file of the curriculum: its name (for the error messages) and
/// its YAML text.
class CurriculumSource {
  const CurriculumSource(this.name, this.text);

  final String name;
  final String text;
}

/// The skills and the levels.
class Curriculum {
  Curriculum._(this.skills, List<Level> levels)
    : levels = List.unmodifiable(levels..sort((a, b) => a.step - b.step));

  /// The skills by ID.
  final Map<String, Skill> skills;

  /// The levels, sorted by step.
  final List<Level> levels;

  Skill skill(String id) {
    final skill = skills[id];
    if (skill == null) throw ArgumentError.value(id, 'id', 'unknown skill');
    return skill;
  }

  Level level(String id) => levels.firstWhere(
    (level) => level.id == id,
    orElse: () => throw ArgumentError.value(id, 'id', 'unknown level'),
  );

  /// Returns the first level for [grade]. If no level has this grade, returns
  /// the first level.
  Level defaultLevelForGrade(int grade) => levels.firstWhere(
    (level) => level.grades.contains(grade),
    orElse: () => levels.first,
  );

  /// Returns the level one step up or down from [current], or [current] at
  /// the two ends of the list.
  Level neighbour(Level current, int direction) {
    final index = levels.indexWhere((level) => level.id == current.id);
    final next = (index + direction).clamp(0, levels.length - 1);
    return levels[next];
  }

  /// Parses and validates the skill files and the level files.
  ///
  /// Throws a [CurriculumException] with all the errors that it finds.
  static Curriculum parse({
    required List<CurriculumSource> skillSources,
    required List<CurriculumSource> levelSources,
  }) {
    final errors = <String>[];
    final skills = <String, Skill>{};
    for (final source in skillSources) {
      final reader = _Reader(source.name, errors);
      final skill = reader.run(() => _parseSkill(reader, source.text));
      if (skill == null) continue;
      if (skills.containsKey(skill.id)) {
        errors.add('${source.name}: the skill ID "${skill.id}" is not unique');
      }
      skills[skill.id] = skill;
    }
    final levels = <Level>[];
    for (final source in levelSources) {
      final reader = _Reader(source.name, errors);
      final level = reader.run(() => _parseLevel(reader, source.text));
      if (level != null) levels.add(level);
    }
    _validateSkills(skills, errors);
    _validateLevels(levels, skills, errors);
    if (errors.isNotEmpty) throw CurriculumException(errors);
    return Curriculum._(Map.unmodifiable(skills), levels);
  }
}

// Reads typed values from a YAML map. Each error goes to the error list.
class _Reader {
  _Reader(this.name, this.errors);

  final String name;
  final List<String> errors;

  T? run<T>(T Function() parse) {
    try {
      return parse();
    } on YamlException catch (error) {
      errors.add('$name: YAML error: ${error.message}');
    } on FormatException catch (error) {
      errors.add('$name: ${error.message}');
    }
    return null;
  }

  Map<Object?, Object?> root(String text) {
    final data = loadYaml(text);
    if (data is! Map) throw const FormatException('the file is not a map');
    return data;
  }

  Object? _get(Map<Object?, Object?> map, String key) {
    if (!map.containsKey(key)) {
      throw FormatException('the field "$key" is missing');
    }
    return map[key];
  }

  String string(Map<Object?, Object?> map, String key) {
    final value = _get(map, key);
    if (value is! String || value.isEmpty) {
      throw FormatException('the field "$key" must be a text');
    }
    return value;
  }

  int integer(Map<Object?, Object?> map, String key) {
    final value = _get(map, key);
    if (value is! int) {
      throw FormatException('the field "$key" must be a whole number');
    }
    return value;
  }

  Map<Object?, Object?> submap(Map<Object?, Object?> map, String key) {
    final value = _get(map, key);
    if (value is! Map) throw FormatException('the field "$key" must be a map');
    return value;
  }

  List<Object?> list(Map<Object?, Object?> map, String key) {
    final value = _get(map, key);
    if (value is! List) {
      throw FormatException('the field "$key" must be a list');
    }
    return value;
  }

  List<int> intList(Map<Object?, Object?> map, String key) {
    final values = list(map, key);
    if (values.any((v) => v is! int)) {
      throw FormatException('the field "$key" must be a list of numbers');
    }
    return values.cast<int>();
  }

  List<String> stringList(Map<Object?, Object?> map, String key) {
    final values = list(map, key);
    if (values.any((v) => v is! String)) {
      throw FormatException('the field "$key" must be a list of texts');
    }
    return values.cast<String>();
  }
}

Skill _parseSkill(_Reader r, String text) {
  final map = r.root(text);
  final id = r.string(map, 'id');
  final operation = Operation.parse(r.string(map, 'operation'));

  final operands = r.submap(map, 'operands');
  final digits = r.intList(operands, 'digits');
  if (digits.length != 2 || digits.any((d) => d < 1 || d > 3)) {
    throw FormatException(
      'skill $id: "operands.digits" must be two numbers from 1 to 3',
    );
  }
  // Optional limits for the two operands.
  final limit = NumberRange(
    operands['min'] is int ? operands['min'] as int : 0,
    operands['max'] is int ? operands['max'] as int : maxCellValue,
  );
  final ranges = <NumberRange>[];
  for (final d in digits) {
    final range = NumberRange.ofDigits(d).intersect(limit);
    if (range == null) {
      throw FormatException(
        'skill $id: "operands.min" and "operands.max" exclude all $d-digit '
        'numbers',
      );
    }
    ranges.add(range);
  }

  final result = r.submap(map, 'result');
  final resultRange = NumberRange(
    r.integer(result, 'min'),
    r.integer(result, 'max'),
  );

  // Subtraction can use "borrow" for the carry rule.
  final hasCarry = map.containsKey('carry');
  final hasBorrow = map.containsKey('borrow');
  if (hasCarry && hasBorrow) {
    throw FormatException('skill $id: use "carry" or "borrow", not the two');
  }
  if (hasBorrow && operation != Operation.sub) {
    throw FormatException('skill $id: "borrow" is for subtraction only');
  }
  final carry = CarryRule.parse(r.string(map, hasBorrow ? 'borrow' : 'carry'));

  return Skill(
    id: id,
    nameHe: r.string(map, 'name_he'),
    operation: operation,
    operands: ranges,
    result: resultRange,
    carry: carry,
    grades: r.intList(map, 'grades'),
    prerequisites: r.stringList(map, 'prerequisites'),
    difficulty: r.integer(map, 'difficulty'),
  );
}

Level _parseLevel(_Reader r, String text) {
  final map = r.root(text);
  final id = r.string(map, 'id');
  final skills = <LevelSkill>[];
  for (final entry in r.list(map, 'skills')) {
    if (entry is! Map) {
      throw FormatException('level $id: each skill must be a map');
    }
    skills.add(LevelSkill(r.string(entry, 'id'), r.integer(entry, 'weight')));
  }
  const known = {'id', 'name_he', 'step', 'grades', 'skills'};
  final games = <String, Map<String, Object?>>{};
  for (final key in map.keys) {
    if (known.contains(key)) continue;
    final value = map[key];
    if (key is! String || value is! Map) {
      throw FormatException('level $id: the field "$key" is not known');
    }
    games[key] = _plain(value) as Map<String, Object?>;
  }
  return Level(
    id: id,
    nameHe: r.string(map, 'name_he'),
    step: r.integer(map, 'step'),
    grades: r.intList(map, 'grades'),
    skills: skills,
    gameSettings: games,
  );
}

// Changes the YAML types to the plain Dart types.
Object? _plain(Object? value) {
  if (value is Map) {
    return <String, Object?>{
      for (final entry in value.entries)
        entry.key.toString(): _plain(entry.value),
    };
  }
  if (value is List) return value.map(_plain).toList();
  return value;
}

void _validateSkills(Map<String, Skill> skills, List<String> errors) {
  for (final skill in skills.values) {
    final where = 'skill ${skill.id}';
    if (skill.result.min < 0 || skill.result.max > maxCellValue) {
      errors.add('$where: the result must be from 0 to $maxCellValue');
    }
    if (skill.result.min > skill.result.max) {
      errors.add('$where: "result.min" is more than "result.max"');
    }
    if (skill.difficulty < 1 || skill.difficulty > 5) {
      errors.add('$where: the difficulty must be from 1 to 5');
    }
    if (skill.grades.isEmpty || skill.grades.any((g) => g < 1 || g > 12)) {
      errors.add('$where: the grades must be from 1 to 12');
    }
    for (final id in skill.prerequisites) {
      if (!skills.containsKey(id)) {
        errors.add('$where: the prerequisite "$id" is not a skill');
      }
      if (id == skill.id) errors.add('$where: the skill needs itself');
    }
  }
  // The prerequisites must not make a loop.
  final done = <String>{};
  final open = <String>{};
  bool hasLoop(String id) {
    if (done.contains(id)) return false;
    if (!open.add(id)) return true;
    final skill = skills[id];
    final loop = skill != null && skill.prerequisites.any(hasLoop);
    open.remove(id);
    done.add(id);
    return loop;
  }

  for (final id in skills.keys) {
    if (hasLoop(id)) {
      errors.add('skill $id: the prerequisites make a loop');
      break;
    }
  }
}

void _validateLevels(
  List<Level> levels,
  Map<String, Skill> skills,
  List<String> errors,
) {
  if (levels.isEmpty) errors.add('the curriculum has no levels');
  final ids = <String>{};
  final steps = <int>{};
  for (final level in levels) {
    final where = 'level ${level.id}';
    if (!ids.add(level.id)) errors.add('$where: the level ID is not unique');
    if (!steps.add(level.step)) errors.add('$where: the step is not unique');
    if (level.skills.isEmpty) errors.add('$where: the level has no skills');
    for (final entry in level.skills) {
      if (!skills.containsKey(entry.skillId)) {
        errors.add('$where: "${entry.skillId}" is not a skill');
      }
      if (entry.weight < 1) {
        errors.add(
          '$where: the weight of "${entry.skillId}" must be 1 or more',
        );
      }
    }
  }
}
