/// The cross-math settings of a level (the `cross_math` section of a level
/// file). Pure Dart.
library;

import '../../../core/curriculum/level.dart';

/// When the game shows hints.
enum HintMode {
  /// The game highlights a first equation at the start of each grid.
  always,

  /// The child asks for a hint with the hint button.
  onRequest,
}

/// The difficulty controls of one level (brief, section 5.3).
///
/// The number ranges, the operations, and the carry and the borrow come from
/// the skills of the level. The generator removes as many numbers as it can,
/// so the level does not give the number of blanks.
class CrossMathSettings {
  const CrossMathSettings({
    required this.equationsMin,
    required this.equationsMax,
    required this.hints,
  });

  /// The ID of the level section for this game.
  static const String sectionId = 'cross_math';

  /// The limits for the number of equations in one grid.
  static const int minEquations = 2;
  static const int maxEquations = 15;

  /// The number of equations in a grid, from [equationsMin] to
  /// [equationsMax].
  final int equationsMin;
  final int equationsMax;
  final HintMode hints;

  /// Reads the `cross_math` section of [level].
  ///
  /// Throws a [FormatException] if the section is missing or not valid.
  static CrossMathSettings of(Level level) {
    final data = level.gameSettings[sectionId];
    if (data == null) {
      throw FormatException('level ${level.id}: no "$sectionId" section');
    }
    String where(String field) => 'level ${level.id}: $sectionId.$field';

    final equations = data['equations'];
    if (equations is! Map ||
        equations['min'] is! int ||
        equations['max'] is! int) {
      throw FormatException('${where('equations')}: give "min" and "max"');
    }
    final low = equations['min'] as int;
    final high = equations['max'] as int;
    if (low < minEquations || high < low || high > maxEquations) {
      throw FormatException(
        '${where('equations')}: give $minEquations <= min <= max <= '
        '$maxEquations',
      );
    }
    final hints = switch (data['hints'] ?? 'on_request') {
      'always' => HintMode.always,
      'on_request' => HintMode.onRequest,
      final other => throw FormatException(
        '${where('hints')}: "$other" is not always or on_request',
      ),
    };
    return CrossMathSettings(
      equationsMin: low,
      equationsMax: high,
      hints: hints,
    );
  }
}
