/// The task "Higher or lower?" ("Show it", level 1, brief, section
/// 13.2.5). Pure Dart.
library;

import 'dart:math';

import 'instrument_library.dart';
import 'pitch_config.dart';
import 'transpose.dart';

/// The answer of the child: the second note is higher, lower, or the
/// same. On the screen: first "<" second (higher), first ">" second
/// (lower), first "=" second (same).
enum PitchDirection { higher, lower, same }

/// One question: two notes.
class HigherLowerQuestion {
  const HigherLowerQuestion(this.first, this.second);

  final int first;
  final int second;

  int get interval => (second - first).abs();

  PitchDirection get answer => second > first
      ? PitchDirection.higher
      : second < first
      ? PitchDirection.lower
      : PitchDirection.same;
}

/// The result of one answer.
class HigherLowerOutcome {
  const HigherLowerOutcome({
    required this.correct,
    required this.steppedUp,
    required this.steppedDown,
  });

  final bool correct;

  /// The task became harder (a smaller interval).
  final bool steppedUp;

  /// The task became easier (a larger interval). The game then plays the
  /// matching demonstration again.
  final bool steppedDown;

  /// True if the game must play the demonstration again.
  bool get replayDemo => steppedDown;
}

/// The adaptive state of "Higher or lower?".
///
/// The difficulty is an index into [HigherLowerConfig.intervals]: 0 is the
/// largest interval. After [HigherLowerConfig.stepUpAfter] correct answers
/// in a row, the index goes up one step. After
/// [HigherLowerConfig.stepDownAfter] misses in a row, it goes down one step.
/// A retry of the same question does not count again.
class HigherLowerTask {
  HigherLowerTask({
    required this.config,
    required this.instrument,
    this.level = 0,
    Random? random,
  }) : _random = random ?? Random();

  final HigherLowerConfig config;
  final Instrument instrument;
  final Random _random;

  /// The difficulty: an index into the intervals.
  int level;
  int _correctRun = 0;
  int _missRun = 0;

  /// The interval of the current difficulty, in semitones.
  int get interval => config.intervals[level];

  /// Makes a new question at the current difficulty. Both notes are in the
  /// range of the instrument. From [HigherLowerConfig.sameFrom], some
  /// questions play the same note two times.
  HigherLowerQuestion next() {
    final up = _random.nextBool();
    final span = config.baseHigh - config.baseLow;
    final first = config.baseLow + (span > 0 ? _random.nextInt(span + 1) : 0);
    if (level >= config.sameFrom && _random.nextInt(100) < config.samePercent) {
      final note = first.clamp(instrument.low, instrument.high);
      final shift = octaveShiftInto([first], instrument.low, instrument.high);
      final same = shift == null ? note : first + shift;
      return HigherLowerQuestion(same, same);
    }
    final second = up ? first + interval : first - interval;
    final shift = octaveShiftInto(
      [first, second],
      instrument.low,
      instrument.high,
    );
    if (shift != null) {
      return HigherLowerQuestion(first + shift, second + shift);
    }
    // The range is small: start at an end of the range.
    return up
        ? HigherLowerQuestion(instrument.low, instrument.low + interval)
        : HigherLowerQuestion(instrument.high, instrument.high - interval);
  }

  /// Records the first answer to [question] and changes the difficulty.
  HigherLowerOutcome answer(HigherLowerQuestion question, PitchDirection a) {
    final correct = question.answer == a;
    var up = false;
    var down = false;
    if (correct) {
      _missRun = 0;
      _correctRun++;
      if (_correctRun >= config.stepUpAfter) {
        _correctRun = 0;
        if (level < config.intervals.length - 1) {
          level++;
          up = true;
        }
      }
    } else {
      _correctRun = 0;
      _missRun++;
      if (_missRun >= config.stepDownAfter) {
        _missRun = 0;
        if (level > 0) {
          level--;
          down = true;
        }
      }
    }
    return HigherLowerOutcome(
      correct: correct,
      steppedUp: up,
      steppedDown: down,
    );
  }
}
