import 'package:anastasia/core/midi/midi_service.dart';
import 'package:flutter/foundation.dart';

/// A [MidiService] for tests. It records each command and plays nothing.
class RecordingMidiService implements MidiService {
  final ValueNotifier<MidiStatus> _status = ValueNotifier(MidiStatus.idle);

  /// The commands, for example `on 1 60 96`, `off 1 60`, `program 1 12`.
  final List<String> events = [];
  int readyCalls = 0;

  /// The keys of the notes that started on [channel], in order.
  List<int> notesOn([int channel = MidiChannels.child]) => [
    for (final e in events)
      if (e.startsWith('on $channel ')) int.parse(e.split(' ')[2]),
  ];

  @override
  ValueListenable<MidiStatus> get status => _status;

  @override
  Future<bool> ensureReady() async {
    readyCalls++;
    _status.value = MidiStatus.ready;
    return true;
  }

  @override
  void programChange(int channel, int program, {int bank = 0}) =>
      events.add('program $channel $program');

  @override
  void noteOn(int channel, int key, int velocity) =>
      events.add('on $channel $key $velocity');

  @override
  void noteOff(int channel, int key) => events.add('off $channel $key');

  @override
  void expression(int channel, int value) => events.add('cc11 $channel $value');

  @override
  void allNotesOff([int? channel]) => events.add('all_off ${channel ?? ''}');

  @override
  void dispose() {}
}
