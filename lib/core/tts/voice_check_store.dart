import 'package:shared_preferences/shared_preferences.dart';

/// Remembers that the parent saw the first-run voice check.
///
/// If the voice is missing, the app shows the voice check at the first start.
/// After the parent closes it, the app does not show it again at the start.
/// The parent can open it again from the settings.
abstract class VoiceCheckStore {
  Future<bool> wasDismissed();
  Future<void> setDismissed(bool value);
}

/// The [VoiceCheckStore] in the shared preferences of the OS.
class SharedPreferencesVoiceCheckStore implements VoiceCheckStore {
  const SharedPreferencesVoiceCheckStore();

  static const String _key = 'voice_check_dismissed';

  @override
  Future<bool> wasDismissed() async {
    final prefs = SharedPreferencesAsync();
    return await prefs.getBool(_key) ?? false;
  }

  @override
  Future<void> setDismissed(bool value) =>
      SharedPreferencesAsync().setBool(_key, value);
}

/// A [VoiceCheckStore] in memory, for tests.
class MemoryVoiceCheckStore implements VoiceCheckStore {
  MemoryVoiceCheckStore({this.dismissed = false});

  bool dismissed;

  @override
  Future<bool> wasDismissed() async => dismissed;

  @override
  Future<void> setDismissed(bool value) async => dismissed = value;
}
