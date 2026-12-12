import 'dart:math';

import 'package:anastasia/core/store/peek_config.dart';
import 'package:anastasia/core/store/peek_scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

final DateTime t0 = DateTime(2026, 12, 12, 10);

const PeekConfig config = PeekConfig(
  firstDelay: SecondsRange(10, 10),
  interval: SecondsRange(40, 40),
  stay: SecondsRange(2, 2),
  slideSeconds: 0.5,
  retrySeconds: 5,
);

PeekScheduler scheduler([int seed = 1]) =>
    PeekScheduler(config: config, start: t0, random: Random(seed));

DateTime at(double seconds) =>
    t0.add(Duration(milliseconds: (seconds * 1000).round()));

void main() {
  test('no peek before the first delay, and no peek with no characters', () {
    final s = scheduler();
    expect(s.poll(at(9), characters: ['a']), isNull);
    expect(s.poll(at(10), characters: const []), isNull);
    final plan = s.poll(at(10), characters: ['a']);
    expect(plan, isNotNull);
    expect(plan!.characterId, 'a');
    expect(plan.stay, const Duration(seconds: 2));
  });

  test('the next peek comes after the peek and the interval', () {
    final s = scheduler();
    expect(s.poll(at(10), characters: ['a']), isNotNull);
    // 10 + 0.5 + 2 + 0.5 + 40 = 53 seconds.
    expect(s.nextAt, at(53));
    expect(s.poll(at(52), characters: ['a']), isNull);
    expect(s.poll(at(53), characters: ['a']), isNotNull);
  });

  test('a busy host delays the peek by the retry time', () {
    final s = scheduler();
    expect(s.poll(at(10), characters: ['a'], busy: true), isNull);
    expect(s.nextAt, at(15));
    expect(s.poll(at(12), characters: ['a']), isNull);
    expect(s.poll(at(15), characters: ['a']), isNotNull);
  });

  test('no place that fits delays the peek', () {
    final s = scheduler();
    expect(s.poll(at(10), characters: ['a'], fits: (_, _) => false), isNull);
    expect(s.nextAt, at(15));
  });

  test('the peek uses only a place that fits', () {
    final s = scheduler();
    final plan = s.poll(
      at(10),
      characters: ['a'],
      fits: (edge, along) => edge == PeekEdge.bottom && along > 0.7,
    );
    expect(plan!.edge, PeekEdge.bottom);
    expect(plan.along, greaterThan(0.7));
  });

  test('with 2 or more characters, never the same one two times in a row', () {
    for (var seed = 0; seed < 20; seed++) {
      final s = scheduler(seed);
      final seen = <String>{};
      String? last;
      var time = 10.0;
      for (var i = 0; i < 30; i++) {
        final plan = s.poll(at(time), characters: ['a', 'b', 'c']);
        expect(plan, isNotNull);
        expect(plan!.characterId, isNot(last));
        last = plan.characterId;
        seen.add(last);
        time += 43;
      }
      expect(seen, {'a', 'b', 'c'});
    }
  });

  test('one character can peek each time', () {
    final s = scheduler();
    expect(s.poll(at(10), characters: ['a'])!.characterId, 'a');
    expect(s.poll(at(53), characters: ['a'])!.characterId, 'a');
  });
}
