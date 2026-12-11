import 'package:flutter/services.dart';

import 'flutter_tts_service.dart';

/// Opens the system screens that install or set the Hebrew voice.
///
/// The platform code is in `MainActivity.kt` (Android) and
/// `MainFlutterWindow.swift` (macOS). It follows
/// `reference/hebrew_tts/android/TtsSettingsIntents.kt`.
class TtsSystemSettings {
  const TtsSystemSettings();

  static const MethodChannel _channel = MethodChannel(
    'io.github.giladmanor.anastasia/tts_settings',
  );

  /// Android: opens the Play Store page of "Speech Services by Google".
  Future<bool> openGoogleTtsStore() => _call('openGoogleTtsStore');

  /// Android: opens the voice installer (`ACTION_INSTALL_TTS_DATA`).
  Future<bool> openVoiceInstaller() => _call('openVoiceInstaller');

  /// Android: opens the TTS settings of the system.
  Future<bool> openTtsSettings() => _call('openTtsSettings');

  /// macOS: opens System Settings → Accessibility → Spoken Content.
  Future<bool> openSpokenContentSettings() =>
      _call('openSpokenContentSettings');

  Future<bool> _call(String method) async {
    try {
      return await _channel.invokeMethod<bool>(method) ?? false;
    } on PlatformException catch (error) {
      ttsLog('$method failed: $error');
      return false;
    } on MissingPluginException {
      ttsLog('$method is not available on this platform');
      return false;
    }
  }
}
