/// Tunes: notes with a pitch and a length. Pure Dart.
library;

import 'dart:math';

import 'transpose.dart';

/// One note of a tune: a MIDI [key] and a length in eighth notes.
class MusicNote {
  const MusicNote(this.key, this.eighths);

  final int key;
  final int eighths;

  MusicNote withKey(int key) => MusicNote(key, eighths);
  MusicNote withEighths(int eighths) => MusicNote(key, eighths);

  @override
  bool operator ==(Object other) =>
      other is MusicNote && other.key == key && other.eighths == eighths;

  @override
  int get hashCode => Object.hash(key, eighths);

  @override
  String toString() => '[$key, $eighths]';
}

/// A tune: notes one after the other, with no rests.
typedef Tune = List<MusicNote>;

/// The length of an eighth note at [bpm] (a beat is a quarter note).
Duration eighthNote(num bpm) =>
    Duration(microseconds: (30000000 / bpm).round());

/// The length of [tune] in eighth notes.
int tuneEighths(Tune tune) => tune.fold(0, (sum, n) => sum + n.eighths);

/// The keys of [tune].
List<int> tuneKeys(Tune tune) => [for (final n in tune) n.key];

/// Moves [tune] by [semitones].
Tune shiftTune(Tune tune, int semitones) => [
  for (final n in tune) n.withKey(n.key + semitones),
];

/// Moves [tune] by octaves into the range from [low] to [high]. The tune
/// stays as it is if no shift fits.
Tune tuneInRange(Tune tune, int low, int high) {
  final shift = octaveShiftInto(tuneKeys(tune), low, high) ?? 0;
  return shift == 0 ? tune : shiftTune(tune, shift);
}

/// The general shape of a tune.
enum TuneShape {
  /// Each note is higher than the note before it.
  up,

  /// Each note is lower than the note before it.
  down,

  /// Up to a high point, then down.
  hill,

  /// Down to a low point, then up.
  valley,
}

/// Makes [count] steps of a scale (indexes into [scale]) with [shape].
///
/// The result starts from a random place that leaves room for the shape.
/// [count] must be at least 2, and 3 for a hill or a valley. The scale must
/// have enough steps.
List<int> shapeSteps(TuneShape shape, int count, int scaleLength, Random r) {
  switch (shape) {
    case TuneShape.up:
    case TuneShape.down:
      final start = r.nextInt(max(1, scaleLength - count + 1));
      final up = [for (var i = 0; i < count; i++) start + i];
      return shape == TuneShape.up ? up : up.reversed.toList();
    case TuneShape.hill:
    case TuneShape.valley:
      // The turn is in the middle: rise for `a` steps, fall for `b` steps.
      final a = (count - 1) ~/ 2 + (count.isEven ? r.nextInt(2) : 0);
      final b = count - 1 - a;
      final span = max(a, b);
      final low = r.nextInt(max(1, scaleLength - span));
      final peak = low + span;
      final steps = <int>[];
      for (var i = 0; i <= a; i++) {
        steps.add(peak - a + i);
      }
      for (var i = 1; i <= b; i++) {
        steps.add(peak - i);
      }
      if (shape == TuneShape.hill) return steps;
      final top = steps.reduce(max);
      final bottom = steps.reduce(min);
      return [for (final s in steps) top + bottom - s];
  }
}

/// Returns the shape of [keys], or null if it has no clear shape (a
/// repeated note, or more than one turn).
TuneShape? shapeOf(List<int> keys) {
  if (keys.length < 2) return null;
  final dirs = <int>[];
  for (var i = 1; i < keys.length; i++) {
    final d = (keys[i] - keys[i - 1]).sign;
    if (d == 0) return null;
    if (dirs.isEmpty || dirs.last != d) dirs.add(d);
  }
  return switch (dirs) {
    [1] => TuneShape.up,
    [-1] => TuneShape.down,
    [1, -1] => TuneShape.hill,
    [-1, 1] => TuneShape.valley,
    _ => null,
  };
}

/// Returns a copy of [tune] with one note changed by [semitones], up or
/// down. The first note does not change. Returns the index of the changed
/// note and the new tune.
(int, Tune) changeOneNote(Tune tune, int semitones, Random r) {
  final index = tune.length < 2 ? 0 : 1 + r.nextInt(tune.length - 1);
  final sign = r.nextBool() ? 1 : -1;
  final copy = [...tune];
  copy[index] = tune[index].withKey(tune[index].key + sign * semitones);
  return (index, copy);
}

/// Returns a copy of [tune] with the lengths of two neighbor notes swapped,
/// so the rhythm changes and the total length stays. Returns null if all
/// the neighbor notes have the same length.
Tune? changeRhythm(Tune tune, Random r) {
  final places = [
    for (var i = 0; i < tune.length - 1; i++)
      if (tune[i].eighths != tune[i + 1].eighths) i,
  ];
  if (places.isEmpty) return null;
  final i = places[r.nextInt(places.length)];
  final copy = [...tune];
  copy[i] = tune[i].withEighths(tune[i + 1].eighths);
  copy[i + 1] = tune[i + 1].withEighths(tune[i].eighths);
  return copy;
}

/// True if [tune] has two neighbor notes with a different length.
bool canChangeRhythm(Tune tune) {
  for (var i = 0; i < tune.length - 1; i++) {
    if (tune[i].eighths != tune[i + 1].eighths) return true;
  }
  return false;
}

/// Returns [count] different items of [pool] in a random order, or fewer
/// if the pool is small.
List<T> pickDistinct<T>(List<T> pool, int count, Random r) {
  final copy = [...pool]..shuffle(r);
  return copy.take(count).toList();
}
