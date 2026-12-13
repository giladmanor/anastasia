// Makes screenshots of the music lab at the size of the Tab A9+ (1920 ×
// 1200, pixel ratio 1.5), with a real font and no debug banner.
//
// Run: flutter test tools/screenshots/music_screenshots_test.dart
//   --dart-define=SHOTS=/path/to/folder
//
// The test loads the Hebrew system font of macOS (see
// hint_screenshots_test.dart). It is not part of `flutter test`.
import 'dart:convert';

import 'package:anastasia/app/app.dart';
import 'package:anastasia/core/midi/latency_store.dart';
import 'package:anastasia/core/midi/midi_scope.dart';
import 'package:anastasia/core/midi/music_clock.dart';
import 'package:anastasia/core/profiles/profile.dart';
import 'package:anastasia/core/progress/profile_progress.dart';
import 'package:anastasia/core/progress/progress_repository.dart';
import 'package:anastasia/core/progress/progress_scope.dart';
import 'package:anastasia/core/tts/tts_scope.dart';
import 'package:anastasia/games/music_lab/music_lab_data.dart';
import 'package:anastasia/games/music_lab/music_lab_screen.dart';
import 'package:anastasia/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../test/support/fake_midi.dart';
import '../../test/support/fake_tts.dart';
import '../../test/support/music_files.dart';
import 'hint_screenshots_test.dart' show Shooter, loadFonts, shotTheme;

const ChildProfile girl = ChildProfile(
  id: 'shot',
  name: 'נועה',
  gender: Gender.female,
);

Future<void> pumpLab(WidgetTester tester, ProfileProgress progress) async {
  tester.view.physicalSize = const Size(1920, 1200);
  tester.view.devicePixelRatio = 1.5;
  final start = tester.binding.clock.now();
  final tts = FakeTtsService();
  await tts.checkVoice();
  await tester.pumpWidget(
    RepaintBoundary(
      key: Shooter.frame,
      child: TtsScope(
        tts: tts,
        child: MidiScope(
          midi: RecordingMidiService(),
          child: MusicLabScope(
            data: Future.value(loadMusicLabFiles()),
            clock: FunctionMusicClock(
              () => tester.binding.clock.now().difference(start),
            ),
            latency: MemoryLatencyStore(0),
            child: ProgressScope(
              repository: MemoryProgressRepository({
                girl.id: jsonEncode(progress.toJson()),
              }),
              child: ProfileScope(
                profile: girl,
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  locale: const Locale('he'),
                  supportedLocales: AppLocalizations.supportedLocales,
                  localizationsDelegates: appLocalizationsDelegates,
                  theme: shotTheme(),
                  home: const MusicLabScreen(),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  // The felt texture is made in the background.
  await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pumpAndSettle();
}

/// Decodes the pictures on the screen (real time), then makes the shot.
Future<void> snap(WidgetTester tester, String name) async {
  await tester.runAsync(
    () => Future.delayed(const Duration(milliseconds: 400)),
  );
  await tester.pump();
  await Shooter(tester).shot(name);
}

void main() {
  setUpAll(loadFonts);

  testWidgets('music lab', (tester) async {
    final progress = ProfileProgress(profileId: girl.id)
      ..musicModules['pitch'] = {'mastered': true};
    await pumpLab(tester, progress);
    await snap(tester, 'music_menu');

    await tester.tap(find.byKey(const Key('musicModule_pitch')));
    await tester.pumpAndSettle();
    await snap(tester, 'music_pitch');

    await tester.tap(find.byKey(const Key('pitchPlayWithIt')));
    await tester.pumpAndSettle();
    await snap(tester, 'music_picker_families');
    await tester.tap(find.byKey(const Key('instrumentFamily_pipe')));
    await tester.pumpAndSettle();
    await snap(tester, 'music_picker_instruments');
    await tester.tap(find.byKey(const Key('instrument_flute')));
    await tester.pumpAndSettle();
    for (final (beat, step) in [
      (0, 0),
      (1, 2),
      (2, 4),
      (3, 2),
      (4, 4),
      (5, 5),
      (6, 7),
    ]) {
      await tester.tap(find.byKey(Key('sequenceCell_${beat}_$step')));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(seconds: 3));
    await tester.tap(find.byKey(const Key('sequencePlay')));
    for (var i = 0; i < 18; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await snap(tester, 'music_staircase');
    await tester.tap(find.byKey(const Key('sequenceStop')));
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('higher or lower', (tester) async {
    final progress = ProfileProgress(profileId: girl.id)
      ..musicInstrument = 'marimba';
    await pumpLab(tester, progress);
    await tester.tap(find.byKey(const Key('musicModule_pitch')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pitchShowIt')));
    await tester.pumpAndSettle();
    await snap(tester, 'music_pitch_tasks');
    await tester.tap(find.byKey(const Key('task_higher_lower')));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    await snap(tester, 'music_higher_lower');
    await tester.tap(find.byKey(const Key('higherLowerStop_higher')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 200));
    await snap(tester, 'music_higher_lower_knob');
    await tester.tap(find.byKey(const Key('higherLowerCheck')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 200));
    await snap(tester, 'music_higher_lower_reveal');
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    await snap(tester, 'music_higher_lower_answer');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
  });

  /// Pumps [seconds] in steps of 100 ms.
  Future<void> run(WidgetTester tester, double seconds) async {
    for (var i = 0; i < seconds * 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.byType(BackButton).first);
    await tester.pumpAndSettle();
  }

  testWidgets('pitch hear it and tasks', (tester) async {
    final progress = ProfileProgress(profileId: girl.id)
      ..musicInstrument = 'grand_piano';
    await pumpLab(tester, progress);
    await tester.tap(find.byKey(const Key('musicModule_pitch')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pitchHearIt')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('hearElevator')));
    await run(tester, 2.5);
    await snap(tester, 'music_pitch_elevator');
    await run(tester, 6);
    await tester.tap(find.byKey(const Key('hearAnimals')));
    await run(tester, 3.2);
    await snap(tester, 'music_pitch_animals');
    await run(tester, 4);
    await back(tester);

    Future<void> task(String id, String shot, double seconds) async {
      await tester.tap(find.byKey(const Key('pitchShowIt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('task_$id')));
      await run(tester, seconds);
      await snap(tester, shot);
    }

    await task('contour', 'music_contour', 3);
    await tester.tap(find.byKey(const Key('contour_same')));
    await run(tester, 4);
    await snap(tester, 'music_contour_answer');
    await back(tester);
    await back(tester);

    await task('find_note', 'music_find_note', 2);
    await tester.tap(find.byKey(const Key('stairsStep_0')));
    await run(tester, 0.5);
    await snap(tester, 'music_find_note_wrong');
    await run(tester, 1);
    await tester.tap(find.byKey(const Key('stairsStep_4')));
    await run(tester, 0.5);
    await snap(tester, 'music_find_note_selected');
    await run(tester, 2);
    await back(tester);
    await back(tester);

    await task('same_tune', 'music_same_tune', 3);
    await run(tester, 3);
    await tester.tap(find.byKey(const Key('sameTuneDifferent')));
    await run(tester, 0.5);
    await snap(tester, 'music_same_tune_answer');
    await run(tester, 6);
    await back(tester);
    await back(tester);

    await task('tune_memory', 'music_tune_memory_listen', 1.2);
    await run(tester, 2);
    await snap(tester, 'music_tune_memory_turn');
    await run(tester, 1);
    await back(tester);
    await back(tester);
  });

  testWidgets('rhythm', (tester) async {
    final progress = ProfileProgress(profileId: girl.id)
      ..musicInstrument = 'marimba';
    await pumpLab(tester, progress);
    await tester.tap(find.byKey(const Key('musicModule_rhythm')));
    await tester.pumpAndSettle();
    await snap(tester, 'music_rhythm');

    await tester.tap(find.byKey(const Key('rhythmHearIt')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('hearBall')));
    await run(tester, 1.1);
    await snap(tester, 'music_rhythm_ball');
    await run(tester, 6);
    await tester.tap(find.byKey(const Key('hearTurtleRabbit')));
    await run(tester, 1.2);
    await snap(tester, 'music_rhythm_turtle_rabbit');
    await run(tester, 6);
    await tester.tap(find.byKey(const Key('hearBlocks')));
    await run(tester, 0.6);
    await snap(tester, 'music_rhythm_blocks_demo');
    await run(tester, 4);
    await back(tester);

    await tester.tap(find.byKey(const Key('rhythmPlayWithIt')));
    await tester.pumpAndSettle();
    for (final (row, step) in [
      (0, 0),
      (0, 2),
      (0, 4),
      (0, 6),
      (1, 2),
      (1, 6),
      (2, 0),
      (2, 4),
      (2, 5),
    ]) {
      await tester.tap(find.byKey(Key('gridCell_${row}_$step')));
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.tap(find.byKey(const Key('gridPlay')));
    await run(tester, 1);
    await snap(tester, 'music_beat_grid');
    await tester.tap(find.byKey(const Key('gridStop')));
    await run(tester, 1);
    await back(tester);

    Future<void> task(String id, String shot, double seconds) async {
      await tester.tap(find.byKey(const Key('rhythmShowIt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('task_$id')));
      await run(tester, seconds);
      await snap(tester, shot);
    }

    await tester.tap(find.byKey(const Key('rhythmShowIt')));
    await tester.pumpAndSettle();
    await snap(tester, 'music_rhythm_tasks');
    await back(tester);

    await task('tap_beat', 'music_tap_beat', 0.5);
    await tester.tap(find.byKey(const Key('rhythmReady')));
    await run(tester, 12);
    await snap(tester, 'music_tap_beat_result');
    await back(tester);
    await back(tester);

    await task('echo', 'music_echo', 1.2);
    await run(tester, 8);
    await back(tester);
    await back(tester);

    await task('blocks', 'music_blocks', 5);
    await tester.tap(find.byKey(const Key('blocksChoice_0')));
    await run(tester, 2);
    await snap(tester, 'music_blocks_answer');
    await run(tester, 6);
    await back(tester);
    await back(tester);

    await task('tempo', 'music_tempo', 8);
    await back(tester);
    await back(tester);

    await task('dragon', 'music_dragon_empty', 0.5);
    for (final key in [
      'dragonLong',
      'dragonShort',
      'dragonShort',
      'dragonLong',
    ]) {
      await tester.tap(find.byKey(Key(key)));
      await tester.pump(const Duration(milliseconds: 200));
    }
    await snap(tester, 'music_dragon');
    await back(tester);
    await back(tester);

    await tester.tap(find.byKey(const Key('rhythmShowIt')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('rhythmCalibrate')));
    await tester.pumpAndSettle();
    await snap(tester, 'music_calibration');
    await back(tester);
    await back(tester);
  });
}
