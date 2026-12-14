import 'dart:math';

import 'package:anastasia/games/music_lab/logic/melody.dart';
import 'package:anastasia/games/music_lab/logic/music_data_errors.dart';
import 'package:anastasia/games/music_lab/logic/tune.dart';
import 'package:anastasia/games/music_lab/melody/melody_module_screen.dart';
import 'package:anastasia/games/music_lab/ui/melody_roll.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/music_test_app.dart';

final MelodyConfig config = musicData.melody;

MusicTestApp melodyApp() => MusicTestApp(
  progressWith(mastered: {'pitch', 'rhythm'}, instrument: 'grand_piano'),
);

void main() {
  group('MelodyConfig', () {
    test('reads the data of the repository', () {
      expect(config.home, 60);
      expect(config.scale.first, 60);
      expect(config.contourSteps, hasLength(3));
      expect(config.contourSteps.last.shapes, hasLength(4));
      expect(config.mastery.passTasks, [MelodyTasks.finishTune]);
    });

    test('each tune of "Finish the tune" ends on the home note', () {
      for (final tune in config.finishTunes) {
        expect(tune.last.key, config.home);
      }
    });

    test('gives all the errors in one exception', () {
      expect(
        () => MelodyConfig.parse('bpm: 1\n', name: 'bad.yaml'),
        throwsA(
          isA<MusicDataException>().having(
            (e) => e.errors.length,
            'errors',
            greaterThan(5),
          ),
        ),
      );
    });
  });

  group('melody questions', () {
    test('"Which line?" plays a tune of the answer shape', () {
      final r = Random(3);
      for (var i = 0; i < 60; i++) {
        for (final step in config.contourSteps) {
          final q = contourQuestion(
            step,
            config.scale,
            config.contourLengths,
            config.contourLast,
            r,
          );
          expect(q.tune, hasLength(step.notes));
          expect(shapeOf(tuneKeys(q.tune)), q.options[q.answer]);
          expect(q.tune.last.eighths, config.contourLast);
        }
      }
    });

    test('"What changed?" changes only the answer', () {
      final r = Random(7);
      for (var i = 0; i < 60; i++) {
        final q = changeQuestion(config.changedTunes, 3, true, r);
        switch (q.answer) {
          case MelodyChange.rhythm:
            expect(tuneKeys(q.second), tuneKeys(q.first));
            expect(q.second, isNot(q.first));
          case MelodyChange.notes:
            expect(
              [for (final n in q.second) n.eighths],
              [for (final n in q.first) n.eighths],
            );
            expect(tuneKeys(q.second), isNot(tuneKeys(q.first)));
          case MelodyChange.nothing:
            expect(q.second, q.first);
        }
      }
    });

    test('"Which picture?" has different pictures and one answer', () {
      final r = Random(9);
      for (var i = 0; i < 40; i++) {
        final q = pictureQuestion(config.whichTunes, 3, 1, r);
        expect(q.options, hasLength(3));
        expect(config.whichTunes.any((t) => _same(t, q.tune)), isTrue);
        for (var a = 0; a < 3; a++) {
          for (var b = a + 1; b < 3; b++) {
            expect(_same(q.options[a], q.options[b]), isFalse);
          }
        }
      }
    });

    test('"Finish the tune" has the correct ending among the choices', () {
      final r = Random(2);
      for (var i = 0; i < 30; i++) {
        final q = finishQuestion(config.finishTunes, config.scale, 4, r);
        expect(q.choices, hasLength(4));
        expect(q.choices[q.answer], q.tune.last.key);
        expect(q.ending(q.answer), q.tune);
        expect(q.start, hasLength(q.tune.length - 1));
      }
    });

    test('slotsToTune and checkMakeTune', () {
      final rows = config.scale;
      final tune = slotsToTune([1, 3, 0, 4, 0, 2, 1, 0], rows);
      expect(tune, const [
        MusicNote(60, 1),
        MusicNote(64, 2),
        MusicNote(67, 2),
        MusicNote(62, 1),
        MusicNote(60, 2),
      ]);
      expect(checkMakeTune(tune, 60, 3), MakeTuneCheck.ok);
      expect(
        checkMakeTune(slotsToTune([1, 0, 0, 0], rows), 60, 3),
        MakeTuneCheck.more,
      );
      expect(
        checkMakeTune(slotsToTune([1, 2, 3, 2], rows), 60, 3),
        MakeTuneCheck.home,
      );
      expect(
        checkMakeTune(slotsToTune([1, 2, 3, 1], rows), 60, 3),
        MakeTuneCheck.longShort,
      );
      expect(slotsToTune([0, 0, 1], rows), const [MusicNote(60, 1)]);
    });
  });

  group('Melody UI', () {
    testWidgets('the melody is locked until pitch and rhythm', (tester) async {
      final app = MusicTestApp(progressWith(instrument: 'grand_piano'));
      await app.pump(tester);
      await app.openModule(tester, 'melody');
      expect(find.byType(MelodyModuleScreen), findsNothing);
    });

    testWidgets('"The rhythm joins" keeps the notes', (tester) async {
      final app = melodyApp();
      await app.pump(tester);
      await app.openModule(tester, 'melody');
      expect(find.byType(MelodyModuleScreen), findsOneWidget);
      await tester.tap(find.byKey(const Key('melodyHearIt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('melRhythm')));
      await tester.pump(const Duration(seconds: 10));
      final notes = app.midi.notesOn();
      expect(notes, [...config.hearKeys, ...config.hearKeys]);
      await tester.pumpAndSettle();
    });

    testWidgets('"Which line?": the correct line gives a star', (tester) async {
      final app = melodyApp();
      await app.pump(tester);
      await app.openModule(tester, 'melody');
      await app.openTask(tester, MelodyTasks.contour);
      await tester.pump(const Duration(seconds: 6));
      final shape = shapeOf(app.midi.notesOn())!;
      await tester.tap(
        find.byWidgetPredicate((w) => w is ShapeLine && w.shape == shape),
      );
      await tester.pump();
      expect(app.attempts.single['module'], 'melody');
      expect(app.attempts.single['taskType'], MelodyTasks.contour);
      expect(app.attempts.single['correct'], isTrue);
      await tester.pump(const Duration(seconds: 8));
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    });

    testWidgets('"Finish the tune": try the home note, then check', (
      tester,
    ) async {
      final app = melodyApp();
      await app.pump(tester);
      await app.openModule(tester, 'melody');
      await app.openTask(tester, MelodyTasks.finishTune);
      await tester.pump(const Duration(seconds: 10));
      final played = app.midi.notesOn().length;
      await tester.tap(
        find
            .ancestor(
              of: find.byWidgetPredicate((w) => w is StepDot && w.step == 0),
              matching: find.byType(GestureDetector),
            )
            .first,
      );
      await tester.pump(const Duration(seconds: 10));
      final notes = app.midi.notesOn();
      expect(notes.length, played * 2 + 1);
      expect(notes.last, config.home);
      await tester.tap(find.byKey(const Key('choiceCheck')));
      await tester.pump();
      expect(app.attempts.single['correct'], isTrue);
      expect(app.stored.musicModules['melody']!['passed'], ['finish_tune']);
      await tester.pump(const Duration(seconds: 8));
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    });

    testWidgets('"My melody" checks the rule and plays the tune', (
      tester,
    ) async {
      final app = melodyApp();
      await app.pump(tester);
      await app.openModule(tester, 'melody');
      await app.openTask(tester, MelodyTasks.makeTune);
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byKey(const Key('slotDone')));
      await tester.pump(const Duration(seconds: 6));
      expect(app.attempts.single['correct'], isFalse);
      // The values 1, 3, 0, 4, 0, 2, 1, 0 (slot 0 starts at 1).
      for (final (slot, taps) in [(1, 3), (3, 4), (5, 2), (6, 1)]) {
        for (var t = 0; t < taps; t++) {
          await tester.tap(find.byKey(Key('slot_$slot')));
          await tester.pump(const Duration(milliseconds: 20));
        }
      }
      final before = app.midi.notesOn().length;
      await tester.tap(find.byKey(const Key('slotDone')));
      await tester.pump(const Duration(seconds: 6));
      expect(app.midi.notesOn().sublist(before), [60, 64, 67, 62, 60]);
      expect(app.tts.spoken.last, contains('מלחינה'));
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    });

    testWidgets('the melody maker holds a note over an empty column', (
      tester,
    ) async {
      final app = melodyApp();
      await app.pump(tester);
      await app.openModule(tester, 'melody');
      await tester.tap(find.byKey(const Key('melodyPlayWithIt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('maker_0_0')));
      await tester.tap(find.byKey(const Key('maker_2_2')));
      await tester.pump();
      expect(app.midi.notesOn(), [60, 64]);
      await tester.tap(find.byKey(const Key('makerPlay')));
      await tester.pump(const Duration(seconds: 3));
      expect(app.midi.notesOn().sublist(2, 4), [60, 64]);
      await tester.tap(find.byKey(const Key('makerPlay')));
      await tester.pumpAndSettle();
    });
  });
}

bool _same(Tune a, Tune b) =>
    a.length == b.length &&
    [for (var i = 0; i < a.length; i++) a[i] == b[i]].every((x) => x);
