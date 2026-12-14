import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_midi_pro/flutter_midi_pro.dart';

import 'midi_service.dart';

/// The General MIDI SoundFont of the app: a small subset of FluidR3 GM (MIT
/// license). See `assets/soundfonts/LICENSES.md`.
const String defaultSoundFontAsset = 'assets/soundfonts/fluid_r3_lab.sf2';

/// The time from the end of an instrument load to the first note on the
/// channel.
///
/// On macOS, `flutter_midi_pro` loads an instrument with
/// `AVAudioUnitSampler.loadSoundBankInstrument`. The sampler does not play
/// a note that starts less than about 10 ms after the load (measured on the
/// family Mac). Thus the first note of each new instrument was silent. 40 ms
/// gives a margin.
const Duration instrumentSettleTime = Duration(milliseconds: 40);

/// The calls of [SoundFontMidiService] to the synthesizer plugin. Channels
/// are 0-based here, as in the plugin. Tests give a fake.
abstract class MidiSynth {
  bool get isInitialized;
  Future<void> init();

  /// Loads the SoundFont asset. Returns the ID of the SoundFont.
  Future<int> loadSoundFont(String asset);
  Future<void> selectInstrument(int sfId, int channel, int bank, int program);
  Future<void> playNote(int sfId, int channel, int key, int velocity);
  Future<void> stopNote(int sfId, int channel, int key);
  Future<void> controlChange(int sfId, int channel, int controller, int value);
  Future<void> stopAllNotes(int sfId);
  Future<void> dispose();
}

/// The [MidiSynth] of the `flutter_midi_pro` plugin: FluidSynth on Android,
/// AVFoundation on macOS.
class MidiProSynth implements MidiSynth {
  final MidiPro _pro = MidiPro();

  @override
  bool get isInitialized => _pro.isInitialized;

  // 48 kHz is the native rate of most Android devices. A buffer of 128
  // frames is about 3 ms: a fast response, safe on the Tab A9+.
  @override
  Future<void> init() => _pro.init(sampleRate: 48000, bufferSize: 128);

  @override
  Future<int> loadSoundFont(String asset) =>
      _pro.loadSoundfontAsset(assetPath: asset);

  @override
  Future<void> selectInstrument(int sfId, int channel, int bank, int program) =>
      _pro.selectInstrument(
        sfId: sfId,
        channel: channel,
        bank: bank,
        program: program,
      );

  @override
  Future<void> playNote(int sfId, int channel, int key, int velocity) =>
      _pro.playNote(sfId: sfId, channel: channel, key: key, velocity: velocity);

  @override
  Future<void> stopNote(int sfId, int channel, int key) =>
      _pro.stopNote(sfId: sfId, channel: channel, key: key);

  @override
  Future<void> controlChange(
    int sfId,
    int channel,
    int controller,
    int value,
  ) => _pro.controlChange(
    sfId: sfId,
    channel: channel,
    controller: controller,
    value: value,
  );

  @override
  Future<void> stopAllNotes(int sfId) => _pro.stopAllNotes(sfId: sfId);

  @override
  Future<void> dispose() => _pro.dispose();
}

/// A [MidiService] that plays a SoundFont with a [MidiSynth] (by default
/// the `flutter_midi_pro` plugin).
///
/// The synthesizer starts at the first [ensureReady], not when the app
/// starts. Before it is ready, the service ignores the notes. If the start
/// fails, the status is [MidiStatus.unavailable] and the service stays
/// silent.
///
/// A program change loads the instrument only if the channel does not have
/// it yet. While a load runs, and for [instrumentSettleTime] after it, the
/// other commands of the channel wait. Thus the first note of a new
/// instrument always sounds.
class SoundFontMidiService implements MidiService {
  SoundFontMidiService({
    this.soundFontAsset = defaultSoundFontAsset,
    MidiSynth? synth,
    this.settleTime = instrumentSettleTime,
  }) : _synth = synth ?? MidiProSynth();

  /// The asset path of the SoundFont file.
  final String soundFontAsset;

  /// The wait after an instrument load (see [instrumentSettleTime]).
  final Duration settleTime;

  final MidiSynth _synth;
  final ValueNotifier<MidiStatus> _status = ValueNotifier(MidiStatus.idle);

  /// The requested instrument of each channel (1 to 16): (bank, program).
  final Map<int, (int, int)> _programs = {MidiChannels.drums: (drumBank, 0)};

  /// The instrument that the synthesizer has (or loads now) on each channel.
  final Map<int, (int, int)> _loaded = {};

  /// The load that runs now on each channel. It completes after the settle
  /// time.
  final Map<int, Future<void>> _loading = {};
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
      if (!_synth.isInitialized) await _synth.init();
      final sfId = await _synth.loadSoundFont(soundFontAsset);
      if (_disposed) return false;
      _sfId = sfId;
      for (final entry in _programs.entries.toList()) {
        final (bank, program) = entry.value;
        await _synth.selectInstrument(sfId, entry.key - 1, bank, program);
        _loaded[entry.key] = entry.value;
      }
      await Future<void>.delayed(settleTime);
      if (_disposed) return false;
      // A program change during the start: load it now.
      for (final entry in _programs.entries) {
        if (_loaded[entry.key] != entry.value) {
          _load(entry.key, entry.value.$1, entry.value.$2);
        }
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

  bool get _ready => _sfId != null && _status.value == MidiStatus.ready;

  /// Loads an instrument on [channel] after the load that runs now, then
  /// waits for the settle time.
  Future<void> _load(int channel, int bank, int program) {
    _loaded[channel] = (bank, program);
    final sfId = _sfId!;
    final before = _loading[channel] ?? Future<void>.value();
    late final Future<void> load;
    load = before
        .then((_) => _synth.selectInstrument(sfId, channel - 1, bank, program))
        .then((_) => Future<void>.delayed(settleTime))
        .catchError((Object error) => midiLog('error: $error'))
        .whenComplete(() {
          if (identical(_loading[channel], load)) _loading.remove(channel);
        });
    _loading[channel] = load;
    return load;
  }

  /// Runs a plugin call on [channel] and does not wait for it. If an
  /// instrument loads on the channel, the call waits for the load. An error
  /// goes to the log.
  void _send(int channel, Future<void> Function(int sfId) call) {
    if (!_ready) return;
    final sfId = _sfId!;
    Future<void> run() =>
        call(sfId).catchError((Object error) => midiLog('error: $error'));
    final loading = _loading[channel];
    unawaited(loading == null ? run() : loading.then((_) => run()));
  }

  @override
  Future<void> programChange(int channel, int program, {int bank = 0}) {
    checkMidiArgs(channel: channel, value: program, name: 'program');
    _programs[channel] = (bank, program);
    // Before the start, [_start] loads the instrument.
    if (!_ready) return Future<void>.value();
    // The channel has this instrument already. A new load would silence the
    // next note for no reason.
    if (_loaded[channel] == (bank, program)) {
      return _loading[channel] ?? Future<void>.value();
    }
    return _load(channel, bank, program);
  }

  @override
  void noteOn(int channel, int key, int velocity) {
    checkMidiArgs(channel: channel, value: key, name: 'key');
    checkMidiArgs(value: velocity, name: 'velocity');
    _send(channel, (sfId) => _synth.playNote(sfId, channel - 1, key, velocity));
  }

  @override
  void noteOff(int channel, int key) {
    checkMidiArgs(channel: channel, value: key, name: 'key');
    _send(channel, (sfId) => _synth.stopNote(sfId, channel - 1, key));
  }

  @override
  void expression(int channel, int value) {
    checkMidiArgs(channel: channel, value: value);
    _send(
      channel,
      (sfId) => _synth.controlChange(
        sfId,
        channel - 1,
        MidiControl.expression,
        value,
      ),
    );
  }

  @override
  void allNotesOff([int? channel]) {
    if (channel == null) {
      if (!_ready) return;
      final sfId = _sfId!;
      unawaited(
        _synth
            .stopAllNotes(sfId)
            .catchError((Object error) => midiLog('error: $error')),
      );
      return;
    }
    checkMidiArgs(channel: channel);
    _send(
      channel,
      (sfId) =>
          _synth.controlChange(sfId, channel - 1, MidiControl.allNotesOff, 0),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    final started = _starting != null;
    _status.value = MidiStatus.idle;
    if (started && _synth.isInitialized) {
      unawaited(
        _synth.dispose().catchError(
          (Object error) => midiLog('cannot stop: $error'),
        ),
      );
    }
  }
}
