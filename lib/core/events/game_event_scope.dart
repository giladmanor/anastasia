import 'package:material_ui/material_ui.dart';

import 'game_events.dart';

/// Gives the [GameEventBus] of the app to the widgets below it.
class GameEventScope extends InheritedWidget {
  const GameEventScope({super.key, required this.bus, required super.child});

  final GameEventBus bus;

  /// Returns the bus of the app, or null if there is no scope.
  static GameEventBus? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GameEventScope>()?.bus;

  @override
  bool updateShouldNotify(GameEventScope oldWidget) => oldWidget.bus != bus;
}
