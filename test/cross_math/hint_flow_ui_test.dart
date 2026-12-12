import 'dart:convert';

import 'package:anastasia/app/app.dart';
import 'package:anastasia/core/audio/audio_scope.dart';
import 'package:anastasia/core/audio/sound_effects.dart';
import 'package:anastasia/core/events/game_event_scope.dart';
import 'package:anastasia/core/events/game_events.dart';
import 'package:anastasia/core/profiles/profile.dart';
import 'package:anastasia/core/progress/profile_progress.dart';
import 'package:anastasia/core/progress/progress_repository.dart';
import 'package:anastasia/core/progress/progress_scope.dart';
import 'package:anastasia/core/tts/tts_scope.dart';
import 'package:anastasia/games/cross_math/cross_math_screen.dart';
import 'package:anastasia/games/cross_math/logic/hint_models.dart';
import 'package:anastasia/games/cross_math/logic/hint_progress.dart';
import 'package:anastasia/games/cross_math/logic/hints.dart';
import 'package:anastasia/games/cross_math/logic/puzzle.dart';
import 'package:anastasia/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:anastasia/games/cross_math/ui/hint_panel.dart';
import 'package:material_ui/material_ui.dart';

import '../support/curriculum_files.dart';
import '../support/fake_tts.dart';

class _NoSounds implements SoundEffects {
  @override
  void play(SoundEffect effect, {int intensity = 1}) {}

  @override
  void dispose() {}
}

const _a = Cell(0, 0), _b = Cell(0, 1), _c = Cell(0, 2);
const _d = Cell(1, 0), _e = Cell(1, 1), _f = Cell(1, 2);
const _g = Cell(2, 0), _h = Cell(2, 1);

/// A grid with "47 + 38 = ?" in the first row. Two cells are open: the
/// sum (85) and the last cell of the second column (38 − 15 = 23).
Puzzle _puzzle() => Puzzle(
  layout: Layout(const [
    Line(LineAxis.across, 0, 0),
    Line(LineAxis.across, 1, 0),
    Line(LineAxis.down, 0, 0),
    Line(LineAxis.down, 0, 1),
  ]),
  equations: const [
    Equation(Line(LineAxis.across, 0, 0), Operation.add, 'demo'),
    Equation(Line(LineAxis.across, 1, 0), Operation.add, 'demo'),
    Equation(Line(LineAxis.down, 0, 0), Operation.add, 'demo'),
    Equation(Line(LineAxis.down, 0, 1), Operation.sub, 'demo'),
  ],
  solution: {_a: 47, _b: 38, _c: 85, _d: 13, _e: 15, _f: 28, _g: 60, _h: 23},
  blanks: {_c, _h},
  levelId: 'level_03',
  seed: 0,
);

/// The game with the 47 + 38 grid, a fake voice, a fake clock, and a new
/// hint store.
class _HintGame {
  _HintGame({bool introSeen = true, this.persistent = false}) {
    if (introSeen) store.markIntroSeen('p1');
    if (persistent && introSeen) {
      final progress = ProfileProgress(profileId: 'p1')..hintIntroSeen = true;
      repository.data['p1'] = jsonEncode(progress.toJson());
    }
  }

  /// If true, the screen saves the hint levels with the progress of the
  /// profile ([ProgressHintStore]), as in the app. If false, [store].
  final bool persistent;
  final MemoryProgressRepository repository = MemoryProgressRepository();

  final Puzzle puzzle = _puzzle();
  final FakeTtsService tts = FakeTtsService();
  final GameEventBus bus = GameEventBus();
  final InMemoryHintProgressStore store = InMemoryHintProgressStore();
  final List<GameEvent> events = [];
  DateTime now = DateTime(2026, 3, 1, 10);

  String get family =>
      HintPlan(puzzle.equations.first, _c, 85).problem(puzzle.solution).family;

  List<Object?> get hintSteps => [
    for (final e in events)
      if (e.type == GameEventType.hintUsed) e.data['step'],
  ];

  Future<void> start(WidgetTester tester, {bool reduceMotion = false}) async {
    tester.view.physicalSize = const Size(1920, 1200);
    tester.view.devicePixelRatio = 1.5;
    addTearDown(tester.view.reset);
    await tts.checkVoice();
    bus.events.listen(events.add);
    final curriculum = loadCurriculumFiles();
    await tester.pumpWidget(
      TtsScope(
        tts: tts,
        child: GameEventScope(
          bus: bus,
          child: AudioScope(
            effects: _NoSounds(),
            child: ProgressScope(
              repository: repository,
              child: ProfileScope(
                profile: const ChildProfile(id: 'p1', gender: Gender.female),
                child: MaterialApp(
                  locale: const Locale('he'),
                  supportedLocales: AppLocalizations.supportedLocales,
                  localizationsDelegates: appLocalizationsDelegates,
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(disableAnimations: reduceMotion),
                    child: child!,
                  ),
                  home: CrossMathScreen(
                    curriculum: curriculum,
                    adaptation: loadAdaptationFile(),
                    seed: 1,
                    startLevelId: 'level_03',
                    firstPuzzle: puzzle,
                    hintStore: persistent ? null : store,
                    hintStoreFor: persistent ? ProgressHintStore.new : null,
                    clock: () => now,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> select(WidgetTester tester, Cell cell) async {
    await tester.tap(find.byKey(Key('cell_${cell.id}')));
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> hint(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('hintButton')));
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Types [value] in the selected cell.
  Future<void> type(WidgetTester tester, int value) async {
    for (final digit in '$value'.split('')) {
      await tester.tap(find.byKey(Key('pad_$digit')));
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 600));
  }

  /// Pumps the panel until it shows beat [index] (or until the timeout).
  Future<bool> waitForBeat(WidgetTester tester, int index) async {
    final finder = find.byKey(ValueKey('hintBeat_$index'));
    for (var i = 0; i < 600 && finder.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    return finder.evaluate().isNotEmpty;
  }

  /// Closes the panel and lets its timers end.
  Future<void> finish(WidgetTester tester) async {
    if (find.byKey(const Key('hintCloseButton')).evaluate().isNotEmpty) {
      await tester.tap(find.byKey(const Key('hintCloseButton')));
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }
}

final Finder _panel = find.byKey(const Key('hintPanel'));

void main() {
  testWidgets('The second wrong try opens the model at the first level', (
    tester,
  ) async {
    final game = _HintGame();
    await game.start(tester);
    await game.select(tester, _c);
    await game.type(tester, 86);
    expect(_panel, findsNothing);
    expect(game.hintSteps, isEmpty);
    await game.type(tester, 86);
    expect(_panel, findsOneWidget);
    expect(game.hintSteps, [HintStage.model.number]);
    expect(await game.waitForBeat(tester, 0), isTrue);
    expect(
      game.tts.spoken.any((t) => t.startsWith('רוצה רמז? הנה עזרה קטנה.')),
      isTrue,
    );
    await game.finish(tester);
  });

  testWidgets('A known error gets a targeted nudge, one time for each value', (
    tester,
  ) async {
    final game = _HintGame();
    await game.start(tester);
    await game.select(tester, _c);
    // 75: the child did not carry the new ten.
    await game.type(tester, 75);
    expect(game.hintSteps, ['targeted']);
    expect(game.tts.spoken.last, contains('7 ועוד 8 זה יותר מ־10'));
    expect(_panel, findsNothing);
    // The same value again: the second wrong try gives the hint.
    await game.type(tester, 75);
    expect(game.hintSteps, ['targeted', HintStage.model.number]);
    await game.finish(tester);
  });

  testWidgets('At level 2: a nudge, a wait before the model, then the answer '
      'after two more wrong tries', (tester) async {
    final game = _HintGame();
    game.store.write(
      'p1',
      game.family,
      HintFamilyRecord(level: HintLevel.l2, lastSeen: game.now),
    );
    await game.start(tester);
    await game.select(tester, _c);

    await game.hint(tester);
    expect(game.hintSteps, [HintStage.nudge.number]);
    expect(game.tts.spoken.last, startsWith('הקשיבי לתרגיל:'));
    expect(_panel, findsNothing);

    // A fast second tap repeats the nudge: no new stage.
    await game.hint(tester);
    expect(game.hintSteps, [HintStage.nudge.number]);
    expect(_panel, findsNothing);

    // After the wait, the button gives the model.
    game.now = game.now.add(const Duration(seconds: 6));
    await game.hint(tester);
    expect(game.hintSteps, [HintStage.nudge.number, HintStage.model.number]);
    expect(_panel, findsOneWidget);

    // Two wrong tries after the model give the answer.
    await game.type(tester, 86);
    expect(game.hintSteps.last, HintStage.model.number);
    await game.type(tester, 86);
    expect(game.hintSteps.last, HintStage.answer.number);
    expect(_panel, findsOneWidget);
    expect(await game.waitForBeat(tester, 0), isTrue);
    expect(find.textContaining('85'), findsWidgets);

    // The child types the answer and gets a star.
    await game.type(tester, 85);
    expect(find.byKey(Key('star_${_c.id}')), findsOneWidget);
    expect(_panel, findsNothing);
    await game.finish(tester);
  });

  testWidgets('The model stops before the last step; the child continues', (
    tester,
  ) async {
    final game = _HintGame();
    await game.start(tester, reduceMotion: true);
    await game.select(tester, _c);
    await game.hint(tester);
    expect(_panel, findsOneWidget);
    for (var i = 0; i < 400; i++) {
      if (game.hintSteps.contains(HintStage.guided.number)) break;
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(game.hintSteps, [HintStage.model.number, HintStage.guided.number]);
    // The panel stays open, with the question of the last step.
    expect(_panel, findsOneWidget);
    await game.finish(tester);
  });

  testWidgets('Replay plays the model again; close removes the panel', (
    tester,
  ) async {
    final game = _HintGame();
    await game.start(tester);
    await game.select(tester, _c);
    await game.hint(tester);
    expect(await game.waitForBeat(tester, 1), isTrue);
    await tester.tap(find.byKey(const Key('hintReplayButton')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('hintBeat_0')), findsOneWidget);
    await tester.tap(find.byKey(const Key('hintCloseButton')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(_panel, findsNothing);
    await game.finish(tester);
  });

  testWidgets('The panel does not cover the equation', (tester) async {
    final game = _HintGame();
    await game.start(tester);
    await game.select(tester, _c);
    await game.hint(tester);
    final panel = tester.getRect(_panel);
    for (final cell in [_a, _b, _c]) {
      final rect = tester.getRect(find.byKey(Key('cell_${cell.id}')));
      expect(panel.overlaps(rect), isFalse, reason: cell.id);
    }
    await game.finish(tester);
  });

  testWidgets('The intro comes one time, before the first hint', (
    tester,
  ) async {
    final game = _HintGame(introSeen: false);
    await game.start(tester);
    await game.select(tester, _c);
    await game.hint(tester);
    expect(find.byKey(const Key('hintIntro')), findsOneWidget);
    expect(game.hintSteps, isEmpty);
    expect(game.tts.spoken.last, 'לפני הרמז, נכיר שלוש מילים.');

    await tester.tap(find.byKey(const Key('hintIntroSkip')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('hintIntro')), findsNothing);
    expect(game.store.introSeen('p1'), isTrue);
    // After the intro, the hint that the child asked for comes.
    expect(game.hintSteps, [HintStage.model.number]);
    expect(_panel, findsOneWidget);
    await game.finish(tester);
  });

  group('placeHintPanel', () {
    const area = Rect.fromLTWH(0, 0, 1200, 900);

    test('the panel goes below the equation if there is space', () {
      const avoid = Rect.fromLTWH(200, 100, 600, 120);
      final rect = placeHintPanel(area: area, avoid: avoid);
      expect(rect.top, greaterThanOrEqualTo(avoid.bottom));
      expect(rect.overlaps(avoid), isFalse);
    });

    test('the panel goes above an equation at the bottom', () {
      const avoid = Rect.fromLTWH(200, 760, 600, 120);
      final rect = placeHintPanel(area: area, avoid: avoid);
      expect(rect.bottom, lessThanOrEqualTo(avoid.top));
      expect(rect.overlaps(avoid), isFalse);
    });

    test('the panel goes to the side of a long column', () {
      const avoid = Rect.fromLTWH(20, 0, 120, 900);
      final rect = placeHintPanel(area: area, avoid: avoid);
      expect(rect.left, greaterThanOrEqualTo(avoid.right));
      expect(rect.overlaps(avoid), isFalse);
    });

    test('the panel stays in the area', () {
      const avoid = Rect.fromLTWH(500, 400, 120, 120);
      final rect = placeHintPanel(area: area, avoid: avoid);
      expect(area.contains(rect.topLeft), isTrue);
      expect(rect.right, lessThanOrEqualTo(area.right));
      expect(rect.bottom, lessThanOrEqualTo(area.bottom));
    });
  });

  testWidgets('The app store saves the hint levels with the profile progress', (
    tester,
  ) async {
    final game = _HintGame(persistent: true);
    await game.start(tester);
    await game.select(tester, _c);
    // A correct answer with no hint: the streak of the family goes up.
    await game.type(tester, 85);
    var stored = await game.repository.load('p1');
    expect(stored.hintIntroSeen, isTrue);
    expect(stored.hintFamilies[game.family], containsPair('streak', 1));
    expect(stored.hintFamilies[game.family], containsPair('level', 3));

    // Two wrong tries open the model: the hint starts the streak again.
    await game.select(tester, _h);
    await game.type(tester, 24);
    await game.type(tester, 24);
    expect(game.hintSteps, isNotEmpty);
    stored = await game.repository.load('p1');
    expect(stored.hintFamilies.length, 2);
    await game.finish(tester);
  });
}
