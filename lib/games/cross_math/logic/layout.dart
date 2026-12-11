/// The crossword layout of cross math. Pure Dart.
///
/// The numbers are in a "number grid" of rows and columns. An equation is a
/// line of three numbers: `a op b = c`. An across equation goes from left to
/// right (LTR, also in the RTL app). A down equation goes from top to bottom.
/// Two equations can share a number cell where they cross. On the screen, a
/// sign or "=" is between two numbers of an equation.
library;

/// A position in the number grid.
class Cell {
  const Cell(this.row, this.col);

  final int row;
  final int col;

  @override
  bool operator ==(Object other) =>
      other is Cell && other.row == row && other.col == col;

  @override
  int get hashCode => row * 1000 + col;

  @override
  String toString() => '($row,$col)';

  /// A short ID for the keys and the game events, for example "r0c2".
  String get id => 'r${row}c$col';
}

/// The direction of an equation.
enum LineAxis { across, down }

/// The three cells of one equation: from a start cell, across or down.
class Line {
  const Line(this.axis, this.row, this.col);

  final LineAxis axis;

  /// The start cell (the first operand).
  final int row;
  final int col;

  /// The cell at [position] (0: first operand, 1: second operand, 2: result).
  Cell cellAt(int position) => axis == LineAxis.across
      ? Cell(row, col + position)
      : Cell(row + position, col);

  /// The first operand, the second operand, the result.
  List<Cell> get cells => [cellAt(0), cellAt(1), cellAt(2)];

  /// A short ID for the keys and the game events, for example "across_r0c2".
  String get id => '${axis.name}_r${row}c$col';

  /// The same line, moved by [dRow] and [dCol].
  Line shift(int dRow, int dCol) => Line(axis, row + dRow, col + dCol);

  @override
  bool operator ==(Object other) =>
      other is Line &&
      other.axis == axis &&
      other.row == row &&
      other.col == col;

  @override
  int get hashCode => Object.hash(axis, row, col);

  @override
  String toString() => id;
}

/// A layout: the equation lines of a puzzle.
class Layout {
  Layout(List<Line> lines) : lines = List.unmodifiable(lines);

  /// The lines, in the order that the generator added them.
  final List<Line> lines;

  /// The cells that have a number.
  Set<Cell> get cells => {for (final line in lines) ...line.cells};

  /// The number of rows of the number grid (from row 0).
  int get rows => cells.fold(0, (m, c) => c.row + 1 > m ? c.row + 1 : m);

  /// The number of columns of the number grid (from column 0).
  int get cols => cells.fold(0, (m, c) => c.col + 1 > m ? c.col + 1 : m);

  /// The lines that contain [cell].
  List<Line> linesOf(Cell cell) =>
      lines.where((l) => l.cells.contains(cell)).toList();

  @override
  String toString() {
    final shown = cells;
    final buffer = StringBuffer();
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        buffer.write(shown.contains(Cell(r, c)) ? '#' : '.');
      }
      buffer.writeln();
    }
    return buffer.toString();
  }
}
