import 'dart:io';

import 'dart:math';

import 'package:anastasia/core/midi/midi_service.dart';
import 'package:anastasia/games/music_lab/harmony/harmony_module_screen.dart';
import 'package:anastasia/games/music_lab/harmony/harmony_tasks.dart';
import 'package:anastasia/games/music_lab/logic/harmony.dart';
import 'package:anastasia/games/music_lab/logic/music_data_errors.dart';
import 'package:anastasia/games/music_lab/music_lab_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/music_test_app.dart';

final HarmonyConfig config = musicData.harmony;

MusicTestApp harmonyApp() => MusicTestApp(
  progressWith(
    mastered: {'pitch', 'rhythm', 'melody'},
    instrument: 'grand_piano',
  ),
);

/// The notes that started on [channel] at the same time as the last note
/// on it (the last chord).
List<int> lastChord(MusicTestApp app, int channel) {
  final ons = [
    for (final e in app.midi.events)
      if (e.startsWith('on $channel ')) int.parse(e.split(' ')[2]),
  ];
  return ons.sublist(ons.length - 3);
}

void main() {
  group('HarmonyConfig', () {
    test('reads the data of the repository', () {
      expect(config.chords.map((c) => c.id), ['home', 'four', 'five', 'six']);
      expect(config.taskBars, hasLength(4));
      expect(config.mastery.task, HarmonyTasks.majorMinor);
      for (final id in [config.chordInstrument, config.bassInstrument]) {
        expect(musicData.instruments.instrument(id), isNotNull, reason: id);
      }
    });

    test('each bar of "Find the chord" has wrong pads for each step', () {
      final r = Random(1);
      for (var i = 0; i < 30; i++) {
        for (final count in config.matchOptions) {
          final q = matchChordQuestion(config, count, r);
          expect(q.options, hasLength(count));
          expect(q.options[q.answer].id, q.bar.chord);
          for (var o = 0; o < count; o++) {
            if (o == q.answer) continue;
            final pcs = q.options[o].pitchClasses;
            expect(q.bar.notes.every((n) => pcs.contains(n.key % 12)), isFalse);
          }
        }
      }
    });

    test('a bar of "Find the chord" with a wrong note is an error', () {
      final text = File(harmonyAsset).readAsStringSync().replaceFirst(
        'notes: [[60, 2], [64, 2], [67, 2], [64, 2]]',
        'notes: [[61, 2], [64, 2], [67, 2], [64, 2]]',
      );
      expect(
        () => HarmonyConfig.parse(text),
        throwsA(
          isA<MusicDataException>().having(
            (e) => e.errors.single,
            'error',
            contains('each note must be a note of the chord'),
          ),
        ),
      );
    });
  });

  group('harmony questions', () {
    test('triads', () {
      expect(triad(60, major: true), [60, 64, 67]);
      expect(triad(60, major: false), [60, 63, 67]);
    });

    test('"Same chord?" follows the change of the step', () {
      final r = Random(4);
      for (var i = 0; i < 40; i++) {
        final q = sameChordQuestion(config.sameRoots, 0, 0, r);
        expect(q.second.first, q.first.first);
        expect(q.answer, 1);
        final far = sameChordQuestion(config.sameRoots, 7, 0, r);
        expect((far.second.first - far.first.first).abs(), 7);
      }
      expect(sameChordQuestion(config.sameRoots, 7, 1, r).answer, 0);
    });

    test('"One or many?" plays a note of the chord', () {
      final r = Random(2);
      for (var i = 0; i < 20; i++) {
        final q = oneOrManyQuestion([60, 64, 67], r);
        expect(q.notes.every([60, 64, 67].contains), isTrue);
        expect(q.answer, q.notes.length > 1 ? 1 : 0);
      }
    });

    test('checkChordSong', () {
      final home = config.chord('home');
      final five = config.chord('five');
      final bars = config.taskBars;
      expect(checkChordSong([home, home, home, home], bars, 'home'), (
        ChordSongCheck.ok,
        null,
      ));
      expect(
        checkChordSong([home, five, home, home], bars, 'home').$1,
        ChordSongCheck.ok,
      );
      expect(checkChordSong([five, home, home, home], bars, 'home'), (
        ChordSongCheck.misfit,
        0,
      ));
      expect(checkChordSong([home, null, home, home], bars, 'home'), (
        ChordSongCheck.empty,
        1,
      ));
      expect(
        checkChordSong(
          [home, home, home, config.chord('four')],
          bars,
          'home',
        ).$1,
        ChordSongCheck.end,
      );
    });
  });

  group('Harmony UI', () {
    testWidgets('"Happy or sad?": the correct answer gives a star', (
      tester,
    ) async {
      final app = harmonyApp();
      await app.pump(tester);
      await app.openModule(tester, 'harmony');
      expect(find.byType(HarmonyModuleScreen), findsOneWidget);
      await app.openTask(tester, HarmonyTasks.majorMinor);
      await tester.pump(const Duration(seconds: 4));
      final chord = lastChord(app, MidiChannels.harmony)..sort();
      final major = chord[1] - chord[0] == 4;
      await tester.tap(find.byKey(Key('choice_${major ? 0 : 1}')));
      await tester.pump();
      expect(app.attempts.single['module'], 'harmony');
      expect(app.attempts.single['correct'], isTrue);
      await tester.pump(const Duration(seconds: 8));
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    });

    testWidgets('"Find the chord": a pad plays the bar with its chord', (
      tester,
    ) async {
      final app = harmonyApp();
      await app.pump(tester);
      await app.openModule(tester, 'harmony');
      await app.openTask(tester, HarmonyTasks.matchChord);
      await tester.pump(const Duration(seconds: 5));
      // The tune of the bar tells the chord.
      final tune = app.midi.notesOn().take(4).toSet();
      final correct = config.matchBars
          .firstWhere(
            (b) => b.notes.map((n) => n.key).toSet().containsAll(tune),
          )
          .chord;
      expect(
        app.midi.notesOn(MidiChannels.bass).last,
        config.chord(correct).bass,
      );
      final pad = find.byWidgetPredicate(
        (w) => w is ChordPadView && w.pad.id == correct,
      );
      await tester.tap(pad);
      await tester.pump(const Duration(seconds: 4));
      await tester.tap(find.byKey(const Key('choiceCheck')));
      await tester.pump();
      expect(app.attempts.single['correct'], isTrue);
      expect(app.stored.musicModules['harmony']!['passed'], ['match_chord']);
      await tester.pump(const Duration(seconds: 8));
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    });

    testWidgets('"Chords for a song": the home chord on each bar fits', (
      tester,
    ) async {
      final app = harmonyApp();
      await app.pump(tester);
      await app.openModule(tester, 'harmony');
      await app.openTask(tester, HarmonyTasks.chordSong);
      await tester.pump(const Duration(seconds: 1));
      for (var slot = 0; slot < 4; slot++) {
        await tester.tap(find.byKey(Key('slot_$slot')));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.tap(find.byKey(const Key('slotDone')));
      await tester.pump(const Duration(seconds: 15));
      expect(app.attempts.single['correct'], isTrue);
      expect(app.tts.spoken.last, contains('שיר יפה'));
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    });

    testWidgets('a chord pad plays its chord and its bass at once', (
      tester,
    ) async {
      final app = harmonyApp();
      await app.pump(tester);
      await app.openModule(tester, 'harmony');
      await tester.tap(find.byKey(const Key('harmonyPlayWithIt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('chordPad_four')));
      await tester.pump();
      final four = config.chord('four');
      expect(app.midi.notesOn(MidiChannels.harmony), four.notes);
      expect(app.midi.notesOn(MidiChannels.bass), [four.bass]);
      await tester.tap(find.byKey(const Key('harmonyBass')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('chordPad_home')));
      await tester.pump();
      expect(app.midi.notesOn(MidiChannels.bass), [four.bass]);
      await tester.pumpAndSettle();
    });
  });
}
