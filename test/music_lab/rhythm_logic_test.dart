import 'dart:math';

import 'package:anastasia/core/midi/latency_store.dart';
import 'package:anastasia/core/midi/music_clock.dart';
import 'package:anastasia/games/music_lab/logic/adaptive_ladder.dart';
import 'package:anastasia/games/music_lab/logic/music_data_errors.dart';
import 'package:anastasia/games/music_lab/logic/rhythm.dart';
import 'package:anastasia/games/music_lab/logic/rhythm_config.dart';
import 'package:anastasia/games/music_lab/logic/rhythm_record.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/music_files.dart';

Duration ms(int value) => Duration(milliseconds: value);

void main() {
  final config = loadMusicLabFiles().rhythm;

  group('RhythmConfig.parse', () {
    test('reads the data of the repository', () {
      expect(config.gridSteps, 8);
      expect(config.gridMinBpm, 70);
      expect(config.gridMaxBpm, 160);
      expect(config.tapBeats, 8);
      expect(config.tapWindowsMs.first, 150);
      expect(config.tapWindowsMs.last, 80);
      expect(config.echoLevels, hasLength(3));
      expect(config.masteryTapRatio, 0.8);
      expect(config.masteryEchoWindow, 5);
      expect(config.masteryEchoCorrect, 4);
    });

    test('each echo pattern is 4 beats long and has a note', () {
      for (final level in config.echoLevels) {
        for (final pattern in level) {
          expect(patternEighths(pattern), 8);
          expect(noteCount(pattern), greaterThan(0));
        }
      }
    });

    test('the first echo level has no eighth notes and no rests', () {
      for (final pattern in config.echoLevels.first) {
        expect(pattern.every((v) => v >= 2), isTrue);
      }
    });

    test('gives all the errors in one exception', () {
      expect(
        () => RhythmConfig.parse('adaptive: {}\n', name: 'bad.yaml'),
        throwsA(
          isA<MusicDataException>().having(
            (e) => e.errors.length,
            'errors',
            greaterThan(3),
          ),
        ),
      );
    });
  });

  group('patterns', () {
    test('eighths and beats come from the tempo', () {
      expect(beatAt(120), ms(500));
      expect(eighthAt(120), ms(250));
    });

    test('patternNotes skips the rests', () {
      final notes = patternNotes([2, 1, 1, -2, 2], 120);
      expect(
        [for (final n in notes) n.start],
        [ms(0), ms(500), ms(750), ms(1500)],
      );
      expect([for (final n in notes) n.eighths], [2, 1, 1, 2]);
      expect(patternEighths([2, 1, 1, -2, 2]), 8);
      expect(noteCount([2, 1, 1, -2, 2]), 4);
    });

    test('mutatePattern keeps the length and changes the pattern', () {
      final random = Random(3);
      for (var i = 0; i < 50; i++) {
        final changed = mutatePattern([2, 2, 1, 1, 2], 1, random);
        expect(patternEighths(changed), 8);
        expect(samePattern(changed, [2, 2, 1, 1, 2]), isFalse);
      }
    });

    test('blocksQuestion has 3 different choices and one answer', () {
      final random = Random(1);
      for (var i = 0; i < 50; i++) {
        final q = blocksQuestion(config.blocksPatterns, 1, random);
        expect(q.choices, hasLength(3));
        for (var a = 0; a < 3; a++) {
          for (var b = a + 1; b < 3; b++) {
            expect(samePattern(q.choices[a], q.choices[b]), isFalse);
          }
        }
        expect(
          config.blocksPatterns.any((p) => samePattern(p, q.pattern)),
          isTrue,
        );
      }
    });

    test('tempoQuestion goes faster or slower by the ratio', () {
      final random = Random(2);
      final answers = <TempoChange>{};
      for (var i = 0; i < 30; i++) {
        final q = tempoQuestion(100, 1.5, random);
        expect(q.firstBpm, 100);
        expect(
          q.secondBpm,
          q.answer == TempoChange.faster ? 150 : closeTo(66.67, 0.01),
        );
        answers.add(q.answer);
      }
      expect(answers, hasLength(2));
    });

    test('checkDragon needs a full bar, a long note, and a short note', () {
      DragonCheck check(List<int> p) =>
          checkDragon(p, barEighths: 8, long: 2, short: 1);
      expect(check([2, 2, 1]), DragonCheck.notFull);
      expect(check([2, 2, 2, 2]), DragonCheck.needShort);
      expect(check([1, 1, 1, 1, 1, 1, 1, 1]), DragonCheck.needLong);
      expect(check([2, 1, 1, 2, 2]), DragonCheck.ok);
    });

    test('BeatGrid toggles cells and gives the rows of a step', () {
      final grid = BeatGrid(rows: 3, steps: 8)
        ..toggle(0, 0)
        ..toggle(2, 0)
        ..toggle(1, 4);
      expect(grid.rowsAt(0), [0, 2]);
      expect(grid.rowsAt(4), [1]);
      grid.toggle(0, 0);
      expect(grid.rowsAt(0), [2]);
      grid.clear();
      expect(grid.rowsAt(4), isEmpty);
    });

    test('tempoAt maps the dial from the turtle to the rabbit', () {
      expect(tempoAt(0, 70, 160), 70);
      expect(tempoAt(1, 70, 160), 160);
      expect(tempoAt(0.5, 70, 160), 115);
      expect(tempoAt(2, 70, 160), 160);
    });
  });

  group('scoreBeatTaps', () {
    final beats = [for (var i = 0; i < 8; i++) ms(1000 + 500 * i)];

    test('taps on the beats are hits', () {
      final score = scoreBeatTaps(beats, beats, latencyMs: 0, windowMs: 80);
      expect(score.hitCount, 8);
      expect(score.ratio, 1);
    });

    test('a tap outside the window is a miss', () {
      final taps = [
        for (var i = 0; i < 8; i++) beats[i] + ms(i.isEven ? 60 : 120),
      ];
      final score = scoreBeatTaps(beats, taps, latencyMs: 0, windowMs: 100);
      expect(score.hits, [true, false, true, false, true, false, true, false]);
      expect(score.offsets.first, 60);
      expect(score.ratio, 0.5);
    });

    test('the latency comes off each tap', () {
      final taps = [for (final b in beats) b + ms(140)];
      expect(
        scoreBeatTaps(beats, taps, latencyMs: 0, windowMs: 80).hitCount,
        0,
      );
      final score = scoreBeatTaps(beats, taps, latencyMs: 130, windowMs: 80);
      expect(score.hitCount, 8);
      expect(score.offsets.first, 10);
    });

    test('one tap does not count for two beats', () {
      final taps = [beats[0] + ms(250)];
      final score = scoreBeatTaps(beats, taps, latencyMs: 0, windowMs: 300);
      expect(score.hitCount, 1);
    });

    test('no taps give no hits', () {
      final score = scoreBeatTaps(beats, [], latencyMs: 0, windowMs: 150);
      expect(score.ratio, 0);
    });
  });

  group('scoreEcho', () {
    const pattern = [2, 1, 1, -2, 2];

    test('an echo that starts late is correct', () {
      final taps = [
        for (final n in patternNotes(pattern, 120)) ms(3000) + n.start,
      ];
      final score = scoreEcho(pattern, 120, taps, windowMs: 120);
      expect(score.correct, isTrue);
    });

    test('a small error inside the window is correct', () {
      final taps = [ms(0), ms(540), ms(700), ms(1560)];
      expect(scoreEcho(pattern, 120, taps, windowMs: 120).correct, isTrue);
    });

    test('a missing tap or an extra tap is not correct', () {
      expect(
        scoreEcho(pattern, 120, [
          ms(0),
          ms(500),
          ms(1500),
        ], windowMs: 120).correct,
        isFalse,
      );
      expect(
        scoreEcho(pattern, 120, [
          ms(0),
          ms(500),
          ms(750),
          ms(1000),
          ms(1500),
        ], windowMs: 120).correct,
        isFalse,
      );
    });

    test('quarters for eighths are not correct', () {
      final taps = [ms(0), ms(500), ms(1000), ms(1500)];
      final score = scoreEcho(pattern, 120, taps, windowMs: 120);
      expect(score.correct, isFalse);
      expect(score.matched, [true, true, false, true]);
    });

    test('no taps are not correct', () {
      final score = scoreEcho(pattern, 120, [], windowMs: 120);
      expect(score.correct, isFalse);
      expect(score.noteCount, 4);
    });
  });

  group('calibrationOffset', () {
    final clicks = [for (var i = 0; i < 8; i++) ms(600 * i)];

    test('gives the median delay of the taps', () {
      final delays = [90, 110, 100, 95, 105, 400, 100, 98];
      final taps = [for (var i = 0; i < 8; i++) clicks[i] + ms(delays[i])];
      // The 400 ms tap is 200 ms before the next click, so it counts as
      // -200. The median of the 8 offsets is (98 + 100) / 2.
      final offset = calibrationOffset(
        clicks,
        taps,
        maxOffsetMs: 300,
        minTaps: 5,
      );
      expect(offset, 99);
    });

    test('ignores taps that are far from each click', () {
      final taps = [for (final c in clicks.take(6)) c + ms(80)];
      expect(
        calibrationOffset(clicks, taps, maxOffsetMs: 50, minTaps: 5),
        isNull,
      );
      expect(calibrationOffset(clicks, taps, maxOffsetMs: 300, minTaps: 5), 80);
    });

    test('needs enough taps', () {
      final taps = [for (final c in clicks.take(4)) c + ms(80)];
      expect(
        calibrationOffset(clicks, taps, maxOffsetMs: 300, minTaps: 5),
        isNull,
      );
    });

    test('an early tapper gives 0, not a negative latency', () {
      final taps = [for (final c in clicks) c - ms(40)];
      expect(calibrationOffset(clicks, taps, maxOffsetMs: 300, minTaps: 5), 0);
    });
  });

  group('RhythmRecord', () {
    test('mastery needs a tap run and 4 of the last 5 echoes', () {
      final record = RhythmRecord.fromJson(null);
      for (final c in [true, true, false, true, true]) {
        record.recordEcho(c);
      }
      expect(record.updateMastery(config), isFalse);
      record.recordTapRun(0.75);
      expect(record.updateMastery(config), isFalse);
      record.recordTapRun(0.875);
      expect(record.updateMastery(config), isTrue);
      expect(record.mastered, isTrue);
      expect(record.updateMastery(config), isFalse);
    });

    test('two misses in the last 5 echoes are not mastery', () {
      final record = RhythmRecord.fromJson(null)..recordTapRun(1);
      for (final c in [true, true, true, false, true, false]) {
        record.recordEcho(c);
      }
      expect(record.meetsMastery(config), isFalse);
    });

    test('goes to JSON and back', () {
      final record = RhythmRecord.fromJson(null)
        ..recordTapRun(0.625)
        ..recordEcho(true)
        ..recordEcho(false)
        ..taskLevels['echo'] = 2;
      final json = record.toJson();
      expect(json['echo_recent'], [1, 0]);
      final back = RhythmRecord.fromJson(json);
      expect(back.bestTapRatio, 0.625);
      expect(back.echoRecent, [true, false]);
      expect(back.taskLevels, {'echo': 2});
      expect(back.mastered, isFalse);
    });

    test('a bad record starts empty', () {
      final record = RhythmRecord.fromJson({
        'echo_recent': 'x',
        'best_tap_ratio': 'y',
      });
      expect(record.echoRecent, isEmpty);
      expect(record.bestTapRatio, 0);
    });
  });

  group('AdaptiveLadder', () {
    test('steps up after correct answers and down after misses', () {
      final ladder = AdaptiveLadder(steps: 3, stepUpAfter: 2, stepDownAfter: 2);
      expect(ladder.record(true).steppedUp, isFalse);
      expect(ladder.record(true).steppedUp, isTrue);
      expect(ladder.level, 1);
      ladder.record(false);
      expect(ladder.record(false).steppedDown, isTrue);
      expect(ladder.level, 0);
      expect(ladder.record(false).steppedDown, isFalse);
      expect(ladder.record(false).steppedDown, isFalse);
      expect(ladder.level, 0);
    });

    test('a miss resets the run of correct answers', () {
      final ladder = AdaptiveLadder(steps: 3, stepUpAfter: 2, stepDownAfter: 2)
        ..record(true)
        ..record(false)
        ..record(true);
      expect(ladder.level, 0);
    });

    test('stays inside the steps', () {
      final ladder = AdaptiveLadder(
        steps: 2,
        stepUpAfter: 1,
        stepDownAfter: 1,
        level: 9,
      );
      expect(ladder.level, 1);
      expect(ladder.record(true).steppedUp, isFalse);
    });
  });

  group('BeatScheduler', () {
    test('the events do not drift when the timers are late', () {
      fakeAsync((async) {
        // The clock runs 7 ms ahead of each timer: a slow device.
        var extra = Duration.zero;
        final clock = FunctionMusicClock(() => async.elapsed + extra);
        final scheduler = BeatScheduler(clock);
        final fired = <Duration>[];
        var done = false;
        final times = [for (var i = 0; i < 32; i++) ms(250 * i)];
        final origin = scheduler.start(
          times,
          (_) {
            fired.add(clock.now);
            extra += ms(7);
          },
          onDone: () => done = true,
          lead: ms(100),
        );
        async.elapse(const Duration(seconds: 10));
        expect(done, isTrue);
        expect(fired, hasLength(32));
        // Each event is at its planned time or a little after it. The
        // error does not grow over the events.
        for (var i = 0; i < 32; i++) {
          final error = fired[i] - (origin + times[i]);
          expect(error.isNegative, isFalse);
          expect(error, lessThan(ms(10)));
        }
      });
    });

    test('cancel stops the events', () {
      fakeAsync((async) {
        final scheduler = BeatScheduler(
          FunctionMusicClock(() => async.elapsed),
        );
        var count = 0;
        var done = false;
        scheduler.start(
          [ms(0), ms(100), ms(200)],
          (_) => count++,
          onDone: () => done = true,
          lead: Duration.zero,
        );
        async.elapse(ms(150));
        scheduler.cancel();
        async.elapse(ms(500));
        expect(count, 2);
        expect(done, isFalse);
        expect(scheduler.running, isFalse);
      });
    });

    test('a new start replaces the last start', () {
      fakeAsync((async) {
        final scheduler = BeatScheduler(
          FunctionMusicClock(() => async.elapsed),
        );
        final first = <int>[];
        final second = <int>[];
        scheduler.start([ms(0), ms(100), ms(200)], first.add);
        async.elapse(ms(160));
        scheduler.start([ms(0), ms(100)], second.add);
        async.elapse(ms(1000));
        expect(first, [0]);
        expect(second, [0, 1]);
      });
    });
  });

  group('LatencyStore', () {
    test('the shared preferences keep the latency of the device', () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      const store = SharedPreferencesLatencyStore();
      expect(await store.load(), isNull);
      await store.save(85);
      expect(await store.load(), 85);
    });

    test('the memory store keeps the latency', () async {
      final store = MemoryLatencyStore();
      expect(await store.load(), isNull);
      await store.save(40);
      expect(await store.load(), 40);
    });
  });
}
