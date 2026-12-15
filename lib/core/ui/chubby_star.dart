import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

/// A chubby felt star with a small face: the reward star of the app.
///
/// The star has fat, round points, a gold felt body from the theme palette
/// (`accent`), a running stitch inside the edge, a shine, and a smile. The
/// painter draws only when the size or the colors change, so a moving star
/// (in a `Transform`) does not paint again in each frame.
class ChubbyStar extends StatelessWidget {
  const ChubbyStar({
    super.key,
    this.size = 48,
    this.face = true,
    this.sleepy = false,
  });

  /// The width and the height of the star.
  final double size;

  /// If false, the star has no eyes and no smile (for very small stars).
  final bool face;

  /// If true, the star yawns: closed eyes and an open round mouth (the break
  /// suggestion, brief 5.8).
  final bool sleepy;

  @override
  Widget build(BuildContext context) {
    final pack = ThemePackTheme.of(context);
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.square(size),
        painter: ChubbyStarPainter(
          palette: pack.palette,
          face: face && size >= 20,
          sleepy: sleepy,
        ),
      ),
    );
  }
}

/// Paints a [ChubbyStar].
class ChubbyStarPainter extends CustomPainter {
  ChubbyStarPainter({
    required this.palette,
    this.face = true,
    this.sleepy = false,
  });

  final ThemePalette palette;
  final bool face;
  final bool sleepy;

  /// The inner radius as a part of the outer radius. A large value gives a
  /// fat star.
  static const double innerRatio = 0.6;

  /// Returns the path of a star with round points, in a square of [size].
  static Path starPath(Size size, {double scale = 1}) {
    final center = size.center(Offset.zero);
    // The star is a little lower than the center, so it looks balanced.
    final outer = size.shortestSide * 0.5 * scale;
    final c = center + Offset(0, outer * 0.06);
    final points = <Offset>[
      for (var i = 0; i < 10; i++)
        c +
            Offset.fromDirection(
              -pi / 2 + i * pi / 5,
              i.isEven ? outer * 0.94 : outer * 0.94 * innerRatio,
            ),
    ];
    // Each corner becomes a curve. The points get a large curve (round tips)
    // and the inner corners a small curve (soft, full shoulders).
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final v = points[i];
      final prev = points[(i + 9) % 10];
      final next = points[(i + 1) % 10];
      final t = i.isEven ? 0.42 : 0.3;
      final a = Offset.lerp(v, prev, t)!;
      final b = Offset.lerp(v, next, t)!;
      if (i == 0) {
        path.moveTo(a.dx, a.dy);
      } else {
        path.lineTo(a.dx, a.dy);
      }
      path.quadraticBezierTo(v.dx, v.dy, b.dx, b.dy);
    }
    return path..close();
  }

  static Color _shade(Color color, double lightness) {
    final hsl = HSLColor.fromColor(color);
    return hsl
        .withLightness((hsl.lightness + lightness).clamp(0.0, 1.0))
        .toColor();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final body = starPath(size);
    final gold = palette.accent;
    final dark = _shade(gold, -0.22);

    // A soft shadow under the felt piece.
    canvas.drawPath(
      body.shift(Offset(0, s * 0.035)),
      Paint()..color = palette.shadow.withValues(alpha: 0.28),
    );

    // The felt body: light in the upper left, darker at the edge.
    canvas.drawPath(
      body,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.35),
          radius: 0.85,
          colors: [_shade(gold, 0.14), gold, _shade(gold, -0.08)],
          stops: const [0, 0.55, 1],
        ).createShader(Offset.zero & size),
    );
    // The cut edge of the felt.
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.03
        ..color = dark.withValues(alpha: 0.7),
    );

    // A running stitch inside the edge.
    if (s >= 24) {
      final stitch = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = max(1.0, s * 0.028)
        ..color = dark;
      final dash = s * 0.06;
      final gap = s * 0.045;
      for (final metric in starPath(size, scale: 0.8).computeMetrics()) {
        for (var d = 0.0; d < metric.length; d += dash + gap) {
          canvas.drawPath(metric.extractPath(d, d + dash), stitch);
        }
      }
    }

    // The shine.
    canvas.save();
    canvas.translate(s * 0.34, s * 0.3);
    canvas.rotate(-0.6);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: s * 0.17, height: s * 0.08),
      Paint()..color = Colors.white.withValues(alpha: 0.6),
    );
    canvas.restore();

    if (!face) return;
    final c = size.center(Offset.zero) + Offset(0, s * 0.06);
    final ink = Paint()..color = palette.text;
    // The cheeks.
    final cheek = Paint()
      ..color = palette.primaryContainer.withValues(alpha: 0.85);
    for (final side in [-1.0, 1.0]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: c + Offset(side * s * 0.19, s * 0.09),
          width: s * 0.11,
          height: s * 0.07,
        ),
        cheek,
      );
    }
    if (sleepy) {
      _paintYawn(canvas, c, s);
      return;
    }
    // The eyes, each with a small light.
    for (final side in [-1.0, 1.0]) {
      final eye = c + Offset(side * s * 0.1, -s * 0.02);
      canvas.drawOval(
        Rect.fromCenter(center: eye, width: s * 0.07, height: s * 0.1),
        ink,
      );
      canvas.drawCircle(
        eye + Offset(s * 0.012, -s * 0.022),
        s * 0.014,
        Paint()..color = Colors.white,
      );
    }
    // The smile.
    canvas.drawArc(
      Rect.fromCenter(
        center: c + Offset(0, s * 0.05),
        width: s * 0.12,
        height: s * 0.09,
      ),
      0.15 * pi,
      0.7 * pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = max(1.2, s * 0.028)
        ..color = palette.text,
    );
  }

  /// Paints closed eyes and an open round mouth.
  void _paintYawn(Canvas canvas, Offset c, double s) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = max(1.2, s * 0.026)
      ..color = palette.text;
    // The closed eyes: two small arcs that curve down.
    for (final side in [-1.0, 1.0]) {
      canvas.drawArc(
        Rect.fromCenter(
          center: c + Offset(side * s * 0.1, -s * 0.03),
          width: s * 0.09,
          height: s * 0.06,
        ),
        0.1 * pi,
        0.8 * pi,
        false,
        line,
      );
    }
    // The open mouth of the yawn.
    canvas.drawOval(
      Rect.fromCenter(
        center: c + Offset(0, s * 0.08),
        width: s * 0.09,
        height: s * 0.12,
      ),
      Paint()..color = palette.text,
    );
  }

  @override
  bool shouldRepaint(ChubbyStarPainter old) =>
      old.palette != palette || old.face != face || old.sleepy != sleepy;
}
