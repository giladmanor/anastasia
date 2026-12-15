import 'dart:convert';

import 'package:anastasia/core/play_time/play_time_log.dart';
import 'package:flutter_test/flutter_test.dart';

final DateTime t0 = DateTime.utc(2026, 12, 14, 10);
DateTime at(int minutes) => t0.add(Duration(minutes: minutes));

void main() {
  PlayTimeLog newLog() =>
      PlayTimeLog(newSessionAfter: const Duration(minutes: 15));

  test('The log counts the time between start and stop', () {
    final log = newLog();
    expect(log.played('p1', t0), Duration.zero);
    log.start('p1', t0);
    expect(log.runningId, 'p1');
    expect(log.played('p1', at(7)), const Duration(minutes: 7));
    log.stop(at(8));
    expect(log.runningId, isNull);
    // A short pause keeps the session.
    expect(log.played('p1', at(12)), const Duration(minutes: 8));
    log.start('p1', at(12));
    log.stop(at(15));
    expect(log.played('p1', at(15)), const Duration(minutes: 11));
  });

  test('A long pause starts a new session', () {
    final log = newLog();
    log.start('p1', t0);
    log.stop(at(18));
    expect(log.played('p1', at(32)), const Duration(minutes: 18));
    // 15 minutes with no play: the session is new.
    expect(log.played('p1', at(33)), Duration.zero);
    log.start('p1', at(40));
    expect(log.played('p1', at(42)), const Duration(minutes: 2));
  });

  test('With no pause length, a pause never starts a new session', () {
    final log = PlayTimeLog();
    log.start('p1', t0);
    log.stop(at(5));
    log.start('p1', at(500));
    expect(log.played('p1', at(501)), const Duration(minutes: 6));
  });

  test('Each profile has its own time', () {
    final log = newLog();
    log.start('p1', t0);
    // A start for a different profile stops the first count.
    log.start('p2', at(4));
    log.stop(at(6));
    expect(log.played('p1', at(6)), const Duration(minutes: 4));
    expect(log.played('p2', at(6)), const Duration(minutes: 2));
  });

  test('A new session sets the time to 0, also while the count runs', () {
    final log = newLog();
    log.start('p1', t0);
    log.newSession('p1', at(20));
    expect(log.played('p1', at(20)), Duration.zero);
    expect(log.played('p1', at(23)), const Duration(minutes: 3));
    log.forget('p1');
    expect(log.runningId, isNull);
    expect(log.records, isEmpty);
  });

  test('A clock that goes back adds no time', () {
    final log = newLog();
    log.start('p1', at(10));
    log.stop(at(5));
    expect(log.played('p1', at(5)), Duration.zero);
  });

  test('The stored format keeps the time and the last play', () {
    final log = newLog();
    log.start('p1', t0);
    log.stop(at(9));
    log.start('p2', at(10));
    final json =
        jsonDecode(jsonEncode(log.toJson(at(12)))) as Map<String, Object?>;
    expect(json['format'], PlayTimeLog.formatVersion);
    final records = PlayTimeLog.recordsFromJson(json);
    expect(records['p1']!.played, const Duration(minutes: 9));
    expect(records['p1']!.lastPlay, at(9));
    // The running count is in the stored time.
    expect(records['p2']!.played, const Duration(minutes: 2));
    expect(records['p2']!.lastPlay, at(12));

    final back = newLog()..records.addAll(records);
    expect(back.played('p1', at(13)), const Duration(minutes: 9));
  });

  test('An unknown format or bad data throws a FormatException', () {
    expect(
      () => PlayTimeLog.recordsFromJson({'format': 9, 'profiles': {}}),
      throwsFormatException,
    );
    expect(
      () => PlayTimeLog.recordsFromJson({
        'format': 1,
        'profiles': {
          'p1': {'played_seconds': -3},
        },
      }),
      throwsFormatException,
    );
  });
}
