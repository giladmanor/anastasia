/// The MIDI audio service of the app (brief, section 13.2).
///
/// All the music of the music lab is General MIDI. A SoundFont synthesizer
/// plays it. No recorded music is in the app.
library;

import 'package:flutter/foundation.dart';

/// The MIDI channels of the app (1 to 16, as in the MIDI standard).
abstract final class MidiChannels {
  /// The instrument that the child selected.
  static const int child = 1;

  /// The harmony (chords).
  static const int harmony = 2;

  /// The bass.
  static const int bass = 3;

  /// The demonstrations ("Hear it").
  static const int demo = 4;

  /// The drum kit. General MIDI keeps channel 10 for the drums.
  static const int drums = 10;

  /// The short sounds of the UI.
  static const int ui = 16;
}

/// The General MIDI bank of the drum kits in a SoundFont.
const int drumBank = 128;

/// The MIDI control change numbers that the app uses.
abstract final class MidiControl {
  /// Expression (CC11): a volume inside the channel volume.
  static const int expression = 11;

  /// All notes off (CC123).
  static const int allNotesOff = 123;
}

/// The status of the synthesizer.
enum MidiStatus {
  /// The synthesizer did not start yet. [MidiService.ensureReady] starts it.
  idle,

  /// The synthesizer starts and loads the SoundFont.
  loading,

  /// The synthesizer can play.
  ready,

  /// The synthesizer cannot play on this device. The app stays silent.
  unavailable,
}

/// Plays General MIDI notes.
///
/// A channel is a number from 1 to 16 (see [MidiChannels]). A program is the
/// 0-based MIDI program number: the data keeps the 1-based General MIDI
/// number, and the code sends the number minus 1. Each command returns at
/// once, so that a tap sounds at once.
abstract class MidiService {
  /// The status of the synthesizer.
  ValueListenable<MidiStatus> get status;

  /// Starts the synthesizer and loads the SoundFont, one time. Returns true
  /// if the synthesizer can play. A screen with sound calls this when it
  /// opens.
  Future<bool> ensureReady();

  /// Selects the instrument of a channel. [program] is 0-based (0 to 127).
  /// The service keeps the selection and applies it again after a start.
  ///
  /// The future completes when the channel can play the new instrument. The
  /// notes that come before that wait in the service, so they are not lost.
  /// A caller that measures time from the first note (a tune, a rhythm)
  /// waits for the future first.
  Future<void> programChange(int channel, int program, {int bank = 0});

  /// Starts a note. [key] and [velocity] are from 0 to 127.
  void noteOn(int channel, int key, int velocity);

  /// Stops a note.
  void noteOff(int channel, int key);

  /// Sets the expression (CC11) of a channel, from 0 to 127.
  void expression(int channel, int value);

  /// Stops all the notes of [channel], or of all channels if it is null.
  void allNotesOff([int? channel]);

  /// Stops the synthesizer and releases its resources.
  void dispose();
}

/// Writes a line to the log with the `[midi]` tag.
void midiLog(String message) {
  // ignore: avoid_print
  print('[midi] $message');
}

/// Checks the arguments of a MIDI command. Throws an [ArgumentError] if a
/// value is out of its range.
void checkMidiArgs({int? channel, int? value, String name = 'value'}) {
  if (channel != null && (channel < 1 || channel > 16)) {
    throw ArgumentError.value(channel, 'channel', 'must be from 1 to 16');
  }
  if (value != null && (value < 0 || value > 127)) {
    throw ArgumentError.value(value, name, 'must be from 0 to 127');
  }
}

/// A [MidiService] that plays nothing. The app uses it when the
/// synthesizer cannot start. Tests can also use it.
class SilentMidiService implements MidiService {
  SilentMidiService();

  final ValueNotifier<MidiStatus> _status = ValueNotifier(
    MidiStatus.unavailable,
  );

  @override
  ValueListenable<MidiStatus> get status => _status;

  @override
  Future<bool> ensureReady() async => false;

  @override
  Future<void> programChange(int channel, int program, {int bank = 0}) async {}

  @override
  void noteOn(int channel, int key, int velocity) {}

  @override
  void noteOff(int channel, int key) {}

  @override
  void expression(int channel, int value) {}

  @override
  void allNotesOff([int? channel]) {}

  @override
  void dispose() {}
}
