/// The grid shapes of cross math. Pure Dart.
///
/// The numbers of a grid are in a 3 × 3 "number grid". A row line is the
/// equation `(r,0) op (r,1) = (r,2)`. A column line is the equation
/// `(0,c) op (1,c) = (2,c)`. A shape selects the lines that are equations.
/// The other positions of the 3 × 3 grid stay empty.
library;

/// A position in the 3 × 3 number grid.
class Cell {
  const Cell(this.row, this.col);

  final int row;
  final int col;

  @override
  bool operator ==(Object other) =>
      other is Cell && other.row == row && other.col == col;

  @override
  int get hashCode => row * 3 + col;

  @override
  String toString() => '($row,$col)';

  /// A short ID for the game events, for example "r0c2".
  String get id => 'r${row}c$col';
}

/// The direction of a line.
enum LineAxis { row, column }

/// One line of the grid: a row or a column with three cells.
class Line {
  const Line(this.axis, this.index);

  final LineAxis axis;
  final int index;

  /// The three cells: the first operand, the second operand, the result.
  List<Cell> get cells => axis == LineAxis.row
      ? [Cell(index, 0), Cell(index, 1), Cell(index, 2)]
      : [Cell(0, index), Cell(1, index), Cell(2, index)];

  /// A short ID for the game events, for example "row0" or "column1".
  String get id => '${axis.name}$index';

  @override
  bool operator ==(Object other) =>
      other is Line && other.axis == axis && other.index == index;

  @override
  int get hashCode => Object.hash(axis, index);

  @override
  String toString() => id;
}

/// A grid shape: the lines of the grid that are equations.
class GridShape {
  const GridShape(this.id, this.lines);

  final String id;

  /// The lines, in the order that the generator fills them.
  final List<Line> lines;

  /// The cells that have a number.
  Set<Cell> get cells => {for (final line in lines) ...line.cells};

  /// The shapes, from easy to hard (brief, section 5.3).
  ///
  /// - `l2`: one row and one column (2 equations, 5 cells).
  /// - `u3`: one row and two columns (3 equations, 7 cells).
  /// - `grid4`: two rows and two columns (4 equations, 8 cells). This is the
  ///   example of the brief, section 5.1.
  /// - `grid6`: three rows and three columns (6 equations, 9 cells).
  static const List<GridShape> all = [
    GridShape('l2', [Line(LineAxis.row, 0), Line(LineAxis.column, 0)]),
    GridShape('u3', [
      Line(LineAxis.row, 0),
      Line(LineAxis.column, 0),
      Line(LineAxis.column, 2),
    ]),
    GridShape('grid4', [
      Line(LineAxis.row, 0),
      Line(LineAxis.row, 1),
      Line(LineAxis.column, 0),
      Line(LineAxis.column, 1),
    ]),
    GridShape('grid6', [
      Line(LineAxis.row, 0),
      Line(LineAxis.row, 1),
      Line(LineAxis.column, 0),
      Line(LineAxis.column, 1),
      Line(LineAxis.row, 2),
      Line(LineAxis.column, 2),
    ]),
  ];

  static GridShape byId(String id) => all.firstWhere(
    (shape) => shape.id == id,
    orElse: () => throw ArgumentError.value(id, 'id', 'unknown grid shape'),
  );

  @override
  String toString() => 'GridShape($id)';
}
