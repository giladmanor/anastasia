import 'package:shared_preferences/shared_preferences.dart';

/// Keeps the audio latency of this device from the "tap to the click"
/// calibration (brief, section 13.2.8). The value is for the device, not
/// for a profile.
abstract class LatencyStore {
  /// The latency in milliseconds, or null if there was no calibration.
  Future<int?> load();

  Future<void> save(int latencyMs);
}

/// The [LatencyStore] in the shared preferences of the device.
class SharedPreferencesLatencyStore implements LatencyStore {
  const SharedPreferencesLatencyStore();

  static const String _key = 'music_latency_ms';

  @override
  Future<int?> load() => SharedPreferencesAsync().getInt(_key);

  @override
  Future<void> save(int latencyMs) =>
      SharedPreferencesAsync().setInt(_key, latencyMs);
}

/// A [LatencyStore] in memory, for tests.
class MemoryLatencyStore implements LatencyStore {
  MemoryLatencyStore([this.latencyMs]);

  int? latencyMs;

  @override
  Future<int?> load() async => latencyMs;

  @override
  Future<void> save(int latencyMs) async => this.latencyMs = latencyMs;
}
