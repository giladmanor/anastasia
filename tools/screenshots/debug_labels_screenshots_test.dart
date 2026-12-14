// Makes screenshots of the UI debug labels on each screen of the app, at the
// size of the Tab A9+ (1920 × 1200, pixel ratio 1.5).
//
// Run: flutter test tools/screenshots/debug_labels_screenshots_test.dart
//   --dart-define=SHOTS=/path/to/folder
//
// For each shot, the test also writes `<name>.txt` with the tag IDs. It
// fails if two tags on one screen have the same ID.
//
// The test loads the Hebrew system font of macOS (see
// hint_screenshots_test.dart). It is not part of `flutter test`.
import 'dart:convert';
import 'dart:io';

import 'package:anastasia/app/app.dart';
import 'package:anastasia/core/debug/debug_labels.dart';
import 'package:anastasia/core/debug/debug_labels_overlay.dart';
import 'package:anastasia/core/debug/debug_labels_store.dart';
import 'package:anastasia/core/midi/latency_store.dart';
import 'package:anastasia/core/midi/music_clock.dart';
import 'package:anastasia/core/profiles/profile.dart';
import 'package:anastasia/core/profiles/profile_repository.dart';
import 'package:anastasia/core/progress/profile_progress.dart';
import 'package:anastasia/core/progress/progress_repository.dart';
import 'package:anastasia/core/store/store_scope.dart';
import 'package:anastasia/core/tts/voice_check_store.dart';
import 'package:anastasia/games/cross_math/ui/grid_board.dart';
import 'package:anastasia/games/music_lab/music_lab_data.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../test/support/fake_midi.dart';
import '../../test/support/fake_tts.dart';
import '../../test/support/label_map_files.dart';
import '../../test/support/music_files.dart';
import '../../test/support/store_files.dart';
import '../../test/support/test_profiles.dart';
import 'hint_screenshots_test.dart' show Shooter, loadFonts, outDir, shotTheme;

Future<void> pumpApp(
  WidgetTester tester, {
  List<ChildProfile> profiles = const [noa],
  ProfileProgress? progress,
}) async {
  tester.view.physicalSize = const Size(1920, 1200);
  tester.view.devicePixelRatio = 1.5;
  addTearDown(tester.view.reset);
  final start = tester.binding.clock.now();
  await tester.pumpWidget(
    RepaintBoundary(
      key: Shooter.frame,
      child: MusicLabScope(
        data: Future.value(loadMusicLabFiles()),
        clock: FunctionMusicClock(
          () => tester.binding.clock.now().difference(start),
        ),
        latency: MemoryLatencyStore(0),
        child: AnastasiaApp(
          theme: shotTheme(),
          tts: FakeTtsService(),
          midi: RecordingMidiService(),
          voiceCheckStore: MemoryVoiceCheckStore(),
          progressRepository: MemoryProgressRepository({
            if (progress != null)
              progress.profileId: jsonEncode(progress.toJson()),
          }),
          profileRepository: MemoryProfileRepository.of(profiles),
          storeData: StoreData.of(loadStoreCatalogFiles()),
          debugLabelsStore: MemoryDebugLabelsStore(enabled: true),
          debugLabelMap: () async => repositoryLabelMap(),
        ),
      ),
    ),
  );
  await settle(tester);
}

/// Waits for the real I/O (the felt texture, the assets), then for the
/// animations. A screen with an endless animation stops after [seconds].
Future<void> settle(WidgetTester tester, {double seconds = 3}) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  for (var i = 0; i < seconds * 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (!tester.binding.hasScheduledFrame) break;
  }
}

/// Taps the widget with [key]. The mode is off for the tap, so that a tag
/// does not take the tap.
Future<void> tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  // Some screens load assets (real I/O) before they show the widget.
  for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.ensureVisible(finder.first);
  await tester.pump();
  final labels = DebugLabelsScope.maybeOf(
    tester.element(find.byType(DebugLabelsOverlay)),
  )!;
  await labels.setEnabled(false);
  await tester.pump();
  await tester.tap(finder.first, warnIfMissed: false);
  await labels.setEnabled(true);
  await settle(tester);
}

Future<void> back(WidgetTester tester) async {
  tester.state<NavigatorState>(find.byType(Navigator).first).pop();
  await settle(tester);
}

/// Makes the shot [name], writes the tag IDs, and checks that each ID is
/// unique.
Future<void> shot(WidgetTester tester, String name) async {
  await tester.pump();
  await Shooter(tester).shot(name);
  final state = tester.state<DebugLabelsOverlayState>(
    find.byType(DebugLabelsOverlay),
  );
  final ids = [for (final tag in state.snapshot.tags) tag.id];
  final lines = [
    for (final tag in state.snapshot.tags) '${tag.id}  "${tag.text}"',
  ];
  File('$outDir/$name.txt')
      .writeAsStringSync('${state.snapshot.screen}\n${lines.join('\n')}\n');
  expect(ids.toSet().length, ids.length, reason: '$name: ${ids.join(', ')}');
}

void main() {
  setUpAll(loadFonts);
  // The asset bundle keeps the loads of an earlier test. Their futures
  // belong to the fake time of that test and do not complete here.
  setUp(rootBundle.clear);

  testWidgets('cross math', (tester) async {
    await pumpApp(tester);
    await tapKey(tester, 'game_cross_math');
    // The screen loads the curriculum and makes a grid (real I/O).
    for (var i = 0; i < 200 && find.byType(GridBoard).evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byType(GridBoard), findsOneWidget);
    await settle(tester);
    await shot(tester, 'cross_math');
    if (find.byKey(const Key('hintButton')).evaluate().isEmpty) return;
    await tapKey(tester, 'hintButton');
    await settle(tester);
    await shot(tester, 'cross_math_hint_intro');
    if (find.byKey(const Key('hintIntroGo')).evaluate().isNotEmpty) {
      await tapKey(tester, 'hintIntroGo');
    }
    await settle(tester, seconds: 4);
    await shot(tester, 'cross_math_hint_panel');
  });

  testWidgets('home, settings, profiles, store', (tester) async {
    await pumpApp(
      tester,
      profiles: const [noa, dan],
      progress: ProfileProgress(profileId: noa.id, stars: 40, owned: ['pinky']),
    );
    await shot(tester, 'home');

    await tapKey(tester, 'settingsButton');
    await shot(tester, 'settings');
    final scroll = find.byType(Scrollable).first;
    await tester.drag(scroll, const Offset(0, -2000));
    await settle(tester);
    await shot(tester, 'settings_end');
    await tapKey(tester, 'resetProgressButton');
    await shot(tester, 'settings_reset_dialog');
    await tapKey(tester, 'resetCancelButton');

    await tester.drag(scroll, const Offset(0, 2000));
    await settle(tester);
    await tapKey(tester, 'profilesButton');
    await shot(tester, 'profile_list');
    await tapKey(tester, 'editProfile_${noa.id}');
    await shot(tester, 'profile_edit');
    await back(tester);
    await tapKey(tester, 'deleteProfile_${dan.id}');
    await shot(tester, 'profile_delete_dialog');
    await tapKey(tester, 'deleteCancelButton');
    await back(tester);
    await back(tester);

    await tapKey(tester, 'homeStarChip');
    await shot(tester, 'store');
    await tapKey(tester, 'storeItem_blinky');
    await shot(tester, 'store_buy_dialog');
  });

  testWidgets('first run', (tester) async {
    await pumpApp(tester, profiles: const []);
    await shot(tester, 'first_run');
  });

  testWidgets('music lab', (tester) async {
    await pumpApp(
      tester,
      progress: ProfileProgress(profileId: noa.id)
        ..musicModules['pitch'] = {'mastered': true}
        ..musicModules['rhythm'] = {'mastered': true},
    );
    await tapKey(tester, 'game_music_lab');
    await shot(tester, 'music_menu');
    await tapKey(tester, 'musicModule_timbre');
    await shot(tester, 'timbre_hub');
    await back(tester);

    await tapKey(tester, 'musicModule_pitch');
    await shot(tester, 'pitch_hub');
    await tapKey(tester, 'pitchPlayWithIt');
    await shot(tester, 'instrument_picker');
    await tapKey(tester, 'instrumentFamily_chromatic_percussion');
    await shot(tester, 'instrument_picker_family');
    await tapKey(tester, 'instrument_marimba');
    await shot(tester, 'pitch_staircase');
    await back(tester);

    await tapKey(tester, 'pitchHearIt');
    await shot(tester, 'pitch_hear_it');
    await tapKey(tester, 'hearElevator');
    await shot(tester, 'pitch_demo_elevator');
    await settle(tester, seconds: 10);
    await back(tester);

    await tapKey(tester, 'pitchShowIt');
    await shot(tester, 'pitch_tasks');
    for (final task in [
      'higher_lower',
      'contour',
      'find_note',
      'same_tune',
      'tune_memory',
    ]) {
      await tapKey(tester, 'task_$task');
      await settle(tester, seconds: 4);
      await shot(tester, 'pitch_task_$task');
      await back(tester);
    }
    await back(tester);
    await back(tester);

    await tapKey(tester, 'musicModule_rhythm');
    await shot(tester, 'rhythm_hub');
    await tapKey(tester, 'rhythmHearIt');
    await shot(tester, 'rhythm_hear_it');
    await back(tester);
    await tapKey(tester, 'rhythmPlayWithIt');
    await shot(tester, 'rhythm_beat_grid');
    await back(tester);
    await tapKey(tester, 'rhythmShowIt');
    await shot(tester, 'rhythm_tasks');
    await tapKey(tester, 'rhythmCalibrate');
    await shot(tester, 'rhythm_calibration');
    await back(tester);
    for (final task in ['echo', 'tap_beat', 'tempo', 'blocks', 'dragon']) {
      await tapKey(tester, 'task_$task');
      await settle(tester, seconds: 4);
      await shot(tester, 'rhythm_task_$task');
      await back(tester);
    }
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('music lab modules 3 to 7 and the capstone', (tester) async {
    final progress = ProfileProgress(profileId: noa.id)
      ..musicInstrument = 'grand_piano';
    for (final id in [
      'pitch',
      'rhythm',
      'timbre',
      'dynamics',
      'melody',
      'harmony',
      'form',
    ]) {
      progress.musicModules[id] = {'mastered': true};
    }
    await pumpApp(tester, progress: progress);
    await tapKey(tester, 'game_music_lab');
    const tasks = {
      'timbre': [
        'which_instrument',
        'same_instrument',
        'which_family',
        'match_sound',
        'parade',
      ],
      'dynamics': [
        'loud_soft',
        'louder_softer',
        'accent',
        'match_level',
        'hill',
      ],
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
    for (final MapEntry(key: module, value: list) in tasks.entries) {
      await tapKey(tester, 'musicModule_$module');
      await tapKey(tester, '${module}HearIt');
      await shot(tester, '${module}_hear_it');
      await back(tester);
      await tapKey(tester, '${module}PlayWithIt');
      await settle(tester, seconds: 2);
      await shot(tester, '${module}_play');
      await back(tester);
      await tapKey(tester, '${module}ShowIt');
      for (final task in list) {
        await tapKey(tester, 'task_$task');
        await settle(tester, seconds: 4);
        await shot(tester, '${module}_task_$task');
        await back(tester);
      }
      await back(tester);
      await back(tester);
    }
    await tapKey(tester, 'musicModule_capstone');
    await settle(tester, seconds: 2);
    await shot(tester, 'capstone');
    await back(tester);
    await tester.pump(const Duration(seconds: 2));
  });
}
