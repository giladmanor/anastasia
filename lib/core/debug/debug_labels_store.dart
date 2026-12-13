import 'package:shared_preferences/shared_preferences.dart';

/// Keeps the switch of the UI debug labels.
///
/// The value is for the device, not for each profile.
abstract class DebugLabelsStore {
  Future<bool> load();
  Future<void> save(bool enabled);
}

/// The [DebugLabelsStore] in the shared preferences of the OS.
class SharedPreferencesDebugLabelsStore implements DebugLabelsStore {
  const SharedPreferencesDebugLabelsStore();

  /// The key in the shared preferences.
  static const String key = 'debug_labels_enabled';

  @override
  Future<bool> load() async =>
      await SharedPreferencesAsync().getBool(key) ?? false;

  @override
  Future<void> save(bool enabled) =>
      SharedPreferencesAsync().setBool(key, enabled);
}

/// A [DebugLabelsStore] in memory, for tests.
class MemoryDebugLabelsStore implements DebugLabelsStore {
  MemoryDebugLabelsStore({this.enabled = false});

  bool enabled;

  @override
  Future<bool> load() async => enabled;

  @override
  Future<void> save(bool enabled) async => this.enabled = enabled;
}
