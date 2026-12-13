import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// Paints soft music motifs behind the music lab: wavy staff lines and some
/// notes. The painting is static, so it is light for the tablet.
class MusicMotifPainter extends CustomPainter {
  const MusicMotifPainter({required this.color});

  /// The color of the lines and the notes. Use a soft color with low alpha.
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = color;
    // Two wavy staffs: one near the top, one near the bottom.
    for (final (top, phase) in [
      (size.height * 0.06, 0.0),
      (size.height * 0.86, 1.6),
    ]) {
      const gap = 11.0;
      for (var i = 0; i < 5; i++) {
        final path = Path();
        for (var x = 0.0; x <= size.width; x += 16) {
          final y = top + i * gap + sin(x / 140 + phase) * 10;
          x == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
        }
        canvas.drawPath(path, line);
      }
      // Some notes on the staff.
      for (var n = 0; n < 9; n++) {
        final x = size.width * (0.06 + n * 0.11);
        final step = (n * 5 + 3) % 9;
        final y = top + step * gap / 2 + sin(x / 140 + phase) * 10;
        _note(canvas, Offset(x, y), 7, fill, line, eighth: n.isOdd);
      }
    }
  }

  static void _note(
    Canvas canvas,
    Offset head,
    double r,
    Paint fill,
    Paint line, {
    bool eighth = false,
  }) {
    canvas.save();
    canvas.translate(head.dx, head.dy);
    canvas.rotate(-0.35);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: r * 2.6, height: r * 1.9),
      fill,
    );
    canvas.restore();
    final stemX = head.dx + r * 1.15;
    canvas.drawLine(
      Offset(stemX, head.dy - r * 0.3),
      Offset(stemX, head.dy - r * 5),
      line,
    );
    if (eighth) {
      final flag = Path()
        ..moveTo(stemX, head.dy - r * 5)
        ..quadraticBezierTo(
          stemX + r * 2.2,
          head.dy - r * 3.6,
          stemX + r * 1.4,
          head.dy - r * 2.2,
        );
      canvas.drawPath(flag, line);
    }
  }

  @override
  bool shouldRepaint(MusicMotifPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Paints the simple picture of one module of the music lab. Unknown IDs
/// get one note.
class ModuleIconPainter extends CustomPainter {
  const ModuleIconPainter({required this.moduleId, required this.color});

  final String moduleId;

  /// The color of the lines and the shapes.
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.save();
    canvas.translate(
      (size.width - s) / 2 + s * 0.1,
      (size.height - s) / 2 + s * 0.1,
    );
    final u = s * 0.8; // The drawing box is u x u.
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(2, u * 0.06)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = color;
    void note(double x, double y, {double r = 0.09, bool eighth = false}) =>
        MusicMotifPainter._note(
          canvas,
          Offset(x * u, y * u),
          r * u,
          fill,
          line,
          eighth: eighth,
        );
    switch (moduleId) {
      case 'pitch':
        // Steps that go up, with a note on the top step.
        final steps = Path()..moveTo(0, u);
        for (var i = 0; i < 4; i++) {
          steps
            ..lineTo(u * i / 4, u * (1 - (i + 1) / 4.5))
            ..lineTo(u * (i + 1) / 4, u * (1 - (i + 1) / 4.5));
        }
        canvas.drawPath(steps, line);
        note(0.8, 0.12, r: 0.08);
      case 'rhythm':
        // A drum with two sticks.
        final drum = Rect.fromLTWH(u * 0.1, u * 0.45, u * 0.8, u * 0.45);
        canvas.drawOval(
          Rect.fromLTWH(drum.left, drum.top - u * 0.1, drum.width, u * 0.2),
          line,
        );
        canvas.drawLine(drum.topLeft, drum.bottomLeft, line);
        canvas.drawLine(drum.topRight, drum.bottomRight, line);
        canvas.drawArc(
          Rect.fromLTWH(drum.left, drum.bottom - u * 0.1, drum.width, u * 0.2),
          0,
          pi,
          false,
          line,
        );
        canvas.drawLine(
          Offset(u * 0.2, u * 0.05),
          Offset(u * 0.45, u * 0.35),
          line,
        );
        canvas.drawLine(
          Offset(u * 0.8, u * 0.05),
          Offset(u * 0.55, u * 0.35),
          line,
        );
      case 'timbre':
        // Three different waves: smooth, square, and zigzag.
        final smooth = Path()..moveTo(0, u * 0.2);
        for (var x = 0.0; x <= 1.0; x += 0.05) {
          smooth.lineTo(x * u, u * (0.2 + 0.1 * sin(x * pi * 4)));
        }
        canvas.drawPath(smooth, line);
        final square = Path()..moveTo(0, u * 0.6);
        for (var i = 0; i < 4; i++) {
          final x0 = i * 0.25 * u;
          final y = i.isEven ? u * 0.42 : u * 0.6;
          square
            ..lineTo(x0, y)
            ..lineTo(x0 + 0.25 * u, y);
        }
        canvas.drawPath(square, line);
        final zigzag = Path()..moveTo(0, u * 0.95);
        for (var i = 1; i <= 8; i++) {
          zigzag.lineTo(i * u / 8, i.isOdd ? u * 0.78 : u * 0.95);
        }
        canvas.drawPath(zigzag, line);
      case 'dynamics':
        // A small note, then a big note: soft and loud.
        canvas.drawPath(
          Path()
            ..moveTo(u * 0.95, u * 0.2)
            ..lineTo(u * 0.05, u * 0.5)
            ..lineTo(u * 0.95, u * 0.8),
          line,
        );
        note(0.2, 0.92, r: 0.05);
        note(0.7, 0.98, r: 0.12);
      case 'melody':
        // A curved line with notes on it.
        final curve = Path()
          ..moveTo(0, u * 0.8)
          ..cubicTo(u * 0.3, u * 0.1, u * 0.6, u * 1.0, u, u * 0.3);
        canvas.drawPath(curve, line..strokeWidth = line.strokeWidth * 0.6);
        note(0.12, 0.62);
        note(0.45, 0.55, eighth: true);
        note(0.85, 0.42);
      case 'harmony':
        // A chord: three notes on one stem.
        for (final y in [0.85, 0.65, 0.45]) {
          canvas.save();
          canvas.translate(u * 0.42, u * y);
          canvas.rotate(-0.35);
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset.zero,
              width: u * 0.26,
              height: u * 0.18,
            ),
            fill,
          );
          canvas.restore();
        }
        canvas.drawLine(
          Offset(u * 0.54, u * 0.85),
          Offset(u * 0.54, u * 0.05),
          line,
        );
      case 'form':
        // Three blocks: A B A.
        final w = u * 0.28;
        for (var i = 0; i < 3; i++) {
          final rect = RRect.fromRectAndRadius(
            Rect.fromLTWH(
              i * (w + u * 0.08),
              i == 1 ? u * 0.3 : u * 0.45,
              w,
              i == 1 ? u * 0.55 : u * 0.4,
            ),
            Radius.circular(u * 0.06),
          );
          canvas.drawRRect(rect, i == 1 ? line : fill);
        }
      case 'capstone':
        // A big note with a crown.
        note(0.4, 0.8, r: 0.15, eighth: true);
        canvas.drawPath(
          Path()
            ..moveTo(u * 0.25, u * 0.25)
            ..lineTo(u * 0.3, 0)
            ..lineTo(u * 0.45, u * 0.15)
            ..lineTo(u * 0.6, 0)
            ..lineTo(u * 0.75, u * 0.15)
            ..lineTo(u * 0.9, 0)
            ..lineTo(u * 0.85, u * 0.25)
            ..close(),
          fill,
        );
      default:
        note(0.45, 0.75, r: 0.15);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ModuleIconPainter oldDelegate) =>
      oldDelegate.moduleId != moduleId || oldDelegate.color != color;
}
