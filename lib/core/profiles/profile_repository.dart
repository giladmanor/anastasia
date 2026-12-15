import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'profile.dart';

/// All the child profiles of the device and the ID of the active profile.
class ProfileBook {
  const ProfileBook({this.profiles = const [], this.activeId});

  /// The version of the stored format. Increase it when the format changes,
  /// and add a migration to [ProfileBook.fromJson].
  ///
  /// Version 2 added `session_minutes` (the soft time limit) to a profile. A
  /// version 1 record has no session length, so the profile gets the default
  /// of the data.
  static const int formatVersion = 2;

  /// The older versions that [ProfileBook.fromJson] can read.
  static const List<int> readableVersions = [1, 2];

  static const ProfileBook empty = ProfileBook();

  /// The profiles, in the order that the parent added them.
  final List<ChildProfile> profiles;

  /// The ID of the active profile. Null if there is no profile.
  final String? activeId;

  bool get isEmpty => profiles.isEmpty;

  /// The active profile. If [activeId] is not valid, the first profile.
  /// Null if there is no profile.
  ChildProfile? get active {
    for (final profile in profiles) {
      if (profile.id == activeId) return profile;
    }
    return profiles.isEmpty ? null : profiles.first;
  }

  ProfileBook copyWith({List<ChildProfile>? profiles, String? activeId}) =>
      ProfileBook(
        profiles: profiles ?? this.profiles,
        activeId: activeId ?? this.activeId,
      );

  Map<String, Object?> toJson() => {
    'format': formatVersion,
    'active': active?.id,
    'profiles': [for (final p in profiles) p.toJson()],
  };

  /// Reads the stored format.
  ///
  /// Throws a [FormatException] if the data is not valid or has a format
  /// version that this app does not know.
  factory ProfileBook.fromJson(Map<String, Object?> json) {
    final format = json['format'];
    if (!readableVersions.contains(format)) {
      throw FormatException('unknown profile format "$format"');
    }
    final list = json['profiles'];
    final active = json['active'];
    if (list is! List) throw const FormatException('there is no profile list');
    if (active != null && active is! String) {
      throw const FormatException('the active ID must be a text');
    }
    final profiles = <ChildProfile>[];
    for (final item in list) {
      if (item is! Map) throw const FormatException('a profile must be a map');
      profiles.add(ChildProfile.fromJson(item.cast<String, Object?>()));
    }
    final ids = profiles.map((p) => p.id).toSet();
    if (ids.length != profiles.length) {
      throw const FormatException('two profiles have the same ID');
    }
    return ProfileBook(profiles: profiles, activeId: active as String?);
  }
}

/// Keeps the child profiles on the device.
abstract class ProfileRepository {
  /// Returns the stored profiles. Returns [ProfileBook.empty] if there is no
  /// stored data, or if the data is not valid.
  Future<ProfileBook> load();

  /// Saves [book].
  Future<void> save(ProfileBook book);
}

void _log(String line) {
  // ignore: avoid_print
  print('[profiles] $line');
}

/// Decodes the stored JSON text. Returns [ProfileBook.empty] if the text is
/// null or not valid. The log line never has a name of a child.
ProfileBook decodeProfiles(String? text) {
  if (text == null) return ProfileBook.empty;
  try {
    final json = jsonDecode(text);
    if (json is! Map<String, Object?>) {
      throw const FormatException('the profiles are not a map');
    }
    return ProfileBook.fromJson(json);
  } on FormatException catch (error) {
    _log('cannot read the profiles: ${error.message}');
    return ProfileBook.empty;
  }
}

/// The [ProfileRepository] in the shared preferences of the OS: one key with
/// the JSON text of all the profiles.
class SharedPreferencesProfileRepository implements ProfileRepository {
  SharedPreferencesProfileRepository({SharedPreferencesAsync? prefs})
    : _given = prefs;

  SharedPreferencesAsync? _given;

  // The plugin starts at the first use, not in the constructor.
  SharedPreferencesAsync get _prefs => _given ??= SharedPreferencesAsync();

  /// The key of the stored profiles.
  static const String key = 'profiles';

  // The writes go one after the other, so an old save never replaces a new
  // save.
  Future<void> _queue = Future.value();

  @override
  Future<ProfileBook> load() async {
    await _queue;
    return decodeProfiles(await _prefs.getString(key));
  }

  @override
  Future<void> save(ProfileBook book) {
    final text = jsonEncode(book.toJson());
    final next = _queue.then((_) => _prefs.setString(key, text)).catchError((
      Object error,
    ) {
      _log('cannot save the profiles: $error');
    });
    _queue = next;
    return next;
  }
}

/// A [ProfileRepository] in memory, for tests. It keeps the JSON text, as
/// the real repository does, so a test also checks the stored format.
class MemoryProfileRepository implements ProfileRepository {
  MemoryProfileRepository([this.text]);

  /// A repository with [profiles]. The first profile is active, if
  /// [activeId] is null.
  factory MemoryProfileRepository.of(
    List<ChildProfile> profiles, {
    String? activeId,
  }) => MemoryProfileRepository(
    jsonEncode(
      ProfileBook(
        profiles: profiles,
        activeId: activeId ?? (profiles.isEmpty ? null : profiles.first.id),
      ).toJson(),
    ),
  );

  /// The stored JSON text. Null if there is no stored data.
  String? text;

  /// The number of calls to [save].
  int saves = 0;

  @override
  Future<ProfileBook> load() async => decodeProfiles(text);

  @override
  Future<void> save(ProfileBook book) async {
    saves++;
    text = jsonEncode(book.toJson());
  }
}
