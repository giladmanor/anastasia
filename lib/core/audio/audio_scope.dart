import 'package:material_ui/material_ui.dart';

import 'sound_effects.dart';

/// Gives the [SoundEffects] of the app to the widgets below it.
class AudioScope extends InheritedWidget {
  const AudioScope({super.key, required this.effects, required super.child});

  final SoundEffects effects;

  /// Returns the sound effects. Returns [SilentSoundEffects] if there is no
  /// scope.
  static SoundEffects of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AudioScope>()?.effects ??
      const SilentSoundEffects();

  @override
  bool updateShouldNotify(AudioScope oldWidget) => oldWidget.effects != effects;
}
