import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// The short effects of cross math (brief, section 5.8). Each effect is
/// shorter than about 1.5 seconds and runs one time. The theme of M6 can
/// change the colors and the shapes.

/// Runs [builder] with a value from 0 to 1 one time. A new [tick] starts the
/// animation again. A tick of 0 shows the end state (no effect).
class TickAnimation extends StatelessWidget {
  const TickAnimation({
    super.key,
    required this.tick,
    required this.duration,
    required this.builder,
    this.curve = Curves.linear,
  });

  final int tick;
  final Duration duration;
  final Curve curve;
  final Widget Function(BuildContext context, double t) builder;

  @override
  Widget build(BuildContext context) {
    if (tick == 0 || MediaQuery.maybeDisableAnimationsOf(context) == true) {
      return builder(context, 1);
    }
    return TweenAnimationBuilder<double>(
      key: ValueKey(tick),
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: curve,
      builder: (context, t, _) => builder(context, t),
    );
  }
}

/// Small sparkles that fly out from the center of a cell.
class SparklesPainter extends CustomPainter {
  SparklesPainter(this.t, this.color);

  /// The animation value, from 0 to 1.
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final center = size.center(Offset.zero);
    final paint = Paint()..color = color.withValues(alpha: 1 - t);
    final reach = size.shortestSide * (0.3 + 0.45 * t);
    for (var i = 0; i < 8; i++) {
      final angle = i * pi / 4 + pi / 8;
      final p = center + Offset(cos(angle), sin(angle)) * reach;
      _star(canvas, p, size.shortestSide * 0.06 * (1 - t * 0.5), paint);
    }
  }

  @override
  bool shouldRepaint(SparklesPainter old) => old.t != t || old.color != color;
}

/// A burst of stars over the full screen: the grid celebration.
class CelebrationPainter extends CustomPainter {
  CelebrationPainter(this.t, this.colors);

  final double t;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final center = size.center(Offset.zero);
    final random = Random(7);
    final alpha = t < 0.7 ? 1.0 : (1 - t) / 0.3;
    for (var i = 0; i < 36; i++) {
      final angle = random.nextDouble() * 2 * pi;
      final speed = 0.35 + random.nextDouble() * 0.65;
      final distance =
          size.shortestSide * 0.6 * speed * Curves.easeOut.transform(t);
      // The stars fall a little, as in a firework.
      final p =
          center +
          Offset(cos(angle), sin(angle)) * distance +
          Offset(0, size.height * 0.15 * t * t);
      final paint = Paint()
        ..color = colors[i % colors.length].withValues(alpha: alpha);
      _star(canvas, p, 10 + 10 * random.nextDouble(), paint);
    }
  }

  @override
  bool shouldRepaint(CelebrationPainter old) => old.t != t;
}

void _star(Canvas canvas, Offset center, double radius, Paint paint) {
  final path = Path();
  for (var i = 0; i < 10; i++) {
    final r = i.isEven ? radius : radius * 0.45;
    final a = -pi / 2 + i * pi / 5;
    final p = center + Offset(cos(a), sin(a)) * r;
    if (i == 0) {
      path.moveTo(p.dx, p.dy);
    } else {
      path.lineTo(p.dx, p.dy);
    }
  }
  path.close();
  canvas.drawPath(path, paint);
}

/// The streak effect: stars fly across the screen. A longer streak gives
/// more stars.
class FlyingStars extends StatelessWidget {
  const FlyingStars({super.key, required this.tick, required this.count});

  final int tick;
  final int count;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.tertiary;
    return IgnorePointer(
      child: TickAnimation(
        tick: tick,
        duration: const Duration(milliseconds: 1200),
        curve: Curves.easeInOut,
        builder: (context, t) {
          if (t >= 1) return const SizedBox.shrink();
          return LayoutBuilder(
            builder: (context, box) => Stack(
              children: [
                for (var i = 0; i < count; i++)
                  Positioned(
                    left: -60 + (box.maxWidth + 120) * t - i * 70,
                    top:
                        box.maxHeight * (0.25 + 0.1 * i) -
                        sin(t * pi) * box.maxHeight * 0.15,
                    child: Icon(
                      Icons.star_rounded,
                      size: 56 + 16.0 * (count - i),
                      color: color,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// The grid celebration over the full screen.
class Celebration extends StatelessWidget {
  const Celebration({super.key, required this.tick});

  final int tick;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = [
      scheme.primary,
      scheme.tertiary,
      Colors.amber,
      scheme.secondary,
    ];
    return IgnorePointer(
      child: TickAnimation(
        tick: tick,
        duration: const Duration(milliseconds: 1500),
        builder: (context, t) => CustomPaint(
          painter: CelebrationPainter(t, colors),
          size: Size.infinite,
        ),
      ),
    );
  }
}
