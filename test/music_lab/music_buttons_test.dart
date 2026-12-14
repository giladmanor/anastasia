import 'package:anastasia/core/midi/midi_service.dart';
import 'package:anastasia/games/music_lab/coming_soon_screen.dart';
import 'package:anastasia/games/music_lab/music_lab_screen.dart';
import 'package:anastasia/games/music_lab/pitch/higher_lower_screen.dart';
import 'package:anastasia/games/music_lab/pitch/pitch_module_screen.dart';
import 'package:anastasia/games/music_lab/pitch/staircase_screen.dart';
import 'package:anastasia/games/music_lab/rhythm/calibration_screen.dart';
import 'package:anastasia/games/music_lab/rhythm/rhythm_module_screen.dart';
import 'package:anastasia/games/music_lab/ui/instrument_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/music_test_app.dart';

/// Each button of the music lab does its action. Each test runs with the
/// UI debug labels off and on: a tag must never block a control, and the
/// overlay must never loop.
///
/// Caution: a loop of microtasks also stops the timer of the test timeout.
/// Run the tests with a timeout of the process to find a hang.
void main() {
  final rhythm = musicData.rhythm;
  const timeout = Timeout(Duration(seconds: 60));

  int drums(MusicTestApp app) => app.midi.events
      .where((e) => e.startsWith('on ${MidiChannels.drums} '))
      .length;

  /// Defines [body] two times: with the debug labels off and on.
  void both(
    String name,
    Future<void> Function(WidgetTester tester, bool labels) body,
  ) {
    for (final labels in [false, true]) {
      testWidgets(
        '$name (debug labels ${labels ? 'on' : 'off'})',
        (tester) => body(tester, labels),
        timeout: timeout,
      );
    }
  }

  MusicTestApp pianoApp(bool labels) =>
      MusicTestApp(progressWith(instrument: 'grand_piano'), 0, labels);

  group('Music lab menu and hubs', () {
    both('the tiles open the modules, a locked tile speaks', (
      tester,
      labels,
    ) async {
      final app = pianoApp(labels);
      await app.pump(tester);
      await app.openMusicLab(tester);
      await tester.tap(find.byKey(const Key('musicModule_pitch')));
      await tester.pumpAndSettle();
      expect(find.byType(PitchModuleScreen), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('musicModule_rhythm')));
      await tester.pumpAndSettle();
      expect(find.byType(RhythmModuleScreen), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(MusicLabScreen), findsOneWidget);
      // A locked module speaks what it needs and opens nothing.
      final before = app.tts.spoken.length;
      await tester.tap(find.byKey(const Key('musicModule_form')));
      await tester.pumpAndSettle();
      expect(find.byType(MusicLabScreen), findsOneWidget);
      expect(app.tts.spoken.length, greaterThan(before));
    });

    both('"coming soon" speaks its text again', (tester, labels) async {
      final app = pianoApp(labels)..data = unbuiltData('timbre');
      await app.pump(tester);
      await app.openMusicLab(tester);
      await tester.tap(find.byKey(const Key('musicModule_timbre')));
      await tester.pumpAndSettle();
      expect(find.byType(ComingSoonScreen), findsOneWidget);
      final before = app.tts.spoken.length;
      await tester.tap(find.byKey(const Key('musicComingSoonSpeak')));
      await tester.pump();
      expect(app.tts.spoken.length, before + 1);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(MusicLabScreen), findsOneWidget);
    });

    both('the instrument picker has two steps and a back button', (
      tester,
      labels,
    ) async {
      final app = MusicTestApp(null, 0, labels);
      await app.pump(tester);
      await app.openPitch(tester);
      await tester.tap(find.byKey(const Key('pitchPlayWithIt')));
      await tester.pumpAndSettle();
      expect(find.byType(InstrumentPicker), findsOneWidget);
      await tester.tap(find.byKey(const Key('instrumentFamily_brass')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('instrument_trumpet')), findsOneWidget);
      // Back goes to the families, not out of the picker.
      await tester.tap(find.byType(BackButton).last);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('instrumentFamily_brass')), findsOneWidget);
      await tester.tap(find.byKey(const Key('instrumentFamily_brass')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('instrument_trumpet')));
      await tester.pumpAndSettle();
      expect(find.byType(StaircaseScreen), findsOneWidget);
      expect(app.stored.musicInstrument, 'trumpet');
    });
  });

  group('Hear it', () {
    both('each button of the pitch "Hear it" plays notes', (
      tester,
      labels,
    ) async {
      final app = pianoApp(labels);
      await app.pump(tester);
      await app.openPitch(tester);
      await tester.tap(find.byKey(const Key('pitchHearIt')));
      await tester.pumpAndSettle();
      for (final key in ['hearElevator', 'hearAnimals']) {
        final before = app.midi.notesOn(MidiChannels.demo).length;
        await tester.tap(find.byKey(Key(key)));
        await tester.pump(const Duration(seconds: 10));
        expect(
          app.midi.notesOn(MidiChannels.demo).length,
          greaterThan(before),
          reason: key,
        );
      }
    });

    both('each button of the rhythm "Hear it" plays the drum', (
      tester,
      labels,
    ) async {
      final app = MusicTestApp(null, 0, labels);
      await app.pump(tester);
      await app.openModule(tester, 'rhythm');
      await tester.tap(find.byKey(const Key('rhythmHearIt')));
      await tester.pumpAndSettle();
      for (final key in ['hearBall', 'hearTurtleRabbit', 'hearBlocks']) {
        final before = drums(app);
        await tester.tap(find.byKey(Key(key)));
        await tester.pump(const Duration(seconds: 15));
        expect(drums(app), greaterThan(before), reason: key);
      }
    });
  });

  group('Play with it', () {
    both('each control of the staircase works', (tester, labels) async {
      final app = pianoApp(labels);
      await app.pump(tester);
      await app.openPitch(tester);
      await tester.tap(find.byKey(const Key('pitchPlayWithIt')));
      await tester.pumpAndSettle();
      final steps = musicData.pitch.staircase.steps;
      await tester.tap(find.byKey(const Key('stairsStep_2')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(app.midi.notesOn().last, steps[2]);
      await tester.tap(find.byKey(const Key('stairsUp')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(app.midi.notesOn().last, steps[3]);
      await tester.tap(find.byKey(const Key('stairsDown')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(app.midi.notesOn().last, steps[2]);
      await tester.tap(find.byKey(const Key('stairsLeapUp')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(app.midi.notesOn().last, steps[2] + 12);
      await tester.tap(find.byKey(const Key('stairsLeapDown')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(app.midi.notesOn().last, steps[2]);
      // Each beats option changes the grid, also while the sequence plays.
      await tester.tap(find.byKey(const Key('sequenceCell_0_1')));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byKey(const Key('sequencePlay')));
      await tester.pump(const Duration(milliseconds: 500));
      for (final beats in [4, 16, 8]) {
        await tester.tap(find.byKey(Key('sequenceBeats_$beats')));
        await tester.pump(const Duration(seconds: 1));
        expect(find.byKey(Key('sequenceCell_${beats - 1}_0')), findsOne);
        expect(find.byKey(Key('sequenceCell_${beats}_0')), findsNothing);
      }
      await tester.tap(find.byKey(const Key('sequenceStop')));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const Key('sequencePlay')), findsOneWidget);
      // "Clear" empties the sequence: "play" then asks for notes.
      await tester.tap(find.byKey(const Key('sequenceClear')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('sequencePlay')));
      await tester.pump();
      expect(app.tts.spoken.last, 'קודם בחרי צלילים בטבלה.');
      expect(find.byKey(const Key('sequencePlay')), findsOneWidget);
      // The instrument chip opens the picker.
      await tester.tap(find.byKey(const Key('instrumentChip')));
      await tester.pumpAndSettle();
      expect(find.byType(InstrumentPicker), findsOneWidget);
      await tester.tap(find.byKey(const Key('instrumentFamily_brass')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('instrument_trumpet')));
      await tester.pump(const Duration(seconds: 3));
      expect(find.byType(StaircaseScreen), findsOneWidget);
      expect(app.midi.events, contains('program ${MidiChannels.child} 56'));
    });

    both('each control of the Beat Grid works', (tester, labels) async {
      final app = pianoApp(labels);
      await app.pump(tester);
      await app.openModule(tester, 'rhythm');
      await tester.tap(find.byKey(const Key('rhythmPlayWithIt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('gridCell_0_0')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(drums(app), 1);
      await tester.tap(find.byKey(const Key('gridPlay')));
      await tester.pump(const Duration(seconds: 3));
      final playing = drums(app);
      expect(playing, greaterThan(1));
      // The tempo dial changes the tempo while the grid plays.
      await tester.drag(
        find.byKey(const Key('tempoDial')),
        const Offset(200, 0),
      );
      await tester.pump(const Duration(seconds: 3));
      expect(drums(app), greaterThan(playing));
      await tester.tap(find.byKey(const Key('gridStop')));
      await tester.pump(const Duration(seconds: 1));
      final stopped = drums(app);
      await tester.pump(const Duration(seconds: 5));
      expect(drums(app), stopped);
      // The instrument option plays the cells on the child channel.
      await tester.tap(find.byKey(const Key('gridInstrument')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('gridCell_1_1')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(app.midi.notesOn().last, rhythm.gridNotes[1]);
      await tester.tap(find.byKey(const Key('gridDrums')));
      await tester.pump();
      // "Clear" empties the grid: "play" then plays no sound.
      await tester.tap(find.byKey(const Key('gridClear')));
      await tester.pump();
      final cleared = drums(app);
      await tester.tap(find.byKey(const Key('gridPlay')));
      await tester.pump(const Duration(seconds: 3));
      expect(drums(app), cleared);
      await tester.tap(find.byKey(const Key('gridStop')));
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('Pitch tasks', () {
    both('Higher or lower: the track, the keys, Enter, and replay', (
      tester,
      labels,
    ) async {
      final app = pianoApp(labels);
      await app.pump(tester);
      await app.openPitch(tester);
      await app.openTask(tester, 'higher_lower');
      await pumpUntil(tester, () => app.midi.notesOn().length == 2);
      await tester.pump(const Duration(seconds: 2));
      // "Hear again" plays the two notes again.
      await tester.tap(find.byKey(const Key('higherLowerReplay')));
      await pumpUntil(tester, () => app.midi.notesOn().length == 4);
      await tester.pump(const Duration(seconds: 2));
      // A tap on a stop moves the knob there and speaks the choice.
      final sign = find.byKey(const Key('higherLowerSign'));
      double knob() =>
          ((tester.widget<CustomPaint>(sign).painter)! as SignPainter).knob;
      expect(knob(), 0);
      await tester.tap(find.byKey(const Key('higherLowerStop_higher')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(knob(), -1);
      expect(app.tts.spoken.last, 'גבוה יותר');
      // The arrow keys move the knob, also after a tap on the track.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump(const Duration(milliseconds: 300));
      expect(knob(), 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump(const Duration(milliseconds: 300));
      expect(knob(), 1);
      // Enter checks the answer.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(app.attempts, hasLength(1));
      await tester.pump(const Duration(seconds: 5));
    });

    both('Up, down, or same: "try again" plays the notes again', (
      tester,
      labels,
    ) async {
      final app = pianoApp(labels);
      await app.pump(tester);
      await app.openPitch(tester);
      await app.openTask(tester, 'contour');
      await pumpUntil(tester, () => app.midi.notesOn().length == 3);
      await tester.pump(const Duration(seconds: 2));
      final notes = app.midi.notesOn();
      final answer = notes.last > notes.first
          ? 'up'
          : notes.last < notes.first
          ? 'down'
          : 'same';
      final wrong = answer == 'up' ? 'down' : 'up';
      await tester.tap(find.byKey(Key('contour_$wrong')));
      await tester.pump(const Duration(seconds: 8));
      expect(app.attempts.single['correct'], false);
      expect(find.byKey(const Key('taskRetry')), findsOneWidget);
      final before = app.midi.notesOn().length;
      await tester.tap(find.byKey(const Key('taskRetry')));
      await tester.pump(const Duration(seconds: 4));
      expect(app.midi.notesOn().length, before + 3);
      await tester.tap(find.byKey(Key('contour_$answer')));
      await tester.pump(const Duration(seconds: 5));
    });

    both('Find my note: "hear again" plays the target', (tester, labels) async {
      final app = pianoApp(labels);
      await app.pump(tester);
      await app.openPitch(tester);
      await app.openTask(tester, 'find_note');
      await pumpUntil(tester, () => app.midi.notesOn().isNotEmpty);
      await tester.pump(const Duration(seconds: 2));
      final target = app.midi.notesOn().last;
      await tester.tap(find.byKey(const Key('findReplay')));
      await tester.pump(const Duration(seconds: 2));
      expect(app.midi.notesOn().last, target);
      expect(app.midi.notesOn().length, 2);
    });

    both('Same tune: "hear again" plays the two tunes', (tester, labels) async {
      final app = pianoApp(labels);
      await app.pump(tester);
      await app.openPitch(tester);
      await app.openTask(tester, 'same_tune');
      await pumpUntil(tester, () => app.midi.notesOn().length == 6);
      await tester.pump(const Duration(seconds: 1));
      final notes = app.midi.notesOn();
      await tester.tap(find.byKey(const Key('sameTuneReplay')));
      await pumpUntil(tester, () => app.midi.notesOn().length == 12);
      expect(app.midi.notesOn().sublist(6), notes);
      await tester.pump(const Duration(seconds: 2));
    });

    both('Play it back: "hear again" and the tone circle', (
      tester,
      labels,
    ) async {
      final app = pianoApp(labels);
      await app.pump(tester);
      await app.openPitch(tester);
      await app.openTask(tester, 'tune_memory');
      await pumpUntil(tester, () => app.midi.notesOn().length == 3);
      await tester.pump(const Duration(seconds: 1));
      final heard = app.midi.notesOn();
      await tester.tap(find.byKey(const Key('memoryReplay')));
      await pumpUntil(tester, () => app.midi.notesOn().length == 6);
      expect(app.midi.notesOn().sublist(3), heard);
      await tester.pump(const Duration(seconds: 1));
      // A field of the tone circle sounds on the pointer down.
      final fields = musicData.pitch.tasks.memory.fields;
      final index = fields.indexOf(heard.first);
      await tester.tap(find.byKey(Key('memoryField_$index')));
      await tester.pump();
      expect(app.midi.notesOn().last, heard.first);
      await tester.pump(const Duration(seconds: 3));
    });
  });

  group('Rhythm tasks', () {
    both('Which blocks match: "hear again" plays the pattern', (
      tester,
      labels,
    ) async {
      final app = MusicTestApp(null, 0, labels);
      await app.pump(tester);
      await app.openModule(tester, 'rhythm');
      await app.openTask(tester, 'blocks');
      await tester.pump(const Duration(seconds: 8));
      final before = drums(app);
      expect(before, greaterThan(0));
      await tester.tap(find.byKey(const Key('blocksReplay')));
      await tester.pump(const Duration(seconds: 8));
      expect(drums(app), before * 2);
    });

    both('Faster or slower: "hear again" plays the beats', (
      tester,
      labels,
    ) async {
      final app = MusicTestApp(null, 0, labels);
      await app.pump(tester);
      await app.openModule(tester, 'rhythm');
      await app.openTask(tester, 'tempo');
      await tester.pump(const Duration(seconds: 15));
      final before = drums(app);
      expect(before, greaterThan(0));
      await tester.tap(find.byKey(const Key('tempoReplay')));
      await tester.pump(const Duration(seconds: 15));
      expect(drums(app), before * 2);
    });

    both('Echo me: "try again" plays the rhythm again', (tester, labels) async {
      final app = MusicTestApp(null, 0, labels);
      await app.pump(tester);
      await app.openModule(tester, 'rhythm');
      await app.openTask(tester, 'echo');
      await pumpUntil(tester, () => app.tts.spoken.last == 'תורך!');
      await tester.pump();
      await tester.tap(find.byKey(const Key('drumPad')));
      await tester.pump(const Duration(seconds: 11));
      expect(find.byKey(const Key('taskRetry')), findsOneWidget);
      final before = drums(app);
      await tester.tap(find.byKey(const Key('taskRetry')));
      await tester.pump(const Duration(seconds: 8));
      expect(drums(app), greaterThan(before));
    });

    both('the dragon: play and undo', (tester, labels) async {
      final app = MusicTestApp(null, 0, labels);
      await app.pump(tester);
      await app.openModule(tester, 'rhythm');
      await app.openTask(tester, 'dragon');
      await tester.tap(find.byKey(const Key('dragonLong')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('dragonShort')));
      await tester.pump();
      final added = drums(app);
      expect(added, 2);
      await tester.tap(find.byKey(const Key('dragonPlay')));
      await tester.pump(const Duration(seconds: 4));
      expect(drums(app), added + 2);
      await tester.tap(find.byKey(const Key('dragonUndo')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('dragonUndo')));
      await tester.pump();
      // With no notes, "play" does nothing.
      final empty = drums(app);
      await tester.tap(find.byKey(const Key('dragonPlay')));
      await tester.pump(const Duration(seconds: 2));
      expect(drums(app), empty);
    });

    both('the drum check: "ready" opens it, then starts the clicks', (
      tester,
      labels,
    ) async {
      final app = MusicTestApp(null, null, labels);
      await app.pump(tester);
      await app.openModule(tester, 'rhythm');
      await app.openTask(tester, 'tap_beat');
      await tester.tap(find.byKey(const Key('rhythmReady')));
      await tester.pumpAndSettle();
      expect(find.byType(CalibrationScreen), findsOneWidget);
      await tester.tap(find.byKey(const Key('rhythmReady')));
      await tester.pump(const Duration(seconds: 3));
      expect(drums(app), greaterThan(0));
      await tester.pump(const Duration(seconds: 10));
      // Too few taps: the drum check asks again and stays open.
      expect(find.byType(CalibrationScreen), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(CalibrationScreen), findsNothing);
    });
  });
}
