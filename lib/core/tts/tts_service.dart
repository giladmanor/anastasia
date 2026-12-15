import 'package:flutter/foundation.dart';

/// The platform of the TTS engine.
enum TtsPlatform { android, macos, other }

/// The result of the voice check.
enum VoiceStatus {
  /// The check runs.
  checking,

  /// The Hebrew voice is ready.
  ready,

  /// Android only: the Google TTS engine is not installed.
  engineMissing,

  /// The engine has no Hebrew voice, or the voice data is not installed.
  hebrewMissing,

  /// The engine did not start.
  failed,

  /// The platform has no TTS support in the app.
  unsupported,
}

/// The state of the voice after a voice check.
@immutable
class VoiceState {
  const VoiceState({
    required this.status,
    required this.platform,
    this.engine,
    this.voiceName,
    this.engines = const [],
    this.detail,
  });

  /// The state before the first check.
  const VoiceState.checking(this.platform)
    : status = VoiceStatus.checking,
      engine = null,
      voiceName = null,
      engines = const [],
      detail = null;

  final VoiceStatus status;
  final TtsPlatform platform;

  /// The package name of the Android engine in use.
  final String? engine;

  /// The name of the voice in use.
  final String? voiceName;

  /// The installed Android engines.
  final List<String> engines;

  /// A technical detail for the log, for example an error message.
  final String? detail;

  /// True if the app can speak.
  bool get canSpeak => status == VoiceStatus.ready;

  @override
  String toString() =>
      'VoiceState(${status.name}, ${platform.name}, engine=$engine, '
      'voice=$voiceName, engines=$engines, detail=$detail)';
}

/// The voice of the app.
///
/// The app uses the system voice through `flutter_tts`. Tests use a fake.
/// If there is no Hebrew voice, [speak] does nothing and the game shows text
/// only.
abstract class TtsService {
  /// The current voice state. It changes after each voice check.
  ValueListenable<VoiceState> get state;

  /// Checks the voice and prepares the engine. Returns the new state.
  ///
  /// The app calls this at the start and again from the voice check screen.
  Future<VoiceState> checkVoice();

  /// Speaks the text. The text goes through `prepareForSpeech` first.
  ///
  /// A new text stops the current text. If the voice is not ready, this
  /// function does nothing. The future ends when the speech ends (or when a
  /// new text or [stop] stops it). Do not depend on it alone: some engines do
  /// not send the end event, so use a timer as a fallback.
  Future<void> speak(String text);

  /// Stops the speech.
  Future<void> stop();

  /// Sets the volume (0 to 1) and the speed of the voice. [rateFactor]
  /// multiplies the normal speech rate of the platform (1 is normal). The
  /// values stay for the next voice checks.
  Future<void> setVoiceStyle({
    required double volume,
    required double rateFactor,
  });

  /// Releases the engine.
  void dispose();
}
