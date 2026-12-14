import 'package:anastasia/games/music_lab/ui/task_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/music_test_app.dart';

/// The modules with the shared screens of ML3, and their tasks.
const Map<String, List<String>> moduleTasks = {
  'timbre': [
    'which_instrument',
    'same_instrument',
    'which_family',
    'match_sound',
    'parade',
  ],
  'dynamics': ['loud_soft', 'louder_softer', 'accent', 'match_level', 'hill'],
  'melody': [
    'melody_contour',
    'what_changed',
    'which_tune',
    'finish_tune',
    'make_tune',
  ],
  'harmony': [
    'one_or_many',
    'major_minor',
    'same_chord',
    'match_chord',
    'chord_song',
  ],
  'form': [
    'same_new',
    'which_form',
    'question_answer',
    'finish_form',
    'build_form',
  ],
};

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
  return app;
}

/// The keys of the controls on the screen that the child can tap now.
List<Key> controlKeys(WidgetTester tester) {
  final finder = find
      .byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w is GestureDetector || w is Listener || w is FeltButton),
      )
      .hitTestable();
  final keys = <Key>{};
  for (final element in finder.evaluate()) {
    final key = element.widget.key!;
    // The star chip and the instrument chip open other screens. Other tests
    // check them.
    if (key == const Key('musicStarChip')) continue;
    if (key == const Key('instrumentChip')) continue;
    keys.add(key);
  }
  return keys.toList();
}

Future<void> closeScreen(WidgetTester tester) async {
  tester.state<NavigatorState>(find.byType(Navigator)).pop();
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

/// Taps each control of the screen, one after the other. The strict MIDI
/// fake fails the test on a note that would be silent. Returns the keys of
/// the controls that gave no sound and no voice.
Future<List<String>> tapEach(WidgetTester tester, MusicTestApp app) async {
  final mute = <String>[];
  for (final key in controlKeys(tester)) {
    // A tap can change the screen. Tap only the controls that are still there.
    final control = find.byKey(key).hitTestable();
    if (control.evaluate().isEmpty) continue;
    final notes = app.midi.events.where((e) => e.startsWith('on ')).length;
    final spoken = app.tts.spoken.length;
    await tester.tap(control.first, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(seconds: 3));
    final after = app.midi.events.where((e) => e.startsWith('on ')).length;
    if (after == notes && app.tts.spoken.length == spoken) {
      mute.add('$key');
    }
  }
  return mute;
}

int noteCount(MusicTestApp app) =>
    app.midi.events.where((e) => e.startsWith('on ')).length;

void main() {
  for (final MapEntry(key: module, value: tasks) in moduleTasks.entries) {
    group('$module: each screen sounds, and each control works', () {
      testWidgets('Hear it and Play with it', (tester) async {
        final app = await startApp(tester);
        await app.openModule(tester, module);
        for (final activity in ['HearIt', 'PlayWithIt']) {
          await tester.tap(find.byKey(Key('$module$activity')));
          await tester.pump(const Duration(seconds: 1));
          await tester.pump(const Duration(seconds: 1));
          final before = noteCount(app);
          final mute = await tapEach(tester, app);
          expect(
            noteCount(app),
            greaterThan(before),
            reason: '$module $activity: no note',
          );
          // Each control of these screens gives a sound or a voice line.
          expect(mute, isEmpty, reason: '$module $activity');
          await tester.pump(const Duration(seconds: 20));
          await closeScreen(tester);
        }
      });

      for (final task in tasks) {
        testWidgets('task $task', (tester) async {
          final app = await startApp(tester);
          await app.openModule(tester, module);
          await app.openTask(tester, task, after: Duration.zero);
          await tester.pump(const Duration(seconds: 8));
          // A create task (level 3) waits for the child. The other tasks play
          // a question at once.
          await tapEach(tester, app);
          expect(noteCount(app), greaterThan(0), reason: '$task: no note');
          await tester.pump(const Duration(seconds: 20));
          await closeScreen(tester);
        });
      }
    });
  }

  testWidgets('the capstone: each control works', (tester) async {
    final app = await startApp(tester);
    await app.openModule(tester, 'capstone');
    await tester.pump(const Duration(seconds: 2));
    await tapEach(tester, app);
    await tapEach(tester, app);
    expect(noteCount(app), greaterThan(0));
    await tester.pump(const Duration(seconds: 30));
    await closeScreen(tester);
  });
}
