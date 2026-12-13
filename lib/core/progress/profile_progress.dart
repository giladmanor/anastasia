/// The progress of one child profile (brief, sections 6 and 7.1). Pure Dart.
///
/// The progress has the current level, the stars, the statistics of each
/// skill, and the results of the last grids. A [ProgressRepository] keeps it
/// on the device. The stored format has a version ([formatVersion]).
library;

import 'dart:math';

import '../adapt/grid_result.dart';

/// The result of one answer. An answer is one blank cell that the child
/// filled correctly.
enum AnswerResult {
  /// Correct after one or more wrong tries, with no hint.
  afterWrong(0),

  /// Correct at the first try, with no hint.
  firstTry(1),

  /// Correct after a hint.
  afterHint(2);

  const AnswerResult(this.code);

  /// The code in the stored format.
  final int code;

  static AnswerResult fromCode(Object? code) => switch (code) {
    0 => afterWrong,
    1 => firstTry,
    2 => afterHint,
    _ => throw FormatException('unknown answer code "$code"'),
  };
}

/// The statistics of one skill for one profile.
class SkillStats {
  SkillStats({
    this.answers = 0,
    this.firstTry = 0,
    this.wrong = 0,
    this.hints = 0,
    this.seconds = 0,
    List<AnswerResult>? recent,
  }) : recent = recent ?? [];

  factory SkillStats.fromJson(Map<String, Object?> json) => SkillStats(
    answers: _int(json, 'answers'),
    firstTry: _int(json, 'first_try'),
    wrong: _int(json, 'wrong'),
    hints: _int(json, 'hints'),
    seconds: (json['seconds'] as num?)?.toDouble() ?? 0,
    recent: _results(json['recent']),
  );

  /// The number of answers (cells filled correctly).
  int answers;

  /// The answers that were correct at the first try, with no hint.
  int firstTry;

  /// The wrong tries.
  int wrong;

  /// The hints that the child used.
  int hints;

  /// The total time of the answers, in seconds.
  double seconds;

  /// The last answers, the oldest first. The list has at most
  /// [ProfileProgress.maxRecent] items.
  final List<AnswerResult> recent;

  /// The part of the answers that were correct at the first try, from 0 to 1.
  /// Null if there are no answers.
  double? get firstTryRate => answers == 0 ? null : firstTry / answers;

  Map<String, Object?> toJson() => {
    'answers': answers,
    'first_try': firstTry,
    'wrong': wrong,
    'hints': hints,
    'seconds': double.parse(seconds.toStringAsFixed(1)),
    'recent': [for (final r in recent) r.code],
  };
}

/// The stored result of one complete grid.
class GridRecord {
  const GridRecord({
    required this.gridId,
    required this.levelId,
    required this.blanks,
    required this.firstTry,
    required this.wrong,
    required this.hints,
    required this.seconds,
    required this.time,
  });

  factory GridRecord.fromResult(
    String gridId,
    GridResult result,
    DateTime time,
  ) => GridRecord(
    gridId: gridId,
    levelId: result.levelId,
    blanks: result.blanks,
    firstTry: result.firstTryCorrect,
    wrong: result.wrongTries,
    hints: result.hints,
    seconds: result.time.inSeconds,
    time: time,
  );

  factory GridRecord.fromJson(Map<String, Object?> json) => GridRecord(
    gridId: _string(json, 'grid'),
    levelId: _string(json, 'level'),
    blanks: _int(json, 'blanks'),
    firstTry: _int(json, 'first_try'),
    wrong: _int(json, 'wrong'),
    hints: _int(json, 'hints'),
    seconds: _int(json, 'seconds'),
    time: DateTime.parse(_string(json, 'time')),
  );

  final String gridId;
  final String levelId;
  final int blanks;
  final int firstTry;
  final int wrong;
  final int hints;
  final int seconds;

  /// The time when the child completed the grid.
  final DateTime time;

  Map<String, Object?> toJson() => {
    'grid': gridId,
    'level': levelId,
    'blanks': blanks,
    'first_try': firstTry,
    'wrong': wrong,
    'hints': hints,
    'seconds': seconds,
    'time': time.toUtc().toIso8601String(),
  };
}

/// The progress of one profile. The game changes it after each answer and
/// each grid. Then the game saves it.
class ProfileProgress {
  ProfileProgress({
    required this.profileId,
    this.levelId,
    this.stars = 0,
    this.gridsAtLevel = 0,
    List<AnswerResult>? levelWindow,
    Map<String, SkillStats>? skills,
    List<GridRecord>? grids,
    Map<String, Map<String, Object?>>? hintFamilies,
    this.hintIntroSeen = false,
    this.starsSpent = 0,
    List<String>? owned,
    Map<String, Map<String, Object?>>? musicModules,
    this.musicInstrument,
  }) : owned = owned ?? [],
       musicModules = musicModules ?? {},
       levelWindow = levelWindow ?? [],
       skills = skills ?? {},
       grids = grids ?? [],
       hintFamilies = hintFamilies ?? {};

  /// The version of the stored format. Increase it when the format changes,
  /// and add a migration to [fromJson].
  ///
  /// Version 2 added [hintFamilies] and [hintIntroSeen]. A version 1 record
  /// has no hint data: it gets an empty map and false.
  ///
  /// Version 3 added [starsSpent] and [owned] (the star store). A version 1
  /// or 2 record gets 0 and an empty list. [stars] stays the total of the
  /// earned stars.
  ///
  /// Version 4 added [musicModules] and [musicInstrument] (the music lab). A
  /// version 1, 2, or 3 record gets an empty map and null.
  static const int formatVersion = 4;

  /// The maximum length of each list of recent answers.
  static const int maxRecent = 50;

  /// The maximum number of stored grid results.
  static const int maxGrids = 100;

  /// The random profile ID. Never the name of the child.
  final String profileId;

  /// The current level. Null for a new profile: the game then starts at the
  /// first (simplest) level.
  String? levelId;

  /// The earned stars: one for each correct answer. The store does not
  /// change this total. See [starBalance].
  int stars;

  /// The stars that the child spent in the star store.
  int starsSpent;

  /// The IDs of the store items that the child bought, the oldest first.
  final List<String> owned;

  /// The stars that the child can spend: the earned stars minus the spent
  /// stars. The star counters show this value.
  int get starBalance => max(0, stars - starsSpent);

  /// The grids that the child completed at the current level.
  int gridsAtLevel;

  /// The answers at the current level, the oldest first. The level rules use
  /// the last answers of this list.
  final List<AnswerResult> levelWindow;

  /// The statistics of each skill, by skill ID.
  final Map<String, SkillStats> skills;

  /// The results of the last grids, the oldest first.
  final List<GridRecord> grids;

  /// The hint data of each hint family (the fade level, the streak, the
  /// time of the last use), by family. A game gives the content of each
  /// record. The progress keeps it as JSON data and does not read it.
  final Map<String, Map<String, Object?>> hintFamilies;

  /// True if the child saw the one-time intro screen of the hints.
  bool hintIntroSeen;

  /// The progress of each module of the music lab, by module ID. The music
  /// lab gives the content of each record (for example `mastered`). The
  /// progress keeps it as JSON data and does not read it.
  final Map<String, Map<String, Object?>> musicModules;

  /// The ID of the instrument that the child selected in the music lab.
  /// Null if the child did not select one.
  String? musicInstrument;

  /// The total number of answers of all skills.
  int get totalAnswers => skills.values.fold(0, (sum, s) => sum + s.answers);

  SkillStats _skill(String id) => skills.putIfAbsent(id, SkillStats.new);

  /// Records one answer (a cell that the child filled correctly).
  void recordAnswer(String skillId, AnswerResult result, {double seconds = 0}) {
    final stats = _skill(skillId)
      ..answers += 1
      ..seconds += seconds;
    if (result == AnswerResult.firstTry) stats.firstTry += 1;
    _push(stats.recent, result);
    _push(levelWindow, result);
  }

  /// Records one wrong try.
  void recordWrong(String skillId) => _skill(skillId).wrong += 1;

  /// Records one hint.
  void recordHint(String skillId) => _skill(skillId).hints += 1;

  /// Records a complete grid at the current level.
  void recordGrid(GridRecord record) {
    gridsAtLevel += 1;
    grids.add(record);
    if (grids.length > maxGrids) grids.removeRange(0, grids.length - maxGrids);
  }

  /// Moves to a different level. The window and the grid count start again.
  void moveToLevel(String id) {
    if (id == levelId) return;
    levelId = id;
    gridsAtLevel = 0;
    levelWindow.clear();
  }

  static void _push(List<AnswerResult> list, AnswerResult result) {
    list.add(result);
    if (list.length > maxRecent) list.removeRange(0, list.length - maxRecent);
  }

  Map<String, Object?> toJson() => {
    'format': formatVersion,
    'profile': profileId,
    'level': levelId,
    'stars': stars,
    'grids_at_level': gridsAtLevel,
    'level_window': [for (final r in levelWindow) r.code],
    'skills': {
      for (final entry in skills.entries) entry.key: entry.value.toJson(),
    },
    'grids': [for (final g in grids) g.toJson()],
    'hint_families': {
      for (final entry in hintFamilies.entries) entry.key: entry.value,
    },
    'hint_intro_seen': hintIntroSeen,
    'stars_spent': starsSpent,
    'owned': owned,
    'music_modules': {
      for (final entry in musicModules.entries) entry.key: entry.value,
    },
    'music_instrument': musicInstrument,
  };

  /// Reads the stored format.
  ///
  /// Throws a [FormatException] if the data is not valid or has a format
  /// version that this app does not know.
  factory ProfileProgress.fromJson(Map<String, Object?> json) {
    final format = json['format'];
    if (format == 1 || format == 2 || format == 3) {
      // Migration from version 1 (no hint data), from version 2 (no store
      // data), and from version 3 (no music data). The missing fields get
      // their default values below.
      json = {...json, 'format': formatVersion};
    } else if (format != formatVersion) {
      throw FormatException('unknown progress format "$format"');
    }
    final hintFamilies = json['hint_families'] ?? const {};
    if (hintFamilies is! Map) {
      throw const FormatException('the hint families must be a map');
    }
    final introSeen = json['hint_intro_seen'] ?? false;
    if (introSeen is! bool) {
      throw const FormatException('"hint_intro_seen" must be true or false');
    }
    final owned = json['owned'] ?? const [];
    if (owned is! List || owned.any((id) => id is! String)) {
      throw const FormatException('"owned" must be a list of texts');
    }
    final musicModules = json['music_modules'] ?? const {};
    if (musicModules is! Map) {
      throw const FormatException('the music modules must be a map');
    }
    final musicInstrument = json['music_instrument'];
    if (musicInstrument != null && musicInstrument is! String) {
      throw const FormatException('"music_instrument" must be a text');
    }
    final skills = json['skills'];
    final grids = json['grids'];
    if (skills is! Map || grids is! List) {
      throw const FormatException('the progress has no skills or grids');
    }
    final level = json['level'];
    if (level != null && level is! String) {
      throw const FormatException('the level must be a text');
    }
    return ProfileProgress(
      profileId: _string(json, 'profile'),
      levelId: level as String?,
      stars: _int(json, 'stars'),
      gridsAtLevel: _int(json, 'grids_at_level'),
      levelWindow: _results(json['level_window']),
      skills: {
        for (final entry in skills.entries)
          entry.key as String: SkillStats.fromJson(_map(entry.value)),
      },
      grids: [for (final g in grids) GridRecord.fromJson(_map(g))],
      hintFamilies: {
        for (final entry in hintFamilies.entries)
          entry.key as String: Map.of(_map(entry.value)),
      },
      hintIntroSeen: introSeen,
      starsSpent: json.containsKey('stars_spent')
          ? _int(json, 'stars_spent')
          : 0,
      owned: [for (final id in owned) id as String],
      musicModules: {
        for (final entry in musicModules.entries)
          entry.key as String: Map.of(_map(entry.value)),
      },
      musicInstrument: musicInstrument as String?,
    );
  }
}

int _int(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! int || value < 0) {
    throw FormatException('"$key" must be a whole number, 0 or more');
  }
  return value;
}

String _string(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! String) throw FormatException('"$key" must be a text');
  return value;
}

Map<String, Object?> _map(Object? value) {
  if (value is! Map) throw const FormatException('an item must be a map');
  return value.cast<String, Object?>();
}

List<AnswerResult> _results(Object? value) {
  if (value == null) return [];
  if (value is! List) throw const FormatException('a window must be a list');
  return [for (final code in value) AnswerResult.fromCode(code)];
}
