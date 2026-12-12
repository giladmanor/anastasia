import 'dart:convert';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../progress/profile_progress.dart';
import '../progress/progress_repository.dart';
import 'profile.dart';
import 'profile_repository.dart';

/// Makes a new random profile ID, for example `p_3f9a0c2b71de`.
///
/// The ID has no relation to the name of the child.
String newProfileId([Random? random]) {
  final r = random ?? Random.secure();
  final hex = List.generate(
    6,
    (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
  return 'p_$hex';
}

/// Keeps the child profiles of the app and the active profile.
///
/// The controller saves each change in the [ProfileRepository]. It also
/// keeps the progress of each profile in order: it moves the progress of the
/// old stub profile to the first real profile, and it removes the progress
/// of a deleted profile.
class ProfileController extends ChangeNotifier {
  ProfileController({
    required this.repository,
    required this.progress,
    String Function()? newId,
  }) : _newId = newId ?? newProfileId;

  final ProfileRepository repository;
  final ProgressRepository progress;
  final String Function() _newId;

  /// The profile ID of the app before real profiles (M1 to M5). The progress
  /// of this ID moves to the first real profile.
  static const String legacyStubId = 'stub';

  ProfileBook _book = ProfileBook.empty;
  bool _loaded = false;

  /// True after [load] completes.
  bool get loaded => _loaded;

  List<ChildProfile> get profiles => _book.profiles;

  /// The active profile. Null if there is no profile.
  ChildProfile? get active => _book.active;

  /// Reads the stored profiles.
  Future<void> load() async {
    try {
      _book = await repository.load();
    } catch (error) {
      // ignore: avoid_print
      print('[profiles] cannot read the profiles: $error');
      _book = ProfileBook.empty;
    }
    _loaded = true;
    notifyListeners();
  }

  /// Adds a profile and makes it active. Returns the new profile.
  ///
  /// For the first profile, the controller moves the progress of the old
  /// stub profile to the new profile, so no stars are lost.
  Future<ChildProfile> add({
    required String name,
    required Gender gender,
    int grade = ChildProfile.defaultGrade,
  }) async {
    final ids = profiles.map((p) => p.id).toSet();
    var id = _newId();
    while (ids.contains(id) || id == legacyStubId) {
      id = _newId();
    }
    final profile = ChildProfile(
      id: id,
      name: name.trim(),
      gender: gender,
      grade: grade,
    );
    if (profiles.isEmpty) await _migrateStubProgress(id);
    await _set(ProfileBook(profiles: [...profiles, profile], activeId: id));
    return profile;
  }

  /// Saves the changes of [profile] (the name, the gender, the grade).
  Future<void> update(ChildProfile profile) => _set(
    _book.copyWith(
      profiles: [
        for (final p in profiles)
          if (p.id == profile.id)
            profile.copyWith(name: profile.name.trim())
          else
            p,
      ],
    ),
  );

  /// Makes the profile [id] active.
  Future<void> setActive(String id) async {
    if (id == active?.id || !profiles.any((p) => p.id == id)) return;
    await _set(_book.copyWith(activeId: id));
  }

  /// Deletes the profile [id] and its progress. If the profile was active,
  /// the first profile that stays becomes active.
  Future<void> delete(String id) async {
    final rest = [
      for (final p in profiles)
        if (p.id != id) p,
    ];
    final activeId = active?.id == id
        ? (rest.isEmpty ? null : rest.first.id)
        : active?.id;
    await _set(ProfileBook(profiles: rest, activeId: activeId));
    try {
      await progress.reset(id);
    } catch (error) {
      // ignore: avoid_print
      print('[profiles] cannot remove the progress of $id: $error');
    }
  }

  Future<void> _set(ProfileBook book) async {
    _book = book;
    notifyListeners();
    await repository.save(book);
  }

  /// Copies the progress of [legacyStubId] to [id], then removes the old
  /// progress. If the stub has no progress, nothing changes.
  Future<void> _migrateStubProgress(String id) async {
    try {
      final old = await progress.load(legacyStubId);
      final empty =
          old.stars == 0 &&
          old.levelId == null &&
          old.totalAnswers == 0 &&
          old.grids.isEmpty;
      if (empty) return;
      // The JSON copy keeps every field. Only the profile ID changes.
      final json = jsonDecode(jsonEncode(old.toJson())) as Map<String, Object?>;
      json['profile'] = id;
      await progress.save(ProfileProgress.fromJson(json));
      await progress.reset(legacyStubId);
      // ignore: avoid_print
      print('[profiles] moved the progress of "$legacyStubId" to $id');
    } catch (error) {
      // ignore: avoid_print
      print('[profiles] cannot move the old progress: $error');
    }
  }
}

/// Gives the [ProfileController] of the app to the widgets below it.
///
/// A widget that calls [of] builds again when the profiles change.
class ProfilesScope extends InheritedNotifier<ProfileController> {
  const ProfilesScope({
    super.key,
    required ProfileController controller,
    required super.child,
  }) : super(notifier: controller);

  /// Returns the controller. Returns null if there is no scope.
  static ProfileController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ProfilesScope>()?.notifier;

  static ProfileController of(BuildContext context) {
    final controller = maybeOf(context);
    assert(controller != null, 'There is no ProfilesScope above this widget.');
    return controller!;
  }
}
