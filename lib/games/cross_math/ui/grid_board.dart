import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/theme.dart';
import '../../../core/ui/math_expression.dart';
import '../logic/puzzle.dart';
import 'cross_math_controller.dart';
import 'effects.dart';

/// The width of a sign column (and the height of a sign row), as a part of
/// the cell size.
const double signFactor = 0.5;

/// The size of the board in cells, for a layout: the numbers, and the signs
/// between them.
({double width, double height}) boardUnits(Layout layout) => (
  width: layout.cols + (layout.cols - 1) * signFactor,
  height: layout.rows + (layout.rows - 1) * signFactor,
);

/// The cross-math board: a crossword of equations.
///
/// The board is LTR, as in Hebrew schoolbooks (brief, section 5.5). The
/// numbers are on the even positions of a token grid, and the signs are
/// between them. A tap on a sign or on "=" reads the equation.
class GridBoard extends StatelessWidget {
  const GridBoard({
    super.key,
    required this.controller,
    required this.cellSize,
    this.cellKey,
  });

  final CrossMathController controller;
  final double cellSize;

  /// Gives a global key for each number cell. The screen uses the keys to
  /// find the position of a cell (the start of a flying star).
  final GlobalKey Function(Cell cell)? cellKey;

  @override
  Widget build(BuildContext context) {
    final puzzle = controller.puzzle;
    final layout = puzzle.layout;
    final cells = layout.cells;
    final sign = cellSize * signFactor;

    // The sign tokens: (token row, token column) to the equation and the
    // sign index (0: the operation, 1: "=").
    final signs = <(int, int), (Equation, int)>{};
    for (final e in puzzle.equations) {
      final r = e.line.row * 2;
      final c = e.line.col * 2;
      if (e.line.axis == LineAxis.across) {
        signs[(r, c + 1)] = (e, 0);
        signs[(r, c + 3)] = (e, 1);
      } else {
        signs[(r + 1, c)] = (e, 0);
        signs[(r + 3, c)] = (e, 1);
      }
    }

    Widget slot(int r, int c) {
      Widget? child;
      if (r.isEven && c.isEven) {
        final cell = Cell(r ~/ 2, c ~/ 2);
        if (cells.contains(cell)) {
          child = _NumberCell(
            controller: controller,
            cell: cell,
            size: cellSize,
          );
          final key = cellKey?.call(cell);
          if (key != null) child = KeyedSubtree(key: key, child: child);
        }
      } else {
        final found = signs[(r, c)];
        if (found != null) {
          final (equation, index) = found;
          child = _Sign(
            key: Key('sign_${equation.line.id}_$index'),
            text: index == 0 ? equation.operation.sign : '=',
            size: cellSize,
            highlighted: controller.highlightedLine == equation.line,
            onTap: () => controller.readLine(equation.line),
          );
        }
      }
      return SizedBox(
        width: c.isEven ? cellSize : sign,
        height: r.isEven ? cellSize : sign,
        child: child,
      );
    }

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var r = 0; r < layout.rows * 2 - 1; r++)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var c = 0; c < layout.cols * 2 - 1; c++) slot(r, c),
              ],
            ),
        ],
      ),
    );
  }
}

class _Sign extends StatelessWidget {
  const _Sign({
    super.key,
    required this.text,
    required this.size,
    required this.highlighted,
    required this.onTap,
  });

  final String text;
  final double size;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(size * 0.2),
      child: Center(
        child: MathExpression(
          text,
          style: TextStyle(
            fontSize: size * 0.38,
            fontWeight: FontWeight.w700,
            color: highlighted
                ? Colors.amber.shade800
                : Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _NumberCell extends StatelessWidget {
  const _NumberCell({
    required this.controller,
    required this.cell,
    required this.size,
  });

  final CrossMathController controller;
  final Cell cell;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = controller;
    final isBlank = c.puzzle.blanks.contains(cell);
    final open = c.isOpen(cell);
    final selected = c.selected == cell;
    final highlighted =
        c.highlightedLine != null && c.highlightedLine!.cells.contains(cell);
    final value = c.round.values[cell];
    final textStyle = TextStyle(
      fontSize: size * 0.4,
      fontWeight: FontWeight.w700,
      color: isBlank ? scheme.primary : scheme.onSurface,
    );

    Widget content;
    if (!open && value != null) {
      content = Text('$value', style: textStyle);
      final tick = c.correctTicks[cell] ?? 0;
      if (tick != 0) {
        // The number jumps in, with small sparkles.
        content = TickAnimation(
          tick: tick,
          duration: const Duration(milliseconds: 650),
          builder: (context, t) => CustomPaint(
            foregroundPainter: SparklesPainter(t, scheme.tertiary),
            child: Center(
              child: Transform.scale(
                scale: Curves.elasticOut.transform(min(1, t * 1.3)) * 1.0,
                child: Text('$value', style: textStyle),
              ),
            ),
          ),
        );
      }
    } else if (selected && c.typed.isNotEmpty) {
      content = Text(c.typed, style: textStyle);
    } else {
      final digit = c.firstDigits[cell];
      final wrong = c.wrongEffects[cell];
      content = Stack(
        alignment: Alignment.center,
        children: [
          if (digit != null)
            Text(
              '$digit…',
              key: Key('firstDigit_${cell.id}'),
              style: textStyle.copyWith(
                color: scheme.primary.withValues(alpha: 0.35),
              ),
            ),
          if (wrong != null)
            // The wrong number wobbles gently and fades out.
            TickAnimation(
              tick: wrong.tick,
              duration: const Duration(milliseconds: 700),
              builder: (context, t) => t >= 1
                  ? const SizedBox.shrink()
                  : Opacity(
                      opacity: 1 - t,
                      child: Text('${wrong.value}', style: textStyle),
                    ),
            ),
        ],
      );
    }

    final wrongTick = c.wrongEffects[cell]?.tick ?? 0;
    final waveTick = c.round.puzzle
        .equationsOf(cell)
        .fold<int>(0, (best, e) => max(best, c.lineWaves[e.line] ?? 0));
    final waveLine = c.lineWaves.entries
        .where((e) => e.value == waveTick)
        .map((e) => e.key)
        .firstOrNull;
    final waveIndex = waveLine?.cells.indexOf(cell) ?? 0;

    final Color fill = open
        ? scheme.surface
        : (isBlank ? scheme.primaryContainer : scheme.surfaceContainerHighest);

    // The edge shows the state (selected, highlighted, open). The stitches
    // are inside the edge, so they do not hide the state.
    final edgeWidth = selected || highlighted ? 4.0 : 2.0;
    final radius = BorderRadius.circular(size * 0.18);
    final small = ThemePackTheme.of(context).stitches.small;
    final stitches = ShapeDecoration(
      shape: StitchedBorder(
        borderRadius: radius,
        stitch: small.copyWith(inset: edgeWidth + small.inset),
      ),
    );

    final tile = TickAnimation(
      tick: waveTick,
      duration: const Duration(milliseconds: 900),
      builder: (context, t) {
        // A wave of color goes along the line: each cell starts a little later.
        final start = waveIndex * 0.15;
        final local = ((t - start) / 0.55).clamp(0.0, 1.0);
        final glow = waveTick == 0 ? 0.0 : sin(local * pi);
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          margin: EdgeInsets.all(size * 0.04),
          decoration: BoxDecoration(
            color: Color.lerp(fill, Colors.amber.shade300, glow * 0.8),
            borderRadius: radius,
            border: Border.all(
              color: selected
                  ? scheme.primary
                  : highlighted
                  ? Colors.amber.shade700
                  : (open ? scheme.outline : Colors.transparent),
              width: edgeWidth,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: scheme.primary.withValues(alpha: 0.45),
                      blurRadius: 16,
                      spreadRadius: 2,
                    ),
                  ]
                : null,
          ),
          foregroundDecoration: stitches,
          child: Center(child: content),
        );
      },
    );

    // The wrong cell wobbles gently from side to side.
    final box = TickAnimation(
      tick: wrongTick,
      duration: const Duration(milliseconds: 500),
      builder: (context, t) => Transform.translate(
        offset: Offset(sin(t * pi * 6) * (1 - t) * size * 0.06, 0),
        child: tile,
      ),
    );

    return Semantics(
      label: value != null && !open ? '$value' : null,
      button: open,
      selected: selected,
      child: GestureDetector(
        key: Key('cell_${cell.id}'),
        onTap: () => c.select(cell),
        onLongPress: () => c.readCell(cell),
        child: AnimatedScale(
          // The selected cell grows a little.
          scale: selected ? 1.08 : 1,
          duration: const Duration(milliseconds: 160),
          child: Stack(
            children: [
              Positioned.fill(child: box),
              if (c.starredCells.contains(cell))
                Positioned(
                  top: size * 0.02,
                  right: size * 0.02,
                  child: Icon(
                    Icons.star_rounded,
                    key: Key('star_${cell.id}'),
                    size: size * 0.26,
                    color: Colors.amber.shade600,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
