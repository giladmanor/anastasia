import 'package:material_ui/material_ui.dart';

import 'midi_service.dart';

/// Gives the [MidiService] to the widgets below it.
class MidiScope extends InheritedWidget {
  const MidiScope({super.key, required this.midi, required super.child});

  final MidiService midi;

  /// Returns the MIDI service of the app. If there is no scope, the service
  /// is silent.
  static MidiService of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MidiScope>()?.midi ??
      (_silent ??= SilentMidiService());

  static MidiService? _silent;

  @override
  bool updateShouldNotify(MidiScope oldWidget) => oldWidget.midi != midi;
}
