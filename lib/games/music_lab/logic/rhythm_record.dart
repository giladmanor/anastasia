/// The stored progress of the rhythm module and the mastery rule. Pure
/// Dart.
library;

import 'rhythm_config.dart';

/// The progress of the rhythm module for one profile.
///
/// The profile progress keeps it as a JSON map under the module ID (see
/// `ProfileProgress.musicModules`).
class RhythmRecord {
  RhythmRecord({
    this.mastered = false,
    this.bestTapRatio = 0,
    List<bool>? echoRecent,
    Map<String, int>? taskLevels,
  }) : echoRecent = echoRecent ?? [],
       taskLevels = taskLevels ?? {};

  /// Reads the stored map. A value that is not valid gets the default.
  factory RhythmRecord.fromJson(Map<String, Object?>? json) {
    if (json == null) return RhythmRecord();
    final echo = json['echo_recent'];
    final levels = json['task_levels'];
    final best = json['best_tap_ratio'];
    return RhythmRecord(
      mastered: json['mastered'] == true,
      bestTapRatio: best is num ? best.toDouble().clamp(0, 1) : 0,
      echoRecent: [
        if (echo is List)
          for (final v in echo) v == 1,
      ],
      taskLevels: {
        if (levels is Map)
          for (final entry in levels.entries)
            if (entry.key is String && entry.value is int && entry.value >= 0)
              entry.key as String: entry.value as int,
      },
    );
  }

  /// The most stored echo answers.
  static const int maxRecent = 50;

  /// True after the child met the mastery rule one time. It stays true.
  bool mastered;

  /// The best part of the beats inside the window in one run of "Tap the
  /// beat", from 0 to 1.
  double bestTapRatio;

  /// The last first answers of "Echo me", the oldest first.
  final List<bool> echoRecent;

  /// The last difficulty of each task, by task type.
  final Map<String, int> taskLevels;

  /// Records one run of "Tap the beat".
  void recordTapRun(double ratio) {
    if (ratio > bestTapRatio) bestTapRatio = ratio;
  }

  /// Records one first answer of "Echo me".
  void recordEcho(bool correct) {
    echoRecent.add(correct);
    if (echoRecent.length > maxRecent) {
      echoRecent.removeRange(0, echoRecent.length - maxRecent);
    }
  }

  /// True if the rule is met: one run of "Tap the beat" at the pass ratio,
  /// and [RhythmConfig.masteryEchoCorrect] of the last
  /// [RhythmConfig.masteryEchoWindow] echoes correct.
  bool meetsMastery(RhythmConfig rule) {
    if (bestTapRatio < rule.masteryTapRatio) return false;
    if (echoRecent.length < rule.masteryEchoWindow) return false;
    final last = echoRecent.sublist(echoRecent.length - rule.masteryEchoWindow);
    return last.where((c) => c).length >= rule.masteryEchoCorrect;
  }

  /// Sets [mastered] if the rule is met. Returns true if the module became
  /// mastered now.
  bool updateMastery(RhythmConfig rule) {
    if (mastered || !meetsMastery(rule)) return false;
    mastered = true;
    return true;
  }

  Map<String, Object?> toJson() => {
    'mastered': mastered,
    'best_tap_ratio': double.parse(bestTapRatio.toStringAsFixed(3)),
    'echo_recent': [for (final c in echoRecent) c ? 1 : 0],
    'task_levels': taskLevels,
  };
}
