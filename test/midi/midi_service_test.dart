import 'package:anastasia/core/midi/midi_service.dart';
import 'package:anastasia/core/midi/soundfont_midi_service.dart';
import 'package:anastasia/games/music_lab/ui/note_player.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_midi.dart';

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

  group('NotePlayer', () {
    test('stops a note after its length', () {
      fakeAsync((async) {
        final midi = RecordingMidiService();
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
        final midi = RecordingMidiService();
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
        final midi = RecordingMidiService();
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
