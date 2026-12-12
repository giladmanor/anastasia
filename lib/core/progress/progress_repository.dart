import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'profile_progress.dart';

/// Keeps the progress of each profile on the device.
///
/// The key is the profile ID, so each profile has its own progress.
abstract class ProgressRepository {
  /// Returns the progress of [profileId]. Returns a new progress (at the
  /// first level, with no stars) if there is no saved progress, or if the
  /// saved data is not valid.
  Future<ProfileProgress> load(String profileId);

  /// Saves [progress]. The repository saves the state at the time of the
  /// call, also if the caller changes [progress] later.
  Future<void> save(ProfileProgress progress);

  /// Removes the progress of [profileId] (the "reset progress" button).
  Future<void> reset(String profileId);
}

void _log(String line) {
  // ignore: avoid_print
  print('[progress] $line');
}

/// Decodes the stored JSON text. Returns a new progress if the text is null
/// or not valid.
ProfileProgress decodeProgress(String profileId, String? text) {
  if (text == null) return ProfileProgress(profileId: profileId);
  try {
    final json = jsonDecode(text);
    if (json is! Map<String, Object?>) {
      throw const FormatException('the progress is not a map');
    }
    final progress = ProfileProgress.fromJson(json);
    if (progress.profileId != profileId) {
      throw const FormatException('the progress is of a different profile');
    }
    return progress;
  } on FormatException catch (error) {
    _log('cannot read the progress of $profileId: ${error.message}');
    return ProfileProgress(profileId: profileId);
  }
}

/// The [ProgressRepository] in the shared preferences of the OS. Each
/// profile has one key with the JSON text of its progress.
class SharedPreferencesProgressRepository implements ProgressRepository {
  SharedPreferencesProgressRepository({SharedPreferencesAsync? prefs})
    : _given = prefs;

  SharedPreferencesAsync? _given;

  // The plugin starts at the first use, not in the constructor.
  SharedPreferencesAsync get _prefs => _given ??= SharedPreferencesAsync();

  // The writes go one after the other, so an old save never replaces a new
  // save.
  Future<void> _queue = Future.value();

  static String keyOf(String profileId) => 'progress.$profileId';

  Future<void> _enqueue(Future<void> Function() write) {
    final next = _queue.then((_) => write()).catchError((Object error) {
      _log('cannot save the progress: $error');
    });
    _queue = next;
    return next;
  }

  @override
  Future<ProfileProgress> load(String profileId) async {
    await _queue;
    return decodeProgress(profileId, await _prefs.getString(keyOf(profileId)));
  }

  @override
  Future<void> save(ProfileProgress progress) {
    final text = jsonEncode(progress.toJson());
    return _enqueue(() => _prefs.setString(keyOf(progress.profileId), text));
  }

  @override
  Future<void> reset(String profileId) =>
      _enqueue(() => _prefs.remove(keyOf(profileId)));
}

/// A [ProgressRepository] in memory, for tests. It keeps the JSON text, as
/// the real repository does, so a test also checks the stored format.
class MemoryProgressRepository implements ProgressRepository {
  MemoryProgressRepository([Map<String, String>? data]) : data = data ?? {};

  /// The stored JSON text of each profile.
  final Map<String, String> data;

  /// The number of calls to [save].
  int saves = 0;

  @override
  Future<ProfileProgress> load(String profileId) async =>
      decodeProgress(profileId, data[profileId]);

  @override
  Future<void> save(ProfileProgress progress) async {
    saves++;
    data[progress.profileId] = jsonEncode(progress.toJson());
  }

  @override
  Future<void> reset(String profileId) async => data.remove(profileId);
}
