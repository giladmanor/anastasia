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
  }

  @override
  Future<void> stop() async {}

  @override
  void dispose() {}
}
