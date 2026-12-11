import 'package:anastasia/core/adapt/grid_result.dart';
import 'package:anastasia/core/adapt/level_rules.dart';
import 'package:flutter_test/flutter_test.dart';

GridResult grid({int blanks = 10, int first = 10, int hints = 0}) => GridResult(
  levelId: 'l',
  blanks: blanks,
  firstTryCorrect: first,
  wrongTries: blanks - first,
  hints: hints,
  time: const Duration(minutes: 1),
);

void main() {
  const rules = LevelRules();

  test('one grid is not enough for a move', () {
    expect(rules.decide([grid()]), LevelMove.stay);
  });

  test('two grids with 90% or more at the first try go up', () {
    expect(rules.decide([grid(first: 9), grid()]), LevelMove.up);
  });

  test('two grids with less than 60% go down', () {
    expect(rules.decide([grid(first: 5), grid(first: 3)]), LevelMove.down);
  });

  test('two grids with many hints go down', () {
    expect(
      rules.decide([grid(first: 7, hints: 3), grid(first: 7, hints: 4)]),
      LevelMove.down,
    );
  });

  test('mixed grids stay', () {
    expect(rules.decide([grid(first: 5), grid()]), LevelMove.stay);
    expect(rules.decide([grid(first: 7), grid(first: 8)]), LevelMove.stay);
  });

  test('only the last grids count', () {
    expect(rules.decide([grid(first: 0), grid(), grid()]), LevelMove.up);
  });
}
