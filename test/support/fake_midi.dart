import 'package:anastasia/core/midi/midi_service.dart';
import 'package:anastasia/core/midi/soundfont_midi_service.dart';
import 'package:flutter/foundation.dart';

import 'sound_font_presets.dart';

/// The (bank, program) of each preset of the SoundFont of the app.
final Set<(int, int)> appSoundFontPresets = soundFontPresets(
  defaultSoundFontAsset,
);

/// A [MidiService] for tests. It records each command and plays nothing.
///
/// The fake is strict: a command that a real synthesizer would play as
/// silence (or not at all) throws a [StateError], and the test fails:
///
/// - a command before [ensureReady];
/// - a note on with velocity 0;
/// - a note on to a channel with no program change (the drum channel has
///   the drum kit at the start);
/// - a program that is not in the SoundFont of the app;
/// - a note on to a channel with the expression (CC11) at 0.
class RecordingMidiService implements MidiService {
  RecordingMidiService({this.strict = true});

  /// False to record the commands with no checks.
  final bool strict;

  final ValueNotifier<MidiStatus> _status = ValueNotifier(MidiStatus.idle);

  /// The commands, for example `on 1 60 96`, `off 1 60`, `program 1 12`.
  final List<String> events = [];
  int readyCalls = 0;

  /// The (bank, program) of each channel.
  final Map<int, (int, int)> programs = {MidiChannels.drums: (drumBank, 0)};

  /// The expression (CC11) of each channel. The default is 127.
  final Map<int, int> expressions = {};

  /// The keys of the notes that started on [channel], in order.
  List<int> notesOn([int channel = MidiChannels.child]) => [
    for (final e in events)
      if (e.startsWith('on $channel ')) int.parse(e.split(' ')[2]),
  ];

  void _check(bool ok, String message) {
    if (strict && !ok) throw StateError('MIDI: $message');
  }

  void _checkStarted(String command) => _check(
    readyCalls > 0,
    '$command before ensureReady: the synthesizer ignores it',
  );

  @override
  ValueListenable<MidiStatus> get status => _status;

  @override
  Future<bool> ensureReady() async {
    readyCalls++;
    _status.value = MidiStatus.ready;
    return true;
  }

  @override
  Future<void> programChange(int channel, int program, {int bank = 0}) async {
    checkMidiArgs(channel: channel, value: program, name: 'program');
    _check(
      appSoundFontPresets.contains((bank, program)),
      'program $program (bank $bank) on channel $channel is not in the '
      'SoundFont',
    );
    programs[channel] = (bank, program);
    events.add('program $channel $program');
  }

  @override
  void noteOn(int channel, int key, int velocity) {
    checkMidiArgs(channel: channel, value: key, name: 'key');
    checkMidiArgs(value: velocity, name: 'velocity');
    _checkStarted('note on $channel $key');
    _check(velocity > 0, 'note on $channel $key with velocity 0');
    _check(
      programs.containsKey(channel),
      'note on $channel $key: the channel has no program',
    );
    _check(
      (expressions[channel] ?? 127) > 0,
      'note on $channel $key: the expression of the channel is 0',
    );
    events.add('on $channel $key $velocity');
  }

  @override
  void noteOff(int channel, int key) {
    checkMidiArgs(channel: channel, value: key, name: 'key');
    events.add('off $channel $key');
  }

  @override
  void expression(int channel, int value) {
    checkMidiArgs(channel: channel, value: value);
    expressions[channel] = value;
    events.add('cc11 $channel $value');
  }

  @override
  void allNotesOff([int? channel]) => events.add('all_off ${channel ?? ''}');

  @override
  void dispose() {}
}
