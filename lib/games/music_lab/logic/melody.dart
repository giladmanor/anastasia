/// The settings and the questions of the melody module (brief, section
/// 13.2.14). Pure Dart.
///
/// The data is in `curriculum/music/melody.yaml`. [MelodyConfig.parse]
/// validates the data and gives all the errors in one
/// `MusicDataException`.
library;

import 'dart:math';

import 'package:yaml/yaml.dart';

import 'module_rules.dart';
import 'music_yaml_reader.dart';
import 'tune.dart';

/// The task types of the melody module.
abstract final class MelodyTasks {
  static const String contour = 'melody_contour';
  static const String whatChanged = 'what_changed';
  static const String whichTune = 'which_tune';
  static const String finishTune = 'finish_tune';
  static const String makeTune = 'make_tune';

  static const Set<String> all = {
    contour,
    whatChanged,
    whichTune,
    finishTune,
    makeTune,
  };
}

/// One step of "Which line?".
class ContourStep {
  const ContourStep(this.notes, this.shapes);

  final int notes;
  final List<TuneShape> shapes;
}

/// All the settings of the melody module. See `melody.yaml`.
class MelodyConfig {
  const MelodyConfig({
    required this.adaptive,
    required this.mastery,
    required this.bpm,
    required this.velocity,
    required this.home,
    required this.scale,
    required this.hearKeys,
    required this.hearLengths,
    required this.evenLength,
    required this.flatKey,
    required this.hearLine,
    required this.playSteps,
    required this.contourSteps,
    required this.contourLengths,
    required this.contourLast,
    required this.pitchChanges,
    required this.sameFrom,
    required this.changedTunes,
    required this.whichOptions,
    required this.whichChanges,
    required this.whichTunes,
    required this.finishOptions,
    required this.finishTunes,
    required this.makeEighths,
    required this.makeMinDifferent,
  });

  final AdaptiveRule adaptive;
  final MasteryRule mastery;
  final int bpm;
  final int velocity;
  final int home;
  final List<int> scale;
  final List<int> hearKeys;
  final List<int> hearLengths;
  final int evenLength;
  final int flatKey;
  final Tune hearLine;
  final int playSteps;
  final List<ContourStep> contourSteps;
  final List<int> contourLengths;
  final int contourLast;
  final List<int> pitchChanges;
  final int sameFrom;
  final List<Tune> changedTunes;
  final List<int> whichOptions;
  final List<int> whichChanges;
  final List<Tune> whichTunes;
  final List<int> finishOptions;
  final List<Tune> finishTunes;
  final int makeEighths;
  final int makeMinDifferent;

  /// Parses and validates the melody settings. Throws a
  /// `MusicDataException` with all the errors that it finds.
  static MelodyConfig parse(String text, {String name = 'melody.yaml'}) {
    final r = MusicYamlReader(name);
    final doc = r.load(text);
    final hear = r.map(doc, 'hear_it', 'hear_it');
    final play = r.map(doc, 'play', 'play');
    final tasks = r.map(doc, 'tasks', 'tasks');
    final contour = r.map(tasks, 'melody_contour', 'tasks');
    final changed = r.map(tasks, 'what_changed', 'tasks');
    final which = r.map(tasks, 'which_tune', 'tasks');
    final finish = r.map(tasks, 'finish_tune', 'tasks');
    final make = r.map(tasks, 'make_tune', 'tasks');
    final scale = r.keys(doc, 'scale', name, minLength: 4);
    for (var i = 1; i < scale.length; i++) {
      if (scale[i] <= scale[i - 1]) r.error('scale', 'the steps must go up');
    }
    final home = r.midi(doc, 'home', name);
    if (scale.isNotEmpty && !scale.contains(home)) {
      r.error('home', 'the home note must be a step of the scale');
    }
    final steps = <ContourStep>[];
    for (final (i, step)
        in r.maps(contour, 'steps', 'melody_contour').indexed) {
      final where = 'melody_contour, step ${i + 1}';
      final notes = r.integer(step, 'notes', where, min: 3, max: 8);
      final shapes = _shapes(r, step, where);
      if (notes > scale.length) r.error(where, 'more notes than steps');
      steps.add(ContourStep(notes, shapes));
    }
    final hearKeys = r.keys(hear, 'keys', 'hear_it', minLength: 2);
    final hearLengths = r.ints(hear, 'lengths', 'hear_it', min: 1, max: 16);
    if (hearKeys.length != hearLengths.length) {
      r.error('hear_it', '"keys" and "lengths" must have the same length');
    }
    final changedTunes = r.tunes(changed, 'tunes', 'what_changed');
    for (final tune in changedTunes) {
      if (tune.length > 1 && !canChangeRhythm(tune)) {
        r.error(
          'what_changed',
          'each tune needs two neighbor notes of a '
              'different length',
        );
      }
    }
    final whichOptions = r.ints(which, 'options', 'which_tune', min: 2, max: 4);
    final whichChanges = r.ints(which, 'changes', 'which_tune', min: 1, max: 4);
    if (whichOptions.length != whichChanges.length) {
      r.error(
        'which_tune',
        '"options" and "changes" must have the same length',
      );
    }
    final finishTunes = r.tunes(finish, 'tunes', 'finish_tune');
    for (final tune in finishTunes) {
      if (tune.length < 3 || !scale.contains(tune.last.key)) {
        r.error(
          'finish_tune',
          'each tune needs 3 notes or more and a last '
              'note on the scale',
        );
      }
    }
    final pitchChanges = r.ints(
      changed,
      'pitch_changes',
      'what_changed',
      min: 1,
      max: 12,
    );
    final config = MelodyConfig(
      adaptive: AdaptiveRule.read(r, doc),
      mastery: MasteryRule.read(r, doc, MelodyTasks.all),
      bpm: r.integer(doc, 'bpm', name, min: 40, max: 240),
      velocity: r.midi(doc, 'velocity', name),
      home: home,
      scale: scale,
      hearKeys: hearKeys,
      hearLengths: hearLengths,
      evenLength: r.integer(hear, 'even_length', 'hear_it', min: 1, max: 8),
      flatKey: r.midi(hear, 'flat_key', 'hear_it'),
      hearLine: r.tune(hear, 'line', 'hear_it', minLength: 3),
      playSteps: r.integer(play, 'steps', 'play', min: 4, max: 16),
      contourSteps: steps,
      contourLengths: r.ints(
        contour,
        'lengths',
        'melody_contour',
        min: 1,
        max: 8,
      ),
      contourLast: r.integer(
        contour,
        'last_length',
        'melody_contour',
        min: 1,
        max: 16,
      ),
      pitchChanges: pitchChanges,
      sameFrom: r.integer(
        changed,
        'same_from',
        'what_changed',
        max: max(0, pitchChanges.length - 1),
      ),
      changedTunes: changedTunes,
      whichOptions: whichOptions,
      whichChanges: whichChanges,
      whichTunes: r.tunes(which, 'tunes', 'which_tune'),
      finishOptions: r.ints(
        finish,
        'options',
        'finish_tune',
        min: 2,
        max: scale.isEmpty ? 2 : scale.length,
      ),
      finishTunes: finishTunes,
      makeEighths: r.integer(make, 'eighths', 'make_tune', min: 4, max: 16),
      makeMinDifferent: r.integer(
        make,
        'min_different',
        'make_tune',
        min: 1,
        max: 8,
      ),
    );
    r.check();
    return config;
  }

  static List<TuneShape> _shapes(MusicYamlReader r, YamlMap m, String where) {
    final value = m['shapes'];
    final shapes = <TuneShape>[];
    if (value is List && value.length >= 2) {
      for (final s in value) {
        final shape = TuneShape.values.where((v) => v.name == s).firstOrNull;
        if (shape == null) {
          r.error(where, 'unknown shape "$s"');
        } else {
          shapes.add(shape);
        }
      }
    } else {
      r.error(where, '"shapes" must be a list of 2 shapes or more');
    }
    return shapes;
  }
}

/// A question of "Which line?".
class ContourQuestion {
  const ContourQuestion(this.tune, this.options, this.answer);

  final Tune tune;
  final List<TuneShape> options;
  final int answer;
}

/// Makes a question of "Which line?" with [step]. The notes come from
/// [scale]. Each note but the last is one of [lengths] long.
ContourQuestion contourQuestion(
  ContourStep step,
  List<int> scale,
  List<int> lengths,
  int last,
  Random r,
) {
  final answer = r.nextInt(step.shapes.length);
  final steps = shapeSteps(step.shapes[answer], step.notes, scale.length, r);
  return ContourQuestion(
    [
      for (var i = 0; i < steps.length; i++)
        MusicNote(
          scale[steps[i]],
          i == steps.length - 1 ? last : lengths[r.nextInt(lengths.length)],
        ),
    ],
    step.shapes,
    answer,
  );
}

/// The answer of "What changed?".
enum MelodyChange { rhythm, notes, nothing }

/// A question of "What changed?".
class ChangeQuestion {
  const ChangeQuestion(this.first, this.second, this.answer, this.options);

  final Tune first;
  final Tune second;
  final MelodyChange answer;
  final List<MelodyChange> options;
}

/// Makes a question of "What changed?". The notes change by
/// [pitchChange] semitones. If [nothing] is true, the answer can also be
/// "nothing".
ChangeQuestion changeQuestion(
  List<Tune> tunes,
  int pitchChange,
  bool nothing,
  Random r,
) {
  final options = [
    MelodyChange.rhythm,
    MelodyChange.notes,
    if (nothing) MelodyChange.nothing,
  ];
  final tune = tunes[r.nextInt(tunes.length)];
  final answer = options[r.nextInt(options.length)];
  final second = switch (answer) {
    MelodyChange.rhythm => changeRhythm(tune, r) ?? tune,
    MelodyChange.notes => changeOneNote(tune, pitchChange, r).$2,
    MelodyChange.nothing => tune,
  };
  return ChangeQuestion(tune, second, answer, options);
}

/// A question of "Which picture?".
class PictureQuestion {
  const PictureQuestion(this.options, this.answer);

  final List<Tune> options;
  final int answer;

  Tune get tune => options[answer];
}

/// Makes a question of "Which picture?" with [count] pictures. Each wrong
/// picture has [changes] changes (a note or the rhythm) and is different
/// from the other pictures.
PictureQuestion pictureQuestion(
  List<Tune> tunes,
  int count,
  int changes,
  Random r,
) {
  final tune = tunes[r.nextInt(tunes.length)];
  final options = <Tune>[tune];
  bool known(Tune t) => options.any((o) => _sameTune(o, t));
  for (var attempt = 0; options.length < count && attempt < 200; attempt++) {
    var wrong = tune;
    for (var c = 0; c < changes; c++) {
      final rhythm = r.nextBool() ? changeRhythm(wrong, r) : null;
      wrong = rhythm ?? changeOneNote(wrong, 2 + r.nextInt(3), r).$2;
    }
    if (!known(wrong)) options.add(wrong);
  }
  options.shuffle(r);
  return PictureQuestion(
    options,
    options.indexWhere((o) => _sameTune(o, tune)),
  );
}

bool _sameTune(Tune a, Tune b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// A question of "Finish the tune": the tune without its last note, the
/// last notes that the child can try, and the index of the correct one.
class FinishQuestion {
  const FinishQuestion(this.tune, this.choices, this.answer);

  /// The full tune. The child hears it without the last note.
  final Tune tune;
  final List<int> choices;
  final int answer;

  Tune get start => tune.sublist(0, tune.length - 1);

  /// The tune with the last note [choice].
  Tune ending(int choice) => [...start, tune.last.withKey(choices[choice])];
}

/// Makes a question of "Finish the tune" with [count] choices from
/// [scale], from low to high.
FinishQuestion finishQuestion(
  List<Tune> tunes,
  List<int> scale,
  int count,
  Random r,
) {
  final tune = tunes[r.nextInt(tunes.length)];
  final others = pickDistinct(
    [
      for (final k in scale)
        if (k != tune.last.key) k,
    ],
    count - 1,
    r,
  );
  final choices = [tune.last.key, ...others]..sort();
  return FinishQuestion(tune, choices, choices.indexOf(tune.last.key));
}

/// The result of the check of "Make a tune".
enum MakeTuneCheck { ok, home, more, longShort }

/// Makes a tune from the slots of "Make a tune". A value of 0 holds the
/// note before it. A value of k (1 or more) starts the note `rows[k - 1]`.
/// A 0 at the start is a silence and gives no note.
Tune slotsToTune(List<int> values, List<int> rows) {
  final tune = <MusicNote>[];
  for (final v in values) {
    if (v > 0 && v <= rows.length) {
      tune.add(MusicNote(rows[v - 1], 1));
    } else if (tune.isNotEmpty) {
      tune[tune.length - 1] = tune.last.withEighths(tune.last.eighths + 1);
    }
  }
  return tune;
}

/// Checks the tune of "Make a tune": it starts and ends on [home], it has
/// [minDifferent] different notes or more, and it has a long note (two
/// eighths or more) and a short note (one eighth).
MakeTuneCheck checkMakeTune(Tune tune, int home, int minDifferent) {
  if (tune.isEmpty || tune.first.key != home || tune.last.key != home) {
    return MakeTuneCheck.home;
  }
  if (tuneKeys(tune).toSet().length < minDifferent) return MakeTuneCheck.more;
  final long = tune.any((n) => n.eighths >= 2);
  final short = tune.any((n) => n.eighths == 1);
  if (!long || !short) return MakeTuneCheck.longShort;
  return MakeTuneCheck.ok;
}
