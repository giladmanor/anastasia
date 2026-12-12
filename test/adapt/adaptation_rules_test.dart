import 'package:anastasia/core/adapt/adaptation_config.dart';
import 'package:anastasia/core/adapt/adaptation_rules.dart';
import 'package:anastasia/core/curriculum/curriculum.dart';
import 'package:anastasia/core/progress/profile_progress.dart';
import 'package:anastasia/games/cross_math/logic/generator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/curriculum_files.dart';

const AnswerResult ok = AnswerResult.firstTry;
const AnswerResult wrong = AnswerResult.afterWrong;
const AnswerResult hinted = AnswerResult.afterHint;

/// A progress at [level] with [grids] complete grids and the [answers] in
/// the level window (all for the skill [skill]).
ProfileProgress progressWith(
  List<AnswerResult> answers, {
  int grids = 2,
  String level = 'level_01',
  String skill = 'add_2d_no_carry',
}) {
  final progress = ProfileProgress(profileId: 'p', levelId: level);
  for (final a in answers) {
    progress.recordAnswer(skill, a);
  }
  progress.gridsAtLevel = grids;
  return progress;
}

List<AnswerResult> mix(int good, int bad, {AnswerResult kind = wrong}) => [
  for (var i = 0; i < good; i++) ok,
  for (var i = 0; i < bad; i++) kind,
];

void main() {
  final curriculum = loadCurriculumFiles();
  final config = loadAdaptationFile();
  final rules = AdaptationRules(config);

  group('The adaptation file', () {
    test('has the thresholds of the brief, with a gap for the hysteresis', () {
      expect(config.levelWindow, 20);
      expect(config.up.minGrids, greaterThanOrEqualTo(2));
      expect(config.down.minGrids, greaterThanOrEqualTo(2));
      expect(config.up.firstTryRate, closeTo(0.85, 0.001));
      expect(config.down.firstTryRate, closeTo(0.60, 0.001));
      expect(config.up.firstTryRate, greaterThan(config.down.firstTryRate));
      expect(config.skillFactors.first.factor, greaterThan(1));
    });

    test('gives all the errors of a file that is not valid', () {
      const bad = '''
version: 2
level:
  window: 5
  up: {min_grids: 0, min_answers: 10, first_try_rate: 0.5, max_hint_rate: 2}
  down: {min_grids: 2, min_answers: 3, first_try_rate: 0.6, hint_rate: 0.5}
skills:
  window: 4
  min_answers: 6
  factors: nope
''';
      expect(
        () => AdaptationConfig.parse(bad),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            allOf([
              contains('"version"'),
              contains('level.up.min_grids'),
              contains('level.up.max_hint_rate'),
              contains('"min_answers" must not be more than "level.window"'),
              contains('must be more than'),
              contains('skills.factors'),
              contains('"skills.min_answers"'),
            ]),
          ),
        ),
      );
    });
  });

  group('The level rules', () {
    test('a new profile starts at the first (simplest) level', () {
      final level = AdaptationRules.levelOf(
        curriculum,
        ProfileProgress(profileId: 'p'),
      );
      expect(level, curriculum.levels.first);
      expect(level.id, 'level_00');
      // A level that is not in the curriculum also gives the first level.
      final lost = ProfileProgress(profileId: 'p', levelId: 'gone');
      expect(AdaptationRules.levelOf(curriculum, lost).id, 'level_00');
    });

    test('sustained success over 2 grids goes up one level', () {
      final progress = progressWith(mix(18, 2));
      expect(rules.decideMove(progress), LevelMove.up);
      final decision = rules.decide(
        curriculum,
        curriculum.level('level_01'),
        progress,
      );
      expect(decision.move, LevelMove.up);
      expect(decision.level.id, 'level_02');
      expect(decision.stats.firstTryRate, closeTo(0.9, 0.001));
    });

    test('one grid is not enough, even if it is perfect', () {
      expect(
        rules.decideMove(progressWith(mix(20, 0), grids: 1)),
        LevelMove.stay,
      );
      expect(
        rules.decideMove(progressWith(mix(0, 20), grids: 1)),
        LevelMove.stay,
      );
    });

    test('too few answers are not enough', () {
      expect(rules.decideMove(progressWith(mix(10, 0))), LevelMove.stay);
    });

    test('many hints stop a move up', () {
      // 85% at the first try, but the rest are all after a hint (15%).
      final progress = progressWith(mix(17, 3, kind: hinted));
      expect(rules.decideMove(progress), LevelMove.stay);
    });

    test('sustained difficulty goes down one level', () {
      expect(rules.decideMove(progressWith(mix(10, 10))), LevelMove.down);
    });

    test('many hints go down one level', () {
      expect(
        rules.decideMove(progressWith(mix(10, 10, kind: hinted))),
        LevelMove.down,
      );
    });

    test('the zone between the two rates stays (hysteresis)', () {
      // 60% and 80%: neither up nor down.
      expect(rules.decideMove(progressWith(mix(12, 8))), LevelMove.stay);
      expect(rules.decideMove(progressWith(mix(16, 4))), LevelMove.stay);
    });

    test('only the last answers of the window count', () {
      // An old bad start, then 20 good answers.
      final progress = progressWith([...mix(0, 30), ...mix(20, 0)]);
      expect(rules.decideMove(progress), LevelMove.up);
    });

    test('after a move, the next move needs new grids at the new level', () {
      final progress = progressWith(mix(20, 0));
      final decision = rules.decide(
        curriculum,
        curriculum.level('level_01'),
        progress,
      );
      progress.moveToLevel(decision.level.id);
      expect(progress.levelId, 'level_02');
      expect(progress.gridsAtLevel, 0);
      expect(progress.levelWindow, isEmpty);
      expect(rules.decideMove(progress), LevelMove.stay);
      // One bad grid at the new level does not move the child down at once.
      for (final a in mix(2, 10)) {
        progress.recordAnswer('add_2d_no_carry', a);
      }
      progress.gridsAtLevel = 1;
      expect(rules.decideMove(progress), LevelMove.stay);
    });

    test('the two ends of the level list stay', () {
      final first = curriculum.levels.first;
      final last = curriculum.levels.last;
      final down = rules.decide(
        curriculum,
        first,
        progressWith(mix(0, 20), level: first.id),
      );
      expect(down.move, LevelMove.stay);
      expect(down.level, first);
      final up = rules.decide(
        curriculum,
        last,
        progressWith(mix(20, 0), level: last.id),
      );
      expect(up.move, LevelMove.stay);
      expect(up.level, last);
    });
  });

  group('The skill weights', () {
    final level = curriculum.level('level_04');

    test('a new profile gets the weights of the level file', () {
      final weights = rules.skillWeights(
        level,
        ProfileProgress(profileId: 'p'),
      );
      expect(weights, {for (final s in level.skills) s.skillId: s.weight});
    });

    test('a hard skill comes more often, and each skill stays', () {
      final progress = ProfileProgress(profileId: 'p', levelId: level.id);
      for (final a in mix(2, 8)) {
        progress.recordAnswer('add_2d_carry', a); // 20%: hard
      }
      for (final a in mix(7, 3)) {
        progress.recordAnswer('sub_2d_borrow', a); // 70%: a little hard
      }
      for (final a in mix(10, 0)) {
        progress.recordAnswer('add_2d_no_carry', a); // 100%: easy
      }
      for (final a in mix(0, 3)) {
        progress.recordAnswer('sub_2d_no_borrow', a); // too few answers
      }
      final weights = rules.skillWeights(level, progress);
      expect(weights['add_2d_carry'], 2 * 3);
      expect(weights['sub_2d_borrow'], 2 * 2);
      expect(weights['add_2d_no_carry'], 1);
      expect(weights['sub_2d_no_borrow'], 1);
      for (final s in level.skills) {
        expect(weights[s.skillId], greaterThanOrEqualTo(s.weight));
      }
    });

    test('only the last answers of a skill count', () {
      final progress = ProfileProgress(profileId: 'p');
      for (final a in [...mix(0, 20), ...mix(10, 0)]) {
        progress.recordAnswer('add_2d_carry', a);
      }
      expect(rules.skillFactor(progress.skills['add_2d_carry']), 1);
    });

    test('the generator gives more equations of a heavy skill', () {
      final generator = PuzzleGenerator(curriculum);
      final base = curriculum.level('level_01');
      final heavy = base.withWeights({'add_2d_no_carry': 6});
      int adds(Level level) {
        var count = 0;
        for (var seed = 0; seed < 8; seed++) {
          final puzzle = generator.generate(level, seed);
          count += puzzle.equations
              .where((e) => e.skillId == 'add_2d_no_carry')
              .length;
        }
        return count;
      }

      expect(adds(heavy), greaterThan(adds(base)));
    });
  });
}
