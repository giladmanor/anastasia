/// The stored progress of the pitch module and the mastery rule. Pure Dart.
library;

import 'pitch_config.dart';

/// One answer of "Higher or lower?": the interval and the result.
class IntervalAnswer {
  const IntervalAnswer(this.interval, this.correct);

  final int interval;
  final bool correct;
}

/// The progress of the pitch module for one profile.
///
/// The profile progress keeps it as a JSON map under the module ID (see
/// `ProfileProgress.musicModules`).
class PitchRecord {
  PitchRecord({
    this.mastered = false,
    this.level = 0,
    this.l2Passed = 0,
    List<IntervalAnswer>? recent,
    Map<String, int>? taskLevels,
  }) : recent = recent ?? [],
       taskLevels = taskLevels ?? {};

  /// Reads the stored map. A value that is not valid gets the default.
  factory PitchRecord.fromJson(Map<String, Object?>? json) {
    if (json == null) return PitchRecord();
    final recent = <IntervalAnswer>[];
    final list = json['hl_recent'];
    if (list is List) {
      for (final item in list) {
        if (item is List && item.length == 2 && item[0] is int) {
          recent.add(IntervalAnswer(item[0] as int, item[1] == 1));
        }
      }
    }
    final level = json['hl_level'];
    final l2 = json['l2_passed'];
    final levels = <String, int>{};
    final stored = json['task_levels'];
    if (stored is Map) {
      for (final entry in stored.entries) {
        if (entry.key is String && entry.value is int && entry.value >= 0) {
          levels[entry.key as String] = entry.value as int;
        }
      }
    }
    return PitchRecord(
      mastered: json['mastered'] == true,
      level: level is int && level >= 0 ? level : 0,
      l2Passed: l2 is int && l2 >= 0 ? l2 : 0,
      recent: recent,
      taskLevels: levels,
    );
  }

  /// The most stored answers.
  static const int maxRecent = 50;

  /// True after the child met the mastery rule one time. It stays true.
  bool mastered;

  /// The last difficulty of "Higher or lower?".
  int level;

  /// The passed level 2 tasks.
  int l2Passed;

  /// The last difficulty of each other task, by task type.
  final Map<String, int> taskLevels;

  /// The last answers of "Higher or lower?", the oldest first.
  final List<IntervalAnswer> recent;

  /// Records one first answer of "Higher or lower?".
  void recordAnswer(int interval, bool correct) {
    recent.add(IntervalAnswer(interval, correct));
    if (recent.length > maxRecent) {
      recent.removeRange(0, recent.length - maxRecent);
    }
  }

  /// True if the answers meet the mastery rule: [PitchMasteryConfig.correct]
  /// of the last [PitchMasteryConfig.window] answers with an interval of
  /// [PitchMasteryConfig.maxInterval] or smaller are correct, and the child
  /// passed [PitchMasteryConfig.l2Passed] level 2 tasks.
  bool meetsMastery(PitchMasteryConfig rule) {
    final small = recent.where((a) => a.interval <= rule.maxInterval).toList();
    if (small.length < rule.window) return false;
    final last = small.sublist(small.length - rule.window);
    final correct = last.where((a) => a.correct).length;
    return correct >= rule.correct && l2Passed >= rule.l2Passed;
  }

  /// Sets [mastered] if the rule is met. Returns true if the module became
  /// mastered now.
  bool updateMastery(PitchMasteryConfig rule) {
    if (mastered || !meetsMastery(rule)) return false;
    mastered = true;
    return true;
  }

  Map<String, Object?> toJson() => {
    'mastered': mastered,
    'hl_level': level,
    'l2_passed': l2Passed,
    'task_levels': taskLevels,
    'hl_recent': [
      for (final a in recent) [a.interval, a.correct ? 1 : 0],
    ],
  };
}
