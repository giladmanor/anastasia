import 'package:anastasia/core/tts/speech_text.dart';
import 'package:anastasia/core/tts/tts_service.dart';
import 'package:flutter/foundation.dart';

/// A [TtsService] for tests. It records each spoken text and does not speak.
class FakeTtsService implements TtsService {
  FakeTtsService({
    this.result = VoiceStatus.ready,
    this.platform = TtsPlatform.macos,
  }) : _state = ValueNotifier(VoiceState.checking(platform));

  /// The status that the next [checkVoice] gives.
  VoiceStatus result;
  final TtsPlatform platform;
  final ValueNotifier<VoiceState> _state;

  /// The texts that [speak] got, before the preparation.
  final List<String> spoken = [];

  /// The texts that the engine would get, after `prepareForSpeech`.
  final List<String> prepared = [];

  int checks = 0;

  /// The time of one speech. The future of [speak] completes after it, as
  /// the real voice does. The default is no time.
  Duration speechTime = Duration.zero;

  /// Called with each text that [speak] gets, for example to put the speech
  /// into one time line with the MIDI commands.
  void Function(String text)? onSpeak;

  @override
  ValueListenable<VoiceState> get state => _state;

  @override
  Future<VoiceState> checkVoice() async {
    checks++;
    _state.value = VoiceState(
      status: result,
      platform: platform,
      voiceName: result == VoiceStatus.ready ? 'Carmit' : null,
    );
    return _state.value;
  }

  @override
  Future<void> speak(String text) async {
    if (!_state.value.canSpeak) return;
    spoken.add(text);
    prepared.add(prepareForSpeech(text));
    onSpeak?.call(text);
    if (speechTime > Duration.zero) await Future<void>.delayed(speechTime);
  }

  @override
  Future<void> stop() async {}

  /// The values of the last [setVoiceStyle].
  double volume = 1.0;
  double rateFactor = 1.0;

  @override
  Future<void> setVoiceStyle({
    required double volume,
    required double rateFactor,
  }) async {
    this.volume = volume;
    this.rateFactor = rateFactor;
  }

  @override
  void dispose() {}
}
