/// The rules for the level (brief, section 7.2). Pure Dart.
///
/// This is the minimal rules engine of M4. M5 adds the mastery of each skill,
/// the new skills, and the review mix.
library;

import 'grid_result.dart';

/// The decision for the next grid.
enum LevelMove {
  /// Go down one step.
  down(-1),

  /// Stay at the same level.
  stay(0),

  /// Go up one step.
  up(1);

  const LevelMove(this.direction);

  /// -1, 0, or 1.
  final int direction;
}

/// Decides the level of the next grid from the last grids.
class LevelRules {
  const LevelRules({
    this.window = 2,
    this.upRate = 0.9,
    this.downRate = 0.6,
    this.manyHints = 3,
  });

  /// The number of grids that a decision needs.
  final int window;

  /// Go up after [window] grids with this first-try rate or more.
  final double upRate;

  /// Go down after [window] grids with less than this first-try rate.
  final double downRate;

  /// Go down after [window] grids with this number of hints or more.
  final int manyHints;

  /// Decides from [history], the grids at the current level (the last grid is
  /// the last item). The caller clears the history after a move.
  LevelMove decide(List<GridResult> history) {
    if (history.length < window) return LevelMove.stay;
    final last = history.sublist(history.length - window);
    if (last.every((r) => r.firstTryRate >= upRate)) {
      return LevelMove.up;
    }
    if (last.every((r) => r.firstTryRate < downRate || r.hints >= manyHints)) {
      return LevelMove.down;
    }
    return LevelMove.stay;
  }
}
