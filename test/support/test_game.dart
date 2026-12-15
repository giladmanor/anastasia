import 'package:anastasia/app/app.dart';
import 'package:anastasia/core/adapt/adaptation_config.dart';
import 'package:anastasia/core/adapt/adaptation_rules.dart';
import 'package:anastasia/core/audio/audio_scope.dart';
import 'package:anastasia/core/audio/sound_effects.dart';
import 'package:anastasia/core/curriculum/curriculum.dart';
import 'package:anastasia/core/debug/debug_labels.dart';
import 'package:anastasia/core/debug/debug_labels_overlay.dart';
import 'package:anastasia/core/events/game_event_scope.dart';
import 'package:anastasia/core/events/game_events.dart';
import 'package:anastasia/core/play_time/play_time_controller.dart';
import 'package:anastasia/core/profiles/profile.dart';
import 'package:anastasia/core/progress/profile_progress.dart';
import 'package:anastasia/core/progress/progress_repository.dart';
import 'package:anastasia/core/progress/progress_scope.dart';
import 'package:anastasia/core/store/store_scope.dart';
import 'package:anastasia/core/tts/tts_scope.dart';
import 'package:anastasia/games/cross_math/cross_math_screen.dart';
import 'package:anastasia/games/cross_math/logic/generator.dart';
import 'package:anastasia/games/cross_math/logic/hint_progress.dart';
import 'package:anastasia/games/cross_math/logic/puzzle.dart';
import 'package:anastasia/games/cross_math/logic/solver.dart';
import 'package:anastasia/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'curriculum_files.dart';
import 'fake_tts.dart';
import 'store_files.dart';

/// Records the sound effects.
class RecordingSoundEffects implements SoundEffects {
  final List<SoundEffect> played = [];

  @override
  void play(SoundEffect effect, {int intensity = 1}) => played.add(effect);

  @override
  void dispose() {}
}

final Curriculum curriculum = loadCurriculumFiles();
final AdaptationConfig adaptation = loadAdaptationFile();

/// The first puzzle of the game at [levelId] for a new profile: the
/// position is the step of the level, so the mix has some review equations
/// of the level below (brief, section 7.2).
Puzzle firstPuzzleOf(String levelId, int seed) {
  final level = curriculum.level(levelId);
  final mix = AdaptationRules(
    adaptation,
  ).mixAt(curriculum, level.step.toDouble(), ProfileProgress(profileId: 'p1'));
  return PuzzleGenerator(curriculum).generate(level, seed, mix: mix);
}

/// One test game: the screen, the fakes, and the puzzle of the first grid.
class TestGame {
  TestGame(
    this.levelId,
    this.seed, {
    this.gender = Gender.female,
    MemoryProgressRepository? repository,
    StoreData? storeData,
    this.clock,
    this.playTime,
    this.debugLabels,
  }) : storeData = storeData ?? StoreData.of(loadStoreCatalogFiles()),
       repository = repository ?? MemoryProgressRepository(),
       puzzle = firstPuzzleOf(levelId ?? 'level_00', seed);

  /// The start level. If null, the saved level of the profile.
  final String? levelId;
  final MemoryProgressRepository repository;
  final int seed;
  final Gender gender;
  final Puzzle puzzle;
  final FakeTtsService tts = FakeTtsService();
  final GameEventBus bus = GameEventBus();
  final RecordingSoundEffects sounds = RecordingSoundEffects();
  final List<GameEvent> events = [];

  /// The store data. The default is the data of the repository (from the
  /// files).
  final StoreData storeData;

  /// The clock of the game. If null, the real time.
  final DateTime Function()? clock;

  /// The play time of the soft time limit. If null, the game has no time
  /// limit.
  final PlayTimeController? playTime;

  /// The controller of the UI debug labels. If null, the game has no debug
  /// labels overlay.
  final DebugLabelsController? debugLabels;

  /// A new hint store for each test. The child saw the intro of the hints.
  final InMemoryHintProgressStore hintStore = InMemoryHintProgressStore()
    ..markIntroSeen('p1');

  List<GameEvent> eventsOf(String type) =>
      events.where((e) => e.type == type).toList();

  /// Starts the game. The default size is the Tab A9+ in landscape.
  Future<void> start(
    WidgetTester tester, {
    Size size = const Size(1920, 1200),
    double pixelRatio = 1.5,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = pixelRatio;
    addTearDown(tester.view.reset);
    await tts.checkVoice();
    bus.events.listen(events.add);
    Widget withPlayTime(Widget child) {
      final controller = playTime;
      return controller == null
          ? child
          : PlayTimeScope(controller: controller, child: child);
    }

    Widget withDebugLabels(Widget child) {
      final controller = debugLabels;
      return controller == null
          ? child
          : DebugLabelsScope(controller: controller, child: child);
    }

    await tester.pumpWidget(
      withDebugLabels(
        withPlayTime(
          TtsScope(
            tts: tts,
            child: GameEventScope(
              bus: bus,
              child: AudioScope(
                effects: sounds,
                child: ProgressScope(
                  repository: repository,
                  child: StoreScope(
                    data: storeData,
                    child: ProfileScope(
                      profile: ChildProfile(id: 'p1', gender: gender),
                      child: MaterialApp(
                        locale: const Locale('he'),
                        supportedLocales: AppLocalizations.supportedLocales,
                        localizationsDelegates: appLocalizationsDelegates,
                        builder: debugLabels == null
                            ? null
                            : (context, child) =>
                                  DebugLabelsOverlay(child: child!),
                        home: CrossMathScreen(
                          curriculum: curriculum,
                          adaptation: adaptation,
                          seed: seed,
                          startLevelId: levelId,
                          hintStore: hintStore,
                          clock: clock,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Taps the cell and types the value on the pad. The game checks the value
  /// at once, with no "OK", when it has the digits of the correct value.
  Future<void> enter(WidgetTester tester, Cell cell, int value) async {
    await tester.tap(find.byKey(Key('cell_${cell.id}')));
    await tester.pump();
    for (final digit in '$value'.split('')) {
      await tester.tap(find.byKey(Key('pad_$digit')));
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  /// A wrong value with the same number of digits as the value of [cell].
  int wrongValue(Cell cell) {
    final value = puzzle.solution[cell]!;
    final last = value % 10;
    return value - last + (last + 1) % 10;
  }

  /// The blanks in the order of the solver.
  List<Cell> get solveOrder => [
    for (final step in solvePuzzle(puzzle).steps) step.cell,
  ];
}
