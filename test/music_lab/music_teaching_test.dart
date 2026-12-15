import 'package:anastasia/core/midi/midi_service.dart';
import 'package:anastasia/games/music_lab/logic/rhythm.dart';
import 'package:anastasia/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/music_test_app.dart';
import 'hear_it_order_test.dart' show expectSteps, isNote, speech, startApp;

final AppLocalizations he = lookupAppLocalizations(const Locale('he'));

/// The activities that follow the methods of real music classes (brief,
/// section 13.2, `docs/pedagogy/music_teaching.md`): sol and mi, the body
/// moves, the rhythm syllables, the animal orchestra, the surprise, the
/// drone, and the rondo.
void main() {
  test('the Kodály syllables of a pattern', () {
    const syllables = RhythmSyllables(
      quarter: 'ta',
      eighth: 'ti',
      half: 'ta-a',
      rest: 'sh',
    );
    expect(syllables.of([2, 1, 1, 4, -2]), ['ta', 'ti', 'ti', 'ta-a', 'sh']);
    expect(syllables.spoken([2, 1, 1, 2, 2]), 'ta, ti-ti, ta, ta');
    // A single eighth note stays alone.
    expect(syllables.spoken([1, 2, 1]), 'ti, ta, ti');
    final data = musicData.rhythm;
    expect(data.syllables.quarter, 'טָה');
    expect(data.moves, BodyMove.values);
    expect(data.moveBeats, 8);
  });

  Future<MusicTestApp> openHearIt(WidgetTester tester, String module) async {
    final app = await startApp(tester);
    await app.openModule(tester, module);
    await tester.tap(find.byKey(Key('${module}HearIt')));
    await tester.pumpAndSettle();
    await tester.pump(speech);
    return app;
  }

  testWidgets('pitch: sol and mi with the body, then the chant', (
    tester,
  ) async {
    final app = await openHearIt(tester, 'pitch');
    await expectSteps(tester, app, 'hearSolMi', [
      he.pitchSolMiHighLine('female', 'סול'),
      he.pitchSolMiLowLine('female', 'מי'),
      he.pitchSolMiChantLine('female'),
    ]);
    final chant = musicData.pitch.hearIt.solMiChant;
    final notes = app.midi.notesOn(MidiChannels.demo);
    expect(notes, [67, 64, ...chant]);
  });

  testWidgets('harmony: the drone, then a tune over the drone', (tester) async {
    final app = await openHearIt(tester, 'harmony');
    await expectSteps(tester, app, 'harmDrone', [
      he.harmDemoDroneLine1('female'),
      he.harmDemoDroneLine2('female'),
    ]);
    // The drone (do and sol) sounds two times on the bass channel.
    expect(app.midi.notesOn(MidiChannels.bass), [48, 55, 48, 55]);
    expect(
      app.midi.notesOn(MidiChannels.child),
      hasLength(musicData.harmony.hearDroneTune.length),
    );
  });

  testWidgets('form: the rondo plays five phrases', (tester) async {
    final app = await openHearIt(tester, 'form');
    await expectSteps(tester, app, 'formRondo', [
      he.formDemoRondoLine('female'),
    ]);
    final phrases = [
      for (final id in musicData.form.hearRondo) musicData.form.phrase(id),
    ];
    expect(
      app.midi.notesOn(MidiChannels.child),
      hasLength(phrases.fold<int>(0, (n, p) => n + p.notes.length)),
    );
  });

  testWidgets('dynamics: the surprise ends with a loud chord', (tester) async {
    final app = await openHearIt(tester, 'dynamics');
    final start = app.midi.events.length;
    await tester.tap(find.byKey(const Key('dynSurprise')));
    await tester.pump(const Duration(seconds: 40));
    final events = app.midi.events.sublist(start);
    final config = musicData.dynamics;
    final says = [
      for (final e in events)
        if (e.startsWith('say ')) e.substring(4),
    ];
    expect(says, [
      he.dynDemoSurpriseLine1('female'),
      he.dynDemoSurpriseLine2('female'),
      he.dynDemoSurpriseLine3('female'),
    ]);
    final ons = [
      for (final e in events)
        if (e.startsWith('on ${MidiChannels.demo} ')) e.split(' '),
    ];
    final tune = config.surpriseTune;
    // The full tune, the tune without its last note, then the chord.
    expect(ons, hasLength(tune.length * 2 - 1 + config.surpriseChord.length));
    final velocities = [for (final on in ons) int.parse(on[3])];
    expect(velocities.first, config.surpriseSoft);
    expect(velocities[tune.length], config.surpriseSofter);
    expect(velocities.last, config.surpriseLoud);
    expect([
      for (final on in ons.skip(ons.length - 5)) int.parse(on[2]),
    ], config.surpriseChord);
    // The last line comes after the chord.
    expect(events.lastIndexWhere(isNote), lessThan(events.length));
    await tester.pumpAndSettle();
  });

  testWidgets('timbre: each animal of the story plays its instrument', (
    tester,
  ) async {
    final app = await openHearIt(tester, 'timbre');
    final start = app.midi.events.length;
    await tester.tap(find.byKey(const Key('timbreStory')));
    await tester.pump(const Duration(seconds: 5));
    // The stage shows the animals while the story plays.
    expect(find.byKey(const Key('storyCharacter_0')), findsOneWidget);
    await tester.pump(const Duration(seconds: 60));
    final events = app.midi.events.sublist(start);
    final story = musicData.timbre.story;
    final says = [
      for (final e in events)
        if (e.startsWith('say ')) e.substring(4),
    ];
    expect(says, [
      he.timbreStoryIntro('female'),
      for (final c in story) c.line,
    ]);
    // Each line comes before the notes of its animal.
    final notes = app.midi.notesOn(MidiChannels.demo);
    expect(notes, hasLength(story.fold<int>(0, (n, c) => n + c.tune.length)));
    await tester.pumpAndSettle();
  });

  testWidgets('rhythm: the body moves keep the beat', (tester) async {
    final app = await openHearIt(tester, 'rhythm');
    final start = app.midi.events.length;
    await tester.tap(find.byKey(const Key('hearMove')));
    await tester.pump(const Duration(seconds: 40));
    final events = app.midi.events.sublist(start);
    final says = [
      for (final e in events)
        if (e.startsWith('say ')) e.substring(4),
    ];
    expect(says, [
      he.rhythmMoveIntro('female'),
      he.rhythmMoveClap('female'),
      he.rhythmMovePat('female'),
      he.rhythmMoveMarch('female'),
      he.rhythmMoveStamp('female'),
    ]);
    final config = musicData.rhythm;
    expect(
      app.midi.notesOn(MidiChannels.drums),
      hasLength(config.moves.length * config.moveBeats),
    );
    await tester.pumpAndSettle();
  });

  testWidgets('rhythm: the blocks show and speak the syllables', (
    tester,
  ) async {
    final app = await openHearIt(tester, 'rhythm');
    await tester.tap(find.byKey(const Key('hearBlocks')));
    await tester.pump(const Duration(seconds: 30));
    final config = musicData.rhythm;
    expect(find.byKey(const Key('syllable_0')), findsOneWidget);
    expect(find.text(config.syllables.quarter), findsWidgets);
    expect(
      app.tts.spoken,
      containsAllInOrder([
        he.rhythmSyllablesLine('female'),
        config.syllables.spoken(config.hearPattern),
      ]),
    );
    // The pattern plays two times.
    expect(
      app.midi.notesOn(MidiChannels.drums),
      hasLength(2 * noteCount(config.hearPattern)),
    );
    await tester.pumpAndSettle();
  });
}
