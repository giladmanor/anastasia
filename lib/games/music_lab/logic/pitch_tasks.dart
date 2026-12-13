/// The questions of the pitch tasks "Up, down, or same?", "Find my note",
/// "Sort the animals", and "Make a going-up tune". Pure Dart.
library;

import 'dart:math';

import 'instrument_library.dart';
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

/// Returns the steps that the child can select in "Find my note": [count]
/// step indexes of a staircase with [stepCount] steps, spread evenly and
/// always with the lowest and the highest step.
List<int> findChoices(int count, int stepCount) {
  final n = count.clamp(2, stepCount);
  if (n == stepCount) return [for (var i = 0; i < stepCount; i++) i];
  return {for (var i = 0; i < n; i++) ((stepCount - 1) * i / (n - 1)).round()}
      .toList()
    ..sort();
}

/// Makes the notes of 3 animals for "Sort the animals": different notes in
/// the range of [instrument], with at least [minGap] semitones between
/// each two. The list is in a random order (the order of the animals on the
/// screen). Returns null if the range is too small.
List<int>? sortNotes(int minGap, Instrument instrument, Random random) {
  // Prefer the middle of the range. Use the full range if it is necessary.
  var low = max(instrument.low, 48);
  var high = min(instrument.high, 84);
  if (high - low < 2 * minGap) {
    low = instrument.low;
    high = instrument.high;
  }
  if (high - low < 2 * minGap) return null;
  final a = low + random.nextInt(high - 2 * minGap - low + 1);
  final b = a + minGap + random.nextInt(high - minGap - (a + minGap) + 1);
  final c = b + minGap + random.nextInt(high - (b + minGap) + 1);
  return [a, b, c]..shuffle(random);
}

/// True if the order (the indexes of [notes], lowest first) sorts the notes
/// from low to high.
bool isSortedLowToHigh(List<int> notes, List<int> order) {
  if (order.length != notes.length) return false;
  for (var i = 1; i < order.length; i++) {
    if (notes[order[i]] <= notes[order[i - 1]]) return false;
  }
  return true;
}

/// Returns the index of the first note of [tune] that does not go up from
/// the note before, or null if each note goes up.
int? firstNotRising(List<int> tune) {
  for (var i = 1; i < tune.length; i++) {
    if (tune[i] <= tune[i - 1]) return i;
  }
  return null;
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
