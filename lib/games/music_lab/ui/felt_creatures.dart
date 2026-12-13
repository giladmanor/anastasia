import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// The simple felt creatures of the music lab. They are original shapes,
/// not characters of a brand.
enum Creature { bear, bird, turtle, rabbit, dragon, cat, frog, chick }

/// Shows one [Creature] in a square of [size].
class CreatureView extends StatelessWidget {
  const CreatureView(this.creature, {super.key, required this.size});

  final Creature creature;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CustomPaint(painter: CreaturePainter(creature)),
  );
}

/// Paints one [Creature] with flat felt colors, a soft edge, and a face.
class CreaturePainter extends CustomPainter {
  const CreaturePainter(this.creature);

  final Creature creature;

  static const Color _ink = Color(0xFF3B2232);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.save();
    canvas.translate((size.width - s) / 2, (size.height - s) / 2);
    canvas.scale(s / 100);
    switch (creature) {
      case Creature.bear:
        _ears(canvas, const Color(0xFF8D6E63), 28, 22, 13);
        _body(canvas, const Color(0xFF8D6E63));
        _blob(canvas, const Offset(50, 62), 15, 11, const Color(0xFFD7B899));
        _face(canvas, eyeY: 46, nose: true);
      case Creature.bird:
        _blob(canvas, const Offset(50, 55), 36, 34, const Color(0xFF90CAF9));
        _blob(canvas, const Offset(28, 60), 14, 20, const Color(0xFF64B5F6));
        _beak(canvas, const Offset(78, 52));
        _face(canvas, eyeY: 45, mouth: false, eyeX: 12);
      case Creature.turtle:
        for (final x in [24.0, 76.0]) {
          _blob(canvas, Offset(x, 80), 9, 8, const Color(0xFF9CCC65));
        }
        _blob(canvas, const Offset(86, 58), 13, 12, const Color(0xFF9CCC65));
        _blob(canvas, const Offset(48, 60), 36, 27, const Color(0xFF6D9F45));
        _shellPattern(canvas);
        _eye(canvas, const Offset(90, 55));
      case Creature.rabbit:
        _blob(canvas, const Offset(38, 22), 8, 22, const Color(0xFFF5F0F0));
        _blob(canvas, const Offset(62, 22), 8, 22, const Color(0xFFF5F0F0));
        _blob(canvas, const Offset(38, 22), 4, 15, const Color(0xFFF8BBD0));
        _blob(canvas, const Offset(62, 22), 4, 15, const Color(0xFFF8BBD0));
        _body(canvas, const Color(0xFFF5F0F0));
        _face(canvas, eyeY: 52, nose: true);
      case Creature.dragon:
        final spikes = Path()
          ..moveTo(26, 34)
          ..lineTo(34, 14)
          ..lineTo(44, 30)
          ..lineTo(52, 10)
          ..lineTo(60, 30)
          ..lineTo(70, 14)
          ..lineTo(76, 34)
          ..close();
        canvas.drawPath(spikes, Paint()..color = const Color(0xFFFFB74D));
        _body(canvas, const Color(0xFF81C784));
        _blob(canvas, const Offset(50, 70), 20, 14, const Color(0xFFC5E1A5));
        _face(canvas, eyeY: 48);
      case Creature.cat:
        for (final dx in [-1.0, 1.0]) {
          final ear = Path()
            ..moveTo(50 + dx * 14, 30)
            ..lineTo(50 + dx * 32, 10)
            ..lineTo(50 + dx * 34, 38)
            ..close();
          canvas.drawPath(ear, Paint()..color = const Color(0xFFFFA726));
        }
        _body(canvas, const Color(0xFFFFA726));
        _face(canvas, eyeY: 50, nose: true, whiskers: true);
      case Creature.frog:
        _blob(canvas, const Offset(32, 30), 13, 13, const Color(0xFF66BB6A));
        _blob(canvas, const Offset(68, 30), 13, 13, const Color(0xFF66BB6A));
        _blob(canvas, const Offset(50, 60), 40, 30, const Color(0xFF66BB6A));
        _eye(canvas, const Offset(32, 30), r: 6);
        _eye(canvas, const Offset(68, 30), r: 6);
        canvas.drawArc(
          const Rect.fromLTWH(30, 50, 40, 20),
          0.2,
          pi - 0.4,
          false,
          _line(),
        );
      case Creature.chick:
        _blob(canvas, const Offset(50, 56), 34, 34, const Color(0xFFFFEE58));
        _beak(canvas, const Offset(50, 58), down: true);
        _face(canvas, eyeY: 46, mouth: false);
    }
    canvas.restore();
  }

  static Paint _line() => Paint()
    ..color = _ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round;

  static void _blob(Canvas c, Offset center, double rx, double ry, Color col) {
    final rect = Rect.fromCenter(center: center, width: rx * 2, height: ry * 2);
    c.drawOval(
      rect.shift(const Offset(0, 2)),
      Paint()..color = const Color(0x22000000),
    );
    c.drawOval(rect, Paint()..color = col);
  }

  static void _body(Canvas c, Color color) =>
      _blob(c, const Offset(50, 56), 34, 32, color);

  static void _ears(Canvas c, Color color, double dx, double y, double r) {
    _blob(c, Offset(50 - dx, y + 8), r, r, color);
    _blob(c, Offset(50 + dx, y + 8), r, r, color);
  }

  static void _eye(Canvas c, Offset at, {double r = 4}) {
    c.drawCircle(at, r, Paint()..color = _ink);
    c.drawCircle(
      at + Offset(-r * 0.35, -r * 0.35),
      r * 0.35,
      Paint()..color = Colors.white,
    );
  }

  static void _face(
    Canvas c, {
    required double eyeY,
    double eyeX = 12,
    bool nose = false,
    bool mouth = true,
    bool whiskers = false,
  }) {
    _eye(c, Offset(50 - eyeX, eyeY));
    _eye(c, Offset(50 + eyeX, eyeY));
    if (nose) c.drawCircle(Offset(50, eyeY + 10), 3.5, Paint()..color = _ink);
    if (mouth) {
      c.drawArc(
        Rect.fromCenter(center: Offset(50, eyeY + 14), width: 14, height: 8),
        0.2,
        pi - 0.4,
        false,
        _line(),
      );
    }
    if (whiskers) {
      final line = _line()..strokeWidth = 1.6;
      for (final dx in [-1.0, 1.0]) {
        c.drawLine(
          Offset(50 + dx * 10, eyeY + 12),
          Offset(50 + dx * 28, eyeY + 8),
          line,
        );
        c.drawLine(
          Offset(50 + dx * 10, eyeY + 15),
          Offset(50 + dx * 28, eyeY + 17),
          line,
        );
      }
    }
    c.drawCircle(
      Offset(50 - eyeX - 6, eyeY + 9),
      4,
      Paint()..color = const Color(0x55F06292),
    );
    c.drawCircle(
      Offset(50 + eyeX + 6, eyeY + 9),
      4,
      Paint()..color = const Color(0x55F06292),
    );
  }

  static void _beak(Canvas c, Offset at, {bool down = false}) {
    final p = down
        ? (Path()
            ..moveTo(at.dx - 7, at.dy)
            ..lineTo(at.dx + 7, at.dy)
            ..lineTo(at.dx, at.dy + 9)
            ..close())
        : (Path()
            ..moveTo(at.dx - 4, at.dy - 6)
            ..lineTo(at.dx + 12, at.dy)
            ..lineTo(at.dx - 4, at.dy + 6)
            ..close());
    c.drawPath(p, Paint()..color = const Color(0xFFFF9800));
  }

  static void _shellPattern(Canvas c) {
    final line = _line()
      ..color = const Color(0xFF4E7A2E)
      ..strokeWidth = 2.5;
    c.drawLine(const Offset(30, 50), const Offset(66, 50), line);
    c.drawLine(const Offset(36, 40), const Offset(42, 72), line);
    c.drawLine(const Offset(60, 40), const Offset(54, 72), line);
  }

  @override
  bool shouldRepaint(CreaturePainter oldDelegate) =>
      oldDelegate.creature != creature;
}
