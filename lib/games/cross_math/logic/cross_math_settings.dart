/// The cross-math settings of a level (the `cross_math` section of a level
/// file). Pure Dart.
library;

import '../../../core/curriculum/level.dart';
import 'grid_shape.dart';

/// The cells that can be blank.
enum BlankCells {
  /// Only the result cells of the equations (easy).
  results,

  /// Any cell: operands and results.
  any,
}

/// When the game shows hints.
enum HintMode {
  /// The game highlights a first equation at the start of each grid.
  always,

  /// The child asks for a hint with the hint button.
  onRequest,
}

/// The difficulty controls of one level (brief, section 5.3).
///
/// The carry and the borrow come from the skills of the level.
class CrossMathSettings {
  const CrossMathSettings({
    required this.shape,
    required this.blanksMin,
    required this.blanksMax,
    required this.blankCells,
    required this.chain,
    required this.hints,
  });

  /// The ID of the level section for this game.
  static const String sectionId = 'cross_math';

  final GridShape shape;
  final int blanksMin;
  final int blanksMax;
  final BlankCells blankCells;

  /// True: at least one blank needs a different blank first.
  final bool chain;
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

    final shapeId = data['shape'];
    if (shapeId is! String) throw FormatException(where('shape'));
    final GridShape shape;
    try {
      shape = GridShape.byId(shapeId);
    } on ArgumentError {
      throw FormatException('${where('shape')}: unknown shape "$shapeId"');
    }

    final blanks = data['blanks'];
    if (blanks is! Map || blanks['min'] is! int || blanks['max'] is! int) {
      throw FormatException('${where('blanks')}: give "min" and "max"');
    }
    final min = blanks['min'] as int;
    final max = blanks['max'] as int;
    final cellCount = shape.cells.length;
    if (min < 1 || max < min || max >= cellCount) {
      throw FormatException(
        '${where('blanks')}: give 1 <= min <= max < $cellCount',
      );
    }

    final blankCells = switch (data['blank_cells']) {
      'results' => BlankCells.results,
      'any' => BlankCells.any,
      final other => throw FormatException(
        '${where('blank_cells')}: "$other" is not results or any',
      ),
    };
    final chain = data['chain'] ?? false;
    if (chain is! bool) throw FormatException(where('chain'));
    final hints = switch (data['hints'] ?? 'on_request') {
      'always' => HintMode.always,
      'on_request' => HintMode.onRequest,
      final other => throw FormatException(
        '${where('hints')}: "$other" is not always or on_request',
      ),
    };
    return CrossMathSettings(
      shape: shape,
      blanksMin: min,
      blanksMax: max,
      blankCells: blankCells,
      chain: chain,
      hints: hints,
    );
  }
}
