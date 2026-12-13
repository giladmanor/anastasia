import 'package:anastasia/core/midi/midi_service.dart';
import 'package:anastasia/core/progress/profile_progress.dart';
import 'package:anastasia/games/music_lab/logic/pitch_tasks.dart';
import 'package:anastasia/games/music_lab/rhythm/calibration_screen.dart';
import 'package:anastasia/games/music_lab/rhythm/rhythm_module_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/music_test_app.dart';

/// The notes of the staircase of the grand piano (no octave shift).
const List<int> stairs = [60, 62, 64, 65, 67, 69, 71, 72];

final rhythm = musicData.rhythm;

/// The number of drum notes with [key] on channel 10.
int drumCount(MusicTestApp app, int key) =>
    app.midi.events.where((e) => e.startsWith('on 10 $key ')).length;

/// A progress with the grand piano.
ProfileProgress piano() => progressWith(instrument: 'grand_piano');

void main() {
  group('Pitch: Hear it', () {
    testWidgets('the elevator rises and falls on channel 4', (tester) async {
      final app = MusicTestApp(piano());
      await app.pump(tester);
      await app.openPitch(tester);
      await tester.tap(find.byKey(const Key('pitchHearIt')));
      await tester.pumpAndSettle();
      expect(app.midi.events, contains('program ${MidiChannels.demo} 0'));
      await tester.tap(find.byKey(const Key('hearElevator')));
      await tester.pump();
      expect(app.tts.spoken.last, contains('המעלית עולה'));
      await tester.pump(const Duration(seconds: 10));
      final notes = app.midi.notesOn(MidiChannels.demo);
      expect(notes, [
        60, 62, 64, 65, 67, 69, 71, 72, //
        71, 69, 67, 65, 64, 62, 60,
      ]);
      // One velocity for each note.
      expect(
        app.midi.events
            .where((e) => e.startsWith('on 4 '))
            .every((e) => e.endsWith(' 90')),
        isTrue,
      );
    });

    testWidgets('the bear sings low and the bird sings high', (tester) async {
      final app = MusicTestApp(piano());
      await app.pump(tester);
      await app.openPitch(tester);
      await tester.tap(find.byKey(const Key('pitchHearIt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('hearAnimals')));
      await tester.pump(const Duration(seconds: 10));
      final notes = app.midi.notesOn(MidiChannels.demo);
      expect(notes, hasLength(10));
      expect(
        notes.sublist(0, 5).reduce((a, b) => a > b ? a : b),
        lessThan(notes.sublist(5).reduce((a, b) => a < b ? a : b)),
      );
    });
  });

  group('Pitch: Show it', () {
    testWidgets('the task menu has five tasks', (tester) async {
      final app = MusicTestApp(piano());
      await app.pump(tester);
      await app.openPitch(tester);
      await tester.tap(find.byKey(const Key('pitchShowIt')));
      await tester.pumpAndSettle();
      for (final id in [
        'higher_lower',
        'contour',
        'find_note',
        'sort_animals',
        'going_up',
      ]) {
        expect(find.byKey(Key('task_$id')), findsOneWidget);
      }
      expect(app.tts.spoken.last, 'בחרי משימה.');
    });

    testWidgets('Higher or lower logs the attempts and gives stars', (
      tester,
    ) async {
      final app = MusicTestApp(piano());
      await app.pump(tester);
      await app.openPitch(tester);
      await app.openTask(tester, 'higher_lower');
      await pumpUntil(tester, () => app.midi.notesOn().length == 2);
      await tester.pump(const Duration(seconds: 1));
      final notes = app.midi.notesOn();
      await tester.tap(
        find.byKey(Key(notes[1] > notes[0] ? 'answerHigher' : 'answerLower')),
      );
      await tester.pump();
      final attempt = app.attempts.single;
      expect(attempt['module'], 'pitch');
      expect(attempt['level'], 1);
      expect(attempt['taskType'], 'higher_lower');
      expect(attempt['difficulty'], 0);
      expect(attempt['correct'], true);
      expect(attempt['responseTimeMs'], isA<int>());
      expect(attempt['timestamp'], isA<String>());
      expect(app.stored.stars, 1);
      expect(find.text('1'), findsWidgets);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('Up, down, or same: a wrong answer replays and retries', (
      tester,
    ) async {
      final app = MusicTestApp(piano());
      await app.pump(tester);
      await app.openPitch(tester);
      await app.openTask(tester, 'contour');
      expect(app.tts.spoken, contains(startsWith('הקשיבי לשלושה צלילים')));
      await pumpUntil(tester, () => app.midi.notesOn().length == 3);
      await tester.pump(const Duration(seconds: 1));
      final notes = app.midi.notesOn();
      final answer = contourOf(notes)!;
      final wrong = Contour.values.firstWhere((c) => c != answer);
      await tester.tap(find.byKey(Key('contour_${wrong.name}')));
      await tester.pump();
      expect(app.tts.spoken.last, 'כמעט! הקשיבי שוב, ונסי עוד פעם.');
      await pumpUntil(tester, () => app.midi.notesOn().length == 6);
      await tester.pump(const Duration(seconds: 1));
      // The same notes play again.
      expect(app.midi.notesOn().sublist(3), notes);
      expect(find.byKey(const Key('taskRetry')), findsOneWidget);
      expect(app.attempts.single['correct'], false);
      expect(app.stored.stars, 0);

      // A retry, then the correct answer: no second attempt, no star.
      await tester.tap(find.byKey(const Key('taskRetry')));
      await pumpUntil(tester, () => app.midi.notesOn().length == 9);
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byKey(Key('contour_${answer.name}')));
      await tester.pump();
      expect(app.attempts, hasLength(1));
      expect(app.stored.stars, 0);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('Find my note: the child finds the target note', (
      tester,
    ) async {
      final app = MusicTestApp(piano());
      await app.pump(tester);
      await app.openPitch(tester);
      await app.openTask(tester, 'find_note');
      await pumpUntil(tester, () => app.midi.notesOn().length == 1);
      await tester.pump(const Duration(seconds: 1));
      final target = app.midi.notesOn().single;
      final step = stairs.indexOf(target);
      // The first level has 3 steps: the lowest, the middle, the highest.
      expect([0, 4, 7], contains(step));
      await tester.tap(find.byKey(Key('stairsStep_$step')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('findSubmit')));
      await tester.pump();
      final attempt = app.attempts.single;
      expect(attempt['taskType'], 'find_note');
      expect(attempt['level'], 2);
      expect(attempt['correct'], true);
      expect(app.stored.musicModules['pitch']!['l2_passed'], 1);
      expect(app.stored.stars, 1);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('Find my note: a wrong note says higher or lower', (
      tester,
    ) async {
      final app = MusicTestApp(piano());
      await app.pump(tester);
      await app.openPitch(tester);
      await app.openTask(tester, 'find_note');
      await pumpUntil(tester, () => app.midi.notesOn().length == 1);
      await tester.pump(const Duration(seconds: 1));
      final target = stairs.indexOf(app.midi.notesOn().single);
      final wrong = target == 0 ? 7 : 0;
      await tester.tap(find.byKey(Key('stairsStep_$wrong')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('findSubmit')));
      await tester.pump();
      expect(
        app.tts.spoken.last,
        target > wrong
            ? 'כמעט! הצליל שלי גבוה יותר. הקשיבי.'
            : 'כמעט! הצליל שלי נמוך יותר. הקשיבי.',
      );
      await tester.pump(const Duration(seconds: 2));
      // The chosen note, then the target.
      expect(app.midi.notesOn().sublist(2), [stairs[wrong], stairs[target]]);
      expect(find.byKey(const Key('taskRetry')), findsOneWidget);
      expect(app.stored.musicModules['pitch']!['l2_passed'], 0);
    });

    testWidgets('Find my note can complete the mastery', (tester) async {
      final progress = piano()
        ..musicModules['pitch'] = {
          'hl_recent': [
            for (var i = 0; i < 10; i++) [3, 1],
          ],
          'l2_passed': 0,
        };
      final app = MusicTestApp(progress);
      await app.pump(tester);
      await app.openPitch(tester);
      await app.openTask(tester, 'find_note');
      await pumpUntil(tester, () => app.midi.notesOn().length == 1);
      await tester.pump(const Duration(seconds: 1));
      final step = stairs.indexOf(app.midi.notesOn().single);
      await tester.tap(find.byKey(Key('stairsStep_$step')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('findSubmit')));
      await tester.pump();
      expect(app.stored.musicModules['pitch']!['mastered'], true);
      expect(app.tts.spoken.last, contains('גובה הצליל'));
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('Sort the animals: the child sorts from low to high', (
      tester,
    ) async {
      final app = MusicTestApp(piano());
      await app.pump(tester);
      await app.openPitch(tester);
      await app.openTask(tester, 'sort_animals');
      await tester.pump(const Duration(seconds: 1));
      // Hear each animal: a tap puts it in the row, a second tap takes it
      // out.
      final notes = <int>[];
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byKey(Key('sortAnimal_$i')));
        await tester.pump(const Duration(milliseconds: 700));
        notes.add(app.midi.notesOn().last);
      }
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byKey(Key('sortAnimal_$i')));
        await tester.pump(const Duration(milliseconds: 700));
      }
      final order = [0, 1, 2]..sort((a, b) => notes[a].compareTo(notes[b]));
      for (final i in order) {
        await tester.tap(find.byKey(Key('sortAnimal_$i')));
        await tester.pump(const Duration(milliseconds: 700));
      }
      await tester.tap(find.byKey(const Key('sortDone')));
      await tester.pump();
      expect(app.attempts.single['taskType'], 'sort_animals');
      expect(app.attempts.single['correct'], true);
      expect(app.stored.stars, 1);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('a going-up tune is correct, a tune that falls is not', (
      tester,
    ) async {
      final app = MusicTestApp(piano());
      await app.pump(tester);
      await app.openPitch(tester);
      await app.openTask(tester, 'going_up');
      expect(app.tts.spoken, contains(startsWith('בני מנגינה של 4 צלילים')));
      Future<void> tune(List<int> steps) async {
        for (final s in steps) {
          await tester.tap(find.byKey(Key('stairsStep_$s')));
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.tap(find.byKey(const Key('tuneDone')));
        await tester.pump(const Duration(seconds: 4));
      }

      await tune([0, 2, 1, 5]);
      expect(app.tts.spoken.last, startsWith('כמעט! כאן המנגינה לא עולה'));
      expect(app.attempts.single['correct'], false);
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.byKey(const Key('tuneUndo')));
        await tester.pump();
      }
      await tune([0, 2, 4, 7]);
      // A fixed tune does not count again.
      expect(app.attempts, hasLength(1));
      expect(app.tts.spoken.last, 'איזו מנגינה שעולה! יפה מאוד!');
      // The tune played after "Done!".
      expect(app.midi.notesOn().sublist(app.midi.notesOn().length - 4), [
        60,
        64,
        67,
        72,
      ]);
    });
  });

  group('Rhythm', () {
    testWidgets('the rhythm module opens with three activities', (
      tester,
    ) async {
      final app = MusicTestApp();
      await app.pump(tester);
      await app.openModule(tester, 'rhythm');
      expect(find.byType(RhythmModuleScreen), findsOneWidget);
      expect(find.byKey(const Key('rhythmHearIt')), findsOneWidget);
      expect(find.byKey(const Key('rhythmPlayWithIt')), findsOneWidget);
      expect(find.byKey(const Key('rhythmShowIt')), findsOneWidget);
      expect(app.tts.spoken.last, contains('קצב הוא הדופק'));
    });

    testWidgets('the ball bounces with a click on each beat', (tester) async {
      final app = MusicTestApp();
      await app.pump(tester);
      await app.openModule(tester, 'rhythm');
      await tester.tap(find.byKey(const Key('rhythmHearIt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('hearBall')));
      await tester.pump(const Duration(seconds: 8));
      expect(
        drumCount(app, rhythm.clickKey) + drumCount(app, rhythm.accentKey),
        rhythm.hearBeats,
      );
    });

    testWidgets('the turtle and the rabbit play the same pattern', (
      tester,
    ) async {
      final app = MusicTestApp();
      await app.pump(tester);
      await app.openModule(tester, 'rhythm');
      await tester.tap(find.byKey(const Key('rhythmHearIt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('hearTurtleRabbit')));
      final times = <DateTime>[];
      await pumpUntil(tester, () {
        if (drumCount(app, rhythm.patternKey) > times.length) {
          times.add(tester.binding.clock.now());
        }
        return times.length == 10;
      });
      // The rabbit plays the same notes in a shorter time.
      final turtle = times[4].difference(times[0]);
      final rabbit = times[9].difference(times[5]);
      expect(rabbit, lessThan(turtle));
      final ratio = turtle.inMilliseconds / rabbit.inMilliseconds;
      expect(ratio, closeTo(rhythm.rabbitBpm / rhythm.turtleBpm, 0.1));
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('the Beat Grid loops on the drums and stops', (tester) async {
      final app = MusicTestApp();
      await app.pump(tester);
      await app.openModule(tester, 'rhythm');
      await tester.tap(find.byKey(const Key('rhythmPlayWithIt')));
      await tester.pumpAndSettle();
      // A kick on the first step, a snare on the fifth.
      await tester.tap(find.byKey(const Key('gridCell_2_0')));
      await tester.tap(find.byKey(const Key('gridCell_1_4')));
      await tester.pump();
      final kick = rhythm.gridDrums[2];
      final snare = rhythm.gridDrums[1];
      expect(drumCount(app, kick), 1);
      await tester.tap(find.byKey(const Key('gridPlay')));
      // One bar at 100 BPM is 2.4 s. Three bars play.
      await tester.pump(const Duration(milliseconds: 7300));
      expect(drumCount(app, kick), 1 + 3);
      expect(drumCount(app, snare), 1 + 3);
      await tester.tap(find.byKey(const Key('gridStop')));
      await tester.pump(const Duration(seconds: 5));
      expect(drumCount(app, kick), 4);
    });

    testWidgets('the Beat Grid can play the instrument of the child', (
      tester,
    ) async {
      final app = MusicTestApp(piano());
      await app.pump(tester);
      await app.openModule(tester, 'rhythm');
      await tester.tap(find.byKey(const Key('rhythmPlayWithIt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('gridInstrument')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('gridCell_0_0')));
      await tester.pump(const Duration(seconds: 1));
      expect(app.midi.notesOn(), [rhythm.gridNotes[0]]);
    });

    /// Taps the drum [delay] after each click of [key], until [count] taps.
    Future<void> tapOnClicks(
      WidgetTester tester,
      MusicTestApp app,
      List<int> keys,
      int count, {
      Duration delay = Duration.zero,
    }) async {
      var seen = 0;
      var tapped = 0;
      var waited = Duration.zero;
      while (tapped < count) {
        final now = keys.fold(0, (sum, k) => sum + drumCount(app, k));
        if (now > seen) {
          seen = now;
          if (delay > Duration.zero) await tester.pump(delay);
          await tester.tap(find.byKey(const Key('drumPad')));
          tapped++;
        }
        await tester.pump(const Duration(milliseconds: 5));
        waited += const Duration(milliseconds: 5);
        if (waited > const Duration(seconds: 30)) fail('No clicks.');
      }
    }

    testWidgets('Tap the beat: taps on the beats pass', (tester) async {
      final app = MusicTestApp();
      await app.pump(tester);
      await app.openModule(tester, 'rhythm');
      await app.openTask(tester, 'tap_beat');
      expect(app.tts.spoken.last, contains('הקישי על התוף'));
      await tester.tap(find.byKey(const Key('rhythmReady')));
      await tester.pump();
      // The count-in has the accent. Tap only on the clicks after it.
      await tapOnClicks(tester, app, [rhythm.clickKey], rhythm.tapBeats);
      await tester.pump(const Duration(seconds: 2));
      final attempt = app.attempts.single;
      expect(attempt['module'], 'rhythm');
      expect(attempt['taskType'], 'tap_beat');
      expect(attempt['correct'], true);
      expect(app.stored.musicModules['rhythm']!['best_tap_ratio'], 1.0);
      expect(app.stored.stars, 1);
      expect(find.byKey(const Key('tapBeatResult')), findsOneWidget);
      expect(app.tts.spoken, contains('8 מתוך 8 פעמות בזמן!'));
    });

    testWidgets('Tap the beat: the latency comes off the late taps', (
      tester,
    ) async {
      final app = MusicTestApp(null, 200);
      await app.pump(tester);
      await app.openModule(tester, 'rhythm');
      await app.openTask(tester, 'tap_beat');
      await tester.tap(find.byKey(const Key('rhythmReady')));
      await tester.pump();
      await tapOnClicks(
        tester,
        app,
        [rhythm.clickKey],
        rhythm.tapBeats,
        delay: const Duration(milliseconds: 200),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(app.attempts.single['correct'], true);
    });

    testWidgets('Tap the beat: with no taps, a gentle try again', (
      tester,
    ) async {
      final app = MusicTestApp();
      await app.pump(tester);
      await app.openModule(tester, 'rhythm');
      await app.openTask(tester, 'tap_beat');
      await tester.tap(find.byKey(const Key('rhythmReady')));
      await tester.pump(const Duration(seconds: 12));
      expect(app.attempts.single['correct'], false);
      expect(app.stored.stars, 0);
      expect(app.tts.spoken.last, startsWith('יפה! בואי ננסה שוב'));
    });

    testWidgets('with no saved latency, the calibration opens first', (
      tester,
    ) async {
      final app = MusicTestApp(null, null);
      await app.pump(tester);
      await app.openModule(tester, 'rhythm');
      await app.openTask(tester, 'tap_beat');
      await tester.tap(find.byKey(const Key('rhythmReady')));
      await tester.pumpAndSettle();
      expect(find.byType(CalibrationScreen), findsOneWidget);
      expect(app.tts.spoken.last, contains('הקישי על התוף עם כל טיק'));
      await tester.tap(find.byKey(const Key('rhythmReady')));
      await tester.pump();
      await tapOnClicks(
        tester,
        app,
        [rhythm.clickKey, rhythm.accentKey],
        rhythm.calibrationClicks,
        delay: const Duration(milliseconds: 60),
      );
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      final latency = await app.latency.load();
      expect(latency, inInclusiveRange(55, 75));
      expect(app.tts.spoken, contains('תודה! עכשיו המשחק מכיר את המכשיר.'));
      expect(find.byType(CalibrationScreen), findsNothing);
      // The latency is for the device, not in the progress.
      expect(
        app.repository.data.values.any((v) => v.contains('rhythm')),
        isFalse,
      );
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('the calibration asks again with too few taps', (tester) async {
      final app = MusicTestApp();
      await app.pump(tester);
      await app.openModule(tester, 'rhythm');
      await tester.tap(find.byKey(const Key('rhythmShowIt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('rhythmCalibrate')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('rhythmReady')));
      await tester.pump(const Duration(seconds: 8));
      expect(app.tts.spoken.last, 'צריך עוד כמה הקשות. בואי ננסה שוב.');
      expect(await app.latency.load(), 0);
      expect(find.byType(CalibrationScreen), findsOneWidget);
    });

    testWidgets('Echo me: the same rhythm back is correct', (tester) async {
      final app = MusicTestApp();
      await app.pump(tester);
      await app.openModule(tester, 'rhythm');
      await app.openTask(tester, 'echo', after: Duration.zero);
      // Record the times of the notes of the pattern.
      final times = <DateTime>[];
      await pumpUntil(tester, () {
        if (drumCount(app, rhythm.patternKey) > times.length) {
          times.add(tester.binding.clock.now());
        }
        return app.tts.spoken.last == 'תורך!';
      });
      expect(times, isNotEmpty);
      await tester.pump();
      // Tap the same rhythm, 2 s later.
      await tester.pump(const Duration(seconds: 2));
      for (var i = 0; i < times.length; i++) {
        if (i > 0) await tester.pump(times[i].difference(times[i - 1]));
        await tester.tap(find.byKey(const Key('drumPad')));
      }
      await tester.pump(const Duration(seconds: 4));
      final attempt = app.attempts.single;
      expect(attempt['taskType'], 'echo');
      expect(attempt['correct'], true);
      expect(app.stored.musicModules['rhythm']!['echo_recent'], [1]);
      expect(app.stored.stars, 1);
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('Echo me: one tap is a gentle retry', (tester) async {
      final app = MusicTestApp();
      await app.pump(tester);
      await app.openModule(tester, 'rhythm');
      await app.openTask(tester, 'echo');
      await pumpUntil(tester, () => app.tts.spoken.last == 'תורך!');
      await tester.pump();
      await tester.tap(find.byKey(const Key('drumPad')));
      await tester.pump(const Duration(seconds: 6));
      expect(app.attempts.single['correct'], false);
      expect(app.stored.musicModules['rhythm']!['echo_recent'], [0]);
      expect(app.tts.spoken, contains('כמעט! הקשיבי שוב לקצב שלי.'));
      await tester.pump(const Duration(seconds: 5));
      expect(find.byKey(const Key('taskRetry')), findsOneWidget);
    });

    testWidgets('Which blocks match: one counted answer for a question', (
      tester,
    ) async {
      final app = MusicTestApp();
      await app.pump(tester);
      await app.openModule(tester, 'rhythm');
      await app.openTask(tester, 'blocks');
      await tester.pump(const Duration(seconds: 6));
      expect(find.byKey(const Key('blocksChoice_2')), findsOneWidget);
      await tester.tap(find.byKey(const Key('blocksChoice_0')));
      await tester.pump();
      final attempt = app.attempts.single;
      expect(attempt['taskType'], 'blocks');
      expect(attempt['level'], 1);
      expect(app.stored.stars, attempt['correct'] == true ? 1 : 0);
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('Faster or slower: the correct answer gives a star', (
      tester,
    ) async {
      final app = MusicTestApp();
      await app.pump(tester);
      await app.openModule(tester, 'rhythm');
      await app.openTask(tester, 'tempo', after: Duration.zero);
      final times = <DateTime>[];
      await pumpUntil(tester, () {
        if (drumCount(app, rhythm.patternKey) > times.length) {
          times.add(tester.binding.clock.now());
        }
        return times.length == 10;
      });
      await tester.pump(const Duration(seconds: 3));
      final first = times[1].difference(times[0]);
      final second = times[6].difference(times[5]);
      await tester.tap(
        find.byKey(Key(second < first ? 'tempo_faster' : 'tempo_slower')),
      );
      await tester.pump();
      expect(app.attempts.single['taskType'], 'tempo');
      expect(app.attempts.single['correct'], true);
      expect(app.stored.stars, 1);
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('the dragon needs a long and a short note', (tester) async {
      final app = MusicTestApp();
      await app.pump(tester);
      await app.openModule(tester, 'rhythm');
      await app.openTask(tester, 'dragon');
      expect(app.tts.spoken.last, startsWith('בני קצב לדרקון'));
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.byKey(const Key('dragonLong')));
        await tester.pump();
      }
      await tester.tap(find.byKey(const Key('dragonDone')));
      await tester.pump(const Duration(seconds: 4));
      expect(app.tts.spoken.last, 'הדרקון צריך גם צליל קצר!');
      expect(app.attempts.single['correct'], false);
      await tester.tap(find.byKey(const Key('dragonUndo')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('dragonShort')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('dragonShort')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('dragonDone')));
      await tester.pump(const Duration(seconds: 4));
      expect(app.tts.spoken.last, 'הדרקון רוקד! איזה קצב נהדר!');
      expect(app.attempts, hasLength(1));
    });

    testWidgets('rhythm mastery shows the star in the menu', (tester) async {
      final progress = ProfileProgress(profileId: piano().profileId)
        ..musicModules['rhythm'] = {
          'best_tap_ratio': 0.9,
          'echo_recent': [1, 1, 0, 1],
        };
      final app = MusicTestApp(progress);
      await app.pump(tester);
      await app.openModule(tester, 'rhythm');
      await app.openTask(tester, 'echo', after: Duration.zero);
      final times = <DateTime>[];
      await pumpUntil(tester, () {
        if (drumCount(app, rhythm.patternKey) > times.length) {
          times.add(tester.binding.clock.now());
        }
        return app.tts.spoken.last == 'תורך!';
      });
      await tester.pump(const Duration(seconds: 1));
      for (var i = 0; i < times.length; i++) {
        if (i > 0) await tester.pump(times[i].difference(times[i - 1]));
        await tester.tap(find.byKey(const Key('drumPad')));
      }
      await tester.pump(const Duration(seconds: 4));
      expect(app.stored.musicModules['rhythm']!['mastered'], true);
      expect(app.tts.spoken, contains('אלופה! למדת את הקצב!'));
      // Back to the menu.
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
      }
      expect(find.byKey(const Key('musicMastered_rhythm')), findsOneWidget);
    });
  });
}
