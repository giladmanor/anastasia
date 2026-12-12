import 'package:anastasia/app/app.dart';
import 'package:anastasia/core/audio/audio_scope.dart';
import 'package:anastasia/core/audio/sound_effects.dart';
import 'package:anastasia/core/curriculum/curriculum.dart';
import 'package:anastasia/core/events/game_event_scope.dart';
import 'package:anastasia/core/events/game_events.dart';
import 'package:anastasia/core/profiles/profile.dart';
import 'package:anastasia/core/tts/tts_scope.dart';
import 'package:anastasia/games/cross_math/cross_math_screen.dart';
import 'package:anastasia/games/cross_math/logic/generator.dart';
import 'package:anastasia/games/cross_math/logic/hint_progress.dart';
import 'package:anastasia/games/cross_math/logic/hints.dart';
import 'package:anastasia/games/cross_math/logic/puzzle.dart';
import 'package:anastasia/games/cross_math/logic/solver.dart';
import 'package:anastasia/games/cross_math/ui/grid_board.dart';
import 'package:anastasia/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/curriculum_files.dart';
import '../support/fake_tts.dart';

/// Records the sound effects.
class RecordingSoundEffects implements SoundEffects {
  final List<SoundEffect> played = [];

  @override
  void play(SoundEffect effect, {int intensity = 1}) => played.add(effect);

  @override
  void dispose() {}
}

final Curriculum curriculum = loadCurriculumFiles();

/// One test game: the screen, the fakes, and the puzzle of the first grid.
class TestGame {
  TestGame(this.levelId, this.seed, {this.gender = Gender.female})
    : puzzle = PuzzleGenerator(curriculum)
          .generate(curriculum.level(levelId), seed);

  final String levelId;
  final int seed;
  final Gender gender;
  final Puzzle puzzle;
  final FakeTtsService tts = FakeTtsService();
  final GameEventBus bus = GameEventBus();
  final RecordingSoundEffects sounds = RecordingSoundEffects();
  final List<GameEvent> events = [];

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
    await tester.pumpWidget(
      TtsScope(
        tts: tts,
        child: GameEventScope(
          bus: bus,
          child: AudioScope(
            effects: sounds,
            child: ProfileScope(
              profile: ChildProfile(id: 'p1', gender: gender),
              child: MaterialApp(
                locale: const Locale('he'),
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: appLocalizationsDelegates,
                home: CrossMathScreen(
                  curriculum: curriculum,
                  seed: seed,
                  startLevelId: levelId,
                  hintStore: hintStore,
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

const femaleWrongLines = {
  'כמעט! בואי ננסה שוב.',
  'כמעט! נסי שוב.',
  'עוד ניסיון קטן, את בדרך הנכונה.',
};

const femalePraiseLines = {
  'נכון!',
  'יפה מאוד!',
  'מצוינת! צדקת.',
  'איזה יופי! חשבת נכון.',
  'כל הכבוד! בדקת היטב.',
};

void main() {
  testWidgets('The grid shows each equation LTR with the signs', (
    tester,
  ) async {
    final game = TestGame('level_03', 1);
    await game.start(tester);

    expect(find.byKey(const Key('pad_ok')), findsOneWidget);
    expect(game.eventsOf(GameEventType.gridStart), hasLength(1));
    // The givens are on the screen.
    for (final entry in game.puzzle.givens.entries) {
      expect(
        find.descendant(
          of: find.byKey(Key('cell_${entry.key.id}')),
          matching: find.text('${entry.value}'),
        ),
        findsOneWidget,
      );
    }
    // The first operand of an across equation is on the left of its result.
    final across = game.puzzle.equations.firstWhere(
      (e) => e.line.axis == LineAxis.across,
    );
    final left = tester.getCenter(
      find.byKey(Key('cell_${across.cells.first.id}')),
    );
    final right = tester.getCenter(
      find.byKey(Key('cell_${across.cells.last.id}')),
    );
    expect(left.dx, lessThan(right.dx));
    // The grid has 10 or more equations.
    expect(game.puzzle.equations.length, greaterThanOrEqualTo(10));
    expect(find.byKey(Key('sign_${across.line.id}_0')), findsOneWidget);
    // A subtraction shows U+2212, not the hyphen.
    final hasSub = game.puzzle.equations.any(
      (e) => e.operation == Operation.sub,
    );
    if (hasSub) expect(find.text('−'), findsWidgets);
    expect(find.text('-'), findsNothing);
    // The start text speaks to a girl.
    expect(game.tts.spoken.last, 'מלאי את המספרים החסרים.');
  });

  testWidgets('A correct value gets praise, a sound, and the events', (
    tester,
  ) async {
    final game = TestGame('level_03', 1);
    await game.start(tester);
    final cell = game.solveOrder.first;
    final value = game.puzzle.solution[cell]!;
    final spokenBefore = game.tts.spoken.length;

    await game.enter(tester, cell, value);

    final answer = game.eventsOf(GameEventType.gridAnswer).single;
    expect(answer.data['correct'], isTrue);
    expect(answer.data['expression'] as String, contains('$value'));
    expect(answer.profileId, 'p1');
    expect(game.eventsOf(GameEventType.cellCorrect).single.data['try'], 1);
    expect(game.sounds.played, contains(SoundEffect.correct));
    expect(
      find.descendant(
        of: find.byKey(Key('cell_${cell.id}')),
        matching: find.text('$value'),
      ),
      findsOneWidget,
    );
    // The first correct value always gets a voice line, never a wrong line.
    expect(game.tts.spoken.length, spokenBefore + 1);
    expect(femaleWrongLines, isNot(contains(game.tts.spoken.last)));
    if (game.eventsOf(GameEventType.equationComplete).isEmpty) {
      expect(femalePraiseLines, contains(game.tts.spoken.last));
    }
  });

  testWidgets('A wrong value is gentle; the second wrong try gives a hint', (
    tester,
  ) async {
    final game = TestGame('level_03', 1);
    await game.start(tester);
    final cell = game.solveOrder.first;
    final wrong = game.wrongValue(cell);

    await game.enter(tester, cell, wrong);
    expect(femaleWrongLines, contains(game.tts.spoken.last));
    expect(game.sounds.played, contains(SoundEffect.wrong));
    final event = game.eventsOf(GameEventType.cellWrong).single;
    expect(event.data['value'], wrong);
    expect(event.data['try'], 1);
    expect(
      game.eventsOf(GameEventType.gridAnswer).single.data['correct'],
      isFalse,
    );
    // The wrong value fades out of the cell.
    expect(
      find.descendant(
        of: find.byKey(Key('cell_${cell.id}')),
        matching: find.text('$wrong'),
      ),
      findsNothing,
    );

    // A new child gets the model of the method at once (L3).
    await tester.tap(find.byKey(Key('cell_${cell.id}')));
    await tester.pump();
    for (final digit in '$wrong'.split('')) {
      await tester.tap(find.byKey(Key('pad_$digit')));
      await tester.pump();
    }
    await tester.pump(const Duration(seconds: 1));
    expect(
      game.tts.spoken.any((t) => t.startsWith('רוצה רמז? הנה עזרה קטנה.')),
      isTrue,
    );
    expect(find.byKey(const Key('hintPanel')), findsOneWidget);
    final hint = game.eventsOf(GameEventType.hintUsed).single;
    expect(hint.data['step'], HintStage.model.number);
    expect(hint.data['level'], 'l3');
    expect(game.sounds.played, contains(SoundEffect.hint));
    await tester.tap(find.byKey(const Key('hintCloseButton')));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('The hint button gives the model; a correct value after a '
      'hint gets a star', (tester) async {
    final game = TestGame('level_03', 1);
    await game.start(tester);
    final plan = planHint(game.puzzle, game.puzzle.blanks)!;
    await tester.tap(find.byKey(Key('cell_${plan.cell.id}')));
    await tester.pump();

    await tester.tap(find.byKey(const Key('hintButton')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('hintPanel')), findsOneWidget);
    final hint = game.eventsOf(GameEventType.hintUsed).single;
    expect(hint.data['step'], HintStage.model.number);
    expect(hint.data['family'], plan.problem(game.puzzle.solution).family);

    // A correct value after a hint gets a star and praise for the effort.
    await tester.tap(find.byKey(Key('cell_${plan.cell.id}')));
    await tester.pump();
    for (final digit in '${plan.answer}'.split('')) {
      await tester.tap(find.byKey(Key('pad_$digit')));
      await tester.pump();
    }
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(Key('star_${plan.cell.id}')), findsOneWidget);
    expect(find.byKey(const Key('hintPanel')), findsNothing);
    if (game.eventsOf(GameEventType.equationComplete).isEmpty) {
      expect(game.tts.spoken.last, 'הצלחת! כל הכבוד על ההתמדה.');
    }
    await tester.pumpAndSettle();
  });

  testWidgets('A complete grid gives a celebration and a next grid', (
    tester,
  ) async {
    final game = TestGame('level_03', 1);
    await game.start(tester);
    for (final cell in game.solveOrder) {
      await game.enter(tester, cell, game.puzzle.solution[cell]!);
    }

    final done = game.eventsOf(GameEventType.gridComplete).single;
    expect(done.data['first_try_correct_pct'], 100);
    expect(done.data['grid'], game.puzzle.id);
    expect(game.eventsOf(GameEventType.equationComplete), isNotEmpty);
    expect(game.sounds.played, contains(SoundEffect.gridComplete));
    expect(game.tts.spoken.last, endsWith('רוצה עוד תשבץ? לחצי על החץ.'));
    expect(find.byKey(const Key('starCount')), findsOneWidget);
    expect(find.text('1'), findsWidgets);
    expect(find.byKey(const Key('pad_ok')), findsNothing);

    await tester.tap(find.byKey(const Key('nextGridButton')));
    await tester.pumpAndSettle();
    expect(game.eventsOf(GameEventType.gridStart), hasLength(2));
    expect(find.byKey(const Key('pad_ok')), findsOneWidget);
    expect(game.tts.spoken.last, 'הנה תשבץ חדש. מלאי את המספרים החסרים.');
  });

  testWidgets('Two perfect grids move the child one level up', (tester) async {
    final game = TestGame('level_01', 3);
    await game.start(tester);
    final generator = PuzzleGenerator(curriculum);
    final grids = <String>[];
    for (var grid = 0; grid < 2; grid++) {
      final id = game.eventsOf(GameEventType.gridStart).last.data['grid']!;
      grids.add(id as String);
      final seed = int.parse(id.split('-').last);
      final puzzle = generator.generate(curriculum.level('level_01'), seed);
      for (final step in solvePuzzle(puzzle).steps) {
        await game.enter(tester, step.cell, step.value);
      }
      await tester.tap(find.byKey(const Key('nextGridButton')));
      await tester.pumpAndSettle();
    }
    final start = game.eventsOf(GameEventType.gridStart).last;
    expect(start.data['level'], 'level_02');
    expect(game.tts.spoken.last, startsWith('כל הכבוד! עולים שלב.'));
    expect(game.eventsOf(GameEventType.gridComplete).last.data['next'], 'up');
  });

  testWidgets('A streak of three gets a special line', (tester) async {
    final game = TestGame('level_06', 2);
    await game.start(tester);
    final order = game.solveOrder;
    expect(order.length, greaterThanOrEqualTo(4));
    for (final cell in order.take(3)) {
      await game.enter(tester, cell, game.puzzle.solution[cell]!);
    }
    expect(game.eventsOf(GameEventType.streak).single.data['length'], 3);
    expect(game.tts.spoken.last, 'שלוש ברצף! את אלופה!');
    expect(game.sounds.played, contains(SoundEffect.streak));
  });

  testWidgets('The speaker reads an equation with "כמה" for a blank', (
    tester,
  ) async {
    final game = TestGame('level_03', 1);
    await game.start(tester);
    final equation = game.puzzle.equations.firstWhere(
      (e) => e.cells.any(game.puzzle.blanks.contains),
    );
    await tester.tap(find.byKey(Key('sign_${equation.line.id}_1')));
    await tester.pumpAndSettle();
    expect(game.tts.spoken.last, contains('כמה'));
    expect(game.tts.spoken.last, endsWith('?'));
    expect(game.tts.prepared.last, isNot(contains(RegExp(r'\d'))));
  });

  testWidgets('The keyboard enters a value on macOS', (tester) async {
    final game = TestGame('level_03', 1);
    await game.start(tester);
    final cell = game.solveOrder.firstWhere(
      (c) => game.puzzle.solution[c]! >= 10,
    );
    await tester.tap(find.byKey(Key('cell_${cell.id}')));
    await tester.pump();
    const digitKeys = [
      LogicalKeyboardKey.digit0,
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
      LogicalKeyboardKey.digit5,
      LogicalKeyboardKey.digit6,
      LogicalKeyboardKey.digit7,
      LogicalKeyboardKey.digit8,
      LogicalKeyboardKey.digit9,
    ];
    final value = game.puzzle.solution[cell]!;
    // A wrong digit and Backspace first.
    await tester.sendKeyEvent(LogicalKeyboardKey.digit9);
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    for (final digit in '$value'.split('')) {
      await tester.sendKeyEvent(digitKeys[int.parse(digit)]);
    }
    await tester.pumpAndSettle();
    final answer = game.eventsOf(GameEventType.gridAnswer).single;
    expect(answer.data['correct'], isTrue);
    // Enter submits a value that is too short.
    final next = game.solveOrder.firstWhere(
      (c) => c != cell && game.puzzle.solution[c]! >= 10,
    );
    await tester.tap(find.byKey(Key('cell_${next.id}')));
    await tester.pump();
    // Only the first digit of the answer: the game waits for Enter.
    final first = '${game.puzzle.solution[next]!}'[0];
    await tester.sendKeyEvent(digitKeys[int.parse(first)]);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(
      game.eventsOf(GameEventType.gridAnswer).last.data['correct'],
      isFalse,
    );
  });

  testWidgets('A boy gets the masculine form', (tester) async {
    final game = TestGame('level_03', 1, gender: Gender.male);
    await game.start(tester);
    expect(game.tts.spoken.last, 'מלא את המספרים החסרים.');
    final cell = game.solveOrder.first;
    await game.enter(tester, cell, game.wrongValue(cell));
    expect({
      'כמעט! בוא ננסה שוב.',
      'כמעט! נסה שוב.',
      'עוד ניסיון קטן, אתה בדרך הנכונה.',
    }, contains(game.tts.spoken.last));
  });

  testWidgets('The "always" hint mode shows the first equation', (
    tester,
  ) async {
    final game = TestGame('level_01', 5);
    await game.start(tester);
    expect(
      game.tts.spoken.last,
      anyOf(
        'מלאי את המספרים החסרים. נתחיל מהשורה הזאת.',
        'מלאי את המספרים החסרים. נתחיל מהטור הזה.',
      ),
    );
    expect(game.eventsOf(GameEventType.hintUsed), isEmpty);
  });

  testWidgets('The game accepts a correct value with no OK; OK submits a '
      'short value', (tester) async {
    final game = TestGame('level_03', 1);
    await game.start(tester);
    final cell = game.solveOrder.firstWhere(
      (c) => game.puzzle.solution[c]! >= 10,
    );
    final digits = '${game.puzzle.solution[cell]!}';
    await tester.tap(find.byKey(Key('cell_${cell.id}')));
    await tester.pump();
    await tester.tap(find.byKey(Key('pad_${digits[0]}')));
    await tester.pump();
    // One digit of two: no check yet.
    expect(game.eventsOf(GameEventType.gridAnswer), isEmpty);
    await tester.tap(find.byKey(const Key('pad_ok')));
    await tester.pumpAndSettle();
    final answer = game.eventsOf(GameEventType.gridAnswer).single;
    expect(answer.data['correct'], isFalse);
    expect(femaleWrongLines, contains(game.tts.spoken.last));

    await game.enter(tester, cell, int.parse(digits));
    expect(
      game.eventsOf(GameEventType.gridAnswer).last.data['correct'],
      isTrue,
    );
  });

  for (final (name, size, ratio) in [
    ('the smallest Mac window', const Size(960, 600), 1.0),
    ('a large Mac screen', const Size(3024, 1890), 2.0),
  ]) {
    testWidgets('The largest grids fit $name', (tester) async {
      for (final seed in [0, 1, 2]) {
        final game = TestGame('level_06', seed);
        await game.start(tester, size: size, pixelRatio: ratio);
        expect(tester.takeException(), isNull);
        final board = tester.getRect(find.byType(GridBoard));
        final screen = Offset.zero & (size / ratio);
        expect(screen.contains(board.topLeft), isTrue);
        expect(screen.contains(board.bottomRight - const Offset(1, 1)), isTrue);
        final pad = tester.getSize(find.byKey(const Key('pad_5')));
        expect(pad.width, greaterThanOrEqualTo(56));
      }
    });
  }
}
