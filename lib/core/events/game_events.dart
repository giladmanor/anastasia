/// The game events and the event bus (brief, section 8.4). Pure Dart.
///
/// A game sends events to the bus. In M4 a logger writes each event to the
/// log. In M8 the tutor bridge sends the events to the hub.
library;

import 'dart:async';
import 'dart:convert';

/// The types of the game events.
abstract final class GameEventType {
  static const String gridStart = 'grid_start';
  static const String cellCorrect = 'cell_correct';
  static const String cellWrong = 'cell_wrong';
  static const String gridAnswer = 'grid_answer';
  static const String hintUsed = 'hint_used';
  static const String equationComplete = 'equation_complete';
  static const String streak = 'streak';
  static const String gridComplete = 'grid_complete';
  static const String levelChange = 'level_change';
}

/// One game event.
class GameEvent {
  GameEvent({
    required this.type,
    required this.gameId,
    required this.profileId,
    this.data = const {},
    DateTime? time,
  }) : time = time ?? DateTime.now();

  final String type;
  final DateTime time;
  final String gameId;

  /// The random profile ID. Never the name of the child.
  final String profileId;
  final Map<String, Object?> data;

  Map<String, Object?> toJson() => {
    'type': type,
    'time': time.toUtc().toIso8601String(),
    'game': gameId,
    'profile': profileId,
    'data': data,
  };

  @override
  String toString() => jsonEncode(toJson());
}

/// Sends each game event to its listeners.
class GameEventBus {
  final StreamController<GameEvent> _controller =
      StreamController<GameEvent>.broadcast(sync: true);

  /// The events. A listener gets each event at once.
  Stream<GameEvent> get events => _controller.stream;

  void emit(GameEvent event) {
    if (!_controller.isClosed) _controller.add(event);
  }

  Future<void> close() => _controller.close();
}

/// Writes each event of a bus to the log.
class GameEventLogger {
  GameEventLogger(GameEventBus bus, {void Function(String line)? log})
    : _log = log ?? _defaultLog {
    _subscription = bus.events.listen((event) => _log('[game_event] $event'));
  }

  final void Function(String line) _log;
  late final StreamSubscription<GameEvent> _subscription;

  Future<void> cancel() => _subscription.cancel();

  // ignore: avoid_print
  static void _defaultLog(String line) => print(line);
}
