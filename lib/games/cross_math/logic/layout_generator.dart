/// The generator of crossword layouts. Pure Dart.
///
/// The generator starts with one across equation. Then, again and again, it
/// adds a new equation that crosses a number of an earlier equation at a
/// right angle. Thus the layout is always one connected structure. The rules
/// of a valid layout:
///
/// 1. Two equations in the same direction do not share a cell.
/// 2. Two numbers that are next to each other in a row must be in the same
///    across equation. Two numbers that are next to each other in a column
///    must be in the same down equation. Thus a child cannot read a false
///    equation, and two equations do not touch end to end.
/// 3. Each equation shares at most two of its three cells. Thus each
///    equation has at least one cell of its own, and the values can always be
///    filled one equation after the other.
/// 4. The layout fits in [maxRows] × [maxCols] numbers (the screen).
library;

import 'dart:math';

import 'layout.dart';

class LayoutGenerator {
  const LayoutGenerator({this.maxRows = 8, this.maxCols = 10});

  /// The maximum size of the number grid. 8 × 10 numbers fit on the 1920 ×
  /// 1200 tablet in landscape (1280 × 800 dp) with cells of about 62 dp.
  /// A smaller box often has no space for 15 equations.
  final int maxRows;
  final int maxCols;

  /// Makes a layout with exactly [count] equations, or returns null.
  ///
  /// At each step, the generator lists each valid new line and selects one
  /// at random. A line that crosses more existing numbers gets a higher
  /// weight, because it uses the space of the screen better.
  Layout? generate(int count, Random random) {
    final lines = <Line>[const Line(LineAxis.across, 0, 0)];
    while (lines.length < count) {
      final cells = {for (final l in lines) ...l.cells};
      final options = <Line>{};
      for (final base in lines) {
        final axis = base.axis == LineAxis.across
            ? LineAxis.down
            : LineAxis.across;
        for (final cell in base.cells) {
          for (var position = 0; position < 3; position++) {
            final line = axis == LineAxis.across
                ? Line(axis, cell.row, cell.col - position)
                : Line(axis, cell.row - position, cell.col);
            if (!lines.contains(line) && _valid([...lines, line])) {
              options.add(line);
            }
          }
        }
      }
      if (options.isEmpty) return null;
      final list = options.toList()..sort(_byPosition);
      final weights = [
        for (final line in list)
          1 + 4 * (line.cells.where(cells.contains).length - 1),
      ];
      var pick = random.nextInt(weights.reduce((a, b) => a + b));
      var index = 0;
      while (pick >= weights[index]) {
        pick -= weights[index];
        index++;
      }
      lines.add(list[index]);
    }
    // Move the layout so that the smallest row and column are 0.
    final cells = {for (final l in lines) ...l.cells};
    final top = cells.map((c) => c.row).reduce(min);
    final left = cells.map((c) => c.col).reduce(min);
    return Layout([for (final l in lines) l.shift(-top, -left)]);
  }

  // A fixed order, so that the same seed gives the same layout.
  static int _byPosition(Line a, Line b) => a.axis != b.axis
      ? a.axis.index - b.axis.index
      : (a.row != b.row ? a.row - b.row : a.col - b.col);

  /// Returns true if [lines] obey the rules of a valid layout.
  bool _valid(List<Line> lines) {
    final across = <Cell, Line>{};
    final down = <Cell, Line>{};
    for (final line in lines) {
      final map = line.axis == LineAxis.across ? across : down;
      for (final cell in line.cells) {
        if (map.containsKey(cell)) return false; // Rule 1.
        map[cell] = line;
      }
    }
    final cells = {...across.keys, ...down.keys};
    // Rule 4.
    final rows = cells.map((c) => c.row);
    final cols = cells.map((c) => c.col);
    if (rows.reduce(max) - rows.reduce(min) + 1 > maxRows) return false;
    if (cols.reduce(max) - cols.reduce(min) + 1 > maxCols) return false;
    // Rule 2.
    for (final cell in cells) {
      final right = Cell(cell.row, cell.col + 1);
      if (cells.contains(right) &&
          (across[cell] == null || across[cell] != across[right])) {
        return false;
      }
      final below = Cell(cell.row + 1, cell.col);
      if (cells.contains(below) &&
          (down[cell] == null || down[cell] != down[below])) {
        return false;
      }
    }
    // Rule 3.
    for (final line in lines) {
      final shared = line.cells
          .where((c) => across.containsKey(c) && down.containsKey(c))
          .length;
      if (shared > 2) return false;
    }
    return true;
  }
}
