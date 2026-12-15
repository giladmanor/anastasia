/// The mix of levels for the next grid (brief, section 7.2). Pure Dart.
library;

import '../curriculum/level.dart';

/// One level of a mix and its share of the equations.
class LevelShare {
  const LevelShare(this.level, this.share);

  /// The level, with the skill weights for the child.
  final Level level;

  /// The part of the equations that come from this level, from 0 to 1.
  final double share;

  @override
  String toString() => '${level.id}:${share.toStringAsFixed(2)}';
}

/// The levels of the next grid with their shares. The total of the shares
/// is 1. The first item has the largest share.
class LevelMix {
  LevelMix(List<LevelShare> shares)
    : shares = List.unmodifiable(
        [...shares]..sort((a, b) => b.share.compareTo(a.share)),
      );

  /// A mix with one level only.
  LevelMix.single(Level level) : this([LevelShare(level, 1)]);

  final List<LevelShare> shares;

  /// The share of the level [id], or 0.
  double shareOf(String id) {
    for (final s in shares) {
      if (s.level.id == id) return s.share;
    }
    return 0;
  }

  /// The shares in percent, by level ID, for the events and the settings.
  Map<String, int> get percents => {
    for (final s in shares) s.level.id: (s.share * 100).round(),
  };

  @override
  String toString() => 'LevelMix($shares)';
}
