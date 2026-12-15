import 'dart:convert';

import 'package:anastasia/core/events/game_events.dart';
import 'package:anastasia/core/progress/profile_progress.dart';
import 'package:anastasia/core/progress/progress_repository.dart';
import 'package:anastasia/games/cross_math/logic/puzzle.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_game.dart';

String starCount(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('starCount'))).data!;

/// Taps [cell] and types [value], with no wait for the animations.
Future<void> type(WidgetTester tester, Cell cell, int value) async {
  await tester.tap(find.byKey(Key('cell_${cell.id}')));
  await tester.pump();
  for (final digit in '$value'.split('')) {
    await tester.tap(find.byKey(Key('pad_$digit')));
    await tester.pump();
  }
}

final Finder flyingStar = find.byKey(const Key('flyingStar'));

void main() {
  testWidgets('A star pops out of the cell, flies, and then the counter '
      'goes up by 1', (tester) async {
    final game = TestGame('level_00', 1);
    await game.start(tester);
    expect(starCount(tester), '0');
    final cell = game.solveOrder.first;
    final cellCenter = tester.getCenter(find.byKey(Key('cell_${cell.id}')));

    await type(tester, cell, game.puzzle.solution[cell]!);
    await tester.pump();
    expect(flyingStar, findsOneWidget);
    // The counter waits for the star.
    expect(starCount(tester), '0');

    await tester.pump(const Duration(milliseconds: 600));
    expect(flyingStar, findsOneWidget);
    // The star is on its way up to the top bar.
    expect(tester.getCenter(flyingStar).dy, lessThan(cellCenter.dy));
    expect(starCount(tester), '0');

    await tester.pump(const Duration(milliseconds: 450));
    expect(flyingStar, findsNothing);
    expect(starCount(tester), '1');
    // The star is saved at once.
    expect(jsonDecode(game.repository.data['p1']!)['stars'], 1);
    expect(game.eventsOf(GameEventType.cellCorrect).single.data['stars'], 1);
    await tester.pumpAndSettle();
  });

  testWidgets('Two stars can fly at the same time', (tester) async {
    final game = TestGame('level_00', 1);
    await game.start(tester);
    final order = game.solveOrder;
    await type(tester, order[0], game.puzzle.solution[order[0]]!);
    await tester.pump(const Duration(milliseconds: 200));
    await type(tester, order[1], game.puzzle.solution[order[1]]!);
    await tester.pump();
    expect(flyingStar, findsNWidgets(2));
    expect(starCount(tester), '0');
    await tester.pump(const Duration(milliseconds: 900));
    // The first star arrived; the second star is still in the air.
    expect(flyingStar, findsOneWidget);
    expect(starCount(tester), '1');
    await tester.pumpAndSettle();
    expect(starCount(tester), '2');
  });

  testWidgets('A wrong answer gives no star', (tester) async {
    final game = TestGame('level_00', 1);
    await game.start(tester);
    final cell = game.solveOrder.first;
    await type(tester, cell, game.wrongValue(cell));
    await tester.pump();
    expect(flyingStar, findsNothing);
    await tester.pumpAndSettle();
    expect(starCount(tester), '0');
    final progress = await game.repository.load('p1');
    expect(progress.skills.values.single.wrong, 1);
  });

  testWidgets('With "reduce motion", the counter goes up at once', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final game = TestGame('level_00', 1);
    await game.start(tester);
    final cell = game.solveOrder.first;
    await type(tester, cell, game.puzzle.solution[cell]!);
    await tester.pump();
    expect(flyingStar, findsNothing);
    expect(starCount(tester), '1');
    await tester.pumpAndSettle();
  });

  testWidgets('A new profile starts at level 0', (tester) async {
    final game = TestGame(null, 1);
    await game.start(tester);
    expect(
      game.eventsOf(GameEventType.gridStart).single.data['level'],
      'level_00',
    );
    final progress = await game.repository.load('p1');
    expect(progress.levelId, 'level_00');
  });

  testWidgets('The stars and the statistics stay after a restart', (
    tester,
  ) async {
    final first = TestGame(null, 1);
    await first.start(tester);
    for (final cell in first.solveOrder.take(3)) {
      await first.enter(tester, cell, first.puzzle.solution[cell]!);
    }
    expect(starCount(tester), '3');
    // The app closes.
    await tester.pumpWidget(const SizedBox());

    final second = TestGame(null, 2, repository: first.repository);
    await second.start(tester);
    expect(starCount(tester), '3');
    final progress = await second.repository.load('p1');
    expect(progress.totalAnswers, 3);
    expect(progress.levelStats.values.fold(0, (sum, s) => sum + s.answers), 3);
  });

  testWidgets('The game resumes at the saved level', (tester) async {
    final saved = ProfileProgress(profileId: 'p1', levelId: 'level_02')
      ..stars = 41;
    final repository = MemoryProgressRepository({
      'p1': jsonEncode(saved.toJson()),
    });
    final game = TestGame(null, 1, repository: repository);
    await game.start(tester);
    expect(
      game.eventsOf(GameEventType.gridStart).single.data['level'],
      'level_02',
    );
    expect(starCount(tester), '41');
  });

  testWidgets('An old record (format 4) starts at the mapped position', (
    tester,
  ) async {
    final old = ProfileProgress(profileId: 'p1', stars: 9).toJson()
      ..['format'] = 4
      ..['level'] =
          'level_04' // the old level of carry and borrow
      ..['grids_at_level'] = 2
      ..['level_window'] = [1, 1];
    final repository = MemoryProgressRepository({'p1': jsonEncode(old)});
    final game = TestGame(null, 1, repository: repository);
    await game.start(tester);
    final start = game.eventsOf(GameEventType.gridStart).single.data;
    expect(start['level'], 'level_05');
    expect(start['position'], 5.0);
    final saved = await repository.load('p1');
    expect(saved.position, 5.0);
    expect(saved.legacyLevelId, isNull);
    expect(saved.stars, 9);
  });
}
