import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/ui/math_expression.dart';
import '../../../l10n/app_localizations.dart';
import '../logic/puzzle.dart';
import 'cross_math_controller.dart';
import 'effects.dart';

/// The width of a sign column (and the height of a sign row), as a part of
/// the cell size.
const double signFactor = 0.5;

/// The size of the speaker column and row, as a part of the cell size.
const double speakerFactor = 0.7;

/// The size of the grid in cells: 3 cells, 2 signs, and the speakers.
const double gridUnits = 3 + 2 * signFactor + speakerFactor;

/// The cross-math grid.
///
/// The grid is LTR, as in Hebrew schoolbooks (brief, section 5.5). The
/// numbers are on the even positions of a 5 × 5 layout, and the signs are
/// between them. The speaker of a row is on its right side. The speaker of a
/// column is below it.
class GridBoard extends StatelessWidget {
  const GridBoard({
    super.key,
    required this.controller,
    required this.cellSize,
  });

  final CrossMathController controller;
  final double cellSize;

  @override
  Widget build(BuildContext context) {
    final puzzle = controller.puzzle;
    final cells = puzzle.shape.cells;
    final sign = cellSize * signFactor;
    final speaker = cellSize * speakerFactor;

    Widget slot(int r, int c) {
      final width = c == 5 ? speaker : (c.isEven ? cellSize : sign);
      final height = r == 5 ? speaker : (r.isEven ? cellSize : sign);
      return SizedBox(
        width: width,
        height: height,
        child: _content(context, r, c, cells),
      );
    }

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var r = 0; r < 6; r++)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [for (var c = 0; c < 6; c++) slot(r, c)],
            ),
        ],
      ),
    );
  }

  Widget? _content(BuildContext context, int r, int c, Set<Cell> cells) {
    final puzzle = controller.puzzle;
    // A number cell.
    if (r < 5 && c < 5 && r.isEven && c.isEven) {
      final cell = Cell(r ~/ 2, c ~/ 2);
      if (!cells.contains(cell)) return null;
      return _NumberCell(controller: controller, cell: cell, size: cellSize);
    }
    // A sign of a row equation.
    if (r < 5 && r.isEven && c.isOdd && c < 5) {
      final equation = puzzle.equationOf(Line(LineAxis.row, r ~/ 2));
      if (equation == null) return null;
      return _Sign(
        text: c == 1 ? equation.operation.sign : '=',
        size: cellSize,
        onTap: () => controller.readLine(equation.line),
      );
    }
    // A sign of a column equation.
    if (c < 5 && c.isEven && r.isOdd && r < 5) {
      final equation = puzzle.equationOf(Line(LineAxis.column, c ~/ 2));
      if (equation == null) return null;
      return _Sign(
        text: r == 1 ? equation.operation.sign : '=',
        size: cellSize,
        onTap: () => controller.readLine(equation.line),
      );
    }
    // The speaker of a row.
    if (c == 5 && r < 5 && r.isEven) {
      final line = Line(LineAxis.row, r ~/ 2);
      if (puzzle.equationOf(line) == null) return null;
      return _Speaker(controller: controller, line: line, size: cellSize);
    }
    // The speaker of a column.
    if (r == 5 && c < 5 && c.isEven) {
      final line = Line(LineAxis.column, c ~/ 2);
      if (puzzle.equationOf(line) == null) return null;
      return _Speaker(controller: controller, line: line, size: cellSize);
    }
    return null;
  }
}

class _Sign extends StatelessWidget {
  const _Sign({required this.text, required this.size, required this.onTap});

  final String text;
  final double size;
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
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _Speaker extends StatelessWidget {
  const _Speaker({
    required this.controller,
    required this.line,
    required this.size,
  });

  final CrossMathController controller;
  final Line line;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: IconButton(
        key: Key('speak_${line.id}'),
        iconSize: size * 0.34,
        tooltip: AppLocalizations.of(context).readEquationTooltip,
        icon: const Icon(Icons.volume_up_rounded),
        onPressed: () => controller.readLine(line),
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
            borderRadius: BorderRadius.circular(size * 0.18),
            border: Border.all(
              color: selected
                  ? scheme.primary
                  : highlighted
                  ? Colors.amber.shade700
                  : (open ? scheme.outline : Colors.transparent),
              width: selected || highlighted ? 4 : 2,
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
