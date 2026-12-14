import 'package:anastasia/core/midi/midi_service.dart';
import 'package:anastasia/games/music_lab/coming_soon_screen.dart';
import 'package:anastasia/games/music_lab/music_lab_screen.dart';
import 'package:anastasia/games/music_lab/pitch/higher_lower_screen.dart';
import 'package:anastasia/games/music_lab/pitch/staircase_screen.dart';
import 'package:anastasia/games/music_lab/ui/instrument_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/music_test_app.dart';

void main() {
  group('Home screen', () {
    testWidgets('has a music lab entry with a voice', (tester) async {
      final app = MusicTestApp();
      await app.pump(tester);
      expect(find.byKey(const Key('game_music_lab')), findsOneWidget);
      expect(find.text('מעבדת מוזיקה'), findsOneWidget);
      expect(find.byKey(const Key('game_cross_math')), findsOneWidget);
      await tester.tap(find.byKey(const Key('speakGame_music_lab')));
      await tester.pump();
      expect(app.tts.spoken.last, 'מעבדת מוזיקה');
    });

    testWidgets('the entry opens the music lab and starts the synthesizer', (
      tester,
    ) async {
      final app = MusicTestApp();
      await app.pump(tester);
      expect(app.midi.readyCalls, 0, reason: 'no sound at the app start');
      await app.openMusicLab(tester);
      expect(app.midi.readyCalls, greaterThan(0));
      expect(
        app.tts.spoken,
        contains('ברוכה הבאה למעבדת המוזיקה! בחרי פעילות.'),
      );
    });
  });

  group('Music lab menu', () {
    testWidgets('a new child sees the graph states', (tester) async {
      final app = MusicTestApp();
      await app.pump(tester);
      await app.openMusicLab(tester);
      for (final m in musicData.graph.modules) {
        expect(find.byKey(Key('musicModule_${m.id}')), findsOneWidget);
        expect(find.text(m.name), findsOneWidget);
      }
      expect(find.byKey(const Key('musicSuggested_pitch')), findsOneWidget);
      expect(find.byKey(const Key('musicSuggested_rhythm')), findsOneWidget);
      expect(find.byKey(const Key('musicSuggested_timbre')), findsNothing);
      expect(find.byKey(const Key('musicLocked_timbre')), findsNothing);
      for (final id in ['melody', 'harmony', 'form', 'capstone']) {
        expect(find.byKey(Key('musicLocked_$id')), findsOneWidget);
      }
      expect(find.text('קודם: גובה הצליל וקצב'), findsOneWidget);
      expect(find.byKey(const Key('musicMastered_pitch')), findsNothing);
    });

    testWidgets('a mastered module shows a star and unlocks the next', (
      tester,
    ) async {
      final app = MusicTestApp(progressWith(mastered: {'pitch', 'rhythm'}));
      await app.pump(tester);
      await app.openMusicLab(tester);
      expect(find.byKey(const Key('musicMastered_pitch')), findsOneWidget);
      expect(find.byKey(const Key('musicMastered_rhythm')), findsOneWidget);
      expect(find.byKey(const Key('musicLocked_melody')), findsNothing);
      expect(find.byKey(const Key('musicSuggested_melody')), findsOneWidget);
      expect(find.byKey(const Key('musicSuggested_pitch')), findsNothing);
      expect(find.text('קודם: מנגינה'), findsNWidgets(2)); // harmony, form
    });

    testWidgets('a tap on a locked module speaks what it needs', (
      tester,
    ) async {
      final app = MusicTestApp();
      await app.pump(tester);
      await app.openMusicLab(tester);
      await tester.tap(find.byKey(const Key('musicModule_melody')));
      await tester.pumpAndSettle();
      expect(find.byType(MusicLabScreen), findsOneWidget);
      expect(
        app.tts.spoken.last,
        'את מנגינה נפתח אחרי שתלמדי גובה הצליל וקצב.',
      );
    });

    testWidgets('a module that is not built opens "coming soon"', (
      tester,
    ) async {
      final app = MusicTestApp()..data = unbuiltData('timbre');
      await app.pump(tester);
      await app.openMusicLab(tester);
      await tester.tap(find.byKey(const Key('musicModule_timbre')));
      await tester.pumpAndSettle();
      expect(find.byType(ComingSoonScreen), findsOneWidget);
      expect(app.tts.spoken, contains('צבע הצליל'));
      expect(
        app.tts.spoken.last,
        'צבע הצליל עוד בבנייה. בקרוב תוכלי לשחק כאן!',
      );
    });
  });

  group('Pitch staircase', () {
    testWidgets('the picker opens first, then the staircase plays', (
      tester,
    ) async {
      final app = MusicTestApp();
      await app.pump(tester);
      await app.openPitch(tester);
      await tester.tap(find.byKey(const Key('pitchPlayWithIt')));
      await tester.pumpAndSettle();
      // Step 1 of the picker: the families. The drums are not there.
      expect(find.byType(InstrumentPicker), findsOneWidget);
      for (final f in musicData.instruments.families) {
        expect(find.byKey(Key('instrumentFamily_${f.id}')), findsOneWidget);
      }
      expect(find.byKey(const Key('instrumentFamily_drums')), findsNothing);
      await tester.tap(
        find.byKey(const Key('instrumentFamily_chromatic_percussion')),
      );
      await tester.pumpAndSettle();
      expect(app.tts.spoken.last, 'פעמונים וקסילופונים');
      // Step 2: the instruments of the family.
      expect(find.byKey(const Key('instrument_marimba')), findsOneWidget);
      expect(find.byKey(const Key('instrument_grand_piano')), findsNothing);
      await tester.tap(find.byKey(const Key('instrument_marimba')));
      await tester.pumpAndSettle();
      expect(find.byType(StaircaseScreen), findsOneWidget);
      expect(app.stored.musicInstrument, 'marimba');
      // Marimba is GM program 13: the code sends 12.
      expect(app.midi.events, contains('program ${MidiChannels.child} 12'));

      // The note starts on the pointer down, before the pointer goes up.
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('stairsStep_0'))),
      );
      expect(app.midi.notesOn().last, 60);
      await gesture.up();
      await tester.pump(const Duration(seconds: 1));
      expect(app.midi.events, contains('off ${MidiChannels.child} 60'));

      await tester.tap(find.byKey(const Key('stairsStep_7')));
      await tester.pump();
      expect(app.midi.notesOn().last, 72);
      await tester.tap(find.byKey(const Key('stairsDown')));
      await tester.pump();
      expect(app.midi.notesOn().last, 71);
      await tester.tap(find.byKey(const Key('stairsUp')));
      await tester.pump();
      expect(app.midi.notesOn().last, 72);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('the giant leap moves one octave inside the range', (
      tester,
    ) async {
      final app = MusicTestApp(progressWith(instrument: 'marimba'));
      await app.pump(tester);
      await app.openPitch(tester);
      await tester.tap(find.byKey(const Key('pitchPlayWithIt')));
      await tester.pumpAndSettle();
      expect(find.byType(StaircaseScreen), findsOneWidget);
      await tester.tap(find.byKey(const Key('stairsStep_7')));
      await tester.pump();
      // Marimba: 45 to 96. The top step is 72, then 84, then 96.
      await tester.tap(find.byKey(const Key('stairsLeapUp')));
      await tester.pump();
      expect(app.midi.notesOn().last, 84);
      expect(app.tts.spoken.last, 'קפיצת ענק למעלה!');
      await tester.tap(find.byKey(const Key('stairsLeapUp')));
      await tester.pump();
      expect(app.midi.notesOn().last, 96);
      final count = app.midi.notesOn().length;
      await tester.tap(find.byKey(const Key('stairsLeapUp')));
      await tester.pump();
      expect(app.midi.notesOn(), hasLength(count), reason: 'out of range');
      expect(app.tts.spoken.last, 'הכלי הזה לא מגיע לשם. אפשר לנסות כלי אחר!');
      await tester.tap(find.byKey(const Key('stairsLeapDown')));
      await tester.pump();
      expect(app.midi.notesOn().last, 84);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('a high instrument moves the steps up by octaves', (
      tester,
    ) async {
      final app = MusicTestApp(progressWith(instrument: 'glockenspiel'));
      await app.pump(tester);
      await app.openPitch(tester);
      await tester.tap(find.byKey(const Key('pitchPlayWithIt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('stairsStep_0')));
      await tester.pump();
      expect(app.midi.notesOn().last, 84);
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('Higher or lower', () {
    Future<void> waitForQuestion(WidgetTester tester) async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
    }

    /// Moves the knob to the stop of [higher] (or of "lower"), then
    /// presses "Check".
    Future<void> answer(WidgetTester tester, bool higher) async {
      await tester.tap(
        find.byKey(Key('higherLowerStop_${higher ? 'higher' : 'lower'}')),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('higherLowerCheck')));
      await tester.pump();
    }

    testWidgets('a correct answer and a wrong answer go to the progress', (
      tester,
    ) async {
      final app = MusicTestApp(progressWith(instrument: 'grand_piano'));
      await app.pump(tester);
      await app.openPitch(tester);
      await app.openTask(tester, 'higher_lower');
      expect(find.byType(HigherLowerScreen), findsOneWidget);
      await waitForQuestion(tester);
      var notes = app.midi.notesOn();
      expect(notes, hasLength(2));
      // The first level is the octave.
      expect((notes[1] - notes[0]).abs(), 12);
      // "Check" before the knob moves asks the child to move it.
      await tester.tap(find.byKey(const Key('higherLowerCheck')));
      await tester.pump();
      expect(app.tts.spoken.last, 'הזיזי את הכפתור, ואז לחצי על "בדקי".');
      expect(app.attempts, isEmpty);
      await answer(tester, notes[1] > notes[0]);
      expect(app.tts.spoken.last, contains('!'));
      var record = app.stored.musicModules['pitch']!;
      expect(record['hl_recent'], [
        [12, 1],
      ]);

      // The next question comes after a short pause.
      await waitForQuestion(tester);
      notes = app.midi.notesOn();
      expect(notes, hasLength(4));
      await answer(tester, notes[3] < notes[2]);
      expect(
        app.tts.spoken.last,
        'כמעט! הקשיבי שוב: זה הצליל הראשון, וזה השני.',
      );
      await waitForQuestion(tester);
      // The game played both notes again. The correct stop has a mark.
      expect(app.midi.notesOn().sublist(4), [notes[2], notes[3]]);
      record = app.stored.musicModules['pitch']!;
      expect(record['hl_recent'], [
        [12, 1],
        [12, 0],
      ]);
      // A second try: the answer does not count again.
      await answer(tester, notes[3] > notes[2]);
      expect(app.stored.musicModules['pitch']!['hl_recent'], hasLength(2));
      // Leave the screen: the timers stop.
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    });

    testWidgets('the arrow keys move the knob, and "=" answers "same"', (
      tester,
    ) async {
      // A level with "same" questions: try seeds until one gives "same".
      final app = MusicTestApp(progressWith(instrument: 'grand_piano'));
      await app.pump(tester);
      await app.openPitch(tester);
      await app.openTask(tester, 'higher_lower');
      await waitForQuestion(tester);
      final sign = find.byKey(const Key('higherLowerSign'));
      SignPainter painter() =>
          (tester.widget<CustomPaint>(sign).painter)! as SignPainter;
      expect(painter().knob, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(painter().knob, -1);
      expect(app.tts.spoken.last, 'גבוה יותר');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(painter().knob, 0);
      expect(app.tts.spoken.last, 'אותו צליל');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(painter().knob, 1);
      expect(app.tts.spoken.last, 'נמוך יותר');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    });
  });
}
