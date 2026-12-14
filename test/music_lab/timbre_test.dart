import 'dart:math';

import 'package:anastasia/core/midi/midi_service.dart';
import 'package:anastasia/games/music_lab/logic/music_data_errors.dart';
import 'package:anastasia/games/music_lab/logic/timbre.dart';
import 'package:anastasia/games/music_lab/timbre/timbre_module_screen.dart';
import 'package:anastasia/games/music_lab/timbre/timbre_tasks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/music_test_app.dart';

final TimbreConfig config = musicData.timbre;

/// The instrument of the last program change on the demonstration channel.
String lastDemoInstrument(MusicTestApp app) {
  final program = int.parse(
    app.midi.events
        .lastWhere((e) => e.startsWith('program ${MidiChannels.demo} '))
        .split(' ')[2],
  );
  return musicData.instruments.instruments
      .firstWhere((i) => i.midiProgram == program)
      .id;
}

/// Taps the option card that shows the instrument [id].
Future<void> tapCardOf(WidgetTester tester, String id) async {
  final card = find.byWidgetPredicate((w) => w is NamedCard && w.look.id == id);
  await tester.tap(card);
  await tester.pump();
}

void main() {
  group('TimbreConfig', () {
    test('reads the data of the repository', () {
      expect(config.whichOptions, [2, 3, 4]);
      expect(config.mastery.task, TimbreTasks.whichInstrument);
      expect(config.mastery.passTasks, [TimbreTasks.matchSound]);
      expect(config.paradeParts, hasLength(3));
    });

    test('each instrument of the data is in the library', () {
      for (final id in config.instrumentIds) {
        expect(musicData.instruments.instrument(id), isNotNull, reason: id);
      }
    });

    test('the parade choices have enough families for the parts', () {
      final families = {
        for (final id in config.paradeChoices)
          musicData.instruments.instrument(id)!.familyId,
      };
      expect(families.length, greaterThanOrEqualTo(config.paradeParts.length));
    });

    test('gives all the errors in one exception', () {
      expect(
        () => TimbreConfig.parse('bpm: 1\n', name: 'bad.yaml'),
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

  group('timbre questions', () {
    final library = musicData.instruments;

    test('the options of "Which instrument?" are of different families', () {
      final r = Random(4);
      for (var i = 0; i < 50; i++) {
        for (final count in config.whichOptions) {
          final q = instrumentQuestion(
            library,
            config.pool,
            config.tunes,
            count,
            r,
          );
          expect(q.options, hasLength(count));
          expect(allFamiliesDifferent(q.options), isTrue);
          expect(q.answer, inInclusiveRange(0, count - 1));
        }
      }
    });

    test('"Same instrument?" follows the contrast of the step', () {
      final r = Random(2);
      for (var i = 0; i < 50; i++) {
        final far = sameInstrumentQuestion(
          library,
          TimbreContrast.otherFamily,
          0,
          config.tunes,
          r,
        );
        expect(far.same, isFalse);
        expect(far.first.familyId, isNot(far.second.familyId));
        final near = sameInstrumentQuestion(
          library,
          TimbreContrast.sameFamily,
          0,
          config.tunes,
          r,
        );
        expect(near.first.familyId, near.second.familyId);
        expect(near.answer, 1);
      }
      final same = sameInstrumentQuestion(
        library,
        TimbreContrast.otherFamily,
        1,
        config.tunes,
        r,
      );
      expect(same.answer, 0);
    });

    test('"Which family?" plays an instrument of the correct family', () {
      final r = Random(8);
      for (var i = 0; i < 30; i++) {
        final q = familyQuestion(library, config.tunes, 4, r);
        expect(q.options, hasLength(4));
        expect(q.instrument.familyId, q.options[q.answer].id);
      }
    });
  });

  group('Timbre UI', () {
    testWidgets('the module opens with three activities', (tester) async {
      final app = MusicTestApp();
      await app.pump(tester);
      await app.openModule(tester, 'timbre');
      expect(find.byType(TimbreModuleScreen), findsOneWidget);
      for (final key in ['timbreHearIt', 'timbrePlayWithIt', 'timbreShowIt']) {
        expect(find.byKey(Key(key)), findsOneWidget);
      }
    });

    testWidgets('the parade plays the same notes with each instrument', (
      tester,
    ) async {
      final app = MusicTestApp();
      await app.pump(tester);
      await app.openModule(tester, 'timbre');
      await tester.tap(find.byKey(const Key('timbreHearIt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('timbreParade')));
      await tester.pump(const Duration(seconds: 20));
      final programs = app.midi.events
          .where((e) => e.startsWith('program ${MidiChannels.demo} '))
          .toSet();
      expect(programs.length, config.parade.length);
      final notes = app.midi.notesOn(MidiChannels.demo);
      final length = config.tunes.first.length;
      expect(notes.length, length * config.parade.length);
      // The intervals stay the same: only the timbre changes.
      final first = notes.sublist(0, length);
      for (var i = 1; i < config.parade.length; i++) {
        final next = notes.sublist(i * length, (i + 1) * length);
        expect(
          [for (var j = 0; j < length; j++) next[j] - next[0]],
          [for (var j = 0; j < length; j++) first[j] - first[0]],
        );
      }
      await tester.pumpAndSettle();
    });

    testWidgets('"Which instrument?": a correct answer gives a star', (
      tester,
    ) async {
      final app = MusicTestApp();
      await app.pump(tester);
      await app.openModule(tester, 'timbre');
      await app.openTask(tester, TimbreTasks.whichInstrument);
      await tester.pump(const Duration(seconds: 6));
      // No picture pops in: it would give the answer.
      expect(
        find.byKey(const Key('instrumentPopIn_grand_piano')),
        findsNothing,
      );
      await tapCardOf(tester, lastDemoInstrument(app));
      expect(app.attempts, hasLength(1));
      expect(app.attempts.single['module'], 'timbre');
      expect(app.attempts.single['taskType'], 'which_instrument');
      expect(app.attempts.single['correct'], isTrue);
      expect(app.stored.stars, 1);
      expect(app.stored.musicModules['timbre']!['recent'], [
        [0, 1],
      ]);
      await tester.pump(const Duration(seconds: 6));
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    });

    testWidgets('"Which instrument?": a wrong answer counts one time', (
      tester,
    ) async {
      final app = MusicTestApp();
      await app.pump(tester);
      await app.openModule(tester, 'timbre');
      await app.openTask(tester, TimbreTasks.whichInstrument);
      await tester.pump(const Duration(seconds: 6));
      final answer = lastDemoInstrument(app);
      final wrong = find.byWidgetPredicate(
        (w) => w is NamedCard && w.look.id != answer,
      );
      await tester.tap(wrong.first);
      await tester.pump();
      expect(app.attempts.single['correct'], isFalse);
      expect(app.tts.spoken.last, contains('כמעט'));
      await tester.pump(const Duration(seconds: 6));
      await tapCardOf(tester, answer);
      expect(app.attempts, hasLength(1), reason: 'a retry does not count');
      expect(app.stored.stars, 0);
      await tester.pump(const Duration(seconds: 6));
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    });

    testWidgets('"Find the instrument" plays a card, then checks', (
      tester,
    ) async {
      final app = MusicTestApp();
      await app.pump(tester);
      await app.openModule(tester, 'timbre');
      await app.openTask(tester, TimbreTasks.matchSound);
      await tester.pump(const Duration(seconds: 6));
      final answer = lastDemoInstrument(app);
      expect(find.byKey(const Key('choiceCheck')), findsOneWidget);
      final before = app.midi.notesOn(MidiChannels.demo).length;
      await tapCardOf(tester, answer);
      await tester.pump(const Duration(seconds: 3));
      expect(app.midi.notesOn(MidiChannels.demo).length, greaterThan(before));
      expect(app.attempts, isEmpty, reason: 'a try is not an answer');
      await tester.tap(find.byKey(const Key('choiceCheck')));
      await tester.pump();
      expect(app.attempts.single['correct'], isTrue);
      expect(app.attempts.single['level'], 2);
      expect(app.stored.musicModules['timbre']!['passed'], ['match_sound']);
      await tester.pump(const Duration(seconds: 6));
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    });

    testWidgets('"The small orchestra" needs three families', (tester) async {
      final app = MusicTestApp();
      await app.pump(tester);
      await app.openModule(tester, 'timbre');
      await app.openTask(tester, TimbreTasks.parade);
      await tester.pump(const Duration(seconds: 1));
      // An empty part.
      await tester.tap(find.byKey(const Key('slotDone')));
      await tester.pump(const Duration(seconds: 1));
      expect(app.tts.spoken.last, contains('לכל חלק צריך כלי'));
      expect(app.attempts.single['correct'], isFalse);
      // Slot 0: the first choice, slot 1: the second, slot 2: the third.
      for (var slot = 0; slot < 3; slot++) {
        for (var taps = 0; taps <= slot; taps++) {
          await tester.tap(find.byKey(Key('slot_$slot')));
          await tester.pump(const Duration(milliseconds: 50));
        }
      }
      await tester.tap(find.byKey(const Key('slotDone')));
      await tester.pump(const Duration(seconds: 10));
      expect(app.tts.spoken.last, contains('תזמורת'));
      expect(app.attempts, hasLength(1), reason: 'the same creation');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    });

    testWidgets('the board plays a key with the selected instrument', (
      tester,
    ) async {
      final app = MusicTestApp(progressWith(instrument: 'grand_piano'));
      await app.pump(tester);
      await app.openModule(tester, 'timbre');
      await tester.tap(find.byKey(const Key('timbrePlayWithIt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('board_flute')));
      await tester.pump();
      expect(app.midi.events.last, 'program ${MidiChannels.child} 73');
      expect(app.tts.spoken.last, 'חליל צד');
      await tester.tap(find.byKey(const Key('boardKey_0')));
      await tester.pump();
      expect(app.midi.notesOn(), [60]);
      await tester.pumpAndSettle();
    });
  });
}
