/// The settings of the rhythm module (brief, section 13.2.11). Pure Dart.
///
/// The data is in `curriculum/music/rhythm.yaml`. [RhythmConfig.parse]
/// validates the data and gives all the errors in one [MusicDataException].
library;

import 'package:yaml/yaml.dart';

import 'music_data_errors.dart';
import 'rhythm.dart';

/// All the settings of the rhythm module. See `rhythm.yaml` for the
/// meaning of each value.
class RhythmConfig {
  const RhythmConfig({
    required this.stepUpAfter,
    required this.stepDownAfter,
    required this.clickKey,
    required this.accentKey,
    required this.patternKey,
    required this.velocity,
    required this.hearBpm,
    required this.hearBeats,
    required this.turtleBpm,
    required this.rabbitBpm,
    required this.hearPattern,
    required this.gridSteps,
    required this.gridMinBpm,
    required this.gridMaxBpm,
    required this.gridDefaultBpm,
    required this.gridDrums,
    required this.gridNotes,
    required this.tapBpm,
    required this.tapCountIn,
    required this.tapBeats,
    required this.tapWindowsMs,
    required this.tapPassRatio,
    required this.echoBpm,
    required this.echoWindowMs,
    required this.echoLevels,
    required this.blocksBpm,
    required this.blocksPatterns,
    required this.blocksChanges,
    required this.tempoBaseBpm,
    required this.tempoPattern,
    required this.tempoRatios,
    required this.dragonBpm,
    required this.dragonBarEighths,
    required this.dragonLong,
    required this.dragonShort,
    required this.calibrationBpm,
    required this.calibrationClicks,
    required this.calibrationMinTaps,
    required this.calibrationMaxOffsetMs,
    required this.masteryTapRatio,
    required this.masteryEchoWindow,
    required this.masteryEchoCorrect,
    this.moves = const [BodyMove.clap, BodyMove.pat],
    this.moveBeats = 4,
    this.syllables = const RhythmSyllables(),
  });

  /// "Move to the beat": the body moves, in order. Each move lasts
  /// [moveBeats] beats.
  final List<BodyMove> moves;
  final int moveBeats;

  /// The Kodály rhythm syllables (ta, ti-ti).
  final RhythmSyllables syllables;

  final int stepUpAfter;
  final int stepDownAfter;
  final int clickKey;
  final int accentKey;
  final int patternKey;
  final int velocity;
  final int hearBpm;
  final int hearBeats;
  final int turtleBpm;
  final int rabbitBpm;
  final RhythmPattern hearPattern;
  final int gridSteps;
  final int gridMinBpm;
  final int gridMaxBpm;
  final int gridDefaultBpm;
  final List<int> gridDrums;
  final List<int> gridNotes;
  final int tapBpm;
  final int tapCountIn;
  final int tapBeats;
  final List<int> tapWindowsMs;
  final double tapPassRatio;
  final int echoBpm;
  final int echoWindowMs;
  final List<List<RhythmPattern>> echoLevels;
  final int blocksBpm;
  final List<RhythmPattern> blocksPatterns;
  final List<int> blocksChanges;
  final int tempoBaseBpm;
  final RhythmPattern tempoPattern;
  final List<double> tempoRatios;
  final int dragonBpm;
  final int dragonBarEighths;
  final int dragonLong;
  final int dragonShort;
  final int calibrationBpm;
  final int calibrationClicks;
  final int calibrationMinTaps;
  final int calibrationMaxOffsetMs;
  final double masteryTapRatio;
  final int masteryEchoWindow;
  final int masteryEchoCorrect;

  /// Parses and validates the rhythm settings. Throws a
  /// [MusicDataException] with all the errors that it finds.
  static RhythmConfig parse(String text, {String name = 'rhythm.yaml'}) {
    final errors = <String>[];
    final doc = loadMusicYaml(text, name, errors);
    if (doc == null) throw MusicDataException(errors);
    final empty = YamlMap();

    YamlMap section(String key) {
      final value = doc[key];
      if (value is YamlMap) return value;
      errors.add('$name: "$key" must be a map');
      return empty;
    }

    int number(
      YamlMap m,
      String s,
      String key, {
      int min = 0,
      int max = 1000,
    }) => readInt(m, key, '$name, $s', errors, min: min, max: max) ?? min;

    double ratio(YamlMap m, String s, String key, double min, double max) {
      final v = m[key];
      if (v is! num || v < min || v > max) {
        errors.add('$name, $s: "$key" must be a number from $min to $max');
        return min;
      }
      return v.toDouble();
    }

    int bpm(YamlMap m, String s, String key) =>
        number(m, s, key, min: 30, max: 240);

    int key(YamlMap m, String s, String k) => number(m, s, k, max: 127);

    List<int> ints(
      YamlMap m,
      String s,
      String k, {
      int min = 0,
      int max = 127,
    }) {
      final v = m[k];
      if (v is! YamlList ||
          v.isEmpty ||
          v.any((x) => x is! int || x < min || x > max)) {
        errors.add(
          '$name, $s: "$k" must be a list of numbers from $min to $max',
        );
        return const [];
      }
      return List.unmodifiable([for (final x in v) x as int]);
    }

    RhythmPattern pattern(Object? v, String where, {int? eighths}) {
      if (v is! YamlList ||
          v.isEmpty ||
          v.any((x) => x is! int || x == 0 || x.abs() > 8)) {
        errors.add(
          '$where: a pattern must be a list of lengths (1 to 8, '
          'negative for a rest)',
        );
        return const [2];
      }
      final p = List<int>.unmodifiable([for (final x in v) x as int]);
      if (p.first < 0) errors.add('$where: a pattern must start with a note');
      if (eighths != null && patternEighths(p) != eighths) {
        errors.add('$where: the pattern must have $eighths eighth notes');
      }
      return p;
    }

    List<RhythmPattern> patterns(Object? v, String where, {int? eighths}) {
      if (v is! YamlList || v.isEmpty) {
        errors.add('$where: must be a list of patterns');
        return const [];
      }
      return List.unmodifiable([
        for (var i = 0; i < v.length; i++)
          pattern(v[i], '$where ${i + 1}', eighths: eighths),
      ]);
    }

    final a = section('adaptive');
    final s = section('sounds');
    final h = section('hear_it');
    final g = section('beat_grid');
    final t = section('tap_beat');
    final e = section('echo');
    final b = section('blocks');
    final f = section('faster_slower');
    final d = section('dragon');
    final c = section('calibration');
    final m = section('mastery');

    final gridDrums = ints(g, 'beat_grid', 'drums');
    final gridNotes = ints(g, 'beat_grid', 'notes');
    if (gridDrums.length != gridNotes.length) {
      errors.add(
        '$name, beat_grid: "drums" and "notes" must have the same '
        'length',
      );
    }
    final minBpm = bpm(g, 'beat_grid', 'min_bpm');
    final maxBpm = bpm(g, 'beat_grid', 'max_bpm');
    final defaultBpm = bpm(g, 'beat_grid', 'default_bpm');
    if (maxBpm <= minBpm || defaultBpm < minBpm || defaultBpm > maxBpm) {
      errors.add('$name, beat_grid: the tempos must be min < default < max');
    }
    final windows = ints(t, 'tap_beat', 'windows_ms', min: 20, max: 500);
    for (var i = 1; i < windows.length; i++) {
      if (windows[i] > windows[i - 1]) {
        errors.add('$name, tap_beat: "windows_ms" must not grow');
        break;
      }
    }
    final echoLevels = <List<RhythmPattern>>[];
    final levels = e['levels'];
    if (levels is! YamlList || levels.isEmpty) {
      errors.add('$name, echo: "levels" must be a list of pattern lists');
    } else {
      for (var i = 0; i < levels.length; i++) {
        echoLevels.add(
          patterns(
            levels[i],
            '$name, echo, level ${i + 1}, pattern',
            eighths: 8,
          ),
        );
      }
    }
    final ratiosValue = f['ratios'];
    final ratios = <double>[];
    if (ratiosValue is! YamlList ||
        ratiosValue.isEmpty ||
        ratiosValue.any((x) => x is! num || x <= 1 || x > 4)) {
      errors.add('$name, faster_slower: "ratios" must be numbers above 1');
    } else {
      ratios.addAll([for (final x in ratiosValue) (x as num).toDouble()]);
    }

    final moves = <BodyMove>[];
    final movesValue = h['moves'];
    if (movesValue is! YamlList || movesValue.isEmpty) {
      errors.add('$name, hear_it: "moves" must be a list of body moves');
    } else {
      for (final v in movesValue) {
        final move = BodyMove.values.where((m) => m.name == v).firstOrNull;
        if (move == null) {
          errors.add(
            '$name, hear_it: the move "$v" is not one of '
            '${BodyMove.values.map((m) => m.name).join(', ')}',
          );
        } else {
          moves.add(move);
        }
      }
    }
    final y = section('syllables');
    String syllable(String key) =>
        readText(y, key, '$name, syllables', errors) ?? key;
    final syllables = RhythmSyllables(
      quarter: syllable('quarter'),
      eighth: syllable('eighth'),
      half: syllable('half'),
      rest: syllable('rest'),
    );

    final config = RhythmConfig(
      moves: List.unmodifiable(moves),
      moveBeats: number(h, 'hear_it', 'move_beats', min: 2, max: 16),
      syllables: syllables,
      stepUpAfter: number(a, 'adaptive', 'step_up_after', min: 1, max: 20),
      stepDownAfter: number(a, 'adaptive', 'step_down_after', min: 1, max: 20),
      clickKey: key(s, 'sounds', 'click'),
      accentKey: key(s, 'sounds', 'accent'),
      patternKey: key(s, 'sounds', 'pattern'),
      velocity: number(s, 'sounds', 'velocity', min: 1, max: 127),
      hearBpm: bpm(h, 'hear_it', 'bpm'),
      hearBeats: number(h, 'hear_it', 'beats', min: 1, max: 32),
      turtleBpm: bpm(h, 'hear_it', 'turtle_bpm'),
      rabbitBpm: bpm(h, 'hear_it', 'rabbit_bpm'),
      hearPattern: pattern(h['pattern'], '$name, hear_it, pattern'),
      gridSteps: number(g, 'beat_grid', 'steps', min: 2, max: 16),
      gridMinBpm: minBpm,
      gridMaxBpm: maxBpm,
      gridDefaultBpm: defaultBpm,
      gridDrums: gridDrums,
      gridNotes: gridNotes,
      tapBpm: bpm(t, 'tap_beat', 'bpm'),
      tapCountIn: number(t, 'tap_beat', 'count_in', max: 8),
      tapBeats: number(t, 'tap_beat', 'beats', min: 2, max: 32),
      tapWindowsMs: windows,
      tapPassRatio: ratio(t, 'tap_beat', 'pass_ratio', 0.1, 1),
      echoBpm: bpm(e, 'echo', 'bpm'),
      echoWindowMs: number(e, 'echo', 'window_ms', min: 20, max: 500),
      echoLevels: List.unmodifiable(echoLevels),
      blocksBpm: bpm(b, 'blocks', 'bpm'),
      blocksPatterns: patterns(
        b['patterns'],
        '$name, blocks, pattern',
        eighths: 8,
      ),
      blocksChanges: ints(b, 'blocks', 'changes', min: 1, max: 8),
      tempoBaseBpm: bpm(f, 'faster_slower', 'base_bpm'),
      tempoPattern: pattern(f['pattern'], '$name, faster_slower, pattern'),
      tempoRatios: List.unmodifiable(ratios),
      dragonBpm: bpm(d, 'dragon', 'bpm'),
      dragonBarEighths: number(d, 'dragon', 'bar_eighths', min: 2, max: 32),
      dragonLong: number(d, 'dragon', 'long', min: 2, max: 8),
      dragonShort: number(d, 'dragon', 'short', min: 1, max: 4),
      calibrationBpm: bpm(c, 'calibration', 'bpm'),
      calibrationClicks: number(c, 'calibration', 'clicks', min: 3, max: 32),
      calibrationMinTaps: number(c, 'calibration', 'min_taps', min: 2, max: 32),
      calibrationMaxOffsetMs: number(
        c,
        'calibration',
        'max_offset_ms',
        min: 50,
        max: 1000,
      ),
      masteryTapRatio: ratio(m, 'mastery', 'tap_pass_ratio', 0.1, 1),
      masteryEchoWindow: number(m, 'mastery', 'echo_window', min: 1, max: 50),
      masteryEchoCorrect: number(m, 'mastery', 'echo_correct', min: 1, max: 50),
    );
    if (config.masteryEchoCorrect > config.masteryEchoWindow) {
      errors.add(
        '$name, mastery: "echo_correct" must not be more than '
        '"echo_window"',
      );
    }
    if (config.dragonShort >= config.dragonLong) {
      errors.add('$name, dragon: "short" must be less than "long"');
    }
    if (errors.isNotEmpty) throw MusicDataException(errors);
    return config;
  }
}
