import 'dart:io';

import 'package:anastasia/core/play_time/time_limit_assets.dart';
import 'package:anastasia/core/play_time/time_limit_config.dart';
import 'package:flutter_test/flutter_test.dart';

/// The data of the repository (`curriculum/time_limit.yaml`).
TimeLimitConfig loadTimeLimitFile() => TimeLimitConfig.parse(
  File(timeLimitAsset).readAsStringSync(),
  name: timeLimitAsset,
);

void main() {
  test('The data file gives the default of 20 minutes', () {
    final config = loadTimeLimitFile();
    expect(config.defaultMinutes, 20);
    expect(config.choices, contains(TimeLimitConfig.noLimit));
    expect(config.choices, contains(20));
    expect(config.newSessionAfter, const Duration(minutes: 15));
    expect(config.minutesFor(null), 20);
    expect(config.minutesFor(45), 45);
    expect(config.minutesFor(0), TimeLimitConfig.noLimit);
  });

  test('The limit is reached at the session length, never with no limit', () {
    expect(TimeLimitConfig.reached(const Duration(minutes: 19), 20), isFalse);
    expect(TimeLimitConfig.reached(const Duration(minutes: 20), 20), isTrue);
    expect(TimeLimitConfig.reached(const Duration(hours: 5), 0), isFalse);
    expect(
      TimeLimitConfig.remaining(const Duration(minutes: 5), 20),
      const Duration(minutes: 15),
    );
    expect(
      TimeLimitConfig.remaining(const Duration(minutes: 25), 20),
      Duration.zero,
    );
    expect(TimeLimitConfig.remaining(const Duration(minutes: 5), 0), isNull);
  });

  test('Data that is not valid gives all the errors in one exception', () {
    const text = '''
version: 2
default_minutes: 25
choices: [10, 10, -5]
new_session_after_minutes: 0
''';
    expect(
      () => TimeLimitConfig.parse(text),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          allOf(
            contains('"version"'),
            contains('the same value two times'),
            contains('0 or more'),
            contains('"default_minutes" must be one of "choices"'),
            contains('"new_session_after_minutes"'),
          ),
        ),
      ),
    );
    expect(
      () => TimeLimitConfig.parse('- a list'),
      throwsA(isA<FormatException>()),
    );
  });
}
