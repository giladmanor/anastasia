/// The shared rules of the modules timbre, dynamics, melody, harmony, and
/// form: the ladder rule, the mastery rule, and the stored record. Pure
/// Dart.
library;

import 'package:yaml/yaml.dart';

import 'music_yaml_reader.dart';

/// The rule of the difficulty ladder of each task (see `AdaptiveLadder`).
class AdaptiveRule {
  const AdaptiveRule({required this.stepUpAfter, required this.stepDownAfter});

  final int stepUpAfter;
  final int stepDownAfter;

  /// Reads the section `adaptive`.
  static AdaptiveRule read(MusicYamlReader r, YamlMap doc) {
    final m = r.map(doc, 'adaptive', 'adaptive');
    return AdaptiveRule(
      stepUpAfter: r.integer(m, 'step_up_after', 'adaptive', min: 1, max: 20),
      stepDownAfter: r.integer(
        m,
        'step_down_after',
        'adaptive',
        min: 1,
        max: 20,
      ),
    );
  }
}

/// The mastery rule of a module.
///
/// The module is mastered when [correct] of the last [window] first answers
/// of [task] are correct at a difficulty of [minDifficulty] or more, and the
/// child passed one of [passTasks] (a correct first answer).
class MasteryRule {
  const MasteryRule({
    required this.task,
    required this.window,
    required this.correct,
    required this.minDifficulty,
    required this.passTasks,
  });

  final String task;
  final int window;
  final int correct;
  final int minDifficulty;
  final List<String> passTasks;

  /// Reads the section `mastery`. [tasks] are the task types of the module.
  static MasteryRule read(MusicYamlReader r, YamlMap doc, Set<String> tasks) {
    const where = 'mastery';
    final m = r.map(doc, 'mastery', where);
    final task = m['task'];
    if (task is! String || !tasks.contains(task)) {
      r.error(where, '"task" must be one of ${tasks.join(', ')}');
    }
    final window = r.integer(m, 'window', where, min: 1, max: 50);
    final correct = r.integer(m, 'correct', where, min: 1, max: 50);
    if (correct > window) {
      r.error(where, '"correct" must not be more than "window"');
    }
    final pass = r.ids(m, 'pass_tasks', where);
    for (final p in pass) {
      if (!tasks.contains(p)) r.error(where, 'unknown pass task "$p"');
    }
    return MasteryRule(
      task: task is String ? task : '',
      window: window,
      correct: correct,
      minDifficulty: r.integer(m, 'min_difficulty', where, max: 20),
      passTasks: pass,
    );
  }
}

/// One counted answer: the difficulty and the result.
class RecordedAnswer {
  const RecordedAnswer(this.difficulty, this.correct);

  final int difficulty;
  final bool correct;
}

/// The stored progress of one module for one profile.
///
/// The profile progress keeps it as a JSON map under the module ID (see
/// `ProfileProgress.musicModules`), for example
/// `{"mastered": false, "recent": [[2, 1], [2, 0]], "passed":
/// ["match_sound"], "task_levels": {"which_instrument": 2}}`. Only the
/// answers of the task of the mastery rule go into `recent`.
class ModuleRecord {
  ModuleRecord({
    this.mastered = false,
    List<RecordedAnswer>? recent,
    Set<String>? passed,
    Map<String, int>? taskLevels,
  }) : recent = recent ?? [],
       passed = passed ?? {},
       taskLevels = taskLevels ?? {};

  /// Reads the stored map. A value that is not valid gets the default.
  factory ModuleRecord.fromJson(Map<String, Object?>? json) {
    if (json == null) return ModuleRecord();
    final list = json['recent'];
    final passed = json['passed'];
    final levels = json['task_levels'];
    return ModuleRecord(
      mastered: json['mastered'] == true,
      recent: [
        if (list is List)
          for (final item in list)
            if (item is List && item.length == 2 && item[0] is int)
              RecordedAnswer(item[0] as int, item[1] == 1),
      ],
      passed: {
        if (passed is List)
          for (final p in passed)
            if (p is String) p,
      },
      taskLevels: {
        if (levels is Map)
          for (final entry in levels.entries)
            if (entry.key is String && entry.value is int && entry.value >= 0)
              entry.key as String: entry.value as int,
      },
    );
  }

  /// The most stored answers.
  static const int maxRecent = 50;

  /// True after the child met the mastery rule one time. It stays true.
  bool mastered;

  /// The last first answers of the task of the mastery rule, the oldest
  /// first.
  final List<RecordedAnswer> recent;

  /// The tasks that the child passed (a correct first answer).
  final Set<String> passed;

  /// The last difficulty of each task, by task type.
  final Map<String, int> taskLevels;

  /// Records one first answer of [task].
  void record(MasteryRule rule, String task, int difficulty, bool correct) {
    if (task == rule.task) {
      recent.add(RecordedAnswer(difficulty, correct));
      if (recent.length > maxRecent) {
        recent.removeRange(0, recent.length - maxRecent);
      }
    }
    if (correct && rule.passTasks.contains(task)) passed.add(task);
  }

  /// True if [rule] is met.
  bool meetsMastery(MasteryRule rule) {
    if (!rule.passTasks.any(passed.contains)) return false;
    if (recent.length < rule.window) return false;
    final last = recent.sublist(recent.length - rule.window);
    final good = last.where(
      (a) => a.correct && a.difficulty >= rule.minDifficulty,
    );
    return good.length >= rule.correct;
  }

  /// Sets [mastered] if [rule] is met. Returns true if the module became
  /// mastered now.
  bool updateMastery(MasteryRule rule) {
    if (mastered || !meetsMastery(rule)) return false;
    mastered = true;
    return true;
  }

  Map<String, Object?> toJson() => {
    'mastered': mastered,
    'recent': [
      for (final a in recent) [a.difficulty, a.correct ? 1 : 0],
    ],
    'passed': passed.toList()..sort(),
    'task_levels': taskLevels,
  };
}
