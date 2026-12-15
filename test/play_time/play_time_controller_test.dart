import 'dart:convert';

import 'package:anastasia/core/events/game_events.dart';
import 'package:anastasia/core/play_time/play_time_controller.dart';
import 'package:anastasia/core/play_time/play_time_store.dart';
import 'package:anastasia/core/profiles/profile.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_profiles.dart';
import 'time_limit_config_test.dart' show loadTimeLimitFile;

/// The controller with a fake clock that a test moves.
class Harness {
  Harness({String? stored})
    : store = MemoryPlayTimeStore(stored),
      bus = GameEventBus() {
    bus.events.listen(events.add);
    controller = PlayTimeController(
      store: store,
      config: loadTimeLimitFile(),
      clock: () => now,
      bus: bus,
    );
  }

  DateTime now = DateTime.utc(2026, 12, 14, 10);
  final MemoryPlayTimeStore store;
  final GameEventBus bus;
  final List<GameEvent> events = [];
  late final PlayTimeController controller;

  List<GameEvent> eventsOf(String type) =>
      events.where((e) => e.type == type).toList();

  /// Moves the clock and the timers of the test.
  Future<void> wait(WidgetTester tester, Duration time) async {
    now = now.add(time);
    await tester.pump(time);
  }
}

void main() {
  testWidgets('The time counts only while a game is open and in view', (
    tester,
  ) async {
    final h = Harness();
    final c = h.controller;
    expect(c.counting, isFalse);
    c.enterGame(noa, 'cross_math');
    expect(c.counting, isTrue);
    await h.wait(tester, const Duration(minutes: 5));
    c.setForeground(false);
    await h.wait(tester, const Duration(minutes: 3));
    c.setForeground(true);
    await h.wait(tester, const Duration(minutes: 2));
    // The break screen stops the count.
    c.setBreakOpen(true);
    await h.wait(tester, const Duration(minutes: 4));
    c.setBreakOpen(false);
    c.leaveGame();
    expect(c.counting, isFalse);
    expect(c.playedOf(noa), const Duration(minutes: 7));
    // The store has the time after the game closes.
    expect(h.store.text, contains('"played_seconds":420'));
    c.dispose();
  });

  testWidgets('At the limit, one time_limit_reached event and a break', (
    tester,
  ) async {
    final h = Harness();
    final c = h.controller;
    c.enterGame(noa, 'music_lab');
    await h.wait(tester, const Duration(minutes: 19));
    expect(c.breakDue(noa), isFalse);
    expect(h.eventsOf(PlayTimeEventType.timeLimitReached), isEmpty);
    await h.wait(tester, const Duration(minutes: 1));
    expect(c.breakDue(noa), isTrue);
    final reached = h.eventsOf(PlayTimeEventType.timeLimitReached).single;
    expect(reached.gameId, 'music_lab');
    expect(reached.profileId, noa.id);
    expect(reached.data, {'session_minutes': 20, 'limit_minutes': 20});
    // The event never has the name of the child.
    expect(reached.toString(), isNot(contains(noa.name)));
    await h.wait(tester, const Duration(minutes: 5));
    expect(h.eventsOf(PlayTimeEventType.timeLimitReached), hasLength(1));

    // A parent allows more play: a new session starts.
    c.newSession(noa);
    expect(c.breakDue(noa), isFalse);
    expect(c.playedOf(noa), Duration.zero);
    expect(
      h.eventsOf(PlayTimeEventType.sessionRestart).single.data['source'],
      'parent',
    );
    await h.wait(tester, const Duration(minutes: 20));
    expect(h.eventsOf(PlayTimeEventType.timeLimitReached), hasLength(2));
    c.leaveGame();
    c.dispose();
  });

  testWidgets('The session length of the profile applies; 0 is no limit', (
    tester,
  ) async {
    final h = Harness();
    final c = h.controller;
    final short = noa.withSessionMinutes(10);
    final free = noa.withSessionMinutes(0);
    expect(c.limitOf(noa), 20);
    expect(c.limitOf(short), 10);
    c.enterGame(short, 'cross_math');
    await h.wait(tester, const Duration(minutes: 10));
    expect(c.breakDue(short), isTrue);
    expect(c.breakDue(free), isFalse);
    c.leaveGame();
    c.dispose();
  });

  testWidgets('A pause of 15 minutes starts a new session', (tester) async {
    final h = Harness();
    final c = h.controller;
    c.enterGame(noa, 'cross_math');
    await h.wait(tester, const Duration(minutes: 20));
    c.leaveGame();
    expect(c.breakDue(noa), isTrue);
    await h.wait(tester, const Duration(minutes: 15));
    expect(c.breakDue(noa), isFalse);
    expect(c.playedOf(noa), Duration.zero);
    c.dispose();
  });

  testWidgets('The stored time stays after a new start of the app', (
    tester,
  ) async {
    final now = DateTime.utc(2026, 12, 14, 10);
    final stored = jsonEncode({
      'format': 1,
      'profiles': {
        noa.id: {'played_seconds': 21 * 60, 'last_play': now.toIso8601String()},
      },
    });
    final h = Harness(stored: stored);
    await h.controller.load();
    expect(h.controller.playedOf(noa), const Duration(minutes: 21));
    expect(h.controller.breakDue(noa), isTrue);
    // A different profile has its own time.
    const other = ChildProfile(id: 'p_other', gender: Gender.male);
    expect(h.controller.breakDue(other), isFalse);
    h.controller.dispose();
  });

  testWidgets('With no data of the time limit, no break is due', (
    tester,
  ) async {
    var now = DateTime.utc(2026, 12, 14, 10);
    final c = PlayTimeController(clock: () => now);
    c.enterGame(noa, 'cross_math');
    now = now.add(const Duration(hours: 3));
    expect(c.playedOf(noa), const Duration(hours: 3));
    expect(c.breakDue(noa), isFalse);
    c.leaveGame();
    c.dispose();
  });
}
