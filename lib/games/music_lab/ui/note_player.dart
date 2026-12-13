import 'dart:async';

import '../../../core/midi/midi_service.dart';

/// Plays notes of a fixed length on a [MidiService], and short sequences.
///
/// Each note starts at once. A timer stops it after its length. A new note
/// on the same key keeps sounding: the timer of the old note does not stop
/// it. [stop] cancels the timers and the sequences, and stops the notes.
class NotePlayer {
  NotePlayer(this.midi);

  final MidiService midi;
  final Set<Timer> _timers = {};
  final Map<(int, int), int> _latest = {};
  final Set<Completer<void>> _waits = {};
  int _token = 0;
  int _sequence = 0;

  /// Called when a note starts, for example to show the picture of the
  /// instrument.
  void Function(int channel, Duration length)? onNote;

  /// Plays one note for [length].
  void play(int channel, int key, int velocity, Duration length) {
    onNote?.call(channel, length);
    final token = ++_token;
    _latest[(channel, key)] = token;
    midi.noteOn(channel, key, velocity);
    late final Timer timer;
    timer = Timer(length, () {
      _timers.remove(timer);
      if (_latest[(channel, key)] != token) return;
      _latest.remove((channel, key));
      midi.noteOff(channel, key);
    });
    _timers.add(timer);
  }

  /// Plays [keys] one after the other. Each note sounds for [length], then
  /// a silence of [gap] comes. Returns false if [stop] or a new sequence
  /// cancels this sequence.
  Future<bool> sequence(
    int channel,
    List<int> keys,
    int velocity, {
    required Duration length,
    Duration gap = Duration.zero,
  }) async {
    final id = ++_sequence;
    for (var i = 0; i < keys.length; i++) {
      if (id != _sequence) return false;
      play(channel, keys[i], velocity, length);
      await _wait(length + (i < keys.length - 1 ? gap : Duration.zero));
    }
    return id == _sequence;
  }

  /// Waits for [duration]. [stop] ends the wait at once. Returns false if
  /// [stop] ended it.
  Future<bool> pause(Duration duration) async {
    final id = _sequence;
    await _wait(duration);
    return id == _sequence;
  }

  Future<void> _wait(Duration duration) {
    final done = Completer<void>();
    _waits.add(done);
    late final Timer timer;
    timer = Timer(duration, () {
      _timers.remove(timer);
      if (_waits.remove(done)) done.complete();
    });
    _timers.add(timer);
    return done.future;
  }

  /// Cancels the timers and the sequences, and stops the notes of
  /// [channels].
  void stop(Iterable<int> channels) {
    _sequence++;
    for (final timer in _timers) {
      timer.cancel();
    }
    _timers.clear();
    _latest.clear();
    // The waiting sequences continue and see that they are cancelled.
    for (final wait in _waits) {
      wait.complete();
    }
    _waits.clear();
    for (final channel in channels) {
      midi.allNotesOff(channel);
    }
  }
}
