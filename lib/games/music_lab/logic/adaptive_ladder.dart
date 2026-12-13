/// A difficulty ladder for the tasks of the music lab. Pure Dart.
library;

/// The result of one answer on an [AdaptiveLadder].
class LadderStep {
  const LadderStep({required this.steppedUp, required this.steppedDown});

  /// The task became harder.
  final bool steppedUp;

  /// The task became easier. The game plays the demonstration again.
  final bool steppedDown;
}

/// The difficulty of a task: an index from 0 (the easiest) to
/// `steps - 1` (the hardest).
///
/// After [stepUpAfter] correct answers in a row, the level goes up one
/// step. After [stepDownAfter] misses in a row, it goes down one step.
class AdaptiveLadder {
  AdaptiveLadder({
    required this.steps,
    required this.stepUpAfter,
    required this.stepDownAfter,
    int level = 0,
  }) : level = level.clamp(0, steps - 1);

  final int steps;
  final int stepUpAfter;
  final int stepDownAfter;
  int level;
  int _correctRun = 0;
  int _missRun = 0;

  /// Records one counted answer and changes the level.
  LadderStep record(bool correct) {
    var up = false;
    var down = false;
    if (correct) {
      _missRun = 0;
      if (++_correctRun >= stepUpAfter) {
        _correctRun = 0;
        if (level < steps - 1) {
          level++;
          up = true;
        }
      }
    } else {
      _correctRun = 0;
      if (++_missRun >= stepDownAfter) {
        _missRun = 0;
        if (level > 0) {
          level--;
          down = true;
        }
      }
    }
    return LadderStep(steppedUp: up, steppedDown: down);
  }
}
