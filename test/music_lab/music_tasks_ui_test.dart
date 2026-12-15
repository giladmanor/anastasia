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

/// The area on screen of the tilted card of the instrument.
Rect tiltedRect(WidgetTester tester, Finder card) {
  final size = tester.getSize(card);
  // The tilt is 0.1 radians: the area grows by sin(0.1) of the other side.
  return Rect.fromCenter(
    center: tester.getCenter(card),
    width: size.width * 0.995 + size.height * 0.0998,
    height: size.height * 0.995 + size.width * 0.0998,
  );
}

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

    testWidgets('the car stands on the floor of the note that sounds', (
      tester,
    ) async {
      final app = MusicTestApp(piano());
      await app.pump(tester);
      await app.openPitch(tester);
      await tester.tap(find.byKey(const Key('pitchHearIt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('hearElevator')));
      final floors = [0, 1, 2, 3, 4, 5, 6, 7, 6, 5, 4, 3, 2, 1, 0];
      var seen = 0;
      for (var t = 0; t < 1200 && seen < floors.length; t++) {
        await tester.pump(const Duration(milliseconds: 10));
        final count = app.midi.notesOn(MidiChannels.demo).length;
        if (count == seen) continue;
        seen = count;
        final floor = floors[seen - 1];
        final car = tester.getRect(find.byKey(const Key('elevatorCar')));
        final line = tester.getRect(find.byKey(Key('elevatorFloor_$floor')));
        // The note starts when the car stands on its floor.
        expect(car.bottom, moreOrLessEquals(line.top, epsilon: 0.5));
      }
      expect(seen, floors.length);
      // The picture of the instrument pops in with the notes, in the top
      // left corner below the app bar, at two times its first size.
      final card = find.byKey(const Key('instrumentPopIn_grand_piano'));
      expect(card, findsOne);
      expect(tester.getSize(card), const Size(240, 240));
      final rect = tiltedRect(tester, card);
      expect(rect.top, greaterThan(tester.getRect(find.byType(AppBar)).bottom));
      for (final key in ['hearElevator', 'hearAnimals', 'elevatorShaft']) {
        expect(rect.overlaps(tester.getRect(find.byKey(Key(key)))), isFalse);
      }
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
        'same_tune',
        'tune_memory',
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
        find.byKey(
          Key('higherLowerStop_${notes[1] > notes[0] ? 'higher' : 'lower'}'),
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('higherLowerCheck')));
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
      // The first level has 2 steps: mi and sol (the Kodály order).
      expect([2, 4], contains(step));
      // Each step that the child can select shows the name of its note.
      expect(find.text('מי'), findsOneWidget);
      expect(find.text('סול'), findsOneWidget);
      // One tap: the step sounds at once, and it is the answer.
      await tester.tap(find.byKey(Key('stairsStep_$step')));
      await tester.pump();
      expect(app.midi.notesOn().last, target);
      final attempt = app.attempts.single;
      expect(attempt['taskType'], 'find_note');
      expect(attempt['level'], 2);
      expect(attempt['correct'], true);
      expect(app.stored.musicModules['pitch']!['l2_passed'], 1);
      expect(app.stored.stars, 1);
      await tester.pump(const Duration(milliseconds: 100));
      // The voice says the name of the note.
      expect(
        app.tts.spoken,
        contains(step == 4 ? 'סול! נכון מאוד!' : 'מי! נכון מאוד!'),
      );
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
      // The first level has the steps of mi and sol (Kodály).
      expect([2, 4], contains(target));
      final wrong = target == 2 ? 4 : 2;
      await tester.tap(find.byKey(Key('stairsStep_$wrong')));
      await tester.pump();
      // The wrong step sounds at once, and it has an arrow.
      expect(app.midi.notesOn().last, stairs[wrong]);
      expect(
        find.byIcon(
          target > wrong
              ? Icons.arrow_upward_rounded
              : Icons.arrow_downward_rounded,
        ),
        findsOneWidget,
      );
      expect(
        app.tts.spoken.last,
        target > wrong
            ? 'כמעט! הצליל שלי גבוה יותר. הקשיבי.'
            : 'כמעט! הצליל שלי נמוך יותר. הקשיבי.',
      );
      await tester.pump(const Duration(seconds: 1));
      // Then the target plays again.
      expect(app.midi.notesOn().last, stairs[target]);
      expect(app.attempts.single['correct'], false);
      expect(app.stored.musicModules['pitch']!['l2_passed'], 0);
      // "Hear again" plays the target at once.
      final count = app.midi.notesOn().length;
      await tester.tap(find.byKey(const Key('findReplay')));
      await tester.pump();
      expect(app.midi.notesOn(), hasLength(count + 1));
      // The correct step now: no second attempt, no star.
      await tester.tap(find.byKey(Key('stairsStep_$target')));
      await tester.pump();
      expect(app.attempts, hasLength(1));
      expect(app.stored.stars, 0);
      await tester.pump(const Duration(seconds: 3));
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
      expect(app.stored.musicModules['pitch']!['mastered'], true);
      expect(app.tts.spoken.last, contains('גובה הצליל'));
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('Same tune: the child hears two tunes and answers', (
      tester,
    ) async {
      final app = MusicTestApp(piano());
      await app.pump(tester);
      await app.openPitch(tester);
      await app.openTask(tester, 'same_tune');
      expect(app.tts.spoken, contains(startsWith('הקשיבי לשתי מנגינות')));
      // The first step has 3 notes: two tunes of 3 notes.
      await pumpUntil(tester, () => app.midi.notesOn().length == 6);
      await tester.pump(const Duration(seconds: 1));
      final notes = app.midi.notesOn();
      final same = '${notes.sublist(0, 3)}' == '${notes.sublist(3)}';
      await tester.tap(
        find.byKey(Key(same ? 'sameTuneSame' : 'sameTuneDifferent')),
      );
      await tester.pump();
      final attempt = app.attempts.single;
      expect(attempt['taskType'], 'same_tune');
      expect(attempt['level'], 2);
      expect(attempt['correct'], true);
      expect(app.stored.musicModules['pitch']!['l2_passed'], 1);
      expect(app.stored.stars, 1);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('Same tune: a wrong answer plays the tunes again', (
      tester,
    ) async {
      final app = MusicTestApp(piano());
      await app.pump(tester);
      await app.openPitch(tester);
      await app.openTask(tester, 'same_tune');
      await pumpUntil(tester, () => app.midi.notesOn().length == 6);
      await tester.pump(const Duration(seconds: 1));
      final notes = app.midi.notesOn();
      final same = '${notes.sublist(0, 3)}' == '${notes.sublist(3)}';
      await tester.tap(
        find.byKey(Key(same ? 'sameTuneDifferent' : 'sameTuneSame')),
      );
      await tester.pump();
      expect(
        app.tts.spoken.last,
        same
            ? 'כמעט! הן אותו דבר. הקשיבי שוב.'
            : 'כמעט! צליל אחד השתנה. הקשיבי שוב.',
      );
      await pumpUntil(tester, () => app.midi.notesOn().length == 12);
      expect(app.midi.notesOn().sublist(6), notes);
      await tester.pump(const Duration(seconds: 1));
      // The correct answer goes on. It does not count again.
      await tester.tap(
        find.byKey(Key(same ? 'sameTuneSame' : 'sameTuneDifferent')),
      );
      await tester.pump();
      expect(app.attempts, hasLength(1));
      expect(app.stored.stars, 0);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('Play it back: the child plays back the start of a tune', (
      tester,
    ) async {
      final app = MusicTestApp(piano());
      await app.pump(tester);
      await app.openPitch(tester);
      await app.openTask(tester, 'tune_memory');
      expect(app.tts.spoken, contains(startsWith('הקשיבי למנגינה')));
      final memory = musicData.pitch.tasks.memory;
      // The first length is 3 notes.
      await pumpUntil(tester, () => app.midi.notesOn().length == 3);
      await tester.pump(const Duration(seconds: 1));
      expect(app.tts.spoken.last, 'עכשיו תורך!');
      final heard = app.midi.notesOn();
      // The notes are the start of one of the tunes.
      expect(
        memory.tunes.any((t) => '${t.notes.sublist(0, 3)}' == '$heard'),
        isTrue,
      );
      for (final note in heard) {
        await tester.tap(
          find.byKey(Key('memoryField_${memory.fields.indexOf(note)}')),
        );
        await tester.pump(const Duration(milliseconds: 300));
      }
      await tester.pump(const Duration(seconds: 1));
      final attempt = app.attempts.single;
      expect(attempt['taskType'], 'tune_memory');
      expect(attempt['level'], 3);
      expect(attempt['correct'], true);
      expect(app.stored.stars, 1);
      expect(app.tts.spoken, contains(startsWith('יפה! זה מתוך: ')));
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('Play it back: a wrong note plays the tune again', (
      tester,
    ) async {
      final app = MusicTestApp(piano());
      await app.pump(tester);
      await app.openPitch(tester);
      await app.openTask(tester, 'tune_memory');
      final memory = musicData.pitch.tasks.memory;
      await pumpUntil(tester, () => app.midi.notesOn().length == 3);
      await tester.pump(const Duration(seconds: 1));
      final heard = app.midi.notesOn();
      final first = memory.fields.indexOf(heard.first);
      await tester.tap(
        find.byKey(Key('memoryField_${(first + 1) % memory.fields.length}')),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(app.tts.spoken.last, 'כמעט! הקשיבי שוב.');
      expect(app.attempts.single['correct'], false);
      // The game plays the same notes again.
      await pumpUntil(tester, () => app.midi.notesOn().length == 7);
      expect(app.midi.notesOn().sublist(4), heard);
      await tester.pump(const Duration(seconds: 1));
      // The old key "going_up" in the progress does not change.
      expect(
        (app.stored.musicModules['pitch']!['task_levels'] as Map).keys,
        isNot(contains('going_up')),
      );
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    });

    testWidgets('the staircase plays a step sequence with a marker', (
      tester,
    ) async {
      final app = MusicTestApp(piano());
      await app.pump(tester);
      await app.openPitch(tester);
      await tester.tap(find.byKey(const Key('pitchPlayWithIt')));
      await tester.pumpAndSettle();
      // 8 beats by default.
      expect(find.byKey(const Key('sequenceCell_7_0')), findsOneWidget);
      expect(find.byKey(const Key('sequenceCell_8_0')), findsNothing);
      // An empty sequence does not play.
      await tester.tap(find.byKey(const Key('sequencePlay')));
      await tester.pump();
      expect(app.tts.spoken.last, 'קודם בחרי צלילים בטבלה.');
      // A cell sounds at once.
      await tester.tap(find.byKey(const Key('sequenceCell_0_0')));
      await tester.pump();
      expect(app.midi.notesOn().last, 60);
      await tester.tap(find.byKey(const Key('sequenceCell_1_4')));
      await tester.tap(find.byKey(const Key('sequenceCell_3_7')));
      await tester.pump(const Duration(seconds: 1));
      final before = app.midi.notesOn().length;
      await tester.tap(find.byKey(const Key('sequencePlay')));
      // 8 beats at 100 beats for each minute: 4.8 seconds for each loop.
      await tester.pump(const Duration(milliseconds: 4900));
      expect(app.midi.notesOn().sublist(before, before + 3), [60, 67, 72]);
      expect(find.byKey(const Key('sequenceStop')), findsOneWidget);
      // The loop goes on.
      await tester.pump(const Duration(milliseconds: 4800));
      expect(app.midi.notesOn().length, greaterThanOrEqualTo(before + 6));
      await tester.tap(find.byKey(const Key('sequenceStop')));
      await tester.pump(const Duration(seconds: 1));
      // 16 beats keep the first steps.
      await tester.tap(find.byKey(const Key('sequenceBeats_16')));
      await tester.pump();
      expect(find.byKey(const Key('sequenceCell_15_0')), findsOneWidget);
      await tester.tap(find.byKey(const Key('sequenceClear')));
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('a new instrument on the staircase pops in its picture', (
      tester,
    ) async {
      final app = MusicTestApp(piano());
      await app.pump(tester);
      await app.openPitch(tester);
      await tester.tap(find.byKey(const Key('pitchPlayWithIt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('stairsStep_2')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('instrumentPopIn_grand_piano')), findsOne);
      await tester.pump(const Duration(seconds: 2));
      await tester.tap(find.byKey(const Key('instrumentChip')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('instrumentFamily_brass')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('instrument_trumpet')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(const Key('instrumentPopIn_trumpet')), findsOne);
      await tester.pump(const Duration(seconds: 3));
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

    testWidgets('the picture of the drums on the Beat Grid does not cover '
        'the cells, the tempo dial, or the buttons', (tester) async {
      final app = MusicTestApp();
      await app.pump(tester);
      await app.openModule(tester, 'rhythm');
      await tester.tap(find.byKey(const Key('rhythmPlayWithIt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('gridCell_2_0')));
      await tester.pump(const Duration(milliseconds: 500));
      final cardFinder = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('instrumentPopIn_'),
      );
      expect(tester.getSize(cardFinder), const Size(240, 240));
      final card = tiltedRect(tester, cardFinder);
      // The card is in the bottom left corner. 15% is out of the screen.
      expect(card.bottom, greaterThan(tester.view.physicalSize.height / 1.5));
      final controls = find.byWidgetPredicate((w) {
        final key = w.key;
        if (key is! ValueKey<String>) return false;
        return key.value.startsWith('gridCell_') ||
            const {
              'tempoDial',
              'gridPlay',
              'gridClear',
              'gridDrums',
              'gridInstrument',
            }.contains(key.value);
      });
      expect(controls, findsAtLeast(10));
      for (final element in controls.evaluate()) {
        final rect = tester.getRect(find.byWidget(element.widget));
        expect(card.overlaps(rect), isFalse, reason: '${element.widget.key}');
      }
      await tester.pump(const Duration(seconds: 2));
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
