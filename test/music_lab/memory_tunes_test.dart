import 'dart:io';
import 'dart:math';

import 'package:anastasia/games/music_lab/logic/music_data_errors.dart';
import 'package:anastasia/games/music_lab/logic/pitch_config.dart';
import 'package:anastasia/games/music_lab/logic/pitch_tasks.dart';
import 'package:flutter_test/flutter_test.dart';

/// The tunes of "Play it back" (brief, section 13.2.5): the folk tunes and
/// the classical themes in `curriculum/music/pitch.yaml`.
void main() {
  final text = File('curriculum/music/pitch.yaml').readAsStringSync();
  final memory = PitchConfig.parse(text).tasks.memory;

  test('all the tunes parse and have their data', () {
    expect(memory.tunes.length, greaterThanOrEqualTo(20));
    for (final tune in memory.tunes) {
      expect(tune.name, isNotEmpty, reason: tune.id);
      expect(tune.title, isNotEmpty, reason: tune.id);
      expect(tune.composer, isNotEmpty, reason: tune.id);
      expect(tune.source, isNotEmpty, reason: tune.id);
      expect(tune.publicDomain, isNotEmpty, reason: tune.id);
      // A tune of a known composer has the Hebrew name for the voice.
      expect(
        tune.composer == 'traditional',
        tune.composerName == null,
        reason: tune.id,
      );
      // The year is before 1926: only the public domain.
      expect(tune.year, inInclusiveRange(1600, 1925), reason: tune.id);
    }
  });

  test('each note is a field, in the range C4 to C5', () {
    for (final tune in memory.tunes) {
      expect(tune.notes.every(memory.fields.contains), isTrue, reason: tune.id);
      expect(tune.notes.reduce(min), greaterThanOrEqualTo(60));
      expect(tune.notes.reduce(max), lessThanOrEqualTo(72));
    }
  });

  test('the lengths fit the ladder and the rhythms fit the notes', () {
    for (final tune in memory.tunes) {
      expect(tune.step, lessThan(memory.lengths.length), reason: tune.id);
      expect(
        tune.notes.length,
        greaterThanOrEqualTo(memory.lengths[tune.step]),
        reason: tune.id,
      );
      final rhythm = tune.rhythm;
      expect(rhythm, isNotNull, reason: tune.id);
      expect(rhythm, hasLength(tune.notes.length), reason: tune.id);
      expect(rhythm!.every((r) => r >= 1 && r <= 16), isTrue);
    }
  });

  test('no two tunes are the same', () {
    final ids = {for (final t in memory.tunes) t.id};
    expect(ids, hasLength(memory.tunes.length));
    final melodies = {for (final t in memory.tunes) '${t.notes}'};
    expect(melodies, hasLength(memory.tunes.length));
    // Also the starts of 5 notes are different, so that the child hears a
    // different tune at the early steps.
    final starts = {for (final t in memory.tunes) '${t.notes.take(5)}'};
    expect(starts, hasLength(memory.tunes.length));
  });

  test('each step of the ladder has 2 tunes or more', () {
    for (var step = 0; step < memory.lengths.length; step++) {
      final tunes = memory.tunesFor(step);
      expect(tunes.length, greaterThanOrEqualTo(2), reason: 'step $step');
      for (final tune in tunes) {
        expect(tune.step, lessThanOrEqualTo(step));
        expect(tune.notes.length, greaterThanOrEqualTo(memory.lengths[step]));
      }
    }
    // The classical themes with big leaps come after the first step.
    expect(memory.tunesFor(0).map((t) => t.id), isNot(contains('minuet_g')));
    expect(memory.tunesFor(7).map((t) => t.id), contains('minuet_g'));
  });

  test('pickMemoryTune never gives the same tune two times in a row', () {
    final random = Random(3);
    for (var step = 0; step < memory.lengths.length; step++) {
      var last = pickMemoryTune(memory, step, random, null);
      for (var i = 0; i < 30; i++) {
        final next = pickMemoryTune(memory, step, random, last);
        expect(next.id, isNot(last.id));
        expect(memory.tunesFor(step), contains(next));
        last = next;
      }
    }
  });

  test('memoryNoteLengths uses the rhythm of the tune', () {
    final fifth = memory.tunes.firstWhere((t) => t.id == 'beethoven_fifth');
    final lengths = memoryNoteLengths(memory, fifth, 4);
    expect(lengths, [
      for (final r in [2, 2, 2, 8]) Duration(milliseconds: r * 130),
    ]);
  });

  MusicDataException errorOf(String changed) {
    try {
      PitchConfig.parse(changed);
    } on MusicDataException catch (e) {
      return e;
    }
    fail('no error');
  }

  test('the parser refuses a repeated tune and a wrong rhythm', () {
    final twice = text.replaceFirst(
      'notes: [69, 69, 69, 65, 67, 67, 67, 64]',
      'notes: [60, 60, 67, 67, 69, 69, 67, 65, 65, 64, 64, 62, 62, 60]',
    );
    expect(errorOf(twice).errors.join(), contains('the same as another tune'));
    final rhythm = text.replaceFirst(
      'rhythm: [2, 2, 2, 8, 2, 2, 2, 8]',
      'rhythm: [2, 2, 2, 8]',
    );
    expect(errorOf(rhythm).errors.join(), contains('"rhythm"'));
  });

  test('the parser refuses a tune that is too short for its step', () {
    final short = text
        .replaceFirst(
          'id: mountain_king\n        name: בהיכל מלך ההרים',
          'id: mountain_king\n        name: בהיכל מלך ההרים',
        )
        .replaceFirst(
          'notes: [62, 64, 65, 67, 69, 65, 69]\n        rhythm: [2, 2, 2, 2, 2, 2, 4]',
          'notes: [62, 64, 65]\n        rhythm: [2, 2, 4]',
        );
    expect(errorOf(short).errors.join(), contains('notes or more'));
  });
}
