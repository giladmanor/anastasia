import 'package:material_ui/material_ui.dart';

import 'progress_repository.dart';

/// Gives the [ProgressRepository] of the app to the widgets below it.
class ProgressScope extends InheritedWidget {
  const ProgressScope({
    super.key,
    required this.repository,
    required super.child,
  });

  final ProgressRepository repository;

  /// Returns the repository of the app. If there is no scope, returns a
  /// repository in memory: the progress then stays only while the app runs.
  static ProgressRepository of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ProgressScope>()?.repository ??
      _fallback;

  static final ProgressRepository _fallback = MemoryProgressRepository();

  @override
  bool updateShouldNotify(ProgressScope oldWidget) =>
      oldWidget.repository != repository;
}
