/// The fade level of the hints for each child and each hint family
/// (docs/pedagogy/hints.md, section 4.3). Pure Dart.
///
/// The game reads and writes the data through [HintProgressStore].
/// [ProgressHintStore] keeps the data in the [ProfileProgress] of the
/// profile, so the progress storage saves it. [InMemoryHintProgressStore]
/// keeps the data only while the app runs (for tests).
library;

import '../../../core/progress/profile_progress.dart';
import 'hint_models.dart';

/// The hint data of one child for one hint family.
class HintFamilyRecord {
  const HintFamilyRecord({required this.level, this.streak = 0, this.lastSeen});

  /// The fade level.
  final HintLevel level;

  /// The correct answers in a row in the family without a hint.
  final int streak;

  /// The time of the last answer or hint in the family.
  final DateTime? lastSeen;

  Map<String, Object?> toJson() => {
    'level': level.index,
    'streak': streak,
    if (lastSeen != null) 'last_seen': lastSeen!.toIso8601String(),
  };

  factory HintFamilyRecord.fromJson(Map<String, Object?> json) {
    final level = json['level'];
    final seen = json['last_seen'];
    return HintFamilyRecord(
      level: level is int && level >= 0 && level < HintLevel.values.length
          ? HintLevel.values[level]
          : HintLevel.l3,
      streak: json['streak'] is int ? json['streak'] as int : 0,
      lastSeen: seen is String ? DateTime.tryParse(seen) : null,
    );
  }
}

/// Keeps the hint data of each profile.
///
/// The calls are synchronous. A persistent implementation loads the data of
/// the profile before the game starts and writes the changes in the
/// background.
abstract interface class HintProgressStore {
  /// The record of [family] for [profileId], or null for a new family.
  HintFamilyRecord? read(String profileId, String family);

  void write(String profileId, String family, HintFamilyRecord record);

  /// True if the child saw the one-time intro screen of the hints.
  bool introSeen(String profileId);

  void markIntroSeen(String profileId);
}

/// A [HintProgressStore] in memory. The data stays while the app runs.
class InMemoryHintProgressStore implements HintProgressStore {
  final Map<String, Map<String, HintFamilyRecord>> _records = {};
  final Set<String> _intro = {};

  /// The store that the game uses when the app gives no store.
  static final InMemoryHintProgressStore shared = InMemoryHintProgressStore();

  @override
  HintFamilyRecord? read(String profileId, String family) =>
      _records[profileId]?[family];

  @override
  void write(String profileId, String family, HintFamilyRecord record) =>
      (_records[profileId] ??= {})[family] = record;

  @override
  bool introSeen(String profileId) => _intro.contains(profileId);

  @override
  void markIntroSeen(String profileId) => _intro.add(profileId);

  /// All the families of [profileId], for the tests and the log.
  Map<String, HintFamilyRecord> recordsOf(String profileId) =>
      Map.unmodifiable(_records[profileId] ?? const {});
}

/// A [HintProgressStore] in the [ProfileProgress] of one profile.
///
/// The store writes each change to [progress] and then calls [save]. The
/// progress storage keeps the data with the key of the random profile ID.
/// Thus "reset progress" also resets the hint levels, and a delete of the
/// profile also deletes them.
///
/// The store must use the same [ProfileProgress] object as the game, so
/// that one save never replaces the changes of the other.
class ProgressHintStore implements HintProgressStore {
  ProgressHintStore(this.progress, [this.save]);

  final ProfileProgress progress;

  /// Saves [progress]. If null, the data stays in memory only.
  final void Function(ProfileProgress progress)? save;

  bool _owns(String profileId) => profileId == progress.profileId;

  @override
  HintFamilyRecord? read(String profileId, String family) {
    if (!_owns(profileId)) return null;
    final json = progress.hintFamilies[family];
    return json == null ? null : HintFamilyRecord.fromJson(json);
  }

  @override
  void write(String profileId, String family, HintFamilyRecord record) {
    if (!_owns(profileId)) return;
    progress.hintFamilies[family] = record.toJson();
    save?.call(progress);
  }

  @override
  bool introSeen(String profileId) =>
      _owns(profileId) && progress.hintIntroSeen;

  @override
  void markIntroSeen(String profileId) {
    if (!_owns(profileId) || progress.hintIntroSeen) return;
    progress.hintIntroSeen = true;
    save?.call(progress);
  }
}

/// Makes the [HintProgressStore] of a profile from its loaded progress and
/// the save function of the progress storage.
typedef HintStoreFactory = HintProgressStore Function(
  ProfileProgress progress,
  void Function(ProfileProgress progress) save,
);

/// The fading rules (hints.md, section 4.3). The numbers are first values
/// to tune.
class HintFading {
  HintFading(this.store, this.profileId, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final HintProgressStore store;
  final String profileId;
  final DateTime Function() _clock;

  /// Correct answers in a row without a hint that take the level down.
  static const int streakToFade = 3;

  /// After a break of this length, an independent family (L0) starts at L1.
  static const Duration longBreak = Duration(days: 14);

  /// The level of [family] now. A new family starts at L3.
  HintLevel levelOf(String family) {
    final record = store.read(profileId, family);
    if (record == null) return HintLevel.l3;
    final seen = record.lastSeen;
    if (record.level == HintLevel.l0 &&
        seen != null &&
        _clock().difference(seen) >= longBreak) {
      return HintLevel.l1;
    }
    return record.level;
  }

  void _save(String family, HintLevel level, int streak) => store.write(
    profileId,
    family,
    HintFamilyRecord(level: level, streak: streak, lastSeen: _clock()),
  );

  /// A correct answer without a hint. Three in a row take the level down by
  /// one.
  void correctWithoutHint(String family) {
    final level = levelOf(family);
    final streak = (store.read(profileId, family)?.streak ?? 0) + 1;
    if (streak >= streakToFade) {
      _save(family, level.down, 0);
    } else {
      _save(family, level, streak);
    }
  }

  /// The child used a hint in the family. The streak starts again.
  void hintUsed(String family) => _save(family, levelOf(family), 0);

  /// Two wrong answers on the same cell after a model hint: the level goes
  /// up by one (the contingent rule).
  void struggled(String family) => _save(family, levelOf(family).up, 0);
}
