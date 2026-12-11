import 'package:anastasia/core/events/game_events.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the bus sends each event to its listeners at once', () {
    final bus = GameEventBus();
    final got = <GameEvent>[];
    bus.events.listen(got.add);
    bus.emit(
      GameEvent(type: GameEventType.streak, gameId: 'g', profileId: 'p'),
    );
    expect(got.single.type, 'streak');
  });

  test('the logger writes the event as JSON', () {
    final bus = GameEventBus();
    final lines = <String>[];
    GameEventLogger(bus, log: lines.add);
    bus.emit(
      GameEvent(
        type: GameEventType.gridAnswer,
        gameId: 'cross_math',
        profileId: 'p1',
        data: {'correct': true, 'expression': '47 + 38 = 85'},
        time: DateTime.utc(2026, 12, 11, 12),
      ),
    );
    expect(lines.single, startsWith('[game_event] {"type":"grid_answer"'));
    expect(lines.single, contains('"expression":"47 + 38 = 85"'));
    expect(lines.single, contains('"time":"2026-12-11T12:00:00.000Z"'));
  });
}
