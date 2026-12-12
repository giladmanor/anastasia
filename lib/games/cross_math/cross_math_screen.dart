import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/audio/audio_scope.dart';
import '../../core/curriculum/curriculum.dart';
import '../../core/curriculum/curriculum_assets.dart';
import '../../core/events/game_event_scope.dart';
import '../../core/profiles/profile.dart';
import '../../core/theme/theme.dart';
import '../../core/tts/speech_text.dart';
import '../../core/tts/tts_scope.dart';
import '../../core/ui/child_text.dart';
import '../../core/ui/math_expression.dart';
import '../../l10n/app_localizations.dart';
import 'ui/cross_math_controller.dart';
import 'logic/hint_progress.dart';
import 'logic/puzzle.dart';
import 'ui/effects.dart';
import 'ui/grid_board.dart';
import 'ui/hint_intro.dart';
import 'ui/hint_panel.dart';
import 'ui/number_pad.dart';

/// The grade of the stub profile. M5 adds the grade to the profile.
const int stubGrade = 2;

/// Game 1: cross math.
///
/// The screen loads the curriculum from the assets. Tests give the
/// [curriculum], the [seed], and the [startLevelId].
class CrossMathScreen extends StatefulWidget {
  const CrossMathScreen({
    super.key,
    this.curriculum,
    this.seed,
    this.startLevelId,
    this.hintStore,
    this.firstPuzzle,
    this.clock,
  });

  final Curriculum? curriculum;

  /// The clock of the game, for tests. If null, the game uses the real time.
  final DateTime Function()? clock;

  /// The fade levels of the hints. If null, the game keeps them in memory
  /// while the app runs.
  final HintProgressStore? hintStore;

  /// The puzzle of the first grid, for tests and screenshots. If null, the
  /// generator makes it.
  final Puzzle? firstPuzzle;

  /// The seed of the first grid. If null, the screen selects a random seed.
  final int? seed;

  /// The level of the first grid. If null, the default level of the grade.
  final String? startLevelId;

  @override
  State<CrossMathScreen> createState() => _CrossMathScreenState();
}

class _CrossMathScreenState extends State<CrossMathScreen> {
  Future<Curriculum>? _loading;

  @override
  void initState() {
    super.initState();
    if (widget.curriculum == null) _loading = loadCurriculumFromAssets();
  }

  @override
  Widget build(BuildContext context) {
    final given = widget.curriculum;
    if (given != null) return _game(given);
    return FutureBuilder<Curriculum>(
      future: _loading,
      builder: (context, snapshot) {
        if (snapshot.hasData) return _game(snapshot.data!);
        final l10n = AppLocalizations.of(context);
        return Scaffold(
          appBar: AppBar(title: Text(l10n.crossMathName)),
          body: Center(
            child: snapshot.hasError
                ? Text(l10n.curriculumError)
                : const CircularProgressIndicator(),
          ),
        );
      },
    );
  }

  Widget _game(Curriculum curriculum) => CrossMathGame(
    curriculum: curriculum,
    hintStore: widget.hintStore,
    firstPuzzle: widget.firstPuzzle,
    clock: widget.clock,
    seed: widget.seed ?? Random().nextInt(1 << 31),
    startLevel: widget.startLevelId == null
        ? curriculum.defaultLevelForGrade(stubGrade)
        : curriculum.level(widget.startLevelId!),
  );
}

/// The game screen for a loaded curriculum.
class CrossMathGame extends StatefulWidget {
  const CrossMathGame({
    super.key,
    required this.curriculum,
    required this.seed,
    required this.startLevel,
    this.hintStore,
    this.firstPuzzle,
    this.clock,
  });

  final Curriculum curriculum;
  final int seed;
  final Level startLevel;
  final HintProgressStore? hintStore;
  final Puzzle? firstPuzzle;
  final DateTime Function()? clock;

  @override
  State<CrossMathGame> createState() => _CrossMathGameState();
}

class _CrossMathGameState extends State<CrossMathGame> {
  CrossMathController? _controller;
  final FocusNode _focus = FocusNode(debugLabel: 'crossMath');

  CrossMathController get controller => _controller!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller ??= CrossMathController(
      curriculum: widget.curriculum,
      startLevel: widget.startLevel,
      seed: widget.seed,
      profileId: ProfileScope.of(context).id,
      sounds: AudioScope.of(context),
      bus: GameEventScope.maybeOf(context),
      speak: _speak,
      hintStore: widget.hintStore,
      firstPuzzle: widget.firstPuzzle,
      clock: widget.clock,
    )..addListener(_changed);
  }

  @override
  void dispose() {
    _controller?.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  /// The text of an utterance on the screen and for the voice.
  String _text(Utterance utterance) =>
      utterance.lines.map((line) => ChildText.resolve(context, line)).join(' ');

  /// The text of the lines after the expression.
  String _trailing(Utterance utterance) => utterance.trailing
      .map((line) => ChildText.resolve(context, line))
      .join(' ');

  void _speak(Utterance utterance) {
    final parts = [
      _text(utterance),
      if (utterance.tokens != null) mathCellsToSpeech(utterance.tokens!),
      _trailing(utterance),
      if (utterance.number != null) '${utterance.number}',
    ].where((part) => part.isNotEmpty);
    if (parts.isEmpty) return;
    TtsScope.of(context).speak(parts.join(' '));
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final c = controller;
    final digit = _digitOf(key);
    if (digit != null) {
      c.typeDigit(digit);
    } else if (key == LogicalKeyboardKey.backspace ||
        key == LogicalKeyboardKey.delete) {
      c.deleteDigit();
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      c.gridComplete ? c.nextGrid() : c.submit();
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      c.moveSelection(0, -1);
    } else if (key == LogicalKeyboardKey.arrowRight) {
      c.moveSelection(0, 1);
    } else if (key == LogicalKeyboardKey.arrowUp) {
      c.moveSelection(-1, 0);
    } else if (key == LogicalKeyboardKey.arrowDown) {
      c.moveSelection(1, 0);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  static int? _digitOf(LogicalKeyboardKey key) {
    const digits = [
      LogicalKeyboardKey.digit0,
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
      LogicalKeyboardKey.digit5,
      LogicalKeyboardKey.digit6,
      LogicalKeyboardKey.digit7,
      LogicalKeyboardKey.digit8,
      LogicalKeyboardKey.digit9,
    ];
    const numpad = [
      LogicalKeyboardKey.numpad0,
      LogicalKeyboardKey.numpad1,
      LogicalKeyboardKey.numpad2,
      LogicalKeyboardKey.numpad3,
      LogicalKeyboardKey.numpad4,
      LogicalKeyboardKey.numpad5,
      LogicalKeyboardKey.numpad6,
      LogicalKeyboardKey.numpad7,
      LogicalKeyboardKey.numpad8,
      LogicalKeyboardKey.numpad9,
    ];
    final index = digits.indexOf(key);
    if (index >= 0) return index;
    final pad = numpad.indexOf(key);
    return pad >= 0 ? pad : null;
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        // The game uses the full screen: no app bar. The top row has the
        // back button, the message, and the star counter.
        body: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
                    child: Row(
                      children: [
                        BackButton(
                          onPressed: () => Navigator.maybePop(context),
                        ),
                        Expanded(
                          child: _MessageBanner(
                            text: _text(c.message),
                            tokens: c.message.tokens,
                            trailing: _trailing(c.message),
                            onSpeak: c.repeatMessage,
                          ),
                        ),
                        const SizedBox(width: 16),
                        _StarCounter(stars: c.stars),
                      ],
                    ),
                  ),
                  Expanded(child: _board(context)),
                ],
              ),
              Positioned.fill(
                child: FlyingStars(
                  tick: c.streakTick,
                  count: c.streakLength >= 10
                      ? 3
                      : (c.streakLength >= 5 ? 2 : 1),
                ),
              ),
              Positioned.fill(child: Celebration(tick: c.celebrationTick)),
              if (c.introVisible)
                Positioned.fill(child: HintIntro(onDone: c.finishIntro)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _board(BuildContext context) {
    final c = controller;
    return LayoutBuilder(
      builder: (context, box) {
        // The side panel has the pad (or the next-grid button). The board
        // uses all the rest of the space.
        final keySize = ((box.maxHeight - 24) / 6.0).clamp(56.0, 96.0);
        final panelWidth = keySize * 3.36 + 32;
        final units = boardUnits(c.puzzle.layout);
        final cellSize = min(
          (box.maxWidth - panelWidth - 24) / units.width,
          (box.maxHeight - 16) / units.height,
        ).clamp(32.0, 140.0);
        return Row(
          children: [
            // In the RTL layout, the first child is on the right side.
            SizedBox(
              width: panelWidth,
              child: Center(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  transitionBuilder: (child, animation) =>
                      ScaleTransition(scale: animation, child: child),
                  child: c.gridComplete
                      ? _NextGridButton(
                          key: const ValueKey('next'),
                          size: keySize * 2,
                          onPressed: c.nextGrid,
                        )
                      : Column(
                          key: const ValueKey('pad'),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _HintButton(
                              size: keySize,
                              tick: c.hintTick,
                              onPressed: c.hint,
                            ),
                            SizedBox(height: keySize * 0.2),
                            NumberPad(
                              keySize: keySize,
                              enabled: c.selected != null,
                              onDigit: c.typeDigit,
                              onDelete: c.deleteDigit,
                              onOk: c.submit,
                            ),
                          ],
                        ),
                ),
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, area) => Stack(
                  children: [
                    Center(
                      child: GridBoard(controller: c, cellSize: cellSize),
                    ),
                    if (c.hintPanelOpen && c.hintShow != null)
                      Positioned.fromRect(
                        rect: _panelRect(area.biggest, cellSize),
                        child: HintPanel(
                          show: c.hintShow!,
                          onClose: () {
                            TtsScope.of(context).stop();
                            c.closeHint();
                          },
                          onReplay: c.replayHint,
                          onStop: c.onHintStopped,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// The place of the hint panel in the board area: next to the
  /// highlighted equation, and never on it.
  Rect _panelRect(Size area, double cellSize) {
    final c = controller;
    final units = boardUnits(c.puzzle.layout);
    final origin = Offset(
      (area.width - units.width * cellSize) / 2,
      (area.height - units.height * cellSize) / 2,
    );
    final step = cellSize * (1 + signFactor);
    final line = c.highlightedLine;
    var avoid = Rect.fromCenter(
      center: area.center(Offset.zero),
      width: 0,
      height: 0,
    );
    if (line != null) {
      final start = origin + Offset(line.col * step, line.row * step);
      final long = cellSize * 3 + cellSize * signFactor * 2;
      avoid = line.axis == LineAxis.across
          ? Rect.fromLTWH(start.dx, start.dy, long, cellSize)
          : Rect.fromLTWH(start.dx, start.dy, cellSize, long);
    }
    return placeHintPanel(
      area: (Offset.zero & area).deflate(8),
      avoid: avoid.inflate(6),
    );
  }
}

/// The message banner: the last voice line, with a speaker button.
class _MessageBanner extends StatelessWidget {
  const _MessageBanner({
    required this.text,
    required this.tokens,
    required this.trailing,
    required this.onSpeak,
  });

  final String text;
  final List<String?>? tokens;
  final String trailing;
  final VoidCallback onSpeak;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.headlineSmall;
    return Stitched(
      color: theme.colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(24),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Row(
        children: [
          IconButton(
            key: const Key('speakMessageButton'),
            iconSize: 40,
            tooltip: AppLocalizations.of(context).speakAgainTooltip,
            icon: const Icon(Icons.volume_up_rounded),
            onPressed: onSpeak,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: Wrap(
                key: ValueKey('$text$tokens$trailing'),
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 16,
                children: [
                  Text(text, key: const Key('messageText'), style: style),
                  if (tokens != null)
                    MathExpression(
                      tokens!.map((t) => t ?? '?').join(' '),
                      key: const Key('messageExpression'),
                      style: style?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  if (trailing.isNotEmpty)
                    Text(
                      trailing,
                      key: const Key('messageTrailing'),
                      style: style,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The hint button. It bounces when the game gives a hint.
class _HintButton extends StatelessWidget {
  const _HintButton({
    required this.size,
    required this.tick,
    required this.onPressed,
  });

  final double size;
  final int tick;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TickAnimation(
      tick: tick,
      duration: const Duration(milliseconds: 600),
      builder: (context, t) => Transform.scale(
        scale: 1 + 0.15 * sin(t * pi),
        child: SizedBox(
          width: size * 3.36,
          height: size,
          child: FilledButton.icon(
            key: const Key('hintButton'),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.amber.shade300,
              foregroundColor: Colors.brown.shade900,
            ),
            onPressed: onPressed,
            icon: Icon(Icons.lightbulb_rounded, size: size * 0.45),
            label: Text(
              AppLocalizations.of(context).hintTooltip,
              style: TextStyle(fontSize: size * 0.3),
            ),
          ),
        ),
      ),
    );
  }
}

/// The large button that starts the next grid.
class _NextGridButton extends StatelessWidget {
  const _NextGridButton({
    super.key,
    required this.size,
    required this.onPressed,
  });

  final double size;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: FilledButton(
        key: const Key('nextGridButton'),
        // A round felt button. A large radius gives a circle.
        style: FilledButton.styleFrom(
          shape: StitchedBorder(
            borderRadius: BorderRadius.circular(1000),
            stitch: ThemePackTheme.of(context).stitches.onDark,
          ),
        ),
        onPressed: onPressed,
        // In the RTL layout, this arrow points to the left: forward.
        child: Semantics(
          label: AppLocalizations.of(context).nextGridTooltip,
          child: Icon(Icons.arrow_forward_rounded, size: size * 0.5),
        ),
      ),
    );
  }
}

/// The star counter in the app bar. It grows a little for a new star.
class _StarCounter extends StatelessWidget {
  const _StarCounter({required this.stars});

  final int stars;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: AppLocalizations.of(context).starsTooltip,
      child: TickAnimation(
        tick: stars,
        duration: const Duration(milliseconds: 600),
        builder: (context, t) => Transform.scale(
          scale: 1 + 0.4 * sin(t * pi),
          // A small felt chip with stitches.
          child: Stitched(
            color: Theme.of(context).colorScheme.surface,
            surface: StitchSurface.small,
            borderRadius: BorderRadius.circular(18),
            elevation: 1.5,
            padding: const EdgeInsets.fromLTRB(10, 4, 14, 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.star_rounded,
                  color: Colors.amber.shade600,
                  size: 36,
                ),
                const SizedBox(width: 4),
                Text(
                  '$stars',
                  key: const Key('starCount'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
