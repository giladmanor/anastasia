import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../logic/tune.dart';

/// A picture of a tune, like the piano roll of a music program: one felt
/// block for each note. The left side of a block is the start of the
/// note, its width is the length, and its height on the picture is the
/// pitch. The picture is always left to right.
class MelodyRoll extends StatelessWidget {
  const MelodyRoll({
    super.key,
    required this.tune,
    this.lit,
    this.width = 320,
    this.height = 140,
    this.low,
    this.high,
    this.eighths,
    this.color = const Color(0xFFC9A7E4),
    this.hideLast = false,
  });

  final Tune tune;

  /// The note that sounds now, or null.
  final int? lit;
  final double width;
  final double height;

  /// The lowest and the highest key of the picture. If null, the range of
  /// the tune with a small margin.
  final int? low;
  final int? high;

  /// The length of the picture in eighths. If null, the length of the tune.
  final int? eighths;
  final Color color;

  /// True to show the last note as an empty place with a "?".
  final bool hideLast;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: height,
    child: CustomPaint(
      painter: _RollPainter(
        tune: tune,
        lit: lit,
        low: low,
        high: high,
        eighths: eighths,
        color: color,
        hideLast: hideLast,
      ),
    ),
  );
}

class _RollPainter extends CustomPainter {
  _RollPainter({
    required this.tune,
    required this.lit,
    required this.low,
    required this.high,
    required this.eighths,
    required this.color,
    required this.hideLast,
  });

  final Tune tune;
  final int? lit;
  final int? low;
  final int? high;
  final int? eighths;
  final Color color;
  final bool hideLast;

  static const Color _ink = Color(0xFF3B2232);

  @override
  void paint(Canvas canvas, Size size) {
    if (tune.isEmpty) return;
    final keys = tuneKeys(tune);
    final lo = low ?? keys.reduce(min) - 1;
    final hi = max(high ?? keys.reduce(max) + 1, lo + 1);
    final total = max(eighths ?? tuneEighths(tune), 1);
    final unit = size.width / total;
    final rowHeight = size.height / (hi - lo + 1);
    final border = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    var at = 0;
    for (var i = 0; i < tune.length; i++) {
      final note = tune[i];
      final rect = Rect.fromLTWH(
        at * unit + 2,
        (hi - note.key) * rowHeight + 2,
        note.eighths * unit - 4,
        max(rowHeight - 4, 6),
      );
      final r = RRect.fromRectAndRadius(rect, const Radius.circular(8));
      at += note.eighths;
      if (hideLast && i == tune.length - 1) {
        canvas.drawRRect(
          r,
          Paint()
            ..color = const Color(0x553B2232)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5,
        );
        final text = TextPainter(
          text: TextSpan(
            text: '?',
            style: TextStyle(
              color: _ink,
              fontSize: min(rect.height, rect.width) * 0.8,
              fontWeight: FontWeight.w800,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        text.paint(
          canvas,
          rect.center - Offset(text.width / 2, text.height / 2),
        );
        continue;
      }
      canvas.drawRRect(
        r,
        Paint()
          ..color = i == lit ? Color.lerp(color, Colors.white, 0.55)! : color,
      );
      canvas.drawRRect(r, border);
    }
  }

  @override
  bool shouldRepaint(_RollPainter old) =>
      old.tune != tune ||
      old.lit != lit ||
      old.hideLast != hideLast ||
      old.color != color;
}

/// A picture of the shape of a tune: dots joined by a line.
class ShapeLine extends StatelessWidget {
  const ShapeLine({
    super.key,
    required this.shape,
    this.width = 170,
    this.height = 110,
  });

  final TuneShape shape;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: height,
    child: CustomPaint(painter: _ShapePainter(shape)),
  );
}

class _ShapePainter extends CustomPainter {
  const _ShapePainter(this.shape);

  final TuneShape shape;

  @override
  void paint(Canvas canvas, Size size) {
    final ys = switch (shape) {
      TuneShape.up => [0.0, 0.33, 0.66, 1.0],
      TuneShape.down => [1.0, 0.66, 0.33, 0.0],
      TuneShape.hill => [0.0, 0.6, 1.0, 0.6, 0.0],
      TuneShape.valley => [1.0, 0.4, 0.0, 0.4, 1.0],
    };
    const pad = 14.0;
    final points = [
      for (var i = 0; i < ys.length; i++)
        Offset(
          pad + (size.width - 2 * pad) * i / (ys.length - 1),
          size.height - pad - (size.height - 2 * pad) * ys[i],
        ),
    ];
    final line = Paint()
      ..color = const Color(0xFF3B2232)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(Path()..addPolygon(points, false), line);
    for (final p in points) {
      canvas.drawCircle(p, 10, Paint()..color = const Color(0xFFC9A7E4));
      canvas.drawCircle(p, 10, line..strokeWidth = 3);
    }
  }

  @override
  bool shouldRepaint(_ShapePainter old) => old.shape != shape;
}

/// A ladder of [count] steps with a dot on the step [step], for a note of
/// a scale.
class StepDot extends StatelessWidget {
  const StepDot({
    super.key,
    required this.step,
    required this.count,
    this.height = 150,
  });

  final int step;
  final int count;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 70,
    height: height,
    child: Column(
      children: [
        for (var i = count - 1; i >= 0; i--)
          Expanded(
            child: Center(
              child: Container(
                width: i == step ? 40 : 46,
                height: i == step ? 40 : 4,
                decoration: BoxDecoration(
                  color: i == step
                      ? const Color(0xFFC9A7E4)
                      : const Color(0x553B2232),
                  shape: i == step ? BoxShape.circle : BoxShape.rectangle,
                  border: i == step
                      ? Border.all(color: const Color(0xFF3B2232), width: 3)
                      : null,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
