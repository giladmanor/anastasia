import 'dart:io';

import 'dart:math';

import 'package:anastasia/games/music_lab/form/form_module_screen.dart';
import 'package:anastasia/games/music_lab/form/form_tasks.dart';
import 'package:anastasia/games/music_lab/logic/form.dart';
import 'package:anastasia/games/music_lab/logic/music_data_errors.dart';
import 'package:anastasia/games/music_lab/logic/tune.dart';
import 'package:anastasia/games/music_lab/music_lab_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/music_test_app.dart';

final FormConfig config = musicData.form;

MusicTestApp formApp() => MusicTestApp(
  progressWith(
    mastered: {'pitch', 'rhythm', 'melody'},
    instrument: 'grand_piano',
  ),
);

/// The phrases in [notes], read from the start of each phrase.
List<Phrase> phrasesIn(List<int> notes) {
  final found = <Phrase>[];
  var i = 0;
  while (i < notes.length) {
    final phrase = config.phrases.firstWhere((p) {
      final keys = tuneKeys(p.notes);
      return i + keys.length <= notes.length &&
          [for (var j = 0; j < keys.length; j++) notes[i + j] == keys[j]]
              .every((x) => x);
    });
    found.add(phrase);
    i += phrase.notes.length;
  }
  return found;
}

void main() {
  group('FormConfig', () {
    test('reads the data of the repository', () {
      expect(config.phrases, hasLength(4));
      expect(config.formSteps, hasLength(4));
      // The last step has the rondo (ABACA).
      expect(config.formSteps.last, contains('abaca'));
      expect(config.hearRondo, [
        'circle',
        'square',
        'circle',
        'triangle',
        'circle',
      ]);
      expect(config.mastery.task, FormTasks.whichForm);
      for (final p in config.phrases) {
        expect(tuneEighths(p.notes), 8, reason: p.id);
      }
    });

    test('a plan whose last letter is new is an error', () {
      final text = File(formAsset)
          .readAsStringSync()
          .replaceFirst('forms: [aba, abab, aaba, abca]', 'forms: [aab]');
      expect(
        () => FormConfig.parse(text),
        throwsA(
          isA<MusicDataException>().having(
            (e) => e.errors.single,
            'error',
            contains('earlier letter'),
          ),
        ),
      );
    });
  });

  group('form questions', () {
    test('castForm gives different phrases to different letters', () {
      final cast = castForm('abca', config.phrases, Random(1));
      expect(cast.keys, unorderedEquals(['a', 'b', 'c']));
      expect(cast.values.map((p) => p.id).toSet(), hasLength(3));
      expect(formPhrases('abca', cast).first, cast['a']);
    });

    test('"Same or new?" changes the number of notes of the step', () {
      final r = Random(3);
      for (var i = 0; i < 40; i++) {
        final q = sameNewQuestion(config.phrases, 2, 0, r);
        expect(q.same, isFalse);
        expect(q.second.shape, q.first.shape);
        var changed = 0;
        for (var n = 0; n < q.first.notes.length; n++) {
          if (q.first.notes[n] != q.second.notes[n]) changed++;
        }
        expect(changed, 2);
        final far = sameNewQuestion(config.phrases, 0, 0, r);
        expect(far.second.id, isNot(far.first.id));
      }
      expect(sameNewQuestion(config.phrases, 1, 1, r).answer, 0);
    });

    test('"Finish the song" has the repeated phrase among the choices', () {
      final r = Random(5);
      for (var i = 0; i < 30; i++) {
        final q = finishFormQuestion(config.finishForms, config.phrases, 3, r);
        final last = q.form[q.form.length - 1];
        expect(q.choices[q.answer], q.cast[last]);
        expect(q.start, hasLength(q.form.length - 1));
      }
    });

    test('"Question or answer?" sets the last length', () {
      final q = endingQuestion(config.questions, config.answers, 6, Random(1));
      expect(q.tune.last.eighths, 6);
    });

    test('checkBuildForm', () {
      expect(checkBuildForm([0, 1, 1, 0], 2), BuildFormCheck.ok);
      expect(checkBuildForm([0, -1, 1, 0], 2), BuildFormCheck.empty);
      expect(checkBuildForm([0, 1, 1, 2], 2), BuildFormCheck.ends);
      expect(checkBuildForm([0, 0, 0, 0], 2), BuildFormCheck.contrast);
    });
  });

  group('Form UI', () {
    testWidgets('"Which plan?": the correct plan gives a star', (tester) async {
      final app = formApp();
      await app.pump(tester);
      await app.openModule(tester, 'form');
      expect(find.byType(FormModuleScreen), findsOneWidget);
      await app.openTask(tester, FormTasks.whichForm);
      await tester.pump(const Duration(seconds: 12));
      final played = [for (final p in phrasesIn(app.midi.notesOn())) p.shape];
      var answer = -1;
      for (var i = 0; i < 3; i++) {
        final option = find.byKey(Key('choice_$i'));
        if (option.evaluate().isEmpty) break;
        final shapes = [
          for (final w in tester.widgetList<PhraseBadge>(
            find.descendant(of: option, matching: find.byType(PhraseBadge)),
          ))
            w.shape,
        ];
        if (shapes.length == played.length &&
            [for (var j = 0; j < shapes.length; j++) shapes[j] == played[j]]
                .every((x) => x)) {
          answer = i;
        }
      }
      expect(answer, isNonNegative);
      await tester.tap(find.byKey(Key('choice_$answer')));
      await tester.pump();
      expect(app.attempts.single['module'], 'form');
      expect(app.attempts.single['correct'], isTrue);
      await tester.pump(const Duration(seconds: 15));
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    });

    testWidgets('"Build a song": a sandwich passes', (tester) async {
      final app = formApp();
      await app.pump(tester);
      await app.openModule(tester, 'form');
      await app.openTask(tester, FormTasks.buildForm);
      await tester.pump(const Duration(seconds: 1));
      // The values 0, 1, 1, 0.
      for (final (slot, taps) in [(0, 1), (1, 2), (2, 2), (3, 1)]) {
        for (var t = 0; t < taps; t++) {
          await tester.tap(find.byKey(Key('slot_$slot')));
          await tester.pump(const Duration(milliseconds: 20));
        }
      }
      final before = app.midi.notesOn().length;
      await tester.tap(find.byKey(const Key('slotDone')));
      await tester.pump(const Duration(seconds: 20));
      final a = config.phrases[0];
      final b = config.phrases[1];
      expect(phrasesIn(app.midi.notesOn().sublist(before)), [a, b, b, a]);
      expect(app.attempts.single['correct'], isTrue);
      expect(app.tts.spoken.last, contains('חזרה'));
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    });

    testWidgets('the form blocks play the row', (tester) async {
      final app = formApp();
      await app.pump(tester);
      await app.openModule(tester, 'form');
      await tester.tap(find.byKey(const Key('formPlayWithIt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('formPlace_0')));
      await tester.tap(find.byKey(const Key('formPalette_2')));
      await tester.pump(const Duration(seconds: 3));
      await tester.tap(find.byKey(const Key('formPlace_1')));
      await tester.pump();
      final before = app.midi.notesOn().length;
      await tester.tap(find.byKey(const Key('formPlay')));
      await tester.pump(const Duration(seconds: 8));
      expect(phrasesIn(app.midi.notesOn().sublist(before)), [
        config.phrases[0],
        config.phrases[2],
      ]);
      await tester.pumpAndSettle();
    });
  });
}
