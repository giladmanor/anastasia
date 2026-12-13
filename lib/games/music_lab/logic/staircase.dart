/// The pitch staircase toy ("Play with it", brief, section 13.2.5). Pure
/// Dart.
library;

import 'instrument_library.dart';
import 'pitch_config.dart';
import 'transpose.dart';

/// The state of the pitch staircase: the steps, the octave shift, and the
/// step of the character.
///
/// The steps play the notes of the data, moved by octaves into the range of
/// the instrument. The "giant leap" moves all the steps by
/// [StaircaseConfig.giantLeap] semitones, if the range permits it.
class Staircase {
  Staircase({
    required this.steps,
    required this.low,
    required this.high,
    required this.leap,
    required this.shift,
    this.position = 0,
  });

  /// Makes the staircase for [instrument]. The shift puts all the steps in
  /// the range of the instrument. If no octave shift does this, the steps
  /// start at the lowest note of the instrument.
  factory Staircase.forInstrument(
    StaircaseConfig config,
    Instrument instrument,
  ) {
    final shift =
        octaveShiftInto(config.steps, instrument.low, instrument.high) ??
        instrument.low - config.steps.first;
    return Staircase(
      steps: config.steps,
      low: instrument.low,
      high: instrument.high,
      leap: config.giantLeap,
      shift: shift,
    );
  }

  /// The notes of the steps before the shift, the lowest first.
  final List<int> steps;

  /// The range of the instrument.
  final int low;
  final int high;

  /// The semitones of the giant leap.
  final int leap;

  /// The semitones that the toy adds to each step.
  int shift;

  /// The step of the character, from 0 (the lowest) to `steps.length - 1`.
  int position;

  int get stepCount => steps.length;

  /// The note of [step] after the shift.
  int noteOf(int step) => steps[step] + shift;

  /// The note of the current step.
  int get note => noteOf(position);

  bool get canStepUp => position < steps.length - 1;
  bool get canStepDown => position > 0;

  /// True if a leap up keeps all the steps in the range.
  bool get canLeapUp => steps.last + shift + leap <= high;

  /// True if a leap down keeps all the steps in the range.
  bool get canLeapDown => steps.first + shift - leap >= low;

  /// Moves the character to [step]. Returns the note to play.
  int goTo(int step) {
    position = step.clamp(0, steps.length - 1);
    return note;
  }

  /// Moves one step up, if possible. Returns the note to play, or null.
  int? stepUp() => canStepUp ? goTo(position + 1) : null;

  /// Moves one step down, if possible. Returns the note to play, or null.
  int? stepDown() => canStepDown ? goTo(position - 1) : null;

  /// Moves all the steps up by the leap, if possible. The character stays
  /// on the same step. Returns the note to play, or null.
  int? leapUp() {
    if (!canLeapUp) return null;
    shift += leap;
    return note;
  }

  /// Moves all the steps down by the leap, if possible. Returns the note to
  /// play, or null.
  int? leapDown() {
    if (!canLeapDown) return null;
    shift -= leap;
    return note;
  }
}
