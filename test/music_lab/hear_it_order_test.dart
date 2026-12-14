import 'package:anastasia/core/midi/midi_service.dart';
import 'package:anastasia/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/music_test_app.dart';

/// The time of one speech in these tests.
const Duration speech = Duration(seconds: 2);

final AppLocalizations he = lookupAppLocalizations(const Locale('he'));

/// The app with all the modules open, the piano, and a voice that takes
/// [speech] for each line. Each line goes into the time line of the MIDI
/// commands as `say <text>`.
Future<MusicTestApp> startApp(WidgetTester tester) async {
  final app = MusicTestApp(
    progressWith(
      instrument: 'grand_piano',
      mastered: {
        'pitch',
        'rhythm',
        'timbre',
        'dynamics',
        'melody',
        'harmony',
        'form',
      },
    ),
  );
  await app.pump(tester);
  app.tts.speechTime = speech;
  app.tts.onSpeak = (text) => app.midi.events.add('say $text');
  return app;
}

bool isNote(String e) => e.startsWith('on ');

/// Checks the order of a demonstration with steps: for each line, the line,
/// then no note while the voice speaks it, then one or more notes.
Future<void> expectSteps(
  WidgetTester tester,
  MusicTestApp app,
  String button,
  List<String> lines,
) async {
  final start = app.midi.events.length;
  List<String> since() => app.midi.events.sublist(start);
  await tester.tap(find.byKey(Key(button)));
  await tester.pump();
  for (final line in lines) {
    await pumpUntil(tester, () => since().contains('say $line'));
    final at = since().indexOf('say $line');
    // The sound waits for the end of the speech.
    await tester.pump(speech - const Duration(milliseconds: 100));
    expect(since().sublist(at).where(isNote), isEmpty, reason: line);
    await pumpUntil(tester, () => since().sublist(at).any(isNote));
  }
  await tester.pump(const Duration(seconds: 20));
  // The time line: each line, then its notes. No line of a later step comes
  // before the notes of the step before it.
  final order = [
    for (final e in since())
      if (e.startsWith('say ')) e else if (isNote(e)) 'note',
  ];
  final steps = <String>[];
  for (final e in order) {
    if (e == 'note' && steps.isNotEmpty && steps.last == 'note') continue;
    steps.add(e);
  }
  expect(steps, [
    for (final line in lines) ...['say $line', 'note'],
  ]);
  await tester.pumpAndSettle();
}

void main() {
  group('Pitch: Hear it, one line for each part', () {
    final up = he.pitchElevatorUpLine('female');
    final down = he.pitchElevatorDownLine('female');

    Future<MusicTestApp> openHearIt(WidgetTester tester) async {
      final app = await startApp(tester);
      await app.openPitch(tester);
      await tester.tap(find.byKey(const Key('pitchHearIt')));
      await tester.pumpAndSettle();
      await tester.pump(speech);
      return app;
    }

    testWidgets('the elevator: up line, up notes, down line, down notes', (
      tester,
    ) async {
      final app = await openHearIt(tester);
      final start = app.midi.events.length;
      List<String> since() => app.midi.events.sublist(start);
      await tester.tap(find.byKey(const Key('hearElevator')));
      await tester.pump();
      expect(since().where((e) => !e.startsWith('all_off')), ['say $up']);
      // No note while the voice speaks.
      await tester.pump(speech - const Duration(milliseconds: 100));
      expect(since().where(isNote), isEmpty);
      await pumpUntil(tester, () => since().contains('say $down'));
      final at = since().indexOf('say $down');
      await tester.pump(speech - const Duration(milliseconds: 100));
      expect(since().sublist(at).where(isNote), isEmpty);
      await tester.pump(const Duration(seconds: 10));
      final order = [
        for (final e in since())
          if (e.startsWith('say '))
            e
          else if (e.startsWith('on ${MidiChannels.demo} '))
            int.parse(e.split(' ')[2]),
      ];
      expect(order, [
        'say $up',
        60, 62, 64, 65, 67, 69, 71, 72, //
        'say $down',
        71, 69, 67, 65, 64, 62, 60,
      ]);
      await tester.pumpAndSettle();
    });

    testWidgets('the bear and the bird: a line before each song', (
      tester,
    ) async {
      final app = await openHearIt(tester);
      await expectSteps(tester, app, 'hearAnimals', [
        he.pitchBearLine('female'),
        he.pitchBirdLine('female'),
      ]);
      final notes = app.midi.notesOn(MidiChannels.demo);
      expect(notes, hasLength(10));
    });

    testWidgets('leaving the screen stops the elevator', (tester) async {
      final app = await openHearIt(tester);
      final start = app.midi.events.length;
      await tester.tap(find.byKey(const Key('hearElevator')));
      await tester.pump(speech + const Duration(milliseconds: 900));
      expect(app.midi.notesOn(MidiChannels.demo), isNotEmpty);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      // The screen is closed. Its notes stopped, and no new note comes.
      expect(app.midi.events.last, 'all_off ${MidiChannels.drums}');
      final notes = app.midi.notesOn(MidiChannels.demo).length;
      await tester.pump(const Duration(seconds: 15));
      expect(app.midi.notesOn(MidiChannels.demo).length, notes);
      expect(app.midi.events.sublist(start), isNot(contains('say $down')));
    });

    testWidgets('a new demonstration stops the elevator', (tester) async {
      final app = await openHearIt(tester);
      await tester.tap(find.byKey(const Key('hearElevator')));
      await tester.pump(speech + const Duration(milliseconds: 900));
      final start = app.midi.events.length;
      List<String> since() => app.midi.events.sublist(start);
      await tester.tap(find.byKey(const Key('hearAnimals')));
      await tester.pump();
      expect(since(), contains('say ${he.pitchBearLine('female')}'));
      // The elevator plays no more notes while the voice speaks.
      await tester.pump(speech - const Duration(milliseconds: 100));
      expect(since().where(isNote), isEmpty);
      await tester.pump(const Duration(seconds: 20));
      expect(since(), isNot(contains('say $down')));
      await tester.pumpAndSettle();
    });
  });

  group('Hear it of the new modules, one line for each part', () {
    final cases = <(String, String, List<String>)>[
      (
        'harmony',
        'harmOneMany',
        [he.harmDemoOneManyLine1('female'), he.harmDemoOneManyLine2('female')],
      ),
      (
        'harmony',
        'harmMode',
        [he.harmDemoModeLine1('female'), he.harmDemoModeLine2('female')],
      ),
      (
        'harmony',
        'harmBass',
        [he.harmDemoBassLine1('female'), he.harmDemoBassLine2('female')],
      ),
      (
        'dynamics',
        'dynLoudSoft',
        [he.dynDemoLoudSoftLine1('female'), he.dynDemoLoudSoftLine2('female')],
      ),
      (
        'melody',
        'melRhythm',
        [he.melDemoRhythmLine1('female'), he.melDemoRhythmLine2('female')],
      ),
      (
        'melody',
        'melNotes',
        [he.melDemoNotesLine1('female'), he.melDemoNotesLine2('female')],
      ),
      (
        'form',
        'formQuestion',
        [
          he.formDemoQuestionLine1('female'),
          he.formDemoQuestionLine2('female'),
        ],
      ),
    ];
    for (final (module, button, lines) in cases) {
      testWidgets('$module: $button', (tester) async {
        final app = await startApp(tester);
        await app.openModule(tester, module);
        await tester.tap(find.byKey(Key('${module}HearIt')));
        await tester.pumpAndSettle();
        await tester.pump(speech);
        await expectSteps(tester, app, button, lines);
      });
    }
  });
}
