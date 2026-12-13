/// Moves notes into the range of an instrument. Pure Dart.
library;

/// Returns the octave shift (a multiple of 12 semitones) that puts all the
/// [notes] in the range from [low] to [high]. If more than one shift is
/// possible, the shift nearest to 0 wins (the higher one if there is a tie).
/// Returns null if no shift puts all the notes in the range.
int? octaveShiftInto(List<int> notes, int low, int high) {
  if (notes.isEmpty) return 0;
  final lowest = notes.reduce((a, b) => a < b ? a : b);
  final highest = notes.reduce((a, b) => a > b ? a : b);
  int? best;
  for (var octaves = -10; octaves <= 10; octaves++) {
    final shift = octaves * 12;
    if (lowest + shift < low || highest + shift > high) continue;
    if (best == null || shift.abs() <= best.abs()) best = shift;
  }
  return best;
}
