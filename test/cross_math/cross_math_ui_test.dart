import 'package:anastasia/core/progress/profile_progress.dart';
import 'package:anastasia/core/adapt/adaptation_rules.dart';
import 'package:anastasia/core/audio/sound_effects.dart';
import 'package:anastasia/core/events/game_events.dart';
import 'package:anastasia/core/profiles/profile.dart';
import 'package:anastasia/games/cross_math/logic/generator.dart';
import 'package:anastasia/games/cross_math/logic/hints.dart';
import 'package:anastasia/games/cross_math/logic/puzzle.dart';
import 'package:anastasia/games/cross_math/logic/solver.dart';
import 'package:anastasia/games/cross_math/ui/grid_board.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_game.dart';

const femaleWrongLines = {
  'כמעט! בואי ננסה שוב.',
  'כמעט! נסי שוב.',
  'עוד ניסיון קטן, את בדרך הנכונה.',
};

/// The compliments for a correct cell and a complete equation.
const femalePraiseLines = {
  'מעולה!',
  'נהדר!',
  'כל הכבוד!',
  'יופי!',
  'מצוין!',
  'אלופה!',
  'וואו!',
  'איזה יופי!',
  'בדיוק!',
  'גאונה!',
  'ממש טוב!',
  'את תותחית!',
  'סופר!',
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
    expect(femalePraiseLines, contains(game.tts.spoken.last));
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
    // A complete equation gets a random compliment, not a fixed line. The
    // same compliment never comes two times in a row.
    expect(game.tts.spoken, isNot(contains('התרגיל מוכן!')));
    final compliments = [
      for (final line in game.tts.spoken)
        if (femalePraiseLines.contains(line)) line,
    ];
    expect(compliments.length, greaterThan(2));
    for (var i = 1; i < compliments.length; i++) {
      expect(compliments[i], isNot(compliments[i - 1]));
    }
    // One star for each correct answer.
    final blanks = game.puzzle.blanks.length;
    expect(
      tester.widget<Text>(find.byKey(const Key('starCount'))).data,
      '$blanks',
    );
    expect(game.repository.data['p1'], contains('"stars":$blanks'));
    expect(find.byKey(const Key('pad_ok')), findsNothing);

    await tester.tap(find.byKey(const Key('nextGridButton')));
    await tester.pumpAndSettle();
    expect(game.eventsOf(GameEventType.gridStart), hasLength(2));
    expect(find.byKey(const Key('pad_ok')), findsOneWidget);
    expect(game.tts.spoken.last, 'הנה תשבץ חדש. מלאי את המספרים החסרים.');
  });

  testWidgets('Perfect grids move the position up, then the next level '
      'comes', (tester) async {
    final game = TestGame('level_01', 3);
    await game.start(tester);
    final generator = PuzzleGenerator(curriculum);
    final rules = AdaptationRules(adaptation);
    final positions = <double>[];
    for (var grid = 0; grid < 6; grid++) {
      final start = game.eventsOf(GameEventType.gridStart).last.data;
      if (start['level'] == 'level_02') break;
      final position = (start['position']! as num).toDouble();
      positions.add(position);
      final seed = int.parse((start['grid']! as String).split('-').last);
      final level = AdaptationRules.levelAt(curriculum, position);
      final puzzle = generator.generate(
        level,
        seed,
        mix: rules.mixAt(
          curriculum,
          position,
          ProfileProgress(profileId: 'p1'),
        ),
      );
      expect(
        puzzle.equations.map((e) => e.levelId),
        start['levels'],
        reason: 'the test makes the same puzzle as the game',
      );
      for (final step in solvePuzzle(puzzle).steps) {
        await game.enter(tester, step.cell, step.value);
      }
      final change = game.eventsOf(GameEventType.levelChange).last.data;
      expect(change['move'], 'up');
      expect(change['source'], 'rules');
      expect(change['to'] as num, greaterThan(position));
      await tester.tap(find.byKey(const Key('nextGridButton')));
      await tester.pumpAndSettle();
    }
    expect(positions.length, inInclusiveRange(1, 4));
    for (var i = 1; i < positions.length; i++) {
      expect(positions[i], greaterThan(positions[i - 1]));
    }
    final start = game.eventsOf(GameEventType.gridStart).last;
    expect(start.data['level'], 'level_02');
    expect(game.tts.spoken.last, startsWith('כל הכבוד! עולים שלב.'));
    final stored = await game.repository.load('p1');
    expect(stored.position, greaterThanOrEqualTo(2));
    expect(stored.levelId, 'level_02');
  });

  testWidgets('A grid with × and : shows the signs and reads them', (
    tester,
  ) async {
    final game = TestGame('level_08', 4);
    await game.start(tester);
    final ops = {for (final e in game.puzzle.equations) e.operation};
    expect(ops, containsAll([Operation.mul, Operation.div]));
    for (final e in game.puzzle.equations) {
      final sign = find.byKey(Key('sign_${e.line.id}_0'));
      expect(
        find.descendant(of: sign, matching: find.text(e.operation.sign)),
        findsOneWidget,
      );
    }
    // The speaker of a division reads "חלקי".
    final division = game.puzzle.equations.firstWhere(
      (e) => e.operation == Operation.div,
    );
    await tester.tap(find.byKey(Key('sign_${division.line.id}_0')));
    await tester.pumpAndSettle();
    expect(game.tts.spoken.last, contains('חלקי'));
    final product = game.puzzle.equations.firstWhere(
      (e) => e.operation == Operation.mul,
    );
    await tester.tap(find.byKey(Key('sign_${product.line.id}_0')));
    await tester.pumpAndSettle();
    expect(game.tts.spoken.last, contains('כפול'));
    // The child solves the grid; each answer counts for its level.
    for (final cell in game.solveOrder) {
      await game.enter(tester, cell, game.puzzle.solution[cell]!);
    }
    expect(find.byKey(const Key('nextGridButton')), findsOneWidget);
    final stored = await game.repository.load('p1');
    expect(stored.levelStats.keys, contains('level_08'));
    expect(
      stored.levelStats.values.fold(0, (sum, s) => sum + s.answers),
      game.puzzle.blanks.length,
    );
  });

  testWidgets('A hint for × shows equal jumps', (tester) async {
    final game = TestGame('level_08', 4);
    await game.start(tester);
    // Fill the cells until the solver step of a × or : equation is next.
    for (final step in solvePuzzle(game.puzzle).steps) {
      if (step.equation.operation == Operation.mul ||
          step.equation.operation == Operation.div) {
        await tester.tap(find.byKey(Key('cell_${step.cell.id}')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('hintButton')));
        await tester.pumpAndSettle();
        final hint = game.eventsOf(GameEventType.hintUsed).last.data;
        expect(hint['method'], anyOf('skipCount', 'countJumps'));
        return;
      }
      await game.enter(tester, step.cell, step.value);
    }
    fail('no × or : equation');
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
