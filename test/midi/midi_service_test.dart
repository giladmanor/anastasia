import 'package:anastasia/core/midi/midi_service.dart';
import 'package:anastasia/core/midi/soundfont_midi_service.dart';
import 'package:anastasia/games/music_lab/ui/note_player.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_midi.dart';

/// A [MidiSynth] that records the calls. Channels are 0-based.
class FakeSynth implements MidiSynth {
  final List<String> calls = [];
  bool _initialized = false;

  @override
  bool get isInitialized => _initialized;

  @override
  Future<void> init() async => _initialized = true;

  @override
  Future<int> loadSoundFont(String asset) async => 1;

  @override
  Future<void> selectInstrument(
    int sfId,
    int channel,
    int bank,
    int program,
  ) async => calls.add('select $channel $bank $program');

  @override
  Future<void> playNote(int sfId, int channel, int key, int velocity) async =>
      calls.add('play $channel $key $velocity');

  @override
  Future<void> stopNote(int sfId, int channel, int key) async =>
      calls.add('stop $channel $key');

  @override
  Future<void> controlChange(
    int sfId,
    int channel,
    int controller,
    int value,
  ) async => calls.add('cc $channel $controller $value');

  @override
  Future<void> stopAllNotes(int sfId) async => calls.add('stop all');

  @override
  Future<void> dispose() async => _initialized = false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SoundFontMidiService', () {
    test('stays silent and unavailable when the plugin cannot start', () async {
      final midi = SoundFontMidiService();
      expect(midi.status.value, MidiStatus.idle);
      // Before the start, the commands do nothing.
      midi
        ..programChange(MidiChannels.child, 12)
        ..noteOn(MidiChannels.child, 60, 96)
        ..noteOff(MidiChannels.child, 60)
        ..expression(MidiChannels.child, 100)
        ..allNotesOff();
      // The test has no platform plugin.
      expect(await midi.ensureReady(), isFalse);
      expect(midi.status.value, MidiStatus.unavailable);
      // One start only.
      expect(await midi.ensureReady(), isFalse);
      midi
        ..noteOn(MidiChannels.drums, 38, 100)
        ..dispose();
    });

    test('refuses values out of range', () {
      final midi = SoundFontMidiService();
      expect(() => midi.noteOn(0, 60, 96), throwsArgumentError);
      expect(() => midi.noteOn(17, 60, 96), throwsArgumentError);
      expect(() => midi.noteOn(1, 128, 96), throwsArgumentError);
      expect(() => midi.noteOn(1, 60, -1), throwsArgumentError);
      expect(() => midi.programChange(1, 128), throwsArgumentError);
      expect(() => midi.expression(1, 200), throwsArgumentError);
    });

    test('a note waits for the load of a new instrument', () {
      fakeAsync((async) {
        final synth = FakeSynth();
        final midi = SoundFontMidiService(synth: synth);
        midi.ensureReady();
        async.elapse(const Duration(seconds: 1));
        expect(midi.status.value, MidiStatus.ready);
        synth.calls.clear();
        midi.programChange(MidiChannels.demo, 40);
        midi.noteOn(MidiChannels.demo, 67, 90);
        midi.noteOff(MidiChannels.demo, 67);
        async.flushMicrotasks();
        // The note does not reach the synthesizer with the load. The macOS
        // sampler does not play a note that comes at once after a load.
        expect(synth.calls, ['select 3 0 40']);
        async.elapse(instrumentSettleTime - const Duration(milliseconds: 1));
        expect(synth.calls, ['select 3 0 40']);
        async.elapse(const Duration(milliseconds: 1));
        expect(synth.calls, ['select 3 0 40', 'play 3 67 90', 'stop 3 67']);
        // Another channel does not wait.
        midi.noteOn(MidiChannels.child, 60, 90);
        async.flushMicrotasks();
        expect(synth.calls.last, 'play 0 60 90');
      });
    });

    test('the same instrument again does not load again', () {
      fakeAsync((async) {
        final synth = FakeSynth();
        final midi = SoundFontMidiService(synth: synth);
        midi.programChange(MidiChannels.child, 5);
        midi.ensureReady();
        async.elapse(const Duration(seconds: 1));
        // The start loads the program that came before it.
        expect(synth.calls, contains('select 0 0 5'));
        synth.calls.clear();
        var done = false;
        midi.programChange(MidiChannels.child, 5).then((_) => done = true);
        midi.noteOn(MidiChannels.child, 60, 90);
        async.flushMicrotasks();
        expect(done, isTrue);
        expect(synth.calls, ['play 0 60 90']);
      });
    });

    test('the future of a program change ends after the settle time', () {
      fakeAsync((async) {
        final synth = FakeSynth();
        final midi = SoundFontMidiService(synth: synth);
        midi.ensureReady();
        async.elapse(const Duration(seconds: 1));
        var done = false;
        midi.programChange(MidiChannels.demo, 73).then((_) => done = true);
        async.elapse(instrumentSettleTime ~/ 2);
        expect(done, isFalse);
        async.elapse(instrumentSettleTime);
        expect(done, isTrue);
      });
    });

    test('the channel plan follows General MIDI', () {
      expect(MidiChannels.child, 1);
      expect(MidiChannels.harmony, 2);
      expect(MidiChannels.bass, 3);
      expect(MidiChannels.demo, 4);
      expect(MidiChannels.drums, 10);
      expect(MidiChannels.ui, 16);
      expect(MidiControl.expression, 11);
    });
  });

  group('RecordingMidiService (strict)', () {
    Future<RecordingMidiService> started() async {
      final midi = RecordingMidiService();
      await midi.ensureReady();
      return midi;
    }

    test('refuses a note before the start', () {
      final midi = RecordingMidiService();
      midi.programChange(1, 0);
      expect(() => midi.noteOn(1, 60, 90), throwsStateError);
    });

    test('refuses velocity 0', () async {
      final midi = await started();
      midi.programChange(1, 0);
      expect(() => midi.noteOn(1, 60, 0), throwsStateError);
    });

    test('refuses a note on a channel with no program', () async {
      final midi = await started();
      expect(() => midi.noteOn(MidiChannels.demo, 60, 90), throwsStateError);
      // The drum channel has the drum kit.
      midi.noteOn(MidiChannels.drums, 38, 90);
    });

    test('refuses a program that is not in the SoundFont', () async {
      final midi = await started();
      // GM program 128 (0-based 127), the gunshot, is not in the SoundFont.
      expect(() => midi.programChange(1, 127), throwsStateError);
    });

    test('refuses a note with the expression at 0', () async {
      final midi = await started();
      midi.programChange(1, 0);
      midi.expression(1, 0);
      expect(() => midi.noteOn(1, 60, 90), throwsStateError);
      midi.expression(1, 127);
      midi.noteOn(1, 60, 90);
    });
  });

  group('NotePlayer', () {
    test('stops a note after its length', () {
      fakeAsync((async) {
        final midi = RecordingMidiService(strict: false);
        NotePlayer(midi).play(1, 60, 90, const Duration(milliseconds: 500));
        expect(midi.events, ['on 1 60 90']);
        async.elapse(const Duration(milliseconds: 499));
        expect(midi.events, hasLength(1));
        async.elapse(const Duration(milliseconds: 1));
        expect(midi.events, ['on 1 60 90', 'off 1 60']);
      });
    });

    test('the timer of an old note does not stop a new note', () {
      fakeAsync((async) {
        final midi = RecordingMidiService(strict: false);
        final player = NotePlayer(midi);
        player.play(1, 60, 90, const Duration(milliseconds: 500));
        async.elapse(const Duration(milliseconds: 300));
        player.play(1, 60, 90, const Duration(milliseconds: 500));
        async.elapse(const Duration(milliseconds: 300));
        expect(midi.events.where((e) => e.startsWith('off')), isEmpty);
        async.elapse(const Duration(milliseconds: 200));
        expect(midi.events.last, 'off 1 60');
      });
    });

    test('plays a sequence in order, and stop ends it', () {
      fakeAsync((async) {
        final midi = RecordingMidiService(strict: false);
        final player = NotePlayer(midi);
        bool? finished;
        player
            .sequence(
              4,
              [60, 64, 67],
              80,
              length: const Duration(milliseconds: 200),
              gap: const Duration(milliseconds: 100),
            )
            .then((value) => finished = value);
        async.elapse(const Duration(milliseconds: 350));
        expect(midi.notesOn(4), [60, 64]);
        player.stop(const [4]);
        async.flushMicrotasks();
        expect(finished, isFalse);
        expect(midi.events.last, 'all_off 4');
        async.elapse(const Duration(seconds: 2));
        expect(midi.notesOn(4), [60, 64]);
      });
    });
  });
}
