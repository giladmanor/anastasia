import 'dart:math';

import 'package:anastasia/games/music_lab/logic/module_rules.dart';
import 'package:anastasia/games/music_lab/logic/music_data_errors.dart';
import 'package:anastasia/games/music_lab/logic/music_yaml_reader.dart';
import 'package:anastasia/games/music_lab/logic/tune.dart';
import 'package:flutter_test/flutter_test.dart';

const MasteryRule rule = MasteryRule(
  task: 'a',
  window: 4,
  correct: 3,
  minDifficulty: 1,
  passTasks: ['b'],
);

void main() {
  group('ModuleRecord', () {
    test('records only the task of the rule and the passed tasks', () {
      final record = ModuleRecord();
      record.record(rule, 'a', 1, true);
      record.record(rule, 'c', 1, true);
      record.record(rule, 'b', 0, false);
      expect(record.recent, hasLength(1));
      expect(record.passed, isEmpty);
      record.record(rule, 'b', 0, true);
      expect(record.passed, {'b'});
    });

    test('mastery needs the window, the difficulty, and a pass', () {
      final record = ModuleRecord();
      for (var i = 0; i < 4; i++) {
        record.record(rule, 'a', 1, true);
      }
      expect(record.meetsMastery(rule), isFalse, reason: 'no pass');
      record.record(rule, 'b', 0, true);
      expect(record.updateMastery(rule), isTrue);
      expect(record.updateMastery(rule), isFalse, reason: 'only one time');
      expect(record.mastered, isTrue);
    });

    test('an easy answer does not count for mastery', () {
      final record = ModuleRecord(passed: {'b'});
      for (var i = 0; i < 4; i++) {
        record.record(rule, 'a', 0, true);
      }
      expect(record.meetsMastery(rule), isFalse);
    });

    test('goes to JSON and back; a bad value gets the default', () {
      final record = ModuleRecord(taskLevels: {'a': 2})
        ..record(rule, 'a', 2, true)
        ..record(rule, 'b', 0, true);
      final copy = ModuleRecord.fromJson(record.toJson());
      expect(copy.toJson(), record.toJson());
      final bad = ModuleRecord.fromJson({
        'mastered': 'yes',
        'recent': 'x',
        'passed': [1],
        'task_levels': {'a': -1},
      });
      expect(bad.mastered, isFalse);
      expect(bad.recent, isEmpty);
      expect(bad.passed, isEmpty);
      expect(bad.taskLevels, isEmpty);
      expect(ModuleRecord.fromJson(null).mastered, isFalse);
    });
  });

  group('MasteryRule.read', () {
    test('finds an unknown task and a bad window', () {
      final r = MusicYamlReader('x.yaml');
      final doc = r.load('''
mastery:
  task: nope
  window: 2
  correct: 5
  min_difficulty: 0
  pass_tasks: [zzz]
''');
      MasteryRule.read(r, doc, {'a', 'b'});
      expect(() => r.check(), throwsA(isA<MusicDataException>()));
      expect(r.errors, hasLength(3));
    });
  });

  group('MusicYamlReader', () {
    test('reads a tune and refuses a bad note', () {
      final r = MusicYamlReader('x.yaml');
      final doc = r.load('good: [[60, 2], [64, 1]]\nbad: [[60, 0]]\n');
      expect(r.tune(doc, 'good', 'x'), const [
        MusicNote(60, 2),
        MusicNote(64, 1),
      ]);
      expect(r.tune(doc, 'bad', 'x'), isEmpty);
      expect(r.errors, hasLength(1));
    });
  });

  group('tunes', () {
    const tune = [MusicNote(60, 2), MusicNote(64, 1), MusicNote(67, 1)];

    test('the length and the shift into a range', () {
      expect(tuneEighths(tune), 4);
      expect(tuneKeys(tuneInRange(tune, 70, 90)), [72, 76, 79]);
      expect(tuneInRange(tune, 0, 5), tune);
    });

    test('shapeSteps makes each shape', () {
      final r = Random(3);
      for (var i = 0; i < 50; i++) {
        for (final shape in TuneShape.values) {
          for (final count in [3, 4, 5, 6]) {
            final steps = shapeSteps(shape, count, 8, r);
            expect(steps, hasLength(count));
            expect(steps.every((s) => s >= 0 && s < 8), isTrue);
            expect(shapeOf(steps), shape, reason: '$shape $steps');
          }
        }
      }
    });

    test('shapeOf finds no shape in a zigzag or a repeat', () {
      expect(shapeOf([1, 3, 2, 4]), isNull);
      expect(shapeOf([1, 1, 2]), isNull);
    });

    test('changeOneNote changes one note, not the first', () {
      final r = Random(1);
      for (var i = 0; i < 20; i++) {
        final (index, changed) = changeOneNote(tune, 2, r);
        expect(index, greaterThan(0));
        expect((changed[index].key - tune[index].key).abs(), 2);
        expect(tuneEighths(changed), tuneEighths(tune));
      }
    });

    test('changeRhythm keeps the length and the notes', () {
      final r = Random(1);
      final changed = changeRhythm(tune, r)!;
      expect(tuneKeys(changed), tuneKeys(tune));
      expect(tuneEighths(changed), tuneEighths(tune));
      expect(changed, isNot(tune));
      expect(
        changeRhythm(const [MusicNote(60, 1), MusicNote(62, 1)], r),
        isNull,
      );
    });
  });
}
