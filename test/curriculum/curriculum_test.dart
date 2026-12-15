import 'package:anastasia/core/curriculum/curriculum.dart';
import 'package:anastasia/games/cross_math/logic/cross_math_settings.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/curriculum_files.dart';

const _validSkill = '''
id: a
name_he: "א"
operation: add
operands: {digits: [2, 2]}
result: {min: 20, max: 99}
carry: none
grades: [2]
prerequisites: []
difficulty: 1
''';

const _validLevel = '''
id: l1
name_he: "ל"
step: 0
grades: [2]
skills: [{id: a, weight: 1}]
cross_math: {equations: {min: 10, max: 12}}
''';

List<String> errorsOf(List<String> skills, List<String> levels) {
  try {
    Curriculum.parse(
      skillSources: [
        for (var i = 0; i < skills.length; i++)
          CurriculumSource('s$i.yaml', skills[i]),
      ],
      levelSources: [
        for (var i = 0; i < levels.length; i++)
          CurriculumSource('l$i.yaml', levels[i]),
      ],
    );
    return const [];
  } on CurriculumException catch (e) {
    return e.errors;
  }
}

void main() {
  group('The curriculum data of the repository', () {
    final curriculum = loadCurriculumFiles();

    test('has the skills of the four operations', () {
      expect(
        curriculum.skills.keys,
        containsAll([
          'add_10',
          'sub_10',
          'add_20_carry',
          'sub_20_borrow',
          'add_2d_carry',
          'sub_3d_3d',
          'mul_2_5_10',
          'mul_table_10',
          'div_table_10',
          'mul_2d_1d',
          'div_2d_1d',
        ]),
      );
      expect({
        for (final s in curriculum.skills.values) s.operation,
      }, Operation.values.toSet());
    });

    test('has the 12 levels of the research order (brief, section 7.2)', () {
      expect(curriculum.levels.map((l) => l.id), [
        for (var i = 0; i < 12; i++) 'level_${'$i'.padLeft(2, '0')}',
      ]);
      expect(curriculum.maxStep, 11);
      // The first level with × and the first level with :.
      Set<Operation> ops(String id) => {
        for (final s in curriculum.level(id).skills)
          curriculum.skill(s.skillId).operation,
      };
      for (var i = 0; i < 6; i++) {
        expect(ops('level_0$i'), {Operation.add, Operation.sub});
      }
      expect(ops('level_06'), contains(Operation.mul));
      expect(ops('level_06'), isNot(contains(Operation.div)));
      expect(ops('level_07'), containsAll([Operation.mul, Operation.div]));
      // The old level IDs map to the new levels.
      expect(curriculum.levelForLegacyId('level_00')?.id, 'level_04');
      expect(curriculum.levelForLegacyId('level_04')?.id, 'level_05');
      expect(curriculum.levelForLegacyId('level_06')?.id, 'level_09');
    });

    test('reads the table and the step of a range', () {
      final mul = curriculum.skill('mul_2_5_10');
      expect(mul.factors, [2, 5, 10]);
      expect(mul.accepts(5, 7, 35), isTrue);
      expect(mul.accepts(7, 5, 35), isTrue);
      expect(mul.accepts(3, 7, 21), isFalse); // not in the table
      final div = curriculum.skill('div_2_5_10');
      expect(div.accepts(35, 5, 7), isTrue);
      expect(div.accepts(35, 7, 5), isFalse); // the divisor is not 2, 5, 10
      expect(div.accepts(36, 5, 7), isFalse); // a remainder
      final tens = curriculum.skill('add_tens');
      expect(tens.operands.first, const NumberRange(10, 90, step: 10));
      expect(tens.accepts(30, 40, 70), isTrue);
      expect(tens.accepts(31, 40, 71), isFalse);
    });

    test('has levels sorted by step, each with a cross_math section', () {
      final steps = curriculum.levels.map((l) => l.step).toList();
      expect(steps, [...steps]..sort());
      for (final level in curriculum.levels) {
        expect(() => CrossMathSettings.of(level), returnsNormally);
      }
    });

    test('reads the ranges, the carry rule, and the prerequisites', () {
      final skill = curriculum.skill('add_3d_2d');
      expect(skill.operation, Operation.add);
      expect(skill.operands, [
        const NumberRange(100, 999),
        const NumberRange(10, 99),
      ]);
      expect(skill.result, const NumberRange(110, 999));
      expect(skill.carry, CarryRule.allowed);
      expect(skill.prerequisites, ['add_2d_carry']);
      expect(curriculum.skill('sub_2d_borrow').carry, CarryRule.required);
    });

    test('each skill has valid equations, and each obeys the carry rule', () {
      for (final skill in curriculum.skills.values) {
        var count = 0;
        for (final a in skill.operandRange(0).values) {
          for (final b in skill.operandRange(1).values) {
            final r = skill.operation.apply(a, b);
            if (r == null || !skill.accepts(a, b, r)) continue;
            count++;
            expect(r, inInclusiveRange(0, maxCellValue));
            if (!skill.operation.additive) continue;
            final regroup = skill.operation == Operation.add
                ? hasCarry(a, b)
                : hasBorrow(a, b);
            if (skill.carry == CarryRule.none) expect(regroup, isFalse);
            if (skill.carry == CarryRule.required) expect(regroup, isTrue);
          }
        }
        expect(count, greaterThan(10), reason: skill.id);
      }
    });

    test('selects the default level by grade and moves by one step', () {
      final first = curriculum.defaultLevelForGrade(1);
      // Level 0 is the simplest level: the start of a new profile.
      expect(first.id, 'level_00');
      expect(curriculum.levels.first, first);
      expect(curriculum.defaultLevelForGrade(3).grades, contains(3));
      expect(curriculum.defaultLevelForGrade(9), curriculum.levels.first);
      expect(curriculum.neighbour(first, -1), first);
      expect(curriculum.neighbour(first, 1).step, greaterThan(first.step));
      final last = curriculum.levels.last;
      expect(curriculum.neighbour(last, 1), last);
    });
  });

  group('Carry and borrow', () {
    test('hasCarry finds a carry in each column', () {
      expect(hasCarry(25, 13), isFalse);
      expect(hasCarry(27, 15), isTrue);
      expect(hasCarry(51, 53), isTrue); // tens: 5 + 5
      expect(hasCarry(450, 49), isFalse);
      expect(hasCarry(450, 60), isTrue);
    });

    test('hasBorrow finds a borrow in each column', () {
      expect(hasBorrow(57, 23), isFalse);
      expect(hasBorrow(52, 27), isTrue);
      expect(hasBorrow(310, 20), isTrue); // tens: 1 < 2
      expect(hasBorrow(305, 7), isTrue);
      expect(hasBorrow(999, 999), isFalse);
    });

    test('addition accepts the operands in the two orders', () {
      final skill = loadCurriculumFiles().skill('add_3d_2d');
      expect(skill.accepts(300, 45, 345), isTrue);
      expect(skill.accepts(45, 300, 345), isTrue);
      expect(skill.accepts(45, 300, 346), isFalse);
      final sub = loadCurriculumFiles().skill('sub_3d_2d');
      expect(sub.accepts(345, 45, 300), isTrue);
      expect(sub.accepts(45, 345, -300), isFalse);
    });
  });

  group('Validation', () {
    test('valid data gives no error', () {
      expect(errorsOf([_validSkill], [_validLevel]), isEmpty);
    });

    test('finds a missing field and a bad operation', () {
      final errors = errorsOf(
        [
          _validSkill.replaceFirst('difficulty: 1\n', ''),
          _validSkill
              .replaceFirst('id: a', 'id: b')
              .replaceFirst('add', 'times'),
        ],
        [_validLevel],
      );
      expect(errors.join('\n'), contains('"difficulty" is missing'));
      expect(errors.join('\n'), contains('unknown operation "times"'));
    });

    test('finds an unknown prerequisite and a loop', () {
      final errors = errorsOf(
        [
          _validSkill.replaceFirst('prerequisites: []', 'prerequisites: [b]'),
          _validSkill
              .replaceFirst('id: a', 'id: b')
              .replaceFirst('prerequisites: []', 'prerequisites: [a]'),
          _validSkill
              .replaceFirst('id: a', 'id: c')
              .replaceFirst('prerequisites: []', 'prerequisites: [x]'),
        ],
        [_validLevel],
      );
      expect(errors.join('\n'), contains('"x" is not a skill'));
      expect(errors.join('\n'), contains('loop'));
    });

    test('finds a duplicate ID, bad ranges, and carry with borrow', () {
      final errors = errorsOf(
        [
          _validSkill,
          _validSkill,
          _validSkill
              .replaceFirst('id: a', 'id: d')
              .replaceFirst('max: 99', 'max: 1500')
              .replaceFirst('carry: none', 'carry: none\nborrow: none'),
          _validSkill
              .replaceFirst('id: a', 'id: e')
              .replaceFirst('max: 99', 'max: 1500'),
        ],
        [_validLevel],
      );
      final text = errors.join('\n');
      expect(text, contains('"a" is not unique'));
      expect(text, contains('"carry" or "borrow"'));
      expect(text, contains('from 0 to 999'));
    });

    test('finds a level with an unknown skill and a bad weight', () {
      final errors = errorsOf(
        [_validSkill],
        [
          _validLevel.replaceFirst(
            '[{id: a, weight: 1}]',
            '[{id: z, weight: 1}, {id: a, weight: 0}]',
          ),
        ],
      );
      final text = errors.join('\n');
      expect(text, contains('"z" is not a skill'));
      expect(text, contains('weight of "a"'));
    });

    test('finds a division by 0, a carry rule for ×, a bad table, and a gap '
        'in the steps', () {
      const div = '''
id: d
name_he: "ח"
operation: div
operands: {first: {min: 0, max: 100}, second: {min: 0, max: 10}}
result: {min: 0, max: 10}
grades: [2]
prerequisites: []
difficulty: 2
''';
      final errors = errorsOf(
        [
          _validSkill,
          div,
          div
              .replaceFirst('id: d', 'id: m')
              .replaceFirst('operation: div', 'operation: mul\ncarry: none'),
          _validSkill
              .replaceFirst('id: a', 'id: f')
              .replaceFirst('difficulty: 1', 'difficulty: 1\nfactors: [2]'),
        ],
        [
          _validLevel,
          _validLevel
              .replaceFirst('id: l1', 'id: l2')
              .replaceFirst('step: 0', 'step: 2'),
        ],
      );
      final text = errors.join('\n');
      expect(text, contains('no division by 0'));
      expect(text, contains('"carry" is for "add" and "sub" only'));
      expect(text, contains('"factors" is for "mul" and "div" only'));
      expect(text, contains('with no gap'));
    });

    test('gives a YAML error with the file name', () {
      final errors = errorsOf(['id: [a'], [_validLevel]);
      expect(errors.first, startsWith('s0.yaml: YAML error'));
    });
  });

  group('Cross-math settings', () {
    Level level(String section) => Curriculum.parse(
      skillSources: const [CurriculumSource('s', _validSkill)],
      levelSources: [
        CurriculumSource(
          'l',
          _validLevel.replaceFirst(RegExp(r'cross_math: .*'), section),
        ),
      ],
    ).levels.single;

    test('reads the difficulty controls', () {
      final settings = CrossMathSettings.of(
        level('cross_math: {equations: {min: 12, max: 15}, hints: always}'),
      );
      expect(settings.equationsMin, 12);
      expect(settings.equationsMax, 15);
      expect(settings.hints, HintMode.always);
      final defaults = CrossMathSettings.of(
        level('cross_math: {equations: {min: 10, max: 10}}'),
      );
      expect(defaults.hints, HintMode.onRequest);
    });

    test('refuses bad equation counts and a bad hint mode', () {
      for (final bad in [
        'cross_math: {equations: {min: 1, max: 5}}',
        'cross_math: {equations: {min: 12, max: 10}}',
        'cross_math: {equations: {min: 10, max: 16}}',
        'cross_math: {equations: 12}',
        'cross_math: {equations: {min: 10, max: 12}, hints: sometimes}',
      ]) {
        expect(
          () => CrossMathSettings.of(level(bad)),
          throwsFormatException,
          reason: bad,
        );
      }
    });
  });
}
