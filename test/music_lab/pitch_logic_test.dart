import 'dart:math';

import 'package:anastasia/games/music_lab/logic/higher_lower.dart';
import 'package:anastasia/games/music_lab/logic/instrument_library.dart';
import 'package:anastasia/games/music_lab/logic/music_data_errors.dart';
import 'package:anastasia/games/music_lab/logic/pitch_config.dart';
import 'package:anastasia/games/music_lab/logic/pitch_record.dart';
import 'package:anastasia/games/music_lab/logic/pitch_tasks.dart';
import 'package:anastasia/games/music_lab/logic/staircase.dart';
import 'package:anastasia/games/music_lab/logic/transpose.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/music_files.dart';

Instrument instrument(int low, int high) => Instrument(
  id: 'test',
  name: 'test',
  familyId: 'f',
  program: 1,
  low: low,
  high: high,
);

void main() {
  final data = loadMusicLabFiles();
  final config = data.pitch;

  group('PitchConfig.parse', () {
    test('reads the data of the repository', () {
      expect(config.staircase.steps, [60, 62, 64, 65, 67, 69, 71, 72]);
      expect(config.staircase.giantLeap, 12);
      expect(config.higherLower.intervals, [12, 7, 4, 2]);
      expect(config.higherLower.stepUpAfter, 3);
      expect(config.higherLower.stepDownAfter, 2);
      expect(config.mastery.window, 10);
      expect(config.mastery.correct, 8);
      expect(config.mastery.maxInterval, 4);
      expect(config.mastery.l2Passed, 1);
    });

    test('gives all the errors in one exception', () {
      try {
        PitchConfig.parse('''
staircase:
  steps: [60, 59]
  giant_leap: 0
  velocity: 96
  note_ms: 600
higher_lower:
  intervals: [2, 4]
  step_up_after: 3
  step_down_after: 2
  velocity: 200
  note_ms: 700
  gap_ms: 300
  base_low: 72
  base_high: 55
mastery:
  window: 5
  correct: 8
  max_interval: 4
  l2_passed: 1
''');
        fail('the data is valid');
      } on MusicDataException catch (e) {
        expect(e.errors, contains(contains('"steps" must go up')));
        expect(e.errors, contains(contains('"giant_leap"')));
        expect(e.errors, contains(contains('from large to small')));
        expect(e.errors, contains(contains('"velocity"')));
        expect(e.errors, contains(contains('"base_high"')));
        expect(e.errors, contains(contains('"correct" must not be more')));
      }
    });

    test('a missing section is an error', () {
      expect(
        () => PitchConfig.parse('staircase: {}'),
        throwsA(isA<MusicDataException>()),
      );
    });
  });

  group('octaveShiftInto', () {
    test('gives the octave shift nearest to 0', () {
      expect(octaveShiftInto([60, 72], 33, 96), 0);
      expect(octaveShiftInto([60, 72], 79, 108), 24);
      expect(octaveShiftInto([60, 72], 29, 58), -24);
      expect(octaveShiftInto([60, 72], 61, 80), isNull);
      expect(octaveShiftInto([], 0, 10), 0);
    });
  });

  group('Staircase', () {
    test('moves the steps into the range of each instrument', () {
      for (final i in data.instruments.instruments) {
        final stairs = Staircase.forInstrument(config.staircase, i);
        for (var step = 0; step < stairs.stepCount; step++) {
          expect(
            stairs.noteOf(step),
            inInclusiveRange(i.low, i.high),
            reason: '${i.id}, step $step',
          );
        }
        // The steps stay one C major scale.
        expect(stairs.noteOf(7) - stairs.noteOf(0), 12);
        expect(stairs.shift % 12, 0, reason: i.id);
      }
    });

    test('the glockenspiel plays two octaves higher, the tuba lower', () {
      final library = data.instruments;
      final glock = Staircase.forInstrument(
        config.staircase,
        library.instrument('glockenspiel')!,
      );
      expect(glock.noteOf(0), 84);
      final tuba = Staircase.forInstrument(
        config.staircase,
        library.instrument('tuba')!,
      );
      expect(tuba.noteOf(0), 36);
    });

    test('steps and leaps stay in the range', () {
      final stairs = Staircase.forInstrument(
        config.staircase,
        instrument(48, 84),
      );
      expect(stairs.note, 60);
      expect(stairs.canStepDown, isFalse);
      expect(stairs.stepDown(), isNull);
      expect(stairs.stepUp(), 62);
      expect(stairs.goTo(7), 72);
      expect(stairs.stepUp(), isNull);
      expect(stairs.leapUp(), 84);
      expect(stairs.position, 7);
      expect(stairs.canLeapUp, isFalse);
      expect(stairs.leapUp(), isNull);
      expect(stairs.leapDown(), 72);
      expect(stairs.leapDown(), 60);
      expect(stairs.canLeapDown, isFalse);
      expect(stairs.leapDown(), isNull);
    });
  });

  group('HigherLowerTask', () {
    HigherLowerTask task({Instrument? on, int seed = 1}) => HigherLowerTask(
      config: config.higherLower,
      instrument: on ?? instrument(33, 96),
      random: Random(seed),
    );

    test('each question has the interval of the level, in the range', () {
      for (final i in data.instruments.instruments) {
        final t = task(on: i);
        for (var level = 0; level < 4; level++) {
          t.level = level;
          for (var n = 0; n < 30; n++) {
            final q = t.next();
            expect(q.interval, config.higherLower.intervals[level]);
            expect(q.first, inInclusiveRange(i.low, i.high), reason: i.id);
            expect(q.second, inInclusiveRange(i.low, i.high), reason: i.id);
          }
        }
      }
    });

    test('both directions come', () {
      final t = task();
      final answers = {for (var n = 0; n < 40; n++) t.next().answer};
      expect(answers, PitchDirection.values.toSet());
    });

    test('3 correct in a row step up, 2 misses in a row step down', () {
      final t = task();
      void answer(bool correct) {
        final q = t.next();
        final a = correct
            ? q.answer
            : PitchDirection.values.firstWhere((d) => d != q.answer);
        final outcome = t.answer(q, a);
        expect(outcome.correct, correct);
      }

      answer(true);
      answer(true);
      expect(t.level, 0);
      final q = t.next();
      final up = t.answer(q, q.answer);
      expect(up.steppedUp, isTrue);
      expect(t.level, 1);
      expect(t.interval, 7);
      // One miss resets the run of correct answers.
      answer(true);
      answer(true);
      answer(false);
      answer(true);
      expect(t.level, 1);
      answer(false);
      final q2 = t.next();
      final down = t.answer(
        q2,
        q2.answer == PitchDirection.higher
            ? PitchDirection.lower
            : PitchDirection.higher,
      );
      expect(down.steppedDown, isTrue);
      expect(down.replayDemo, isTrue);
      expect(t.level, 0);
      // The level stays at the ends.
      answer(false);
      answer(false);
      expect(t.level, 0);
    });

    test('the level does not go past the hardest interval', () {
      final t = task()..level = 3;
      for (var n = 0; n < 6; n++) {
        final q = t.next();
        expect(t.answer(q, q.answer).steppedUp, isFalse);
      }
      expect(t.level, 3);
      expect(t.interval, 2);
    });
  });

  group('PitchRecord', () {
    test('mastery needs 8 of the last 10 small intervals and an L2 task', () {
      final rule = config.mastery;
      final record = PitchRecord();
      for (var n = 0; n < 10; n++) {
        record.recordAnswer(12, true); // Large intervals do not count.
      }
      expect(record.meetsMastery(rule), isFalse);
      for (var n = 0; n < 10; n++) {
        record.recordAnswer(n.isEven ? 4 : 2, n != 3 && n != 7);
      }
      expect(record.meetsMastery(rule), isFalse, reason: 'no L2 task');
      record.l2Passed = 1;
      expect(record.meetsMastery(rule), isTrue);
      record.recordAnswer(2, false);
      expect(record.meetsMastery(rule), isFalse, reason: '7 of 10');
      for (var n = 0; n < 3; n++) {
        record.recordAnswer(2, true);
      }
      expect(record.updateMastery(rule), isTrue);
      expect(record.mastered, isTrue);
      // Mastery stays.
      record.recordAnswer(2, false);
      expect(record.updateMastery(rule), isFalse);
      expect(record.mastered, isTrue);
    });

    test('goes back and forth as JSON and keeps the last 50 answers', () {
      final record = PitchRecord(level: 2, l2Passed: 1);
      for (var n = 0; n < 60; n++) {
        record.recordAnswer(4, n.isEven);
      }
      final back = PitchRecord.fromJson(record.toJson());
      expect(back.level, 2);
      expect(back.l2Passed, 1);
      expect(back.recent, hasLength(PitchRecord.maxRecent));
      expect(back.recent.last.correct, isFalse);
      expect(PitchRecord.fromJson(null).level, 0);
      expect(PitchRecord.fromJson({'hl_level': -3}).level, 0);
    });
  });

  group('PitchConfig new sections', () {
    test('reads "hear_it" and "tasks"', () {
      expect(config.hearIt.velocity, 90);
      expect(config.hearIt.elevator, hasLength(8));
      expect(config.tasks.contourSteps, [5, 3, 2]);
      expect(config.tasks.findChoices, [3, 5, 8]);
      expect(config.tasks.sortGaps, [7, 4, 2]);
      expect(config.tasks.tuneNotes, 4);
    });
  });

  group('pitch tasks', () {
    final piano = instrument(21, 108);

    test('contourNotes makes the shape with the step', () {
      final random = Random(5);
      for (final contour in Contour.values) {
        for (final step in [5, 3, 2]) {
          final notes = contourNotes(contour, step, piano, random);
          expect(contourOf(notes), contour);
          if (contour != Contour.same) {
            expect((notes[1] - notes[0]).abs(), step);
          }
        }
      }
    });

    test('contourNotes stays in a small range', () {
      final small = instrument(60, 66);
      final random = Random(1);
      for (final contour in Contour.values) {
        final notes = contourNotes(contour, 3, small, random);
        expect(contourOf(notes), contour);
        expect(notes.every((n) => n >= 60 && n <= 66), isTrue);
      }
    });

    test('contourOf finds a mixed shape', () {
      expect(contourOf([60, 64, 62]), isNull);
      expect(contourOf([60]), isNull);
    });

    test('findChoices spreads the steps and keeps the ends', () {
      expect(findChoices(3, 8), [0, 4, 7]);
      expect(findChoices(5, 8), [0, 2, 4, 5, 7]);
      expect(findChoices(8, 8), [0, 1, 2, 3, 4, 5, 6, 7]);
      expect(findChoices(20, 8), hasLength(8));
    });

    test('sortNotes keeps the gap and the range', () {
      final random = Random(9);
      for (final gap in [7, 4, 2]) {
        for (var i = 0; i < 30; i++) {
          final notes = sortNotes(gap, piano, random)!;
          final sorted = [...notes]..sort();
          expect(sorted[1] - sorted[0], greaterThanOrEqualTo(gap));
          expect(sorted[2] - sorted[1], greaterThanOrEqualTo(gap));
          expect(sorted.first, greaterThanOrEqualTo(48));
          expect(sorted.last, lessThanOrEqualTo(84));
        }
      }
      expect(sortNotes(7, instrument(60, 70), random), isNull);
    });

    test('isSortedLowToHigh checks the order of the child', () {
      expect(isSortedLowToHigh([67, 60, 64], [1, 2, 0]), isTrue);
      expect(isSortedLowToHigh([67, 60, 64], [0, 1, 2]), isFalse);
      expect(isSortedLowToHigh([67, 60, 64], [1, 2]), isFalse);
    });

    test('firstNotRising finds the first note that does not go up', () {
      expect(firstNotRising([0, 2, 4, 7]), isNull);
      expect(firstNotRising([0, 2, 2, 7]), 2);
      expect(firstNotRising([3, 1, 4, 7]), 1);
    });

    test('songInRange puts the bear low and the bird high', () {
      const song = [60, 64, 67, 64, 60];
      final bear = songInRange(song, piano, high: false);
      final bird = songInRange(song, piano, high: true);
      expect(bear.first, lessThan(bird.first));
      expect(bear.every((n) => n >= 21), isTrue);
      expect(bird.every((n) => n <= 108), isTrue);
      expect(bird.first - bear.first, greaterThanOrEqualTo(48));
      expect(songInRange(song, instrument(62, 65), high: true), [
        62,
        64,
        65,
        64,
        62,
      ]);
    });
  });

  group('PitchRecord task levels', () {
    test('go to JSON and back', () {
      final record = PitchRecord.fromJson(null)..taskLevels['contour'] = 2;
      final back = PitchRecord.fromJson(record.toJson());
      expect(back.taskLevels, {'contour': 2});
      expect(PitchRecord.fromJson({'task_levels': 'x'}).taskLevels, isEmpty);
    });
  });
}
