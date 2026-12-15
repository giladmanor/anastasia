/// The settings and the questions of the dynamics module (brief, section
/// 13.2.13). Pure Dart.
///
/// The data is in `curriculum/music/dynamics.yaml`. [DynamicsConfig.parse]
/// validates the data and gives all the errors in one
/// `MusicDataException`.
library;

import 'dart:math';

import 'module_rules.dart';
import 'music_yaml_reader.dart';
import 'tune.dart';

/// The task types of the dynamics module.
abstract final class DynamicsTasks {
  static const String loudSoft = 'loud_soft';
  static const String louderSofter = 'louder_softer';
  static const String accent = 'accent';
  static const String matchLevel = 'match_level';
  static const String hill = 'hill';

  static const Set<String> all = {
    loudSoft,
    louderSofter,
    accent,
    matchLevel,
    hill,
  };
}

/// All the settings of the dynamics module. See `dynamics.yaml`.
class DynamicsConfig {
  const DynamicsConfig({
    required this.adaptive,
    required this.mastery,
    required this.bpm,
    required this.taskInstrument,
    required this.hearTune,
    required this.hearLoud,
    required this.hearSoft,
    required this.rampKey,
    required this.rampNotes,
    required this.ramp,
    required this.swellKey,
    required this.swell,
    required this.swellMs,
    required this.swellSteps,
    this.surpriseTune = const [],
    this.surpriseSoft = 30,
    this.surpriseSofter = 22,
    this.surpriseChord = const [],
    this.surpriseLoud = 120,
    required this.playKeys,
    required this.minVelocity,
    required this.maxVelocity,
    required this.loudSoftTune,
    required this.loudSoftCenter,
    required this.loudSoftDifferences,
    required this.rampTaskKey,
    required this.rampTaskNotes,
    required this.rampTaskMiddle,
    required this.rampTaskChanges,
    required this.steadyFrom,
    required this.accentKey,
    required this.accentNotes,
    required this.accentBase,
    required this.accents,
    required this.matchKey,
    required this.matchLevels,
    required this.hillTune,
    required this.hillLevels,
  });

  final AdaptiveRule adaptive;
  final MasteryRule mastery;
  final int bpm;
  final String taskInstrument;
  final Tune hearTune;
  final int hearLoud;
  final int hearSoft;
  final int rampKey;
  final int rampNotes;
  final List<int> ramp;
  final int swellKey;
  final List<int> swell;
  final int swellMs;
  final int swellSteps;

  /// "The surprise" (Haydn, Symphony No. 94): the theme plays soft
  /// ([surpriseSoft]), then again softer ([surpriseSofter]), and the last
  /// note of the second play is a loud chord ([surpriseChord],
  /// [surpriseLoud]).
  final Tune surpriseTune;
  final int surpriseSoft;
  final int surpriseSofter;
  final List<int> surpriseChord;
  final int surpriseLoud;
  final List<int> playKeys;
  final int minVelocity;
  final int maxVelocity;
  final Tune loudSoftTune;
  final int loudSoftCenter;
  final List<int> loudSoftDifferences;
  final int rampTaskKey;
  final int rampTaskNotes;
  final int rampTaskMiddle;
  final List<int> rampTaskChanges;
  final int steadyFrom;
  final int accentKey;
  final int accentNotes;
  final int accentBase;
  final List<int> accents;
  final int matchKey;
  final List<List<int>> matchLevels;
  final Tune hillTune;
  final List<int> hillLevels;

  /// Parses and validates the dynamics settings. Throws a
  /// `MusicDataException` with all the errors that it finds.
  static DynamicsConfig parse(String text, {String name = 'dynamics.yaml'}) {
    final r = MusicYamlReader(name);
    final doc = r.load(text);
    final hear = r.map(doc, 'hear_it', 'hear_it');
    final surprise = r.map(hear, 'surprise', 'hear_it');
    final play = r.map(doc, 'play', 'play');
    final tasks = r.map(doc, 'tasks', 'tasks');
    final loud = r.map(tasks, 'loud_soft', 'tasks');
    final ramp = r.map(tasks, 'louder_softer', 'tasks');
    final accent = r.map(tasks, 'accent', 'tasks');
    final match = r.map(tasks, 'match_level', 'tasks');
    final hill = r.map(tasks, 'hill', 'tasks');
    final instrument = doc['task_instrument'];
    if (instrument is! String || instrument.isEmpty) {
      r.error(name, '"task_instrument" must be an instrument ID');
    }
    final levels = <List<int>>[];
    final rawLevels = match['levels'];
    if (rawLevels is List && rawLevels.isNotEmpty) {
      for (var i = 0; i < rawLevels.length; i++) {
        final list = r.intsOf(
          rawLevels[i],
          'match_level, level ${i + 1}',
          min: 1,
          max: 127,
          minLength: 2,
        );
        for (var j = 1; j < list.length; j++) {
          if (list[j] <= list[j - 1]) {
            r.error('match_level', 'the levels must go up');
            break;
          }
        }
        levels.add(list);
      }
    } else {
      r.error('match_level', '"levels" must be a list');
    }
    final rampTaskChanges = r.ints(
      ramp,
      'changes',
      'louder_softer',
      min: 1,
      max: 126,
    );
    final config = DynamicsConfig(
      adaptive: AdaptiveRule.read(r, doc),
      mastery: MasteryRule.read(r, doc, DynamicsTasks.all),
      bpm: r.integer(doc, 'bpm', name, min: 40, max: 240),
      taskInstrument: instrument is String ? instrument : '',
      hearTune: r.tune(hear, 'tune', 'hear_it'),
      hearLoud: r.integer(hear, 'loud', 'hear_it', min: 1, max: 127),
      hearSoft: r.integer(hear, 'soft', 'hear_it', min: 1, max: 127),
      rampKey: r.midi(hear, 'ramp_key', 'hear_it'),
      rampNotes: r.integer(hear, 'ramp_notes', 'hear_it', min: 2, max: 16),
      ramp: r.ints(hear, 'ramp', 'hear_it', min: 1, max: 127, minLength: 2),
      swellKey: r.midi(hear, 'swell_key', 'hear_it'),
      swell: r.ints(hear, 'swell', 'hear_it', max: 127, minLength: 2),
      swellMs: r.integer(hear, 'swell_ms', 'hear_it', min: 500, max: 10000),
      swellSteps: r.integer(hear, 'swell_steps', 'hear_it', min: 2, max: 100),
      surpriseTune: r.tune(surprise, 'tune', 'surprise', minLength: 2),
      surpriseSoft: r.integer(surprise, 'soft', 'surprise', min: 1, max: 127),
      surpriseSofter: r.integer(
        surprise,
        'softer',
        'surprise',
        min: 1,
        max: 127,
      ),
      surpriseChord: r.keys(surprise, 'chord', 'surprise', minLength: 2),
      surpriseLoud: r.integer(surprise, 'loud', 'surprise', min: 1, max: 127),
      playKeys: r.keys(play, 'keys', 'play', minLength: 3),
      minVelocity: r.integer(play, 'min_velocity', 'play', min: 1, max: 127),
      maxVelocity: r.integer(play, 'max_velocity', 'play', min: 1, max: 127),
      loudSoftTune: r.tune(loud, 'tune', 'loud_soft'),
      loudSoftCenter: r.integer(loud, 'center', 'loud_soft', min: 1, max: 127),
      loudSoftDifferences: r.ints(
        loud,
        'differences',
        'loud_soft',
        min: 1,
        max: 126,
      ),
      rampTaskKey: r.midi(ramp, 'key', 'louder_softer'),
      rampTaskNotes: r.integer(ramp, 'notes', 'louder_softer', min: 3, max: 12),
      rampTaskMiddle: r.integer(
        ramp,
        'middle',
        'louder_softer',
        min: 1,
        max: 127,
      ),
      rampTaskChanges: rampTaskChanges,
      steadyFrom: r.integer(
        ramp,
        'steady_from',
        'louder_softer',
        max: max(0, rampTaskChanges.length - 1),
      ),
      accentKey: r.midi(accent, 'key', 'accent'),
      accentNotes: r.integer(accent, 'notes', 'accent', min: 3, max: 8),
      accentBase: r.integer(accent, 'base', 'accent', min: 1, max: 127),
      accents: r.ints(accent, 'accents', 'accent', min: 1, max: 126),
      matchKey: r.midi(match, 'key', 'match_level'),
      matchLevels: levels,
      hillTune: r.tune(hill, 'tune', 'hill', minLength: 3),
      hillLevels: r.ints(
        hill,
        'levels',
        'hill',
        min: 1,
        max: 127,
        minLength: 2,
      ),
    );
    r.check();
    return config;
  }
}

/// A velocity in the MIDI range.
int velocityOf(num value) => value.round().clamp(1, 127);

/// A question of "Which is louder?": the velocities of the two plays.
/// Option 0 is the first play, option 1 is the second.
class LoudSoftQuestion {
  const LoudSoftQuestion(this.first, this.second);

  final int first;
  final int second;

  int get answer => first > second ? 0 : 1;
}

/// Makes a question of "Which is louder?" with [difference] around
/// [center].
LoudSoftQuestion loudSoftQuestion(int center, int difference, Random r) {
  final loud = velocityOf(center + difference / 2);
  final soft = velocityOf(center - difference / 2);
  return r.nextBool()
      ? LoudSoftQuestion(loud, soft)
      : LoudSoftQuestion(soft, loud);
}

/// The answer of "Louder or softer?".
enum RampAnswer { louder, softer, steady }

/// A question of "Louder or softer?".
class RampQuestion {
  const RampQuestion(this.velocities, this.answer, this.options);

  final List<int> velocities;
  final RampAnswer answer;

  /// The answers that the child can select.
  final List<RampAnswer> options;
}

/// Makes a question of "Louder or softer?". From [steady], the answer can
/// also be "the same".
RampQuestion rampQuestion(
  int notes,
  int middle,
  int change,
  bool steady,
  Random r,
) {
  final options = [
    RampAnswer.louder,
    RampAnswer.softer,
    if (steady) RampAnswer.steady,
  ];
  final answer = options[r.nextInt(options.length)];
  final from = middle - change / 2;
  final velocities = [
    for (var i = 0; i < notes; i++)
      switch (answer) {
        RampAnswer.louder => velocityOf(from + change * i / (notes - 1)),
        RampAnswer.softer => velocityOf(from + change * (1 - i / (notes - 1))),
        RampAnswer.steady => velocityOf(middle),
      },
  ];
  return RampQuestion(velocities, answer, options);
}

/// A question of "Find the loud note": the velocity of each note, and the
/// index of the loud note.
class AccentQuestion {
  const AccentQuestion(this.velocities, this.answer);

  final List<int> velocities;
  final int answer;
}

/// Makes a question of "Find the loud note".
AccentQuestion accentQuestion(int notes, int base, int accent, Random r) {
  final answer = r.nextInt(notes);
  return AccentQuestion([
    for (var i = 0; i < notes; i++)
      velocityOf(i == answer ? base + accent : base),
  ], answer);
}

/// A question of "Match the loudness": the levels of the buttons and the
/// index of the target.
class LevelQuestion {
  const LevelQuestion(this.levels, this.answer);

  final List<int> levels;
  final int answer;
}

LevelQuestion levelQuestion(List<int> levels, Random r) =>
    LevelQuestion(levels, r.nextInt(levels.length));

/// The result of the check of "The loudness hill".
enum HillCheck {
  /// The loudness goes up to a top, then down.
  ok,

  /// All the notes have the same loudness.
  flat,

  /// The loudness does not go up, then down.
  notHill,
}

/// Checks that [levels] go up to a top, then down: at least one step up,
/// at least one step down, and no step down before the top or up after it.
HillCheck checkHill(List<int> levels) {
  if (levels.toSet().length <= 1) return HillCheck.flat;
  final top = levels.reduce(max);
  final first = levels.indexOf(top);
  final last = levels.lastIndexOf(top);
  if (first == 0 || last == levels.length - 1) return HillCheck.notHill;
  for (var i = 1; i <= first; i++) {
    if (levels[i] < levels[i - 1]) return HillCheck.notHill;
  }
  for (var i = first + 1; i <= last; i++) {
    if (levels[i] != top) return HillCheck.notHill;
  }
  for (var i = last + 1; i < levels.length; i++) {
    if (levels[i] > levels[i - 1]) return HillCheck.notHill;
  }
  return HillCheck.ok;
}

/// The expression values (CC11) of a swell: up from `from` to `to`, then
/// down again, in [steps] steps for each half.
List<int> swellValues(int from, int to, int steps) => [
  for (var i = 0; i <= steps; i++) (from + (to - from) * i / steps).round(),
  for (var i = steps - 1; i >= 0; i--) (from + (to - from) * i / steps).round(),
];
