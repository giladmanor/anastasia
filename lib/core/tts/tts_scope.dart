import 'package:material_ui/material_ui.dart';

import 'tts_service.dart';

/// Gives the [TtsService] to the widgets below it.
class TtsScope extends InheritedWidget {
  const TtsScope({super.key, required this.tts, required super.child});

  final TtsService tts;

  /// Returns the TTS service of the app.
  static TtsService of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<TtsScope>();
    assert(scope != null, 'No TtsScope above this widget.');
    return scope!.tts;
  }

  @override
  bool updateShouldNotify(TtsScope oldWidget) => oldWidget.tts != tts;
}
