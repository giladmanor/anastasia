import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_midi_pro/flutter_midi_pro.dart';

import 'midi_service.dart';

/// The General MIDI SoundFont of the app: a small subset of FluidR3 GM (MIT
/// license). See `assets/soundfonts/LICENSES.md`.
const String defaultSoundFontAsset = 'assets/soundfonts/fluid_r3_lab.sf2';

/// A [MidiService] that plays a SoundFont with the `flutter_midi_pro`
/// plugin: FluidSynth on Android, AVFoundation on macOS.
///
/// The synthesizer starts at the first [ensureReady], not when the app
/// starts. Before it is ready, the service ignores the notes. If the start
/// fails, the status is [MidiStatus.unavailable] and the service stays
/// silent.
class SoundFontMidiService implements MidiService {
  SoundFontMidiService({this.soundFontAsset = defaultSoundFontAsset});

  /// The asset path of the SoundFont file.
  final String soundFontAsset;

  final MidiPro _pro = MidiPro();
  final ValueNotifier<MidiStatus> _status = ValueNotifier(MidiStatus.idle);

  /// The selected instrument of each channel (1 to 16): (bank, program).
  final Map<int, (int, int)> _programs = {MidiChannels.drums: (drumBank, 0)};
  Future<bool>? _starting;
  int? _sfId;
  bool _disposed = false;

  @override
  ValueListenable<MidiStatus> get status => _status;

  @override
  Future<bool> ensureReady() => _starting ??= _start();

  Future<bool> _start() async {
    _status.value = MidiStatus.loading;
    try {
      if (!_pro.isInitialized) {
        // 48 kHz is the native rate of most Android devices. A buffer of
        // 128 frames is about 3 ms: a fast response, safe on the Tab A9+.
        await _pro.init(sampleRate: 48000, bufferSize: 128);
      }
      final sfId = await _pro.loadSoundfontAsset(assetPath: soundFontAsset);
      if (_disposed) return false;
      _sfId = sfId;
      for (final entry in _programs.entries) {
        await _select(entry.key, entry.value.$1, entry.value.$2);
      }
      _status.value = MidiStatus.ready;
      midiLog('ready: $soundFontAsset');
      return true;
    } catch (error) {
      midiLog('cannot start the synthesizer: $error');
      _status.value = MidiStatus.unavailable;
      return false;
    }
  }

  Future<void> _select(int channel, int bank, int program) async {
    final sfId = _sfId;
    if (sfId == null) return;
    await _pro.selectInstrument(
      sfId: sfId,
      channel: channel - 1,
      bank: bank,
      program: program,
    );
  }

  /// Runs a plugin call and does not wait for it. An error goes to the log.
  void _send(Future<void> Function(int sfId) call) {
    final sfId = _sfId;
    if (sfId == null || _status.value != MidiStatus.ready) return;
    unawaited(
      call(sfId).catchError((Object error) => midiLog('error: $error')),
    );
  }

  @override
  void programChange(int channel, int program, {int bank = 0}) {
    checkMidiArgs(channel: channel, value: program, name: 'program');
    _programs[channel] = (bank, program);
    if (_status.value == MidiStatus.ready) {
      unawaited(
        _select(
          channel,
          bank,
          program,
        ).catchError((Object error) => midiLog('error: $error')),
      );
    }
  }

  @override
  void noteOn(int channel, int key, int velocity) {
    checkMidiArgs(channel: channel, value: key, name: 'key');
    checkMidiArgs(value: velocity, name: 'velocity');
    _send(
      (sfId) => _pro.playNote(
        sfId: sfId,
        channel: channel - 1,
        key: key,
        velocity: velocity,
      ),
    );
  }

  @override
  void noteOff(int channel, int key) {
    checkMidiArgs(channel: channel, value: key, name: 'key');
    _send((sfId) => _pro.stopNote(sfId: sfId, channel: channel - 1, key: key));
  }

  @override
  void expression(int channel, int value) {
    checkMidiArgs(channel: channel, value: value);
    _send(
      (sfId) => _pro.controlChange(
        sfId: sfId,
        channel: channel - 1,
        controller: MidiControl.expression,
        value: value,
      ),
    );
  }

  @override
  void allNotesOff([int? channel]) {
    if (channel == null) {
      _send((sfId) => _pro.stopAllNotes(sfId: sfId));
      return;
    }
    checkMidiArgs(channel: channel);
    _send(
      (sfId) => _pro.controlChange(
        sfId: sfId,
        channel: channel - 1,
        controller: MidiControl.allNotesOff,
        value: 0,
      ),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    final started = _starting != null;
    _status.value = MidiStatus.idle;
    if (started && _pro.isInitialized) {
      unawaited(
        _pro.dispose().catchError(
          (Object error) => midiLog('cannot stop: $error'),
        ),
      );
    }
  }
}
