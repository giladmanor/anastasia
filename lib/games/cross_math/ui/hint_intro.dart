import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/theme.dart';
import '../../../core/tts/tts_scope.dart';
import '../../../core/ui/child_text.dart';
import '../../../l10n/app_localizations.dart';
import 'hint_painters.dart';

/// The one-time intro before the first hint (docs/pedagogy/hints.md,
/// section 3.6, "pre-training"). It teaches three words: "יחידה", "עשרת",
/// and "קפיצה". The child can skip it.
class HintIntro extends StatefulWidget {
  const HintIntro({super.key, required this.onDone});

  /// The child skipped the intro or pressed the start button.
  final VoidCallback onDone;

  @override
  State<HintIntro> createState() => _HintIntroState();
}

class _HintIntroState extends State<HintIntro>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  /// The tile that the voice explains now: 0 unit, 1 ten, 2 jump. -1: none.
  int _active = -1;
  bool _finished = false;
  bool _started = false;
  final Set<Timer> _timers = {};

  static final List<GenderedString> _lines = [
    (l, g) => l.hintIntroStart(g),
    (l, g) => l.hintIntroUnit(g),
    (l, g) => l.hintIntroTen(g),
    (l, g) => l.hintIntroJump(g),
    (l, g) => l.hintIntroReady(g),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      scheduleMicrotask(_play);
    }
  }

  @override
  void dispose() {
    for (final timer in _timers) {
      timer.cancel();
    }
    _motion.dispose();
    super.dispose();
  }

  Future<void> _wait(Duration duration) {
    final done = Completer<void>();
    late final Timer timer;
    timer = Timer(duration, () {
      _timers.remove(timer);
      done.complete();
    });
    _timers.add(timer);
    return done.future;
  }

  Future<void> _say(String text) async {
    final tts = TtsScope.of(context);
    final reading = Duration(milliseconds: 600 + 420 * text.split(' ').length);
    if (!tts.state.value.canSpeak) return _wait(reading);
    final done = Completer<void>();
    late final Timer timer;
    timer = Timer(reading + const Duration(seconds: 2), () {
      _timers.remove(timer);
      if (!done.isCompleted) done.complete();
    });
    _timers.add(timer);
    tts.speak(text).whenComplete(() {
      timer.cancel();
      _timers.remove(timer);
      if (!done.isCompleted) done.complete();
    });
    return done.future;
  }

  Future<void> _play() async {
    for (var i = 0; i < _lines.length; i++) {
      if (!mounted) return;
      final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      setState(() => _active = i >= 1 && i <= 3 ? i - 1 : -1);
      if (still) {
        _motion.value = 1;
      } else {
        _motion.forward(from: 0);
      }
      await _say(ChildText.resolve(context, _lines[i]));
      if (!mounted) return;
      await _wait(const Duration(milliseconds: 250));
    }
    if (mounted) setState(() => _finished = true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pack = ThemePackTheme.of(context);
    final colors = HintColors.of(pack.palette);
    final theme = Theme.of(context);
    final words = [l10n.hintWordUnit, l10n.hintWordTen, l10n.hintWordJump];
    return ColoredBox(
      color: pack.palette.shadow.withValues(alpha: 0.35),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000, maxHeight: 620),
          child: Stitched(
            key: const Key('hintIntro'),
            color: pack.palette.surface,
            elevation: 8,
            borderRadius: BorderRadius.circular(36),
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lightbulb_rounded, size: 56, color: colors.glow),
                const SizedBox(height: 8),
                Flexible(
                  child: Row(
                    // The RTL row puts the first word (יחידה) on the right,
                    // where the child starts to read.
                    children: [
                      for (var i = 0; i < 3; i++)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: _Tile(
                              key: Key('hintIntroTile_$i'),
                              kind: i,
                              word: words[i],
                              active: _active == i || _finished,
                              motion: _active == i
                                  ? _motion
                                  : const AlwaysStoppedAnimation(1),
                              colors: colors,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 72,
                  child: _finished
                      ? FilledButton.icon(
                          key: const Key('hintIntroGo'),
                          onPressed: widget.onDone,
                          icon: const Icon(Icons.check_rounded, size: 36),
                          label: ChildText(
                            (l, g) => l.hintIntroGo(g),
                            style: theme.textTheme.headlineSmall?.copyWith(
                              color: pack.palette.onPrimary,
                            ),
                          ),
                        )
                      : TextButton(
                          key: const Key('hintIntroSkip'),
                          onPressed: widget.onDone,
                          child: ChildText(
                            (l, g) => l.hintIntroSkip(g),
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.kind,
    required this.word,
    required this.active,
    required this.motion,
    required this.colors,
  });

  final int kind;
  final String word;
  final bool active;
  final Animation<double> motion;
  final HintColors colors;

  @override
  Widget build(BuildContext context) {
    final pack = ThemePackTheme.of(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      decoration: BoxDecoration(
        color: active
            ? pack.palette.primaryContainer.withValues(alpha: 0.45)
            : pack.palette.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: active ? colors.glow : pack.palette.feltEdge,
          width: active ? 5 : 2,
        ),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Expanded(
            child: CustomPaint(
              size: Size.infinite,
              painter: _IntroPainter(
                kind,
                motion,
                colors,
                DefaultTextStyle.of(context).style,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            word,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: pack.palette.text,
            ),
          ),
        ],
      ),
    );
  }
}

/// Draws one intro picture: a cube, ten cubes that join into a stick, or a
/// jump on a number line.
class _IntroPainter extends CustomPainter {
  _IntroPainter(this.kind, this.t, this.colors, this.textStyle)
    : super(repaint: t);

  final int kind;
  final Animation<double> t;
  final HintColors colors;
  final TextStyle textStyle;

  void _text(Canvas canvas, String text, Offset center, double size) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: textStyle.copyWith(
          fontSize: size,
          fontWeight: FontWeight.w800,
          color: colors.text,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      center - Offset(painter.width / 2, painter.height / 2),
    );
    painter.dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final v = Curves.easeInOut.transform(t.value);
    final s = min(size.height / 12, size.width / 6);
    final c = size.center(Offset.zero);
    Paint fill(Color color) => Paint()..color = color;
    Paint edge(Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.5, s * 0.1)
      ..color = HintColors.edge(color);
    switch (kind) {
      case 0:
        final cube = RRect.fromRectAndRadius(
          Rect.fromCenter(center: c, width: s * 2.4, height: s * 2.4),
          Radius.circular(s * 0.5),
        );
        canvas.drawRRect(cube, fill(colors.units));
        canvas.drawRRect(cube, edge(colors.units));
      case 1:
        // Ten cubes come together into one stick.
        final stick = Rect.fromCenter(
          center: c,
          width: s * 1.1,
          height: s * 10.5,
        );
        for (var k = 0; k < 10; k++) {
          final target = Rect.fromLTWH(
            stick.left,
            stick.top + k * stick.height / 10,
            stick.width,
            stick.height / 10 * 0.92,
          );
          final start = Rect.fromLTWH(
            c.dx + (k.isEven ? -1.6 : 0.5) * s,
            stick.top + (k ~/ 2) * s * 2.1,
            s * 1.1,
            s * 1.1,
          );
          final r = Rect.lerp(start, target, min(1, v * 1.4))!;
          final color = Color.lerp(colors.units, colors.tens, v)!;
          final rrect = RRect.fromRectAndRadius(r, Radius.circular(s * 0.2));
          canvas.drawRRect(rrect, fill(color));
          canvas.drawRRect(rrect, edge(color));
        }
      default:
        // A number line with one jump of ten.
        final y = c.dy + s * 2.2;
        final x0 = size.width * 0.12, x1 = size.width * 0.88;
        final line = Paint()
          ..color = colors.line
          ..strokeWidth = s * 0.25
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(x0, y), Offset(x1, y), line);
        final ax = size.width * 0.25, bx = size.width * 0.75;
        final path = Path()
          ..moveTo(ax, y)
          ..quadraticBezierTo((ax + bx) / 2, y - s * 8, bx, y);
        final arc = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.35
          ..strokeCap = StrokeCap.round
          ..color = colors.tens;
        for (final metric in path.computeMetrics()) {
          canvas.drawPath(metric.extractPath(0, metric.length * v), arc);
        }
        canvas.drawCircle(Offset(ax, y), s * 0.5, fill(colors.tens));
        _text(canvas, '20', Offset(ax, y + s * 1.6), s * 1.3);
        if (v > 0.95) {
          canvas.drawCircle(Offset(bx, y), s * 0.5, fill(colors.tens));
          _text(canvas, '30', Offset(bx, y + s * 1.6), s * 1.3);
          final top = Offset((ax + bx) / 2, y - s * 5.2);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: top, width: s * 3.6, height: s * 1.9),
              Radius.circular(s),
            ),
            fill(colors.labelFill),
          );
          _text(canvas, '+10', top, s * 1.3);
        }
    }
  }

  @override
  bool shouldRepaint(_IntroPainter old) => old.kind != kind || old.t != t;
}
