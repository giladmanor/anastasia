import 'package:anastasia/core/adapt/adaptation_config.dart';
import 'package:anastasia/core/adapt/adaptation_rules.dart';
import 'package:anastasia/core/adapt/level_mix.dart';
import 'package:anastasia/core/progress/profile_progress.dart';
import 'package:anastasia/games/cross_math/logic/generator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/curriculum_files.dart';

const AnswerResult ok = AnswerResult.firstTry;
const AnswerResult wrong = AnswerResult.afterWrong;
const AnswerResult hinted = AnswerResult.afterHint;

List<AnswerResult> mix(int good, int bad, {AnswerResult kind = wrong}) => [
  for (var i = 0; i < good; i++) ok,
  for (var i = 0; i < bad; i++) kind,
];

/// The answers of one grid, all at [step].
List<GridAnswer> at(int step, List<AnswerResult> results) => [
  for (final r in results) GridAnswer(step, r),
];

void main() {
  final curriculum = loadCurriculumFiles();
  final config = loadAdaptationFile();
  final rules = AdaptationRules(config);
  final maxStep = curriculum.maxStep;

  group('The adaptation file', () {
    test('has the values of the brief', () {
      expect(config.mix.upReach, 1.0);
      expect(config.mix.downReach, closeTo(1.2, 1e-9));
      expect(config.position.target, closeTo(0.8, 1e-9));
      expect(config.position.deadBand, greaterThan(0));
      expect(
        config.position.maxDown,
        greaterThanOrEqualTo(config.position.maxUp),
      );
      expect(config.skillFactors.first.factor, greaterThan(1));
    });

    test('gives all the errors of a file that is not valid', () {
      const bad = '''
version: 1
mix: {up_reach: 0, down_reach: 1, min_share: 0.7}
update:
  credit: {first_try: 0.5, after_wrong: 0.8, after_hint: 0}
  target: 1
  slope: 1
  gain: -1
  dead_band: 0.05
  min_answers: 0
  max_up: 2
  max_down: 0.5
  early_grids: 3
  early_factor: 2
skills:
  window: 4
  min_answers: 6
  factors: []
''';
      try {
        AdaptationConfig.parse(bad);
        fail('no exception');
      } on FormatException catch (error) {
        final text = error.message;
        for (final part in [
          '"version"',
          'mix.up_reach',
          'min_share',
          'update.credit',
          'update.target',
          'update.gain',
          'min_answers',
          'max_up',
          'skills.min_answers',
        ]) {
          expect(text, contains(part));
        }
      }
    });
  });

  group('The position', () {
    test('a new profile starts at the first level', () {
      final p = ProfileProgress(profileId: 'p');
      expect(AdaptationRules.positionOf(curriculum, p), 0);
      expect(AdaptationRules.levelOf(curriculum, p).id, 'level_00');
    });

    test('the stored position is used and clamped', () {
      final p = ProfileProgress(profileId: 'p', position: 3.4);
      expect(AdaptationRules.positionOf(curriculum, p), 3.4);
      expect(AdaptationRules.levelOf(curriculum, p).step, 3);
      p.position = 99;
      expect(AdaptationRules.positionOf(curriculum, p), maxStep);
    });

    test('an old level maps to a position with legacy_ids', () {
      final cases = {
        'level_00': 4.0,
        'level_03': 4.0,
        'level_04': 5.0,
        'level_05': 9.0,
        'level_06': 9.0,
      };
      cases.forEach((old, position) {
        final p = ProfileProgress(profileId: 'p', legacyLevelId: old);
        expect(
          AdaptationRules.positionOf(curriculum, p),
          position,
          reason: old,
        );
      });
      final unknown = ProfileProgress(profileId: 'p', legacyLevelId: 'gone');
      expect(AdaptationRules.positionOf(curriculum, unknown), 0);
    });

    test('a level ID with no position gives the step of the level', () {
      final p = ProfileProgress(profileId: 'p', levelId: 'level_07');
      expect(AdaptationRules.positionOf(curriculum, p), 7);
    });
  });

  group('The level mix', () {
    test('a whole position is mostly its level, with some review', () {
      final shares = rules.sharesAt(4, maxStep);
      expect(shares.keys.toSet(), {3, 4});
      expect(shares[4], closeTo(0.857, 0.01));
      expect(shares[3], closeTo(0.143, 0.01));
    });

    test('the share of the next level grows with the position', () {
      double next(double p) => rules.sharesAt(p, maxStep)[4] ?? 0;
      expect(next(3.0), 0);
      expect(next(3.2), greaterThan(0));
      expect(next(3.4), greaterThan(next(3.2)));
      expect(next(3.8), greaterThan(next(3.4)));
      expect(rules.sharesAt(3.4, maxStep)[3], closeTo(0.625, 0.01));
      expect(rules.sharesAt(3.4, maxStep)[4], closeTo(0.375, 0.01));
    });

    test('the shares are continuous at a whole position', () {
      final below = rules.sharesAt(3.9999, maxStep);
      final at = rules.sharesAt(4, maxStep);
      for (final step in {...below.keys, ...at.keys}) {
        expect(below[step] ?? 0, closeTo(at[step] ?? 0, 0.01));
      }
    });

    test('the shares have a total of 1 and stay in the level list', () {
      for (var p = 0.0; p <= maxStep; p += 0.1) {
        final shares = rules.sharesAt(p, maxStep);
        expect(shares.values.fold(0.0, (a, b) => a + b), closeTo(1, 1e-9));
        expect(shares.keys.every((s) => s >= 0 && s <= maxStep), isTrue);
        for (final s in shares.values) {
          expect(s, greaterThanOrEqualTo(config.mix.minShare));
        }
      }
      expect(rules.sharesAt(0, maxStep), {0: 1.0});
    });

    test('the mix has the skill weights of the child', () {
      final progress = ProfileProgress(profileId: 'p');
      for (final a in mix(1, 9)) {
        progress.recordAnswer('mul_2_5_10', a);
      }
      final m = rules.mixAt(curriculum, 6, progress);
      final level6 = m.shares.firstWhere((s) => s.level.id == 'level_06');
      final weight = level6.level.skills
          .firstWhere((s) => s.skillId == 'mul_2_5_10')
          .weight;
      expect(weight, 4 * 3);
    });
  });

  group('The position update', () {
    double move(double p, List<GridAnswer> answers, {int grids = 100}) =>
        rules.update(p, answers, maxStep: maxStep, gridsDone: grids).to;

    test('success moves up, difficulty moves down', () {
      expect(move(3, at(3, mix(12, 0))), greaterThan(3));
      expect(move(3, at(3, mix(4, 8, kind: hinted))), lessThan(3));
    });

    test('the expected rate stays: the dead band (hysteresis)', () {
      // 8 at the first try and 4 after a wrong try: credit 0.83, near the
      // target 0.8.
      final update = rules.update(3, at(3, mix(8, 4)), maxStep: maxStep);
      expect(update.to, 3);
      expect(update.reason, 'dead_band');
      expect(update.move, LevelMove.stay);
    });

    test('success on harder equations moves up faster', () {
      final easy = move(3.4, at(3, mix(12, 0)));
      final hard = move(3.4, at(4, mix(12, 0)));
      expect(hard, greaterThan(easy));
    });

    test('errors on easier equations move down more', () {
      final easy = move(4, at(3, mix(4, 8, kind: hinted)));
      final hard = move(4, at(5, mix(4, 8, kind: hinted)));
      expect(easy, lessThan(hard));
    });

    test('one grid moves at most max_up and max_down', () {
      final rule = config.position;
      expect(move(3, at(5, mix(15, 0))) - 3, closeTo(rule.maxUp, 1e-9));
      expect(
        3 - move(3, at(1, mix(0, 15, kind: hinted))),
        closeTo(rule.maxDown, 1e-9),
      );
    });

    test('a new profile moves faster in its first grids', () {
      final early = move(0, at(0, mix(10, 0)), grids: 0);
      final later = move(0, at(0, mix(10, 0)), grids: 50);
      expect(early, greaterThan(later));
    });

    test('the position stays in the level list', () {
      expect(move(0, at(0, mix(0, 12, kind: hinted))), 0);
      expect(
        rules
            .update(0, at(0, mix(0, 12, kind: hinted)), maxStep: maxStep)
            .reason,
        'bound',
      );
      expect(move(maxStep - 0.1, at(maxStep, mix(15, 0))), maxStep);
    });

    test('a grid with few answers does not move the position', () {
      final update = rules.update(3, at(3, mix(3, 0)), maxStep: maxStep);
      expect(update.to, 3);
      expect(update.reason, 'few_answers');
    });

    test('steady success climbs the levels smoothly', () {
      // A child who answers each equation at the first try.
      var p = 0.0;
      var grids = 0;
      final steps = <double>[];
      while (p < 5 && grids < 100) {
        final shares = rules.sharesAt(p, maxStep);
        final answers = [
          for (final e in shares.entries)
            ...at(e.key, mix((12 * e.value).round(), 0)),
        ];
        final next = move(p, answers, grids: grids);
        steps.add(next - p);
        p = next;
        grids++;
      }
      expect(p, greaterThanOrEqualTo(5));
      // Not too fast, not too slow: about 2 to 5 grids for each level.
      expect(grids, inInclusiveRange(10, 25));
      expect(steps.every((s) => s > 0 && s <= 0.71), isTrue);
    });
  });

  group('The skill weights', () {
    final level = curriculum.level('level_05');

    test('a new profile gets the weights of the level file', () {
      final weights = rules.skillWeights(
        level,
        ProfileProgress(profileId: 'p'),
      );
      expect(weights, {for (final s in level.skills) s.skillId: s.weight});
    });

    test('a hard skill comes more often, and each skill stays', () {
      final progress = ProfileProgress(profileId: 'p');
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
    });

    test('only the last answers of a skill count', () {
      final progress = ProfileProgress(profileId: 'p');
      for (final a in [...mix(0, 20), ...mix(10, 0)]) {
        progress.recordAnswer('add_2d_carry', a);
      }
      expect(rules.skillFactor(progress.skills['add_2d_carry']), 1);
    });
  });

  group('The mix in the generator', () {
    final generator = PuzzleGenerator(curriculum);

    test('the shares of the equations follow the mix (with a seed)', () {
      final level3 = curriculum.level('level_03');
      final level4 = curriculum.level('level_04');
      final m = LevelMix([LevelShare(level3, 0.7), LevelShare(level4, 0.3)]);
      var three = 0, four = 0;
      for (var seed = 0; seed < 40; seed++) {
        final puzzle = generator.generate(level3, seed, mix: m);
        for (final e in puzzle.equations) {
          if (e.levelId == 'level_03') three++;
          if (e.levelId == 'level_04') four++;
          expect(e.levelId, anyOf('level_03', 'level_04'));
        }
      }
      final share = four / (three + four);
      expect(share, inInclusiveRange(0.18, 0.42));
    });

    test('the same seed and mix give the same puzzle', () {
      final m = LevelMix([
        LevelShare(curriculum.level('level_07'), 0.6),
        LevelShare(curriculum.level('level_08'), 0.4),
      ]);
      final a = generator.generate(curriculum.level('level_07'), 5, mix: m);
      final b = generator.generate(curriculum.level('level_07'), 5, mix: m);
      expect(a.toString(), b.toString());
    });

    test('a mix with zero share for a level never uses it', () {
      final m = LevelMix([
        LevelShare(curriculum.level('level_02'), 1),
        LevelShare(curriculum.level('level_09'), 0),
      ]);
      for (var seed = 0; seed < 10; seed++) {
        final puzzle = generator.generate(
          curriculum.level('level_02'),
          seed,
          mix: m,
        );
        expect(puzzle.equations.every((e) => e.levelId == 'level_02'), isTrue);
      }
    });
  });
}
