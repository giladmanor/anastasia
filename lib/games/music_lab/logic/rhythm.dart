/// The rhythm logic of the music lab: patterns, the scoring of taps, the
/// latency calibration, and the questions of the rhythm tasks (brief,
/// section 13.2.11). Pure Dart. The times are [Duration] values from a
/// monotonic clock, so the tests can use fake times.
library;

import 'dart:math';

/// A rhythm pattern: a list of lengths in eighth notes. A positive value is
/// a note, a negative value is a rest. For example `[2, 1, 1, -2, 2]` is a
/// quarter note, two eighth notes, a quarter rest, and a quarter note.
typedef RhythmPattern = List<int>;

/// The length of one eighth note at [bpm] (the beat is a quarter note).
Duration eighthAt(num bpm) =>
    Duration(microseconds: (60000000 / bpm / 2).round());

/// The length of one beat at [bpm].
Duration beatAt(num bpm) => Duration(microseconds: (60000000 / bpm).round());

/// The total length of [pattern] in eighth notes.
int patternEighths(RhythmPattern pattern) =>
    pattern.fold(0, (sum, v) => sum + v.abs());

/// The number of notes (not rests) in [pattern].
int noteCount(RhythmPattern pattern) => pattern.where((v) => v > 0).length;

/// One note of a pattern in time.
class RhythmNote {
  const RhythmNote(this.start, this.length, this.eighths);

  /// The time from the start of the pattern.
  final Duration start;
  final Duration length;

  /// The length in eighth notes (1 short, 2 or more long).
  final int eighths;
}

/// The notes of [pattern] at [bpm], from the start of the pattern.
List<RhythmNote> patternNotes(RhythmPattern pattern, num bpm) {
  final eighth = eighthAt(bpm);
  final notes = <RhythmNote>[];
  var at = 0;
  for (final v in pattern) {
    if (v > 0) notes.add(RhythmNote(eighth * at, eighth * v, v));
    at += v.abs();
  }
  return notes;
}

/// True if two patterns are the same.
bool samePattern(RhythmPattern a, RhythmPattern b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// The result of "Tap the beat".
class BeatTapScore {
  const BeatTapScore(this.hits, this.offsets);

  /// One value for each beat: true if a tap came inside the window.
  final List<bool> hits;

  /// The offset of the matched tap of each beat in milliseconds (after the
  /// latency correction; negative is early), or null.
  final List<int?> offsets;

  int get hitCount => hits.where((h) => h).length;

  /// The part of the beats with a tap inside the window, from 0 to 1.
  double get ratio => hits.isEmpty ? 0 : hitCount / hits.length;
}

/// Scores the [taps] against the [beats].
///
/// [latencyMs] (from the calibration) is taken away from each tap. Each tap
/// matches at most one beat. A beat is a hit if a tap is not more than
/// [windowMs] milliseconds from it.
BeatTapScore scoreBeatTaps(
  List<Duration> beats,
  List<Duration> taps, {
  required int latencyMs,
  required int windowMs,
}) {
  final used = List<bool>.filled(taps.length, false);
  final hits = <bool>[];
  final offsets = <int?>[];
  final latency = Duration(milliseconds: latencyMs);
  for (final beat in beats) {
    int? best;
    var bestDistance = windowMs + 1;
    for (var i = 0; i < taps.length; i++) {
      if (used[i]) continue;
      final offset = (taps[i] - latency - beat).inMilliseconds;
      if (offset.abs() < bestDistance) {
        bestDistance = offset.abs();
        best = i;
      }
    }
    if (best != null && bestDistance <= windowMs) {
      used[best] = true;
      hits.add(true);
      offsets.add((taps[best] - latency - beat).inMilliseconds);
    } else {
      hits.add(false);
      offsets.add(null);
    }
  }
  return BeatTapScore(hits, offsets);
}

/// The result of "Echo me".
class EchoScore {
  const EchoScore({
    required this.matched,
    required this.tapCount,
    required this.noteCount,
  });

  /// One value for each note of the pattern: true if a tap matched it.
  final List<bool> matched;
  final int tapCount;
  final int noteCount;

  /// True if each note has a tap and there are no extra taps.
  bool get correct => tapCount == noteCount && matched.every((m) => m);
}

/// Scores an echo: the [taps] of the child against the notes of [pattern]
/// at [bpm].
///
/// The first tap is the start of the echo, so a constant delay (also the
/// latency) does not change the score. A note matches if a tap is not more
/// than [windowMs] milliseconds from it.
EchoScore scoreEcho(
  RhythmPattern pattern,
  num bpm,
  List<Duration> taps, {
  required int windowMs,
}) {
  final notes = patternNotes(pattern, bpm);
  if (taps.isEmpty) {
    return EchoScore(
      matched: List.filled(notes.length, false),
      tapCount: 0,
      noteCount: notes.length,
    );
  }
  final start = taps.first;
  final relative = [for (final t in taps) t - start];
  final used = List<bool>.filled(relative.length, false);
  final matched = <bool>[];
  for (final note in notes) {
    int? best;
    var bestDistance = windowMs + 1;
    for (var i = 0; i < relative.length; i++) {
      if (used[i]) continue;
      final d = (relative[i] - note.start).inMilliseconds.abs();
      if (d < bestDistance) {
        bestDistance = d;
        best = i;
      }
    }
    if (best != null && bestDistance <= windowMs) {
      used[best] = true;
      matched.add(true);
    } else {
      matched.add(false);
    }
  }
  return EchoScore(
    matched: matched,
    tapCount: taps.length,
    noteCount: notes.length,
  );
}

/// The latency from the "tap to the click" calibration, in milliseconds.
///
/// For each tap, the function finds the nearest click. It uses only the
/// taps that are not more than [maxOffsetMs] from a click. The result is
/// the median of these offsets, from 0 to [maxOffsetMs]. Returns null if
/// fewer than [minTaps] taps are usable.
int? calibrationOffset(
  List<Duration> clicks,
  List<Duration> taps, {
  required int maxOffsetMs,
  required int minTaps,
}) {
  if (clicks.isEmpty) return null;
  final offsets = <int>[];
  for (final tap in taps) {
    var best = (tap - clicks.first).inMilliseconds;
    for (final click in clicks) {
      final d = (tap - click).inMilliseconds;
      if (d.abs() < best.abs()) best = d;
    }
    if (best.abs() <= maxOffsetMs) offsets.add(best);
  }
  if (offsets.length < minTaps) return null;
  offsets.sort();
  final mid = offsets.length ~/ 2;
  final median = offsets.length.isOdd
      ? offsets[mid]
      : ((offsets[mid - 1] + offsets[mid]) / 2).round();
  return median.clamp(0, maxOffsetMs);
}

/// Changes [pattern] [count] times, with the same total length. A change
/// splits a long note into short notes, joins two short notes into one
/// long note, or changes a long note into a rest. Returns a pattern that is
/// different from [pattern] (if a change is possible).
RhythmPattern mutatePattern(RhythmPattern pattern, int count, Random random) {
  var result = List.of(pattern);
  for (var n = 0; n < count; n++) {
    final options = <RhythmPattern Function()>[];
    for (var i = 0; i < result.length; i++) {
      final v = result[i];
      if (v == 2) {
        options.add(
          () => [...result.sublist(0, i), 1, 1, ...result.sublist(i + 1)],
        );
        if (i > 0) {
          options.add(
            () => [...result.sublist(0, i), -2, ...result.sublist(i + 1)],
          );
        }
      }
      if (v == 1 && i + 1 < result.length && result[i + 1] == 1) {
        options.add(
          () => [...result.sublist(0, i), 2, ...result.sublist(i + 2)],
        );
      }
    }
    if (options.isEmpty) break;
    result = options[random.nextInt(options.length)]();
  }
  return result;
}

/// One question of "Which blocks match?": the pattern that plays and the
/// three pictures (one of them is the pattern).
class BlocksQuestion {
  const BlocksQuestion(this.choices, this.answer);

  final List<RhythmPattern> choices;

  /// The index of the correct choice.
  final int answer;

  RhythmPattern get pattern => choices[answer];
}

/// Makes a question of "Which blocks match?". The two other pictures have
/// [changes] changes each, so a smaller value is harder.
BlocksQuestion blocksQuestion(
  List<RhythmPattern> patterns,
  int changes,
  Random random,
) {
  final answer = patterns[random.nextInt(patterns.length)];
  final choices = <RhythmPattern>[answer];
  for (var tries = 0; choices.length < 3 && tries < 100; tries++) {
    final decoy = mutatePattern(answer, changes, random);
    if (noteCount(decoy) == 0) continue;
    if (choices.any((c) => samePattern(c, decoy))) continue;
    choices.add(decoy);
  }
  // A pattern with few changes: use other patterns of the data.
  for (final p in patterns) {
    if (choices.length >= 3) break;
    if (!choices.any((c) => samePattern(c, p))) choices.add(p);
  }
  choices.shuffle(random);
  return BlocksQuestion(
    choices,
    choices.indexWhere((c) => samePattern(c, answer)),
  );
}

/// The answer of "Faster or slower?".
enum TempoChange { faster, slower }

/// One question of "Faster or slower?": the same pattern at two tempos.
class TempoQuestion {
  const TempoQuestion(this.firstBpm, this.secondBpm);

  final double firstBpm;
  final double secondBpm;

  TempoChange get answer =>
      secondBpm > firstBpm ? TempoChange.faster : TempoChange.slower;
}

/// Makes a question of "Faster or slower?" with the tempo [ratio] (more
/// than 1; a smaller ratio is harder).
TempoQuestion tempoQuestion(double baseBpm, double ratio, Random random) =>
    random.nextBool()
    ? TempoQuestion(baseBpm, baseBpm * ratio)
    : TempoQuestion(baseBpm, baseBpm / ratio);

/// The result of the check of a dragon rhythm.
enum DragonCheck {
  /// The rhythm fills the bar and has a long note and a short note.
  ok,

  /// The bar is not full yet.
  notFull,

  /// The rhythm has no long note.
  needLong,

  /// The rhythm has no short note.
  needShort,
}

/// Checks a rhythm for the dragon: it must fill [barEighths] and have at
/// least one long note ([long] eighths or more) and one short note ([short]
/// eighths).
DragonCheck checkDragon(
  RhythmPattern pattern, {
  required int barEighths,
  required int long,
  required int short,
}) {
  if (patternEighths(pattern) != barEighths) return DragonCheck.notFull;
  if (!pattern.any((v) => v >= long)) return DragonCheck.needLong;
  if (!pattern.any((v) => v > 0 && v <= short)) return DragonCheck.needShort;
  return DragonCheck.ok;
}

/// The grid of the "Beat Grid" toy: rows of sounds and 8 steps.
class BeatGrid {
  BeatGrid({required this.rows, required this.steps})
    : _cells = List.generate(rows, (_) => List.filled(steps, false));

  final int rows;
  final int steps;
  final List<List<bool>> _cells;

  bool isOn(int row, int step) => _cells[row][step];

  void toggle(int row, int step) => _cells[row][step] = !_cells[row][step];

  void clear() {
    for (final row in _cells) {
      row.fillRange(0, steps, false);
    }
  }

  /// The rows that sound at [step].
  List<int> rowsAt(int step) => [
    for (var r = 0; r < rows; r++)
      if (_cells[r][step]) r,
  ];
}

/// Returns the tempo for a dial position from 0 (the turtle) to 1 (the
/// rabbit), rounded to a whole number.
int tempoAt(double position, int minBpm, int maxBpm) =>
    (minBpm + (maxBpm - minBpm) * position.clamp(0, 1)).round();

/// The rhythm syllables of the Kodály method (brief, section 13.2.11).
///
/// A quarter note is "ta", two eighth notes are "ti-ti", a half note is
/// "ta-a", and a rest is silent. The texts are data
/// (`curriculum/music/rhythm.yaml`, `syllables`).
class RhythmSyllables {
  const RhythmSyllables({
    this.quarter = 'ta',
    this.eighth = 'ti',
    this.half = 'ta-a',
    this.rest = 'sh',
  });

  /// The syllable of a quarter note (2 eighths).
  final String quarter;

  /// The syllable of an eighth note (1 eighth).
  final String eighth;

  /// The syllable of a note of 3 eighths or more.
  final String half;

  /// The syllable of a rest.
  final String rest;

  /// The syllable of each part of [pattern] (a note or a rest).
  List<String> of(RhythmPattern pattern) => [
    for (final v in pattern)
      v < 0
          ? rest
          : v == 1
          ? eighth
          : v == 2
          ? quarter
          : half,
  ];

  /// The text that the voice speaks for [pattern]. Two eighth notes in a
  /// row join with a hyphen ("ti-ti"). The parts are separated by commas,
  /// so that the voice makes a short stop between them.
  String spoken(RhythmPattern pattern) {
    final words = <String>[];
    final parts = of(pattern);
    for (var i = 0; i < parts.length; i++) {
      if (pattern[i] == 1 && i + 1 < parts.length && pattern[i + 1] == 1) {
        words.add('${parts[i]}-${parts[i + 1]}');
        i++;
      } else {
        words.add(parts[i]);
      }
    }
    return words.join(', ');
  }
}

/// The body moves of the "Move to the beat" demonstration (Orff body
/// percussion and Dalcroze movement). The data gives the order.
enum BodyMove { clap, pat, march, stamp }
