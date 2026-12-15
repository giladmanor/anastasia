/// The settings of the pitch module (brief, section 13.2.5). Pure Dart.
///
/// The data is in `curriculum/music/pitch.yaml`. [PitchConfig.parse]
/// validates the data and gives all the errors in one [MusicDataException].
library;

import 'package:yaml/yaml.dart';

import 'music_data_errors.dart';

/// The settings of the pitch staircase ("Play with it").
class StaircaseConfig {
  const StaircaseConfig({
    this.steps = const [60, 62, 64, 65, 67, 69, 71, 72],
    this.giantLeap = 12,
    this.velocity = 96,
    this.noteMs = 600,
    this.sequenceBeats = const [4, 8, 16],
    this.defaultBeats = 8,
    this.sequenceBpm = 100,
    this.names = const [],
  });

  /// The notes of the steps, the lowest first.
  final List<int> steps;

  /// The Hebrew name of the note of each step (fixed do: "דו" is C), or
  /// an empty list. The voice speaks the names, and some tasks show them.
  final List<String> names;

  /// The name of [note] (a note of [steps]), or null.
  String? nameOf(int note) {
    final i = steps.indexOf(note);
    return i < 0 || i >= names.length ? null : names[i];
  }

  /// The semitones of the "giant leap".
  final int giantLeap;
  final int velocity;
  final int noteMs;

  /// The lengths of the step sequence that the child can select, in beats.
  final List<int> sequenceBeats;

  /// The length of a new step sequence. One of [sequenceBeats].
  final int defaultBeats;

  /// The tempo of the step sequence, in beats for each minute.
  final int sequenceBpm;
}

/// The settings of "Higher or lower?" ("Show it").
class HigherLowerConfig {
  const HigherLowerConfig({
    this.intervals = const [12, 7, 4, 2],
    this.stepUpAfter = 3,
    this.stepDownAfter = 2,
    this.velocity = 96,
    this.noteMs = 700,
    this.gapMs = 300,
    this.baseLow = 55,
    this.baseHigh = 72,
    this.sameFrom = 1,
    this.samePercent = 25,
  });

  /// The first difficulty (an index into [intervals]) that can ask a
  /// question with the same note two times ("=").
  final int sameFrom;

  /// From [sameFrom], the percent of the questions with the same note.
  final int samePercent;

  /// The intervals in semitones, from the easiest to the hardest.
  final List<int> intervals;

  /// The correct answers in a row that make the task harder.
  final int stepUpAfter;

  /// The misses in a row that make the task easier.
  final int stepDownAfter;
  final int velocity;
  final int noteMs;
  final int gapMs;

  /// The range of the first note, before the move into the instrument range.
  final int baseLow;
  final int baseHigh;
}

/// The mastery rule of the pitch module.
class PitchMasteryConfig {
  const PitchMasteryConfig({
    this.window = 10,
    this.correct = 8,
    this.maxInterval = 4,
    this.l2Passed = 1,
  });

  final int window;
  final int correct;
  final int maxInterval;
  final int l2Passed;
}

/// The settings of "Hear it" (the elevator, the bear, and the bird).
class PitchHearItConfig {
  const PitchHearItConfig({
    this.velocity = 90,
    this.noteMs = 450,
    this.elevator = const [60, 62, 64, 65, 67, 69, 71, 72],
    this.song = const [60, 64, 67],
    this.solMiHigh = 67,
    this.solMiLow = 64,
    this.solMiChant = const [67, 64, 67, 67, 64],
  });

  final int velocity;
  final int noteMs;

  /// The notes of the elevator ride up. The ride down plays them again,
  /// from the top.
  final List<int> elevator;

  /// The short song of the bear (in the lowest octave of the instrument)
  /// and of the bird (in the highest octave).
  final List<int> song;

  /// "Sol and mi" (the first two notes of the Kodály order): the high
  /// note (sol), the low note (mi), and a short chant with sol, mi, and
  /// la. Each note is a note of [elevator].
  final int solMiHigh;
  final int solMiLow;
  final List<int> solMiChant;
}

/// One difficulty of "Same tune?": the number of notes and the size of
/// the change.
class SameTuneStep {
  const SameTuneStep(this.notes, this.change);

  /// The number of notes of the tune.
  final int notes;

  /// The semitones that the changed note moves.
  final int change;
}

/// One well-known tune of the memory game. The data gives the source and
/// the reason that the tune is in the public domain.
class MemoryTune {
  const MemoryTune({
    required this.id,
    required this.name,
    required this.notes,
    required this.source,
    required this.publicDomain,
    this.title = '',
    this.composer = 'traditional',
    this.composerName,
    this.year = 0,
    this.rhythm,
    this.step = 0,
  });

  final String id;

  /// The Hebrew name. The voice speaks it after the child plays the tune.
  final String name;

  /// The original title of the piece (for example "Eine kleine
  /// Nachtmusik, K. 525").
  final String title;

  /// The composer, or "traditional" for a folk tune.
  final String composer;

  /// The Hebrew name of the composer (the voice speaks it), or null for a
  /// folk tune.
  final String? composerName;

  /// The year of the piece (the first print or the first performance).
  final int year;

  /// The MIDI notes. Each note is one of [MemoryConfig.fields].
  final List<int> notes;

  /// The length of each note in sixteenth notes, or null for notes of the
  /// same length ([MemoryConfig.noteMs]).
  final List<int>? rhythm;

  /// The first step of the ladder ([MemoryConfig.lengths]) that can ask
  /// for this tune. A tune with big leaps comes later.
  final int step;
  final String source;
  final String publicDomain;

  /// True if the game can ask for this tune at the ladder step [step] with
  /// [length] notes.
  bool fits(int ladderStep, int length) =>
      ladderStep >= step && notes.length >= length;
}

/// The settings of the memory game ("Play it back").
class MemoryConfig {
  const MemoryConfig({
    this.fields = const [60, 62, 64, 65, 67, 69, 71, 72],
    this.lengths = const [3, 4, 5, 6, 7, 8],
    this.stepUpAfter = 2,
    this.stepDownAfter = 2,
    this.noteMs = 450,
    this.gapMs = 120,
    this.sixteenthMs = 130,
    this.tunes = const [],
  });

  /// The notes of the tone fields. The first note is the center field. The
  /// other notes go around the circle, the lowest first.
  final List<int> fields;

  /// The number of notes to remember, from the easiest to the hardest.
  final List<int> lengths;
  final int stepUpAfter;
  final int stepDownAfter;
  final int noteMs;
  final int gapMs;

  /// The length of a sixteenth note in milliseconds, for a tune with a
  /// rhythm.
  final int sixteenthMs;
  final List<MemoryTune> tunes;

  /// The tunes that the game can ask for at the ladder step [step].
  List<MemoryTune> tunesFor(int step) {
    final length = lengths[step.clamp(0, lengths.length - 1)];
    return [
      for (final tune in tunes)
        if (tune.fits(step, length)) tune,
    ];
  }
}

/// The settings of the other "Show it" tasks.
class PitchTasksConfig {
  const PitchTasksConfig({
    this.stepUpAfter = 3,
    this.stepDownAfter = 2,
    this.contourSteps = const [5, 3, 2],
    this.noteMs = 600,
    this.gapMs = 150,
    this.findSteps = const [
      [2, 4],
      [0, 2, 4, 5, 7],
    ],
    this.sameTune = const [SameTuneStep(3, 7), SameTuneStep(4, 4)],
    this.sameTunePercent = 40,
    this.memory = const MemoryConfig(),
  });

  /// The correct answers in a row that make a task harder.
  final int stepUpAfter;

  /// The misses in a row that make a task easier.
  final int stepDownAfter;

  /// "Up, down, or same?": the semitones between two neighbor notes, from
  /// the easiest to the hardest.
  final List<int> contourSteps;
  final int noteMs;
  final int gapMs;

  /// "Find my note": the steps of the staircase that the child can select
  /// (indexes, 0 is the lowest), from the easiest to the hardest. The order
  /// follows the Kodály order: sol and mi, then la, then do, then the
  /// pentatonic scale, then all the steps.
  final List<List<int>> findSteps;

  /// "Same tune?": the difficulties, from the easiest to the hardest.
  final List<SameTuneStep> sameTune;

  /// "Same tune?": the percent of the questions with the same tune.
  final int sameTunePercent;

  /// The memory game.
  final MemoryConfig memory;
}

/// All the settings of the pitch module.
class PitchConfig {
  const PitchConfig({
    this.staircase = const StaircaseConfig(),
    this.higherLower = const HigherLowerConfig(),
    this.mastery = const PitchMasteryConfig(),
    this.hearIt = const PitchHearItConfig(),
    this.tasks = const PitchTasksConfig(),
  });

  final StaircaseConfig staircase;
  final HigherLowerConfig higherLower;
  final PitchMasteryConfig mastery;
  final PitchHearItConfig hearIt;
  final PitchTasksConfig tasks;

  /// Parses and validates the pitch settings. Throws a [MusicDataException]
  /// with all the errors that it finds.
  static PitchConfig parse(String text, {String name = 'pitch.yaml'}) {
    final errors = <String>[];
    final doc = loadMusicYaml(text, name, errors);
    if (doc == null) throw MusicDataException(errors);

    YamlMap? section(String key) {
      final value = doc[key];
      if (value is YamlMap) return value;
      errors.add('$name: "$key" must be a map');
      return null;
    }

    List<int>? notes(YamlMap map, String key, String where) {
      final value = map[key];
      if (value is! YamlList ||
          value.length < 2 ||
          value.any((v) => v is! int || v < 0 || v > 127)) {
        errors.add('$where: "$key" must be a list of 2 or more MIDI numbers');
        return null;
      }
      return [for (final v in value) v as int];
    }

    StaircaseConfig? staircase;
    final s = section('staircase');
    if (s != null) {
      final where = '$name, staircase';
      final before = errors.length;
      final steps = notes(s, 'steps', where);
      if (steps != null) {
        for (var i = 1; i < steps.length; i++) {
          if (steps[i] <= steps[i - 1]) {
            errors.add('$where: "steps" must go up');
            break;
          }
        }
      }
      final leap = readInt(s, 'giant_leap', where, errors, min: 1, max: 24);
      final velocity = readInt(s, 'velocity', where, errors, min: 1, max: 127);
      final noteMs = readInt(s, 'note_ms', where, errors, min: 50, max: 5000);
      final beats = s['sequence_beats'];
      List<int>? beatList;
      if (beats is! YamlList ||
          beats.isEmpty ||
          beats.any((v) => v is! int || v < 2 || v > 32)) {
        errors.add('$where: "sequence_beats" must be a list of 2 to 32 beats');
      } else {
        beatList = List.unmodifiable([for (final v in beats) v as int]);
      }
      final defaultBeats = readInt(
        s,
        'default_beats',
        where,
        errors,
        min: 2,
        max: 32,
      );
      if (beatList != null &&
          defaultBeats != null &&
          !beatList.contains(defaultBeats)) {
        errors.add('$where: "default_beats" must be in "sequence_beats"');
      }
      final bpm = readInt(s, 'sequence_bpm', where, errors, min: 40, max: 200);
      final names = s['names'];
      var nameList = const <String>[];
      if (names != null) {
        if (names is! YamlList ||
            names.any((v) => v is! String || v.trim().isEmpty) ||
            (steps != null && names.length != steps.length)) {
          errors.add('$where: "names" must be one text for each step');
        } else {
          nameList = List.unmodifiable([
            for (final v in names) (v as String).trim(),
          ]);
        }
      }
      if (errors.length == before) {
        staircase = StaircaseConfig(
          steps: List.unmodifiable(steps!),
          giantLeap: leap!,
          velocity: velocity!,
          noteMs: noteMs!,
          sequenceBeats: beatList!,
          defaultBeats: defaultBeats!,
          sequenceBpm: bpm!,
          names: nameList,
        );
      }
    }

    HigherLowerConfig? higherLower;
    final h = section('higher_lower');
    if (h != null) {
      final where = '$name, higher_lower';
      final before = errors.length;
      final intervals = h['intervals'];
      List<int>? list;
      if (intervals is! YamlList ||
          intervals.isEmpty ||
          intervals.any((v) => v is! int || v < 1 || v > 12)) {
        errors.add('$where: "intervals" must be a list of 1 to 12 semitones');
      } else {
        list = [for (final v in intervals) v as int];
        for (var i = 1; i < list.length; i++) {
          if (list[i] >= list[i - 1]) {
            errors.add('$where: "intervals" must go from large to small');
            break;
          }
        }
      }
      final up = readInt(h, 'step_up_after', where, errors, min: 1, max: 20);
      final down = readInt(
        h,
        'step_down_after',
        where,
        errors,
        min: 1,
        max: 20,
      );
      final velocity = readInt(h, 'velocity', where, errors, min: 1, max: 127);
      final noteMs = readInt(h, 'note_ms', where, errors, min: 50, max: 5000);
      final gapMs = readInt(h, 'gap_ms', where, errors, max: 5000);
      final low = readInt(h, 'base_low', where, errors, max: 127);
      final high = readInt(h, 'base_high', where, errors, max: 127);
      if (low != null && high != null && high < low) {
        errors.add('$where: "base_high" must not be lower than "base_low"');
      }
      final sameFrom = readInt(h, 'same_from', where, errors, max: 20);
      if (sameFrom != null && list != null && sameFrom >= list.length) {
        errors.add('$where: "same_from" must be an index into "intervals"');
      }
      final samePercent = readInt(h, 'same_percent', where, errors, max: 90);
      if (errors.length == before) {
        higherLower = HigherLowerConfig(
          intervals: List.unmodifiable(list!),
          stepUpAfter: up!,
          stepDownAfter: down!,
          velocity: velocity!,
          noteMs: noteMs!,
          gapMs: gapMs!,
          baseLow: low!,
          baseHigh: high!,
          sameFrom: sameFrom!,
          samePercent: samePercent!,
        );
      }
    }

    PitchMasteryConfig? mastery;
    final m = section('mastery');
    if (m != null) {
      final where = '$name, mastery';
      final before = errors.length;
      final window = readInt(m, 'window', where, errors, min: 1, max: 50);
      final correct = readInt(m, 'correct', where, errors, min: 1, max: 50);
      if (window != null && correct != null && correct > window) {
        errors.add('$where: "correct" must not be more than "window"');
      }
      final maxInterval = readInt(
        m,
        'max_interval',
        where,
        errors,
        min: 1,
        max: 12,
      );
      final l2 = readInt(m, 'l2_passed', where, errors, max: 50);
      if (errors.length == before) {
        mastery = PitchMasteryConfig(
          window: window!,
          correct: correct!,
          maxInterval: maxInterval!,
          l2Passed: l2!,
        );
      }
    }

    List<int>? ladder(YamlMap map, String key, String where, int max) {
      final value = map[key];
      if (value is! YamlList ||
          value.isEmpty ||
          value.any((v) => v is! int || v < 1 || v > max)) {
        errors.add('$where: "$key" must be a list of numbers from 1 to $max');
        return null;
      }
      return List.unmodifiable([for (final v in value) v as int]);
    }

    PitchHearItConfig? hearIt;
    final e = section('hear_it');
    if (e != null) {
      final where = '$name, hear_it';
      final before = errors.length;
      final velocity = readInt(e, 'velocity', where, errors, min: 1, max: 127);
      final noteMs = readInt(e, 'note_ms', where, errors, min: 50, max: 5000);
      final elevator = notes(e, 'elevator', where);
      final song = notes(e, 'song', where);
      int? solHigh;
      int? solLow;
      List<int>? chant;
      final solMi = e['sol_mi'];
      if (solMi is! YamlMap) {
        errors.add('$where: "sol_mi" must be a map');
      } else {
        final solWhere = '$where, sol_mi';
        solHigh = readInt(solMi, 'high', solWhere, errors, max: 127);
        solLow = readInt(solMi, 'low', solWhere, errors, max: 127);
        chant = notes(solMi, 'chant', solWhere);
        if (elevator != null &&
            [?solHigh, ?solLow, ...?chant].any((n) => !elevator.contains(n))) {
          errors.add('$solWhere: each note must be a note of "elevator"');
        }
        if (solHigh != null && solLow != null && solHigh <= solLow) {
          errors.add('$solWhere: "high" must be higher than "low"');
        }
      }
      if (errors.length == before) {
        hearIt = PitchHearItConfig(
          velocity: velocity!,
          noteMs: noteMs!,
          elevator: List.unmodifiable(elevator!),
          song: List.unmodifiable(song!),
          solMiHigh: solHigh!,
          solMiLow: solLow!,
          solMiChant: List.unmodifiable(chant!),
        );
      }
    }

    PitchTasksConfig? tasks;
    final t = section('tasks');
    if (t != null) {
      final where = '$name, tasks';
      final before = errors.length;
      final up = readInt(t, 'step_up_after', where, errors, min: 1, max: 20);
      final down = readInt(
        t,
        'step_down_after',
        where,
        errors,
        min: 1,
        max: 20,
      );
      final contour = ladder(t, 'contour_steps', where, 12);
      final noteMs = readInt(t, 'note_ms', where, errors, min: 50, max: 5000);
      final gapMs = readInt(t, 'gap_ms', where, errors, max: 5000);
      final findSteps = <List<int>>[];
      final sets = t['find_steps'];
      final stepCount = staircase?.steps.length ?? 8;
      if (sets is! YamlList || sets.isEmpty) {
        errors.add('$where: "find_steps" must be a list of step lists');
      } else {
        for (var i = 0; i < sets.length; i++) {
          final set = sets[i];
          if (set is! YamlList ||
              set.length < 2 ||
              set.any((v) => v is! int || v < 0 || v >= stepCount) ||
              set.toSet().length != set.length) {
            errors.add(
              '$where, find_steps ${i + 1}: a list of 2 or more different '
              'steps from 0 to ${stepCount - 1}',
            );
            continue;
          }
          findSteps.add(
            List.unmodifiable([for (final v in set) v as int]..sort()),
          );
        }
      }
      final sameTune = <SameTuneStep>[];
      final steps = t['same_tune'];
      if (steps is! YamlList || steps.isEmpty) {
        errors.add('$where: "same_tune" must be a list of steps');
      } else {
        for (var i = 0; i < steps.length; i++) {
          final step = steps[i];
          final stepWhere = '$where, same_tune ${i + 1}';
          if (step is! YamlMap) {
            errors.add('$stepWhere: a step must be a map');
            continue;
          }
          final n = readInt(step, 'notes', stepWhere, errors, min: 2, max: 8);
          final c = readInt(step, 'change', stepWhere, errors, min: 1, max: 12);
          if (n != null && c != null) sameTune.add(SameTuneStep(n, c));
        }
      }
      final samePercent = readInt(
        t,
        'same_tune_percent',
        where,
        errors,
        max: 90,
      );
      final memory = _memory(t['memory'], '$where, memory', errors, notes);
      if (errors.length == before) {
        tasks = PitchTasksConfig(
          stepUpAfter: up!,
          stepDownAfter: down!,
          contourSteps: contour!,
          noteMs: noteMs!,
          gapMs: gapMs!,
          findSteps: List.unmodifiable(findSteps),
          sameTune: List.unmodifiable(sameTune),
          sameTunePercent: samePercent!,
          memory: memory!,
        );
      }
    }

    if (errors.isNotEmpty) throw MusicDataException(errors);
    return PitchConfig(
      staircase: staircase!,
      higherLower: higherLower!,
      mastery: mastery!,
      hearIt: hearIt!,
      tasks: tasks!,
    );
  }

  static MemoryConfig? _memory(
    Object? value,
    String where,
    List<String> errors,
    List<int>? Function(YamlMap map, String key, String where) notes,
  ) {
    if (value is! YamlMap) {
      errors.add('$where: "memory" must be a map');
      return null;
    }
    final before = errors.length;
    final fields = notes(value, 'fields', where);
    if (fields != null && fields.toSet().length != fields.length) {
      errors.add('$where: each note of "fields" must be different');
    }
    final lengths = value['lengths'];
    List<int>? lengthList;
    if (lengths is! YamlList ||
        lengths.isEmpty ||
        lengths.any((v) => v is! int || v < 1 || v > 32)) {
      errors.add('$where: "lengths" must be a list of 1 to 32 notes');
    } else {
      lengthList = [for (final v in lengths) v as int];
      for (var i = 1; i < lengthList.length; i++) {
        if (lengthList[i] <= lengthList[i - 1]) {
          errors.add('$where: "lengths" must go up');
          break;
        }
      }
    }
    final up = readInt(value, 'step_up_after', where, errors, min: 1, max: 20);
    final down = readInt(
      value,
      'step_down_after',
      where,
      errors,
      min: 1,
      max: 20,
    );
    final noteMs = readInt(value, 'note_ms', where, errors, min: 50, max: 5000);
    final gapMs = readInt(value, 'gap_ms', where, errors, max: 5000);
    final sixteenthMs = readInt(
      value,
      'sixteenth_ms',
      where,
      errors,
      min: 40,
      max: 1000,
    );
    final tunes = <MemoryTune>[];
    final ids = <String>{};
    final melodies = <String>{};
    final list = value['tunes'];
    if (list is! YamlList || list.isEmpty) {
      errors.add('$where: "tunes" must be a list of tunes');
    } else {
      for (var i = 0; i < list.length; i++) {
        final tuneWhere = '$where, tune ${i + 1}';
        final entry = list[i];
        if (entry is! YamlMap) {
          errors.add('$tuneWhere: a tune must be a map');
          continue;
        }
        final tuneBefore = errors.length;
        final id = readId(entry, tuneWhere, errors);
        final name = readText(entry, 'name', tuneWhere, errors);
        final source = readText(entry, 'source', tuneWhere, errors);
        final pd = readText(entry, 'public_domain', tuneWhere, errors);
        final title = readText(entry, 'title', tuneWhere, errors);
        final composer = readText(entry, 'composer', tuneWhere, errors);
        final composerName = entry['composer_name'];
        if (composerName != null &&
            (composerName is! String || composerName.trim().isEmpty)) {
          errors.add('$tuneWhere: "composer_name" must be a text');
        }
        final year = readInt(entry, 'year', tuneWhere, errors, max: 2100);
        final step = entry['step'] == null
            ? 0
            : readInt(entry, 'step', tuneWhere, errors, max: 50);
        final tuneNotes = notes(entry, 'notes', tuneWhere);
        List<int>? rhythm;
        final r = entry['rhythm'];
        if (r != null) {
          if (r is! YamlList ||
              r.any((v) => v is! int || v < 1 || v > 32) ||
              (tuneNotes != null && r.length != tuneNotes.length)) {
            errors.add(
              '$tuneWhere: "rhythm" must give 1 to 32 sixteenths for each note',
            );
          } else {
            rhythm = List.unmodifiable([for (final v in r) v as int]);
          }
        }
        if (id != null && !ids.add(id)) {
          errors.add('$tuneWhere: the ID "$id" is not unique');
        }
        if (tuneNotes != null && fields != null) {
          if (tuneNotes.any((n) => !fields.contains(n))) {
            errors.add('$tuneWhere: each note must be one of "fields"');
          }
          if (!melodies.add('$tuneNotes')) {
            errors.add('$tuneWhere: the notes are the same as another tune');
          }
          if (lengthList != null && step != null) {
            if (step >= lengthList.length) {
              errors.add('$tuneWhere: "step" must be an index into "lengths"');
            } else if (tuneNotes.length < lengthList[step]) {
              errors.add(
                '$tuneWhere: the tune must have ${lengthList[step]} notes or '
                'more (the length of its first step)',
              );
            }
          }
        }
        if (errors.length != tuneBefore) continue;
        tunes.add(
          MemoryTune(
            id: id!,
            name: name!,
            title: title!,
            composer: composer!,
            composerName: composerName == null
                ? null
                : (composerName as String).trim(),
            year: year!,
            notes: List.unmodifiable(tuneNotes!),
            rhythm: rhythm,
            step: step!,
            source: source!,
            publicDomain: pd!,
          ),
        );
      }
    }
    if (errors.length != before) return null;
    final config = MemoryConfig(
      fields: List.unmodifiable(fields!),
      lengths: List.unmodifiable(lengthList!),
      stepUpAfter: up!,
      stepDownAfter: down!,
      noteMs: noteMs!,
      gapMs: gapMs!,
      sixteenthMs: sixteenthMs!,
      tunes: List.unmodifiable(tunes),
    );
    // Each step needs two tunes or more, so that the game never asks for
    // the same tune two times in a row.
    for (var i = 0; i < lengthList.length; i++) {
      if (config.tunesFor(i).length < 2) {
        errors.add(
          '$where: step ${i + 1} of "lengths" needs 2 tunes or more that fit '
          'it',
        );
      }
    }
    return errors.length != before ? null : config;
  }
}
