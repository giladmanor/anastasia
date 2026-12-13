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
  });

  /// The notes of the steps, the lowest first.
  final List<int> steps;

  /// The semitones of the "giant leap".
  final int giantLeap;
  final int velocity;
  final int noteMs;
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
  });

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
  });

  final int velocity;
  final int noteMs;

  /// The notes of the elevator ride up. The ride down plays them again,
  /// from the top.
  final List<int> elevator;

  /// The short song of the bear (in the lowest octave of the instrument)
  /// and of the bird (in the highest octave).
  final List<int> song;
}

/// The settings of the other "Show it" tasks.
class PitchTasksConfig {
  const PitchTasksConfig({
    this.stepUpAfter = 3,
    this.stepDownAfter = 2,
    this.contourSteps = const [5, 3, 2],
    this.noteMs = 600,
    this.gapMs = 150,
    this.findChoices = const [3, 5, 8],
    this.sortGaps = const [7, 4, 2],
    this.tuneNotes = 4,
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

  /// "Find my note": the number of steps that the child can select, from
  /// the easiest to the hardest.
  final List<int> findChoices;

  /// "Sort the animals": the smallest interval between two animals, from
  /// the easiest to the hardest.
  final List<int> sortGaps;

  /// "Make a going-up tune": the number of notes.
  final int tuneNotes;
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
      if (errors.length == before) {
        staircase = StaircaseConfig(
          steps: List.unmodifiable(steps!),
          giantLeap: leap!,
          velocity: velocity!,
          noteMs: noteMs!,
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
      if (errors.length == before) {
        hearIt = PitchHearItConfig(
          velocity: velocity!,
          noteMs: noteMs!,
          elevator: List.unmodifiable(elevator!),
          song: List.unmodifiable(song!),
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
      final choices = ladder(t, 'find_choices', where, 8);
      if (choices != null && choices.any((c) => c < 2)) {
        errors.add('$where: "find_choices" must be 2 or more');
      }
      final gaps = ladder(t, 'sort_gaps', where, 12);
      final tune = readInt(t, 'tune_notes', where, errors, min: 2, max: 8);
      if (errors.length == before) {
        tasks = PitchTasksConfig(
          stepUpAfter: up!,
          stepDownAfter: down!,
          contourSteps: contour!,
          noteMs: noteMs!,
          gapMs: gapMs!,
          findChoices: choices!,
          sortGaps: gaps!,
          tuneNotes: tune!,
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
}
