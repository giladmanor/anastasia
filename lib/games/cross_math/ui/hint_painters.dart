import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/theme.dart';
import '../../../core/ui/math_expression.dart' show minusSign;
import '../logic/hint_models.dart';
import '../logic/hint_problem.dart';

/// The colors of the hint models. They come from the theme pack, so the
/// models agree with the felt theme (docs/pedagogy/hints.md, section 5:
/// one color for each place, the same in all hints).
@immutable
class HintColors {
  const HintColors({
    required this.units,
    required this.tens,
    required this.hundreds,
    required this.glow,
    required this.text,
    required this.line,
    required this.surface,
    required this.partLeft,
    required this.partRight,
    required this.whole,
    required this.labelFill,
  });

  factory HintColors.of(ThemePalette p) => HintColors(
    units: p.accent,
    tens: p.primary,
    hundreds: p.secondary,
    glow: const Color(0xFFFFB300),
    text: p.text,
    line: p.text,
    surface: p.surface,
    partLeft: p.primaryContainer,
    partRight: Color.lerp(p.accent, Colors.white, 0.45)!,
    whole: p.secondaryContainer,
    labelFill: Color.lerp(p.accent, Colors.white, 0.3)!,
  );

  final Color units;
  final Color tens;
  final Color hundreds;
  final Color glow;
  final Color text;
  final Color line;
  final Color surface;
  final Color partLeft;
  final Color partRight;
  final Color whole;
  final Color labelFill;

  Color place(int place) => switch (place) {
    Place.units => units,
    Place.tens => tens,
    _ => hundreds,
  };

  /// A darker form of a fill, for the edge of a shape.
  static Color edge(Color c) => Color.lerp(c, const Color(0xFF3A1030), 0.35)!;
}

/// The words that the painters show. They come from the ARB files.
@immutable
class HintWords {
  const HintWords({
    this.units = 'יחידות',
    this.tens = 'עשרות',
    this.hundreds = 'מאות',
    this.left = 'נשארו',
    this.removed = 'הורדנו',
    this.base = const TextStyle(),
  });

  /// The text style of the app. The painters change only the size, the
  /// weight, and the color.
  final TextStyle base;

  final String units;
  final String tens;
  final String hundreds;
  final String left;
  final String removed;

  String place(int place) => switch (place) {
    Place.units => units,
    Place.tens => tens,
    _ => hundreds,
  };
}

/// Makes the painter for the change from [from] to [to].
///
/// [t] is the progress of the beat movement (0 to 1). [pulse] is true for a
/// beat that pulses the important part.
CustomPainter hintPainter({
  required HintModel? from,
  required HintModel to,
  required Animation<double> t,
  required HintColors colors,
  required HintWords words,
  bool pulse = false,
}) => switch (to) {
  BlocksModel() => BlocksPainter(
    from: from is BlocksModel ? from : null,
    to: to,
    t: t,
    colors: colors,
    words: words,
    pulse: pulse,
  ),
  NumberLineModel() => NumberLinePainter(
    from: from,
    to: to,
    t: t,
    colors: colors,
    words: words,
    pulse: pulse,
  ),
  BarModel() => BarPainter(
    from: from is BarModel ? from : null,
    to: to,
    t: t,
    colors: colors,
    words: words,
    pulse: pulse,
  ),
  ColumnModel() => ColumnPainter(
    from: from is ColumnModel ? from : null,
    to: to,
    t: t,
    colors: colors,
    words: words,
    pulse: pulse,
  ),
};

/// Keeps the [TextPainter] objects of one painter, so that a frame does not
/// make them again (hints.md, section 6.2).
class _Labels {
  _Labels(this.base);

  final TextStyle base;
  final Map<String, TextPainter> _cache = {};

  TextPainter get(
    String text,
    double size,
    Color color, {
    FontWeight weight = FontWeight.w700,
    TextDirection direction = TextDirection.ltr,
  }) {
    final key =
        '$text|${size.toStringAsFixed(1)}|${color.toARGB32()}|'
        '${weight.value}|${direction.name}';
    return _cache[key] ??= TextPainter(
      text: TextSpan(
        text: text,
        style: base.copyWith(
          fontSize: size,
          fontWeight: weight,
          color: color,
          height: 1.0,
          decoration: TextDecoration.none,
        ),
      ),
      textDirection: direction,
    )..layout();
  }

  /// Paints [text] with its center at [center].
  void paint(
    Canvas canvas,
    String text,
    Offset center,
    double size,
    Color color, {
    double alpha = 1,
    FontWeight weight = FontWeight.w700,
    TextDirection direction = TextDirection.ltr,
  }) {
    if (alpha <= 0.01) return;
    final painter = get(
      text,
      size,
      color.withValues(alpha: color.a * alpha.clamp(0.0, 1.0)),
      weight: weight,
      direction: direction,
    );
    painter.paint(
      canvas,
      center - Offset(painter.width / 2, painter.height / 2),
    );
  }
}

double _ease(double t) => Curves.easeInOut.transform(t.clamp(0.0, 1.0));

/// The part of [t] between [start] and [end], from 0 to 1.
double _segment(double t, double start, double end) =>
    ((t - start) / (end - start)).clamp(0.0, 1.0);

/// A pulse that ends at rest: 0 at t = 0 and at t = 1.
double _pulse(double t, {int times = 3}) => sin(t * pi * 2 * times).abs();

void _dashedRRect(Canvas canvas, RRect rrect, Paint paint, double dash) {
  final path = Path()..addRRect(rrect);
  _dashedPath(canvas, path, paint, dash, dash * 0.8);
}

void _dashedPath(
  Canvas canvas,
  Path path,
  Paint paint,
  double dash,
  double gap, {
  double fraction = 1,
}) {
  for (final metric in path.computeMetrics()) {
    final end = metric.length * fraction;
    var d = 0.0;
    while (d < end) {
      final next = min(d + dash, end);
      canvas.drawPath(metric.extractPath(d, next), paint);
      d = next + gap;
    }
  }
}

// ---------------------------------------------------------------------------
// Base-ten blocks.

enum _Mark { normal, glow, ghost, outline }

class _PieceBox {
  _PieceBox(this.id, this.place, this.rect, this.mark, this.group);

  final String id;
  final int place;
  final Rect rect;
  final _Mark mark;
  final BlockGroup group;
}

class _BlocksLayout {
  _BlocksLayout(BlocksModel m, Size size) {
    const header = 1.7, tag = 1.5, body = 10.0, label = 1.6, digit = 2.6;
    const pad = 0.9, columnGap = 1.1, flowGap = 1.0, margin = 0.4;
    // The flows of each place, in units of one cube.
    final flowsByPlace = <int, List<List<(String, _Mark, BlockGroup)>>>{};
    final widths = <int, List<double>>{};
    for (var p = 0; p < m.places; p++) {
      final flows = <List<(String, _Mark, BlockGroup)>>[];
      List<(String, _Mark, BlockGroup)> piecesOf(BlockGroup g) => [
        for (var i = 0; i < g.count; i++)
          (
            '${g.id}#${g.first + i}',
            i >= g.count - g.ghost
                ? _Mark.ghost
                : (i < g.glow ? _Mark.glow : _Mark.normal),
            g,
          ),
        for (var i = 0; i < g.outlines; i++) ('${g.id}#o$i', _Mark.outline, g),
      ];
      final groups = m.inPlace(p);
      if (m.merged.contains(p)) {
        flows.add([for (final g in groups) ...piecesOf(g)]);
      } else {
        for (final g in groups) {
          flows.add(piecesOf(g));
        }
      }
      if (flows.isEmpty) flows.add([]);
      flowsByPlace[p] = flows;
      widths[p] = [for (final f in flows) _flowWidth(p, f.length)];
    }
    final columnWidth = <int, double>{
      for (var p = 0; p < m.places; p++)
        p: max(
          4.0,
          widths[p]!.fold(0.0, (s, w) => s + w) +
              (widths[p]!.length - 1) * flowGap +
              2 * pad,
        ),
    };
    final totalW =
        columnWidth.values.fold(0.0, (s, w) => s + w) +
        (m.places - 1) * columnGap +
        2 * margin;
    const totalH = header + tag + body + label + digit + 2 * margin;
    s = min(size.width / totalW, size.height / totalH);
    final left0 = (size.width - totalW * s) / 2 + margin * s;
    final top0 = (size.height - totalH * s) / 2 + margin * s;
    final bodyBottom = top0 + (header + tag + body) * s;
    var x = left0;
    for (var p = m.places - 1; p >= 0; p--) {
      final w = columnWidth[p]! * s;
      columns[p] = Rect.fromLTWH(x, top0, w, (totalH - 2 * margin) * s);
      headers[p] = Offset(x + w / 2, top0 + header * s * 0.5);
      tags[p] = Offset(x + w / 2, top0 + (header + tag * 0.5) * s);
      digits[p] = Offset(x + w / 2, bodyBottom + (label + digit * 0.5) * s);
      final flows = flowsByPlace[p]!;
      final contentW =
          (widths[p]!.fold(0.0, (a, b) => a + b) +
              (flows.length - 1) * flowGap) *
          s;
      var fx = x + (w - contentW) / 2;
      for (var f = 0; f < flows.length; f++) {
        final flow = flows[f];
        final fw = widths[p]![f] * s;
        for (var i = 0; i < flow.length; i++) {
          final (id, mark, group) = flow[i];
          pieces[id] = _PieceBox(
            id,
            p,
            _pieceRect(p, i, fx, bodyBottom, s),
            mark,
            group,
          );
        }
        // The count label of a group that is not merged.
        if (!m.merged.contains(p) && flow.isNotEmpty) {
          final g = flow.first.$3;
          if (g.label) {
            labels['${g.id}#label'] = (
              Offset(fx + fw / 2, bodyBottom + label * 0.55 * s),
              '${g.visible}',
            );
          }
        }
        fx += fw + flowGap * s;
      }
      x += w + columnGap * s;
    }
  }

  late final double s;
  final Map<int, Rect> columns = {};
  final Map<int, Offset> headers = {};
  final Map<int, Offset> tags = {};
  final Map<int, Offset> digits = {};
  final Map<String, _PieceBox> pieces = {};
  final Map<String, (Offset, String)> labels = {};

  static double _flowWidth(int place, int n) {
    if (n == 0) return 1;
    return switch (place) {
      Place.units => min(n, 5) * 1.2 - 0.2,
      Place.tens => n * 1.4 - 0.4,
      _ => 10 + (n - 1) * 2.4,
    };
  }

  static Rect _pieceRect(int place, int i, double fx, double bottom, double s) {
    switch (place) {
      case Place.units:
        final col = i % 5, row = i ~/ 5;
        // Rows of five from the bottom up, as in a ten frame. Ten cubes are
        // two full rows.
        final y = bottom - (row + 1) * 1.2 * s + 0.2 * s;
        return Rect.fromLTWH(fx + col * 1.2 * s, y, s, s);
      case Place.tens:
        return Rect.fromLTWH(fx + i * 1.4 * s, bottom - 10 * s, s, 10 * s);
      default:
        // Flats overlap like cards. Each edge stays visible.
        return Rect.fromLTWH(fx + i * 2.4 * s, bottom - 10 * s, 10 * s, 10 * s);
    }
  }
}

/// Draws base-ten blocks: cubes, sticks of ten, and flats of a hundred, in
/// place-value columns. Ten cubes join into a stick (המרה). A stick breaks
/// into ten cubes (פריטה).
class BlocksPainter extends CustomPainter {
  BlocksPainter({
    required this.from,
    required this.to,
    required this.t,
    required this.colors,
    required this.words,
    this.pulse = false,
  }) : super(repaint: t);

  final BlocksModel? from;
  final BlocksModel to;
  final Animation<double> t;
  final HintColors colors;
  final HintWords words;
  final bool pulse;
  late final _Labels _labels = _Labels(words.base);
  _BlocksLayout? _fromLayout;
  _BlocksLayout? _toLayout;
  Size? _size;

  @override
  void paint(Canvas canvas, Size size) {
    if (_size != size) {
      _size = size;
      _toLayout = _BlocksLayout(to, size);
      _fromLayout = from == null ? null : _BlocksLayout(from!, size);
    }
    final a = _fromLayout, b = _toLayout!;
    final raw = t.value;
    final e = _ease(raw);
    final s = a == null ? b.s : ui.lerpDouble(a.s, b.s, e)!;
    final pulseScale = pulse ? _pulse(raw) : 0.0;

    // The columns: a light felt panel in the color of the place.
    for (var p = to.places - 1; p >= 0; p--) {
      final rect = a?.columns[p] == null
          ? b.columns[p]!
          : Rect.lerp(a!.columns[p], b.columns[p], e)!;
      final glowNow = to.glow.contains(p);
      final glowBefore = from?.glow.contains(p) ?? false;
      final g = ui.lerpDouble(glowBefore ? 1 : 0, glowNow ? 1 : 0, e)!;
      final appear = a == null ? _segment(raw, 0, 0.4) : 1.0;
      final rrect = RRect.fromRectAndRadius(rect, Radius.circular(s * 1.1));
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = colors
              .place(p)
              .withValues(alpha: (0.10 + 0.12 * g) * appear),
      );
      if (g > 0.01) {
        canvas.drawRRect(
          rrect.inflate(pulseScale * s * 0.15),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.22
            ..color = colors.glow.withValues(alpha: 0.85 * g),
        );
      }
      final header = a?.headers[p] == null
          ? b.headers[p]!
          : Offset.lerp(a!.headers[p], b.headers[p], e)!;
      _labels.paint(
        canvas,
        words.place(p),
        header,
        s * 1.05,
        HintColors.edge(colors.place(p)),
        alpha: appear,
        direction: TextDirection.rtl,
      );
      _fadeText(
        canvas,
        from?.tags[p],
        to.tags[p],
        a?.tags[p],
        b.tags[p]!,
        e,
        s * 1.2,
        colors.text,
      );
      _fadeText(
        canvas,
        from?.digits[p]?.toString(),
        to.digits[p]?.toString(),
        a?.digits[p],
        b.digits[p]!,
        e,
        s * 2.2,
        HintColors.edge(colors.place(p)),
      );
    }

    // The count labels of the groups.
    final labelKeys = {...?a?.labels.keys, ...b.labels.keys};
    for (final key in labelKeys) {
      final before = a?.labels[key];
      final after = b.labels[key];
      if (after != null && before != null && after.$2 == before.$2) {
        _labels.paint(
          canvas,
          after.$2,
          Offset.lerp(before.$1, after.$1, e)!,
          s * 1.1,
          colors.text,
        );
      } else {
        if (before != null) {
          _labels.paint(
            canvas,
            before.$2,
            before.$1,
            s * 1.1,
            colors.text,
            alpha: 1 - e,
          );
        }
        if (after != null) {
          _labels.paint(
            canvas,
            after.$2,
            after.$1,
            s * 1.1,
            colors.text,
            alpha: a == null ? _segment(raw, 0.3, 0.8) : e,
          );
        }
      }
    }

    // A gold line around the pieces that glow: "these ten make a new ten".
    for (var p = 0; p < to.places; p++) {
      final glowing = [
        for (final box in b.pieces.values)
          if (box.place == p && box.mark == _Mark.glow) box.rect,
      ];
      if (glowing.length < 2) continue;
      final before = a == null
          ? const <String>{}
          : {
              for (final box in a.pieces.values)
                if (box.place == p && box.mark == _Mark.glow) box.id,
            };
      final same = glowing.length == before.length;
      final alpha = same ? 1.0 : _segment(raw, 0.5, 1);
      final bounds = glowing.reduce((x, y) => x.expandToInclude(y));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          bounds.inflate(s * (0.35 + 0.1 * pulseScale)),
          Radius.circular(s * 0.6),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.22
          ..color = colors.glow.withValues(alpha: alpha),
      );
    }

    // The sources of a join or a break: they move into the new pieces.
    final consumed = <String>{};
    final flights = <(Rect, Rect, int, double, double)>[];
    for (final g in to.groups) {
      if (g.bornFrom.isEmpty) continue;
      final sourceIds = [
        for (final src in g.bornFrom)
          for (var i = src.first; i < src.first + src.count; i++)
            '${src.groupId}#$i',
      ];
      final newIds = g.pieceIds;
      final join = newIds.length == 1 && sourceIds.length > 1;
      if (join && a != null) {
        // Ten pieces fly into the segments of the new piece.
        final target = b.pieces[newIds.first]!.rect;
        for (var k = 0; k < sourceIds.length; k++) {
          final src = a.pieces[sourceIds[k]];
          if (src == null) continue;
          consumed.add(sourceIds[k]);
          flights.add((
            src.rect,
            _segmentRect(target, g.place + 0, k, sourceIds.length),
            src.place,
            _segment(raw, 0, 0.6),
            1 - _segment(raw, 0.6, 0.85),
          ));
        }
      }
    }

    final ids = {...?a?.pieces.keys, ...b.pieces.keys};
    for (final id in ids) {
      if (consumed.contains(id)) continue;
      final before = a?.pieces[id];
      final after = b.pieces[id];
      if (before != null && after != null) {
        _drawPiece(
          canvas,
          after.place,
          Rect.lerp(before.rect, after.rect, e)!,
          _markLerp(before.mark, after.mark, e),
          s,
          pulse && after.mark == _Mark.glow ? pulseScale : 0,
        );
      } else if (after != null) {
        final g = after.group;
        final born = g.bornFrom;
        if (born.isNotEmpty && a != null && g.pieceIds.length > 1) {
          // A break: the new pieces come out of the segments of the old
          // piece.
          final src = born.first;
          final srcBox = a.pieces['${src.groupId}#${src.first}'];
          if (srcBox != null) {
            final k = g.pieceIds.indexOf(id);
            final start = _segmentRect(srcBox.rect, srcBox.place, k, 10);
            final f = _ease(_segment(raw, 0.25, 1));
            _drawPiece(
              canvas,
              after.place,
              Rect.lerp(start, after.rect, f)!,
              _markLerp(_Mark.glow, after.mark, f),
              s,
              0,
              alpha: _segment(raw, 0.2, 0.35),
            );
            continue;
          }
        }
        if (born.isNotEmpty && a != null) {
          // The new piece of a join appears when the flights end.
          _drawPiece(
            canvas,
            after.place,
            after.rect,
            _markLerp(after.mark, after.mark, 1),
            s,
            0,
            alpha: _segment(raw, 0.55, 0.85),
          );
          continue;
        }
        final delay = a == null ? (2 - after.place) * 0.1 : 0.0;
        final f = _segment(raw, delay, delay + 0.5);
        _drawPiece(
          canvas,
          after.place,
          _scaleRect(after.rect, 0.6 + 0.4 * _ease(f)),
          _markLerp(after.mark, after.mark, 1),
          s,
          0,
          alpha: f,
        );
      } else if (before != null) {
        // A piece that is gone. The source of a break shakes and fades.
        final shake =
            sin(raw * pi * 10) * s * 0.15 * (1 - _segment(raw, 0, 0.3));
        _drawPiece(
          canvas,
          before.place,
          before.rect.shift(Offset(shake, 0)),
          _markLerp(before.mark, before.mark, 0),
          s,
          0,
          alpha: 1 - _segment(raw, 0.15, 0.35),
        );
      }
    }
    for (final (start, end, place, f, alpha) in flights) {
      final rect = Rect.lerp(start, end, _ease(f))!;
      _drawPiece(canvas, place, rect, (1, 1, 0, 0), s, 0, alpha: alpha);
    }
  }

  void _fadeText(
    Canvas canvas,
    String? before,
    String? after,
    Offset? fromAt,
    Offset toAt,
    double e,
    double size,
    Color color,
  ) {
    if (before == after && after != null) {
      _labels.paint(
        canvas,
        after,
        Offset.lerp(fromAt ?? toAt, toAt, e)!,
        size,
        color,
      );
      return;
    }
    if (before != null && fromAt != null) {
      _labels.paint(canvas, before, fromAt, size, color, alpha: 1 - e);
    }
    if (after != null) {
      _labels.paint(canvas, after, toAt, size, color, alpha: e);
    }
  }

  /// The segment [k] of [n] of a piece: a cube of a stick, or a stick of a
  /// flat.
  static Rect _segmentRect(Rect piece, int place, int k, int n) {
    if (piece.width >= piece.height * 0.9) {
      // A flat: ten sticks side by side.
      final w = piece.width / n;
      return Rect.fromLTWH(
        piece.left + k * w,
        piece.top,
        w * 0.92,
        piece.height,
      );
    }
    final h = piece.height / n;
    return Rect.fromLTWH(piece.left, piece.top + k * h, piece.width, h * 0.92);
  }

  static Rect _scaleRect(Rect r, double f) => Rect.fromCenter(
    center: r.center,
    width: r.width * f,
    height: r.height * f,
  );

  /// (fill alpha, edge alpha, glow, outline) of a mark.
  static (double, double, double, double) _markValues(_Mark m) => switch (m) {
    _Mark.normal => (1, 1, 0, 0),
    _Mark.glow => (1, 1, 1, 0),
    _Mark.ghost => (0.16, 0.3, 0, 0),
    _Mark.outline => (0, 0, 0, 1),
  };

  static (double, double, double, double) _markLerp(
    _Mark x,
    _Mark y,
    double f,
  ) {
    final (a1, b1, c1, d1) = _markValues(x);
    final (a2, b2, c2, d2) = _markValues(y);
    return (
      ui.lerpDouble(a1, a2, f)!,
      ui.lerpDouble(b1, b2, f)!,
      ui.lerpDouble(c1, c2, f)!,
      ui.lerpDouble(d1, d2, f)!,
    );
  }

  void _drawPiece(
    Canvas canvas,
    int place,
    Rect rect,
    (double, double, double, double) mark,
    double s,
    double pulseScale, {
    double alpha = 1,
  }) {
    final (fill, edge, glow, outline) = mark;
    if (alpha <= 0.01) return;
    final color = colors.place(place);
    final r = Radius.circular(s * 0.22);
    final box = pulseScale > 0 ? _scaleRect(rect, 1 + 0.06 * pulseScale) : rect;
    final rrect = RRect.fromRectAndRadius(box, r);
    if (glow > 0.01) {
      canvas.drawRRect(
        rrect.inflate(s * 0.18),
        Paint()..color = colors.glow.withValues(alpha: 0.55 * glow * alpha),
      );
    }
    if (fill > 0.01) {
      canvas.drawRRect(
        rrect,
        Paint()..color = color.withValues(alpha: fill * alpha),
      );
      final lines = Paint()
        ..color = HintColors.edge(color).withValues(alpha: 0.35 * fill * alpha)
        ..strokeWidth = max(1, s * 0.06);
      if (place == Place.tens) {
        // A stick shows its ten cubes.
        for (var k = 1; k < 10; k++) {
          final y = box.top + box.height * k / 10;
          canvas.drawLine(
            Offset(box.left + s * 0.12, y),
            Offset(box.right - s * 0.12, y),
            lines,
          );
        }
      } else if (place == Place.hundreds) {
        for (var k = 1; k < 10; k++) {
          final y = box.top + box.height * k / 10;
          final x = box.left + box.width * k / 10;
          canvas.drawLine(Offset(box.left, y), Offset(box.right, y), lines);
          canvas.drawLine(Offset(x, box.top), Offset(x, box.bottom), lines);
        }
      }
    }
    if (edge > 0.01) {
      canvas.drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(1.2, s * 0.09)
          ..color = HintColors.edge(color).withValues(alpha: edge * alpha),
      );
    }
    if (outline > 0.01) {
      _dashedRRect(
        canvas,
        rrect.deflate(s * 0.04),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(1.5, s * 0.1)
          ..color = colors.text.withValues(alpha: 0.55 * outline * alpha),
        s * 0.22,
      );
    }
  }

  @override
  bool shouldRepaint(BlocksPainter old) =>
      old.to != to || old.from != from || old.colors != colors;
}

// ---------------------------------------------------------------------------
// The bar model.

class _BarLayout {
  _BarLayout(BarModel m, Rect area, {required bool joined}) {
    // Room for a label above the bar, the whole, the parts, and the
    // captions.
    final unit = min(area.height / 3.9, area.width / 9);
    final w = min(area.width * 0.9, unit * 14);
    final h = unit * 0.95;
    final left = area.center.dx - w / 2;
    final top = area.top + area.height / 2 - unit * 1.35;
    whole = Rect.fromLTWH(left, top, w, h);
    final total = max(1, m.left.value + m.right.value);
    final minPart = w * 0.2;
    var lw = w * m.left.value / total;
    lw = lw.clamp(minPart, w - minPart);
    final partTop = joined ? top : top + h + unit * 0.45;
    leftPart = Rect.fromLTWH(left, partTop, lw, h);
    rightPart = Rect.fromLTWH(left + lw, partTop, w - lw, h);
    this.unit = unit;
  }

  late final Rect whole;
  late final Rect leftPart;
  late final Rect rightPart;
  late final double unit;
}

void _paintBar(
  Canvas canvas,
  Rect area,
  BarModel? from,
  BarModel to,
  double raw,
  HintColors colors,
  HintWords words,
  _Labels labels, {
  bool pulse = false,
  double alpha = 1,
}) {
  final e = _ease(raw);
  final a = from == null ? null : _BarLayout(from, area, joined: from.joined);
  final b = _BarLayout(to, area, joined: to.joined);
  final appear = from == null ? _segment(raw, 0, 0.5) * alpha : alpha;
  final pulseValue = pulse ? _pulse(raw) : 0.0;
  final unit = b.unit;
  final radius = Radius.circular(unit * 0.3);

  void part(Rect rect, BarPart p, Color fill, {bool glow = false}) {
    final rrect = RRect.fromRectAndRadius(rect.deflate(unit * 0.04), radius);
    if (glow) {
      canvas.drawRRect(
        rrect.inflate(unit * (0.1 + 0.08 * pulseValue)),
        Paint()..color = colors.glow.withValues(alpha: 0.5 * appear),
      );
    }
    if (p.unknown) {
      canvas.drawRRect(
        rrect,
        Paint()..color = colors.surface.withValues(alpha: appear),
      );
      _dashedRRect(
        canvas,
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = unit * 0.07
          ..color = colors.text.withValues(alpha: 0.7 * appear),
        unit * 0.2,
      );
    } else {
      canvas.drawRRect(rrect, Paint()..color = fill.withValues(alpha: appear));
      canvas.drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = unit * 0.06
          ..color = HintColors.edge(fill).withValues(alpha: 0.8 * appear),
      );
    }
    labels.paint(
      canvas,
      p.text,
      rect.center,
      unit * 0.6,
      colors.text,
      alpha: appear,
    );
    final caption = switch (p.caption) {
      BarCaption.left => words.left,
      BarCaption.removed => words.removed,
      _ => null,
    };
    if (caption != null && !to.joined) {
      labels.paint(
        canvas,
        caption,
        Offset(rect.center.dx, rect.bottom + unit * 0.42),
        unit * 0.42,
        colors.text.withValues(alpha: 0.85),
        alpha: appear * (from?.joined ?? false ? e : 1),
        weight: FontWeight.w600,
        direction: TextDirection.rtl,
      );
    }
  }

  final glowWhole = to.glowUnknown && to.whole.unknown;
  final wholeRect = a == null ? b.whole : Rect.lerp(a.whole, b.whole, e)!;
  if (!to.joined) {
    part(wholeRect, to.whole, colors.whole, glow: glowWhole);
  } else {
    // The parts fill the whole bar. The question is above the bar.
    final text = to.whole.unknown
        ? '${to.joinedText} = ?'
        : '${to.joinedText} = ${to.whole.value}';
    labels.paint(
      canvas,
      MathTextFix.minus(text),
      Offset(wholeRect.center.dx, wholeRect.top - unit * 0.62),
      unit * 0.6,
      colors.text,
      alpha: from?.joined ?? false ? appear : appear * e,
    );
    // The outline of the whole: the two parts fill it.
    _dashedRRect(
      canvas,
      RRect.fromRectAndRadius(wholeRect.inflate(unit * 0.12), radius),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = unit * 0.06
        ..color = colors.text.withValues(alpha: 0.5 * appear),
      unit * 0.2,
    );
    if (glowWhole) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          wholeRect.inflate(unit * (0.12 + 0.08 * pulseValue)),
          radius,
        ),
        Paint()..color = colors.glow.withValues(alpha: 0.45 * appear),
      );
    }
  }
  final leftRect = a == null
      ? b.leftPart
      : Rect.lerp(a.leftPart, b.leftPart, e)!;
  final rightRect = a == null
      ? b.rightPart
      : Rect.lerp(a.rightPart, b.rightPart, e)!;
  final glowLeft = to.glowUnknown && to.left.unknown;
  final glowRight = to.glowUnknown && to.right.unknown;
  part(leftRect, to.left, colors.partLeft, glow: glowLeft);
  part(rightRect, to.right, colors.partRight, glow: glowRight);
}

/// Changes the ASCII minus of a text to U+2212.
abstract final class MathTextFix {
  static String minus(String text) => text.replaceAll('-', minusSign);
}

/// Draws the bar model: the whole on top, the two parts below it. A part
/// with "?" has a dashed outline.
class BarPainter extends CustomPainter {
  BarPainter({
    required this.from,
    required this.to,
    required this.t,
    required this.colors,
    required this.words,
    this.pulse = false,
  }) : super(repaint: t);

  final BarModel? from;
  final BarModel to;
  final Animation<double> t;
  final HintColors colors;
  final HintWords words;
  final bool pulse;
  late final _Labels _labels = _Labels(words.base);

  @override
  void paint(Canvas canvas, Size size) {
    final area = Rect.fromLTWH(
      0,
      size.height * 0.12,
      size.width,
      size.height * 0.76,
    );
    _paintBar(
      canvas,
      area,
      from,
      to,
      t.value,
      colors,
      words,
      _labels,
      pulse: pulse,
    );
  }

  @override
  bool shouldRepaint(BarPainter old) => old.to != to || old.from != from;
}

// ---------------------------------------------------------------------------
// The number line.

/// Draws the open number line: small numbers on the left, arcs for the
/// jumps, a dot at the start, and a flag at the target. A jump of 30 looks
/// longer than a jump of 3 (the length grows with the square root).
class NumberLinePainter extends CustomPainter {
  NumberLinePainter({
    required this.from,
    required this.to,
    required this.t,
    required this.colors,
    required this.words,
    this.pulse = false,
  }) : super(repaint: t);

  final HintModel? from;
  final NumberLineModel to;
  final Animation<double> t;
  final HintColors colors;
  final HintWords words;
  final bool pulse;
  late final _Labels _labels = _Labels(words.base);

  @override
  void paint(Canvas canvas, Size size) {
    final raw = t.value;
    final e = _ease(raw);
    final previous = from is NumberLineModel ? from as NumberLineModel : null;
    final bar = to.bar;
    final hasBar = bar != null;
    final barArea = Rect.fromLTWH(0, 0, size.width, size.height * 0.34);
    final lineArea = hasBar
        ? Rect.fromLTWH(0, size.height * 0.34, size.width, size.height * 0.66)
        : Rect.fromLTWH(0, size.height * 0.05, size.width, size.height * 0.9);
    final pulseValue = pulse ? _pulse(raw) : 0.0;

    if (bar != null) {
      final barFrom = from is BarModel ? from as BarModel : (previous?.bar);
      // The bar shrinks to the top when the line appears.
      if (from is BarModel) {
        final full = Rect.fromLTWH(
          0,
          size.height * 0.12,
          size.width,
          size.height * 0.76,
        );
        final area = Rect.lerp(full, barArea, e)!;
        _paintBar(
          canvas,
          area,
          null,
          barFrom!,
          1,
          colors,
          words,
          _labels,
          alpha: 1,
        );
        // The glow of the bar of this beat.
        if (bar.glowUnknown && e > 0.9) {
          _paintBar(
            canvas,
            barArea,
            barFrom,
            bar,
            raw,
            colors,
            words,
            _labels,
            pulse: pulse,
          );
        }
      } else {
        _paintBar(
          canvas,
          barArea,
          barFrom,
          bar,
          raw,
          colors,
          words,
          _labels,
          pulse: pulse,
        );
      }
    }

    final lineAlpha = previous == null ? _segment(raw, 0.1, 0.6) : 1.0;
    final unit = min(lineArea.height / 6, size.width / 26);
    final y = lineArea.top + lineArea.height * 0.68;
    final xs = _positions(to.stops, lineArea, unit);
    double xOf(int v) => xs[v] ?? lineArea.left;

    // The line with an arrow on the right side (to larger numbers).
    final linePaint = Paint()
      ..color = colors.line.withValues(alpha: 0.85 * lineAlpha)
      ..strokeWidth = unit * 0.16
      ..strokeCap = StrokeCap.round;
    final x0 = lineArea.left + unit * 0.6, x1 = lineArea.right - unit * 0.6;
    canvas.drawLine(Offset(x0, y), Offset(x1, y), linePaint);
    final arrow = Path()
      ..moveTo(x1 + unit * 0.35, y)
      ..lineTo(x1 - unit * 0.3, y - unit * 0.35)
      ..lineTo(x1 - unit * 0.3, y + unit * 0.35)
      ..close();
    canvas.drawPath(arrow, Paint()..color = linePaint.color);

    // The marks: a tick and a number.
    final newMarks = to.marks.where(
      (m) => !(previous?.marks.contains(m) ?? false),
    );
    for (final m in to.marks) {
      final isNew = newMarks.contains(m);
      final alpha = previous == null
          ? lineAlpha
          : (isNew ? _segment(raw, 0.6, 1) : 1.0);
      final x = xOf(m);
      canvas.drawLine(
        Offset(x, y - unit * 0.35),
        Offset(x, y + unit * 0.35),
        Paint()
          ..color = colors.line.withValues(alpha: alpha)
          ..strokeWidth = unit * 0.12,
      );
      _labels.paint(
        canvas,
        '$m',
        Offset(x, y + unit * 1.0),
        unit * 0.72,
        colors.text,
        alpha: alpha,
      );
    }

    // The start: a large dot.
    if (to.start != null) {
      canvas.drawCircle(
        Offset(xOf(to.start!), y),
        unit * 0.32,
        Paint()..color = colors.tens.withValues(alpha: lineAlpha),
      );
    }

    // The target: a flag.
    if (to.target != null) {
      final x = xOf(to.target!);
      final wave = pulse ? sin(raw * pi * 6) * unit * 0.08 : 0.0;
      final pole = Paint()
        ..color = colors.text.withValues(alpha: lineAlpha)
        ..strokeWidth = unit * 0.1;
      canvas.drawLine(Offset(x, y), Offset(x, y - unit * 1.9), pole);
      final flag = Path()
        ..moveTo(x, y - unit * 1.9)
        ..quadraticBezierTo(
          x + unit * 0.5,
          y - unit * 1.75 + wave,
          x + unit * 0.95,
          y - unit * 1.6,
        )
        ..lineTo(x, y - unit * 1.25)
        ..close();
      canvas.drawPath(
        flag,
        Paint()..color = colors.tens.withValues(alpha: lineAlpha),
      );
    }

    // The jumps: arcs over the line. A new jump grows from its start.
    final maxRise = y - lineArea.top - unit * 0.9;
    for (final j in to.jumps) {
      final isNew =
          !(previous?.jumps.any((p) => p.from == j.from && p.to == j.to) ??
              false);
      final grow = isNew ? _ease(_segment(raw, 0, 0.75)) : 1.0;
      final ax = xOf(j.from), bx = xOf(j.to);
      final rise = min(maxRise, (bx - ax) * 0.42 + unit * 0.9);
      final path = Path()
        ..moveTo(ax, y - unit * 0.2)
        ..quadraticBezierTo(
          (ax + bx) / 2,
          y - rise * 2 + unit * 0.2,
          bx,
          y - unit * 0.2,
        );
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = unit * (j.glow ? 0.2 : 0.15)
        ..color = colors.tens.withValues(alpha: j.dashed ? 0.75 : 1);
      if (j.glow) {
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = unit * (0.45 + 0.15 * pulseValue)
            ..color = colors.glow.withValues(alpha: 0.45),
        );
      }
      if (j.dashed) {
        _dashedPath(
          canvas,
          path,
          paint,
          unit * 0.35,
          unit * 0.25,
          fraction: grow,
        );
      } else {
        for (final metric in path.computeMetrics()) {
          canvas.drawPath(metric.extractPath(0, metric.length * grow), paint);
        }
      }
      if (grow >= 0.98) {
        // The arrow head at the end of the jump.
        final head = Path()
          ..moveTo(bx, y - unit * 0.15)
          ..lineTo(bx - unit * 0.42, y - unit * 0.55)
          ..lineTo(bx + unit * 0.12, y - unit * 0.7)
          ..close();
        canvas.drawPath(head, Paint()..color = paint.color);
      }
      // The label of the jump in a small pill above the arc.
      final labelAlpha = isNew ? _segment(raw, 0.45, 0.9) : 1.0;
      final top = Offset((ax + bx) / 2, y - rise - unit * 0.55);
      final scale = 1 + (j.glow ? 0.12 * pulseValue : 0);
      _pill(
        canvas,
        j.label,
        top,
        unit * 0.62 * scale,
        labelAlpha,
        j.glow ? colors.glow : colors.labelFill,
      );
      if (j.unknownEnd) {
        canvas.drawCircle(
          Offset(bx, y + unit * 1.0),
          unit * 0.6,
          Paint()..color = colors.glow.withValues(alpha: 0.35 * labelAlpha),
        );
        _labels.paint(
          canvas,
          '?',
          Offset(bx, y + unit * 1.0),
          unit * 0.8,
          colors.text,
          alpha: labelAlpha,
        );
      }
    }

    // The answer: the total of the jumps under the line.
    if (to.sum != null && to.start != null) {
      final ax = xOf(to.start!);
      final end = to.target ?? to.stops.last;
      final bx = xOf(end);
      final by = y + unit * 1.8;
      final alpha = previous?.sum == null ? e : 1.0;
      final brace = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = unit * 0.1
        ..color = colors.text.withValues(alpha: 0.7 * alpha);
      final path = Path()
        ..moveTo(ax, by)
        ..quadraticBezierTo(
          ax,
          by + unit * 0.4,
          ax + unit * 0.4,
          by + unit * 0.4,
        )
        ..lineTo(bx - unit * 0.4, by + unit * 0.4)
        ..quadraticBezierTo(bx, by + unit * 0.4, bx, by);
      canvas.drawPath(path, brace);
      _pill(
        canvas,
        '${to.sum}',
        Offset((ax + bx) / 2, by + unit * 1.15),
        unit * 0.8,
        alpha,
        colors.glow,
      );
    }
  }

  void _pill(
    Canvas canvas,
    String text,
    Offset center,
    double size,
    double alpha,
    Color fill,
  ) {
    if (alpha <= 0.01) return;
    final painter = _labels.get(text, size, colors.text);
    final rect = Rect.fromCenter(
      center: center,
      width: painter.width + size * 0.8,
      height: painter.height + size * 0.45,
    );
    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(rect.height / 2),
    );
    canvas.drawRRect(rrect, Paint()..color = fill.withValues(alpha: alpha));
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size * 0.08
        ..color = HintColors.edge(fill).withValues(alpha: 0.6 * alpha),
    );
    _labels.paint(canvas, text, center, size, colors.text, alpha: alpha);
  }

  /// The x position of each stop. The distance grows with the square root
  /// of the difference, with a minimum, so that the labels do not touch.
  static Map<int, double> _positions(List<int> stops, Rect area, double unit) {
    final sorted = stops.toSet().toList()..sort();
    final left = area.left + unit * 1.6, right = area.right - unit * 2.0;
    if (sorted.length == 1) return {sorted.first: (left + right) / 2};
    final weights = <double>[
      for (var i = 1; i < sorted.length; i++)
        max(1.3, sqrt((sorted[i] - sorted[i - 1]).toDouble())),
    ];
    final total = weights.fold(0.0, (s, w) => s + w);
    final result = <int, double>{sorted.first: left};
    var x = left;
    for (var i = 1; i < sorted.length; i++) {
      x += (right - left) * weights[i - 1] / total;
      result[sorted[i]] = x;
    }
    return result;
  }

  @override
  bool shouldRepaint(NumberLinePainter old) => old.to != to || old.from != from;
}

// ---------------------------------------------------------------------------
// The column form.

/// Draws the vertical (column) form: the digits in columns, a small digit
/// for a new ten, and a crossed digit for a broken ten.
class ColumnPainter extends CustomPainter {
  ColumnPainter({
    required this.from,
    required this.to,
    required this.t,
    required this.colors,
    required this.words,
    this.pulse = false,
  }) : super(repaint: t);

  final ColumnModel? from;
  final ColumnModel to;
  final Animation<double> t;
  final HintColors colors;
  final HintWords words;
  final bool pulse;
  late final _Labels _labels = _Labels(words.base);

  @override
  void paint(Canvas canvas, Size size) {
    final raw = t.value;
    final e = _ease(raw);
    final appear = from == null ? _segment(raw, 0, 0.5) : 1.0;
    final places = max(to.places, digitCount(to.a));
    final cell = min(size.height / 5.6, size.width / (places + 3));
    final width = cell * (places + 1);
    final left = (size.width - width) / 2;
    final top = (size.height - cell * 5.2) / 2;
    double xOf(int place) => left + cell * (places - place + 0.5);
    final rowCarry = top + cell * 0.5;
    final rowA = top + cell * 1.5;
    final rowB = top + cell * 2.6;
    final rowLine = top + cell * 3.3;
    final rowResult = top + cell * 4.1;

    if (to.focus != null) {
      final x = xOf(to.focus!);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTRB(x - cell * 0.45, top, x + cell * 0.45, top + cell * 4.7),
        Radius.circular(cell * 0.25),
      );
      canvas.drawRRect(
        rect,
        Paint()
          ..color = colors.glow.withValues(
            alpha: (0.25 + (pulse ? 0.15 * _pulse(raw) : 0)) * appear,
          ),
      );
    }
    final digitSize = cell * 0.82;
    for (var q = 0; q < places; q++) {
      final x = xOf(q);
      if (q < digitCount(to.a)) {
        final d = '${digitAt(to.a, q)}';
        _labels.paint(
          canvas,
          d,
          Offset(x, rowA),
          digitSize,
          colors.text,
          alpha: appear,
        );
        final newTop = to.newTop[q];
        if (newTop != null) {
          final f = from?.newTop[q] == null ? e : 1.0;
          // Cross the old digit, and write the new value above it.
          canvas.drawLine(
            Offset(x - cell * 0.28, rowA + cell * 0.3),
            Offset(
              x - cell * 0.28 + cell * 0.56 * f,
              rowA + cell * 0.3 - cell * 0.6 * f,
            ),
            Paint()
              ..color = colors.tens.withValues(alpha: f)
              ..strokeWidth = cell * 0.07
              ..strokeCap = StrokeCap.round,
          );
          _labels.paint(
            canvas,
            '$newTop',
            Offset(x, rowCarry),
            cell * 0.5,
            colors.tens,
            alpha: f,
          );
        }
      }
      if (q < digitCount(to.b)) {
        _labels.paint(
          canvas,
          '${digitAt(to.b, q)}',
          Offset(x, rowB),
          digitSize,
          colors.text,
          alpha: appear,
        );
      }
      final carry = to.carries[q];
      if (carry != null) {
        final f = from?.carries[q] == null ? e : 1.0;
        _labels.paint(
          canvas,
          '$carry',
          Offset(x, rowCarry),
          cell * 0.5,
          colors.tens,
          alpha: f,
        );
      }
      final result = to.result[q];
      if (result != null) {
        final f = from?.result[q] == null ? e : 1.0;
        _labels.paint(
          canvas,
          '$result',
          Offset(x, rowResult),
          digitSize,
          colors.tens,
          alpha: f,
        );
      }
    }
    // The sign and the line.
    _labels.paint(
      canvas,
      to.op.sign,
      Offset(left - cell * 0.1, rowB),
      digitSize,
      colors.text,
      alpha: appear,
    );
    canvas.drawLine(
      Offset(left - cell * 0.5, rowLine),
      Offset(left + width - cell * 0.4, rowLine),
      Paint()
        ..color = colors.text.withValues(alpha: appear)
        ..strokeWidth = cell * 0.07
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(ColumnPainter old) => old.to != to || old.from != from;
}
