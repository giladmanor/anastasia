import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/theme.dart';
import '../../../core/tts/tts_scope.dart';
import '../../../core/ui/child_text.dart';
import '../../../core/ui/math_expression.dart';
import '../../../l10n/app_localizations.dart';
import '../logic/hint_models.dart';
import 'hint_line_text.dart';
import 'hint_painters.dart';

/// What the hint panel plays: the beats, and the lines before them.
class HintShow {
  const HintShow({
    required this.beats,
    required this.playId,
    required this.equation,
    this.startModel,
    this.lead = const [],
  });

  /// The beats to play, in order.
  final List<HintBeat> beats;

  /// A new ID plays the beats again from the start.
  final int playId;

  /// The equation of the hint, for example `47 + 38 = ?`.
  final String equation;

  /// The model on the screen before the first beat (the answer stage starts
  /// from the last picture of the model).
  final HintModel? startModel;

  /// The voice lines before the first beat, for example "נתחיל מהשורה הזאת."
  final List<GenderedString> lead;
}

/// The position of the hint panel: next to the equation, and never on it
/// (docs/pedagogy/hints.md, section 6.5).
///
/// The function tries the free space below, above, on the left, and on the
/// right of [avoid] in [area]. It selects the space where the panel is the
/// largest, up to [preferred].
Rect placeHintPanel({
  required Rect area,
  required Rect avoid,
  Size preferred = const Size(900, 560),
  double gap = 12,
}) {
  final candidates = <Rect>[
    Rect.fromLTRB(area.left, avoid.bottom + gap, area.right, area.bottom),
    Rect.fromLTRB(area.left, area.top, area.right, avoid.top - gap),
    Rect.fromLTRB(area.left, area.top, avoid.left - gap, area.bottom),
    Rect.fromLTRB(avoid.right + gap, area.top, area.right, area.bottom),
  ];
  Rect? best;
  var bestScore = -1.0;
  for (final space in candidates) {
    if (space.width <= 0 || space.height <= 0) continue;
    final w = min(space.width, preferred.width);
    final h = min(space.height, preferred.height);
    // The content is wide: a panel that is too narrow or too low gets a
    // smaller score.
    final score = min(w, h * preferred.width / preferred.height) * h;
    if (score <= bestScore) continue;
    bestScore = score;
    // Near the equation: centered on it, inside the free space.
    final cx = avoid.center.dx.clamp(space.left + w / 2, space.right - w / 2);
    final cy = avoid.center.dy.clamp(space.top + h / 2, space.bottom - h / 2);
    best = Rect.fromCenter(center: Offset(cx, cy), width: w, height: h);
  }
  return best ??
      Rect.fromLTWH(
        area.left,
        area.top,
        min(area.width, preferred.width),
        min(area.height, preferred.height),
      );
}

/// The hint panel: the animation of the model, with a close button and a
/// replay button.
///
/// Each beat starts its movement and its voice line at the same time. The
/// next beat starts when the voice line ends. A timer is the fallback if the
/// voice sends no end event. With reduce motion, each beat shows its last
/// frame at once.
class HintPanel extends StatefulWidget {
  const HintPanel({
    super.key,
    required this.show,
    required this.onClose,
    required this.onReplay,
    required this.onStop,
  });

  final HintShow show;
  final VoidCallback onClose;
  final VoidCallback onReplay;

  /// The model reached its stop beat. The child does the last step.
  final VoidCallback onStop;

  /// The time of the movement of one beat.
  static const Duration motion = Duration(milliseconds: 1100);

  /// The pause after a beat.
  static const Duration pause = Duration(milliseconds: 350);

  /// The fallback time for each word of a voice line.
  static const Duration perWord = Duration(milliseconds: 420);

  @override
  State<HintPanel> createState() => _HintPanelState();
}

class _HintPanelState extends State<HintPanel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: HintPanel.motion,
  );
  int _run = 0;
  int _beat = -1;
  String _caption = '';
  final Set<Timer> _timers = {};
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      // Start after this build: the first beat calls setState.
      scheduleMicrotask(_start);
    }
  }

  @override
  void didUpdateWidget(HintPanel old) {
    super.didUpdateWidget(old);
    if (old.show.playId != widget.show.playId) _start();
  }

  @override
  void dispose() {
    _run++;
    for (final timer in _timers) {
      timer.cancel();
    }
    _motion.dispose();
    super.dispose();
  }

  void _start() {
    _run++;
    final run = _run;
    _beat = -1;
    _caption = '';
    _motion.value = 1;
    _play(run);
  }

  /// Waits for [duration] with a timer that [dispose] can cancel.
  Future<void> _wait(Duration duration) {
    final done = Completer<void>();
    late final Timer timer;
    timer = Timer(duration, () {
      _timers.remove(timer);
      if (!done.isCompleted) done.complete();
    });
    _timers.add(timer);
    return done.future;
  }

  /// Speaks [text] and waits for the end of the speech, or for the fallback
  /// time.
  Future<void> _say(String text) async {
    final tts = TtsScope.of(context);
    final words = text.split(RegExp(r'\s+')).length;
    final reading = HintPanel.perWord * words;
    if (!tts.state.value.canSpeak) {
      // No voice: give the time to read the caption.
      await _wait(reading + const Duration(milliseconds: 600));
      return;
    }
    final done = Completer<void>();
    late final Timer timer;
    timer = Timer(reading + const Duration(milliseconds: 2500), () {
      _timers.remove(timer);
      if (!done.isCompleted) done.complete();
    });
    _timers.add(timer);
    tts.speak(text).whenComplete(() {
      timer.cancel();
      _timers.remove(timer);
      if (!done.isCompleted) done.complete();
    });
    await done.future;
  }

  Future<void> _play(int run) async {
    bool alive() => mounted && run == _run;
    final show = widget.show;
    for (final line in show.lead) {
      if (!mounted || run != _run) return;
      final text = ChildText.resolve(context, line);
      setState(() => _caption = text);
      await _say(text);
    }
    for (var i = 0; i < show.beats.length; i++) {
      if (!mounted || run != _run) return;
      final beat = show.beats[i];
      final text = ChildText.resolve(context, hintLineText(beat.line));
      final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      setState(() {
        _beat = i;
        _caption = text;
      });
      final movement = still
          ? Future<void>.value()
          : _motion.forward(from: 0).orCancel.catchError((_) {});
      if (still) _motion.value = 1;
      await Future.wait([_say(text), movement]);
      if (!alive()) return;
      await _wait(HintPanel.pause);
      if (!alive()) return;
      if (beat.stop) {
        widget.onStop();
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pack = ThemePackTheme.of(context);
    final l10n = AppLocalizations.of(context);
    final colors = HintColors.of(pack.palette);
    final words = HintWords(
      units: l10n.hintPlaceUnits,
      tens: l10n.hintPlaceTens,
      hundreds: l10n.hintPlaceHundreds,
      left: l10n.hintBarLeft,
      removed: l10n.hintBarRemoved,
      base: DefaultTextStyle.of(context).style,
    );
    final show = widget.show;
    final HintModel? to = _beat >= 0
        ? show.beats[_beat].model
        : show.startModel;
    final HintModel? from = _beat > 0
        ? show.beats[_beat - 1].model
        : (_beat == 0 ? show.startModel : null);
    final pulse = _beat >= 0 && show.beats[_beat].motion == HintMotion.pulse;
    final style = theme.textTheme.headlineSmall?.copyWith(
      color: pack.palette.text,
      fontWeight: FontWeight.w600,
    );
    return Stitched(
      key: const Key('hintPanel'),
      color: pack.palette.surface,
      elevation: 6,
      borderRadius: BorderRadius.circular(30),
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
      child: Column(
        children: [
          Row(
            children: [
              _RoundIcon(
                key: const Key('hintCloseButton'),
                icon: Icons.close_rounded,
                tooltip: l10n.hintCloseTooltip,
                onPressed: widget.onClose,
              ),
              Expanded(
                child: Center(
                  child: MathExpression(
                    show.equation,
                    key: const Key('hintEquation'),
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: pack.palette.text,
                    ),
                  ),
                ),
              ),
              _RoundIcon(
                key: const Key('hintReplayButton'),
                icon: Icons.replay_rounded,
                tooltip: l10n.hintReplayTooltip,
                onPressed: widget.onReplay,
              ),
            ],
          ),
          Expanded(
            child: RepaintBoundary(
              child: to == null
                  ? const SizedBox.expand()
                  : CustomPaint(
                      key: ValueKey('hintBeat_$_beat'),
                      size: Size.infinite,
                      painter: hintPainter(
                        from: from,
                        to: to,
                        t: _motion,
                        colors: colors,
                        words: words,
                        pulse: pulse,
                      ),
                    ),
            ),
          ),
          SizedBox(
            height: (style?.fontSize ?? 24) * 2.7,
            child: Center(
              child: Text(
                _caption,
                key: const Key('hintCaption'),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: style,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A round felt icon button of the hint panel and the intro.
class _RoundIcon extends StatelessWidget {
  const _RoundIcon({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = ThemePackTheme.of(context).palette;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: palette.primaryContainer,
        shape: StitchedBorder(
          borderRadius: BorderRadius.circular(100),
          stitch: ThemePackTheme.of(context).stitches.small,
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox.square(
            dimension: 56,
            child: Icon(icon, size: 34, color: palette.onPrimaryContainer),
          ),
        ),
      ),
    );
  }
}
