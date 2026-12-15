import 'package:shared_preferences/shared_preferences.dart';

/// Keeps the play time of the profiles (the JSON text of
/// `PlayTimeLog.toJson`).
///
/// The play time stays when the app stops, so a new start of the app does
/// not start a new session. Only a pause does.
abstract class PlayTimeStore {
  /// Returns the stored JSON text, or null if there is none.
  Future<String?> load();

  Future<void> save(String text);
}

/// The [PlayTimeStore] in the shared preferences of the OS.
class SharedPreferencesPlayTimeStore implements PlayTimeStore {
  SharedPreferencesPlayTimeStore({SharedPreferencesAsync? prefs})
    : _given = prefs;

  SharedPreferencesAsync? _given;

  // The plugin starts at the first use, not in the constructor.
  SharedPreferencesAsync get _prefs => _given ??= SharedPreferencesAsync();

  /// The key in the shared preferences.
  static const String key = 'play_time';

  @override
  Future<String?> load() => _prefs.getString(key);

  @override
  Future<void> save(String text) => _prefs.setString(key, text);
}

/// A [PlayTimeStore] in memory, for tests.
class MemoryPlayTimeStore implements PlayTimeStore {
  MemoryPlayTimeStore([this.text]);

  /// The stored JSON text.
  String? text;

  int saves = 0;

  @override
  Future<String?> load() async => text;

  @override
  Future<void> save(String text) async {
    saves++;
    this.text = text;
  }
}
