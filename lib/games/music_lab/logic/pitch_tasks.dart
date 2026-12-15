/// The questions of the pitch tasks "Up, down, or same?", "Find my note",
/// "Same tune?", and "Play it back". Pure Dart.
library;

import 'dart:math';

import 'instrument_library.dart';
import 'pitch_config.dart';
import 'transpose.dart';

/// The shape of a melody of 3 notes.
enum Contour {
  /// Each note is higher than the note before.
  up,

  /// Each note is lower than the note before.
  down,

  /// The 3 notes are the same.
  same,
}

/// The contour of [notes]: up, down, same, or null for a mixed shape.
Contour? contourOf(List<int> notes) {
  if (notes.length < 2) return null;
  var up = true;
  var down = true;
  var same = true;
  for (var i = 1; i < notes.length; i++) {
    final d = notes[i] - notes[i - 1];
    if (d <= 0) up = false;
    if (d >= 0) down = false;
    if (d != 0) same = false;
  }
  if (up) return Contour.up;
  if (down) return Contour.down;
  if (same) return Contour.same;
  return null;
}

/// Makes the 3 notes of [contour] with [step] semitones between neighbor
/// notes, inside the range of [instrument].
List<int> contourNotes(
  Contour contour,
  int step,
  Instrument instrument,
  Random random,
) {
  final first = 55 + random.nextInt(13);
  final notes = switch (contour) {
    Contour.up => [first, first + step, first + 2 * step],
    Contour.down => [first, first - step, first - 2 * step],
    Contour.same => [first, first, first],
  };
  final shift = octaveShiftInto(notes, instrument.low, instrument.high);
  if (shift != null) return [for (final n in notes) n + shift];
  // A small range: start at the end of the range that has space.
  final base = contour == Contour.down ? instrument.high : instrument.low;
  final sign = switch (contour) {
    Contour.up => 1,
    Contour.down => -1,
    Contour.same => 0,
  };
  return [for (var i = 0; i < 3; i++) base + sign * i * step];
}

/// One question of "Same tune?": the first tune and the second tune. The
/// second tune is the same, or one note is different.
class SameTuneQuestion {
  const SameTuneQuestion(this.first, this.second);

  final List<int> first;
  final List<int> second;

  /// True if the two tunes are the same.
  bool get same => changedIndex == null;

  /// The index of the note that changed, or null.
  int? get changedIndex {
    for (var i = 0; i < first.length; i++) {
      if (first[i] != second[i]) return i;
    }
    return null;
  }
}

/// Makes a question of "Same tune?". The tune has [length] notes on the
/// [scale] (a step walk: each note is near the note before). If [same] is
/// false, one note (not the first) moves [change] semitones up or down.
/// All the notes stay between the lowest and the highest note of [scale].
SameTuneQuestion sameTuneQuestion({
  required List<int> scale,
  required int length,
  required int change,
  required bool same,
  required Random random,
}) {
  var index = random.nextInt(scale.length);
  final tune = <int>[scale[index]];
  for (var i = 1; i < length; i++) {
    final move = random.nextInt(5) - 2;
    index = (index + move).clamp(0, scale.length - 1);
    tune.add(scale[index]);
  }
  if (same) return SameTuneQuestion(tune, List.of(tune));
  final low = scale.first;
  final high = scale.last;
  final at = 1 + random.nextInt(length - 1);
  final up = random.nextBool();
  var moved = tune[at] + (up ? change : -change);
  if (moved < low || moved > high) moved = tune[at] + (up ? -change : change);
  final second = List.of(tune)..[at] = moved;
  return SameTuneQuestion(tune, second);
}

/// Returns the start of [tune] with [length] notes (all the notes if the
/// tune is shorter).
List<int> tuneStart(List<int> tune, int length) =>
    tune.sublist(0, length.clamp(0, tune.length));

/// Compares the notes that the child played with [target]. Returns true
/// if each played note is correct so far.
bool playedSoFarCorrect(List<int> played, List<int> target) {
  if (played.length > target.length) return false;
  for (var i = 0; i < played.length; i++) {
    if (played[i] != target[i]) return false;
  }
  return true;
}

/// Returns the notes of [song] moved by octaves into the lowest (for the
/// bear) or the highest (for the bird) place in the range of [instrument].
/// If the song does not fit, the notes are clamped into the range.
List<int> songInRange(
  List<int> song,
  Instrument instrument, {
  required bool high,
}) {
  int? best;
  for (var octaves = -10; octaves <= 10; octaves++) {
    final shift = octaves * 12;
    final fits = song.every(
      (n) => n + shift >= instrument.low && n + shift <= instrument.high,
    );
    if (!fits) continue;
    if (best == null || (high ? shift > best : shift < best)) best = shift;
  }
  if (best != null) return [for (final n in song) n + best];
  return [for (final n in song) n.clamp(instrument.low, instrument.high)];
}

/// Returns [notes] moved by the octave shift nearest to 0 that puts them in
/// the range of [instrument]. If no shift does this, the notes go into the
/// lowest place of the range (see [songInRange]).
List<int> notesNearMiddle(List<int> notes, Instrument instrument) {
  final shift = octaveShiftInto(notes, instrument.low, instrument.high);
  if (shift == null) return songInRange(notes, instrument, high: false);
  return [for (final n in notes) n + shift];
}

/// Selects a tune of the memory game for the ladder step [step]: a tune
/// that fits the step ([MemoryConfig.tunesFor]), and not [last] if another
/// tune fits.
MemoryTune pickMemoryTune(
  MemoryConfig config,
  int step,
  Random random,
  MemoryTune? last,
) {
  var pool = config.tunesFor(step);
  if (pool.isEmpty) pool = config.tunes;
  final others = [
    for (final tune in pool)
      if (tune.id != last?.id) tune,
  ];
  final from = others.isEmpty ? pool : others;
  return from[random.nextInt(from.length)];
}

/// The time from the start of each of the first [count] notes of [tune] to
/// the start of the next note. A tune with a rhythm uses its sixteenths. A
/// tune with no rhythm gives each note [MemoryConfig.noteMs] and the gap.
List<Duration> memoryNoteLengths(
  MemoryConfig config,
  MemoryTune tune,
  int count,
) {
  final rhythm = tune.rhythm;
  return [
    for (var i = 0; i < count; i++)
      Duration(
        milliseconds: rhythm == null
            ? config.noteMs + config.gapMs
            : rhythm[i] * config.sixteenthMs,
      ),
  ];
}
