import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/adapt/adaptation_assets.dart';
import '../../core/adapt/adaptation_config.dart';
import '../../core/adapt/adaptation_rules.dart';
import '../../core/audio/audio_scope.dart';
import '../../core/curriculum/curriculum.dart';
import '../../core/curriculum/curriculum_assets.dart';
import '../../core/events/game_event_scope.dart';
import '../../core/play_time/break_screen.dart';
import '../../core/play_time/play_time_controller.dart';
import '../../core/profiles/profile.dart';
import '../../core/progress/profile_progress.dart';
import '../../core/progress/progress_repository.dart';
import '../../core/progress/progress_scope.dart';
import '../../core/store/peek_layer.dart';
import '../../core/store/store_screen.dart';
import '../../core/theme/theme.dart';
import '../../core/tts/speech_text.dart';
import '../../core/tts/tts_scope.dart';
import '../../core/ui/chubby_star.dart';
import '../../core/ui/child_text.dart';
import '../../core/ui/math_expression.dart';
import '../../core/ui/star_flight.dart';
import '../../l10n/app_localizations.dart';
import 'logic/hint_progress.dart';
import 'logic/puzzle.dart';
import 'ui/cross_math_controller.dart';
import 'ui/effects.dart';
import 'ui/grid_board.dart';
import 'ui/hint_intro.dart';
import 'ui/hint_panel.dart';
import 'ui/number_pad.dart';

/// Game 1: cross math.
///
/// The screen loads the curriculum, the adaptation thresholds, and the
/// progress of the profile. Then it starts the game at the saved position. A
/// new profile starts at the first (simplest) level. Tests give the
/// [curriculum], the [adaptation], the [seed], and the [startLevelId].
class CrossMathScreen extends StatefulWidget {
  const CrossMathScreen({
    super.key,
    this.curriculum,
    this.adaptation,
    this.seed,
    this.startLevelId,
    this.hintStore,
    this.hintStoreFor,
    this.firstPuzzle,
    this.clock,
  });

  final Curriculum? curriculum;

  /// The adaptation thresholds. If null, the screen loads them from the
  /// assets.
  final AdaptationConfig? adaptation;

  /// The clock of the game, for tests. If null, the game uses the real time.
  final DateTime Function()? clock;

  /// The fade levels of the hints. If null, the screen uses [hintStoreFor].
  final HintProgressStore? hintStore;

  /// Makes the hint store of the profile from the loaded progress. The app
  /// gives [ProgressHintStore.new], so the hint levels are saved with the
  /// progress of the profile. If [hintStore] and [hintStoreFor] are null,
  /// the game keeps the hint levels in memory while the app runs.
  final HintStoreFactory? hintStoreFor;

  /// The puzzle of the first grid, for tests and screenshots. If null, the
  /// generator makes it.
  final Puzzle? firstPuzzle;

  /// The seed of the first grid. If null, the screen selects a random seed.
  final int? seed;

  /// The level of the first grid (the position is its step). If null, the
  /// saved position of the profile.
  final String? startLevelId;

  @override
  State<CrossMathScreen> createState() => _CrossMathScreenState();
}

/// The data that the game needs before it starts.
class _GameData {
  const _GameData(this.curriculum, this.adaptation, this.progress);

  final Curriculum curriculum;
  final AdaptationConfig adaptation;
  final ProfileProgress progress;
}

class _CrossMathScreenState extends State<CrossMathScreen> {
  Future<_GameData>? _loading;
  late ProgressRepository _repository;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _repository = ProgressScope.of(context);
    _loading ??= _load(ProfileScope.of(context).id);
  }

  Future<_GameData> _load(String profileId) async {
    final curriculum = widget.curriculum ?? await loadCurriculumFromAssets();
    final adaptation = widget.adaptation ?? await loadAdaptationFromAssets();
    final progress = await _repository.load(profileId);
    return _GameData(curriculum, adaptation, progress);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_GameData>(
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

  Widget _game(_GameData data) {
    final curriculum = data.curriculum;
    return CrossMathGame(
      curriculum: curriculum,
      rules: AdaptationRules(data.adaptation),
      progress: data.progress,
      onSave: _repository.save,
      hintStore:
          widget.hintStore ??
          widget.hintStoreFor?.call(data.progress, _repository.save),
      firstPuzzle: widget.firstPuzzle,
      clock: widget.clock,
      seed: widget.seed ?? Random().nextInt(1 << 31),
      startPosition: widget.startLevelId == null
          ? AdaptationRules.positionOf(curriculum, data.progress)
          : curriculum.level(widget.startLevelId!).step.toDouble(),
    );
  }
}

/// The game screen for a loaded curriculum.
class CrossMathGame extends StatefulWidget {
  const CrossMathGame({
    super.key,
    required this.curriculum,
    required this.rules,
    required this.progress,
    required this.seed,
    required this.startPosition,
    this.onSave,
    this.hintStore,
    this.firstPuzzle,
    this.clock,
  });

  final Curriculum curriculum;
  final AdaptationRules rules;
  final ProfileProgress progress;
  final int seed;

  /// The position of the child at the start (brief, section 7.2).
  final double startPosition;
  final HintProgressStore? hintStore;
  final Puzzle? firstPuzzle;
  final DateTime Function()? clock;

  /// Saves the progress after each change.
  final void Function(ProfileProgress progress)? onSave;

  @override
  State<CrossMathGame> createState() => _CrossMathGameState();
}

class _CrossMathGameState extends State<CrossMathGame>
    with TickerProviderStateMixin {
  CrossMathController? _controller;
  final FocusNode _focus = FocusNode(debugLabel: 'crossMath');
  late final StarFlights _flights = StarFlights(this);

  /// The star of the counter: the target of each flying star.
  final GlobalKey _counterStarKey = GlobalKey(debugLabel: 'counterStar');

  /// The cells of the board: the start of each flying star.
  final Map<Cell, GlobalKey> _cellKeys = {};

  /// The stars in the air. The counter shows them when they arrive.
  int _inFlight = 0;

  /// A new value bumps the counter.
  int _bumpTick = 0;

  /// The parts of the screen that a peeking character must not cover.
  final GlobalKey _topBarKey = GlobalKey(debugLabel: 'topBar');
  final GlobalKey _padKey = GlobalKey(debugLabel: 'pad');

  /// The last streak and celebration ticks, and the end of their effect.
  int _seenStreak = 0;
  int _seenCelebration = 0;
  DateTime _effectUntil = DateTime(0);

  /// The soft time limit (brief, section 7.4). At the limit, the child
  /// finishes the grid. After the celebration, the break screen opens.
  static const Duration _breakAfterCelebration = Duration(seconds: 3);
  bool _wasComplete = false;
  bool _breakOpen = false;
  Timer? _breakTimer;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  CrossMathController get controller => _controller!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller ??= CrossMathController(
      curriculum: widget.curriculum,
      startPosition: widget.startPosition,
      seed: widget.seed,
      sounds: AudioScope.of(context),
      bus: GameEventScope.maybeOf(context),
      speak: _speak,
      progress: widget.progress,
      rules: widget.rules,
      save: widget.onSave,
      hintStore: widget.hintStore,
      firstPuzzle: widget.firstPuzzle,
      clock: widget.clock,
    )..addListener(_changed);
  }

  @override
  void dispose() {
    _breakTimer?.cancel();
    _flights.dispose();
    _controller?.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _changed() {
    for (final cell in controller.takeNewStars()) {
      _launchStar(cell);
    }
    final c = controller;
    if (c.streakTick != _seenStreak || c.celebrationTick != _seenCelebration) {
      _seenStreak = c.streakTick;
      _seenCelebration = c.celebrationTick;
      // The effects take less than 2 seconds. No peek until they end.
      _effectUntil = _now().add(const Duration(milliseconds: 2500));
    }
    if (c.gridComplete && !_wasComplete) _onGridComplete();
    _wasComplete = c.gridComplete;
    setState(() {});
  }

  /// At the time limit, the break screen opens after the celebration.
  void _onGridComplete() {
    final playTime = PlayTimeScope.read(context);
    if (playTime == null || !playTime.breakDue(ProfileScope.of(context))) {
      return;
    }
    _breakTimer?.cancel();
    _breakTimer = Timer(_breakAfterCelebration, () {
      if (mounted && controller.gridComplete) _offerBreak();
    });
  }

  /// Opens the break screen if a break is due. Returns true if the game can
  /// continue (no break is due, or a parent allowed more play).
  Future<bool> _offerBreak() async {
    if (_breakOpen) return false;
    _breakOpen = true;
    try {
      return await offerBreakIfDue(context);
    } finally {
      _breakOpen = false;
    }
  }

  /// Starts the next grid. At the time limit, the break screen opens first.
  Future<void> _nextGrid() async {
    _breakTimer?.cancel();
    if (!await _offerBreak() || !mounted) return;
    if (controller.gridComplete) controller.nextGrid();
  }

  /// True while a peek must wait: a hint, the intro of the hints, a star
  /// flight, or a streak or grid celebration.
  bool _peekBusy() {
    final c = controller;
    return c.hintPanelOpen ||
        c.introVisible ||
        _inFlight > 0 ||
        _now().isBefore(_effectUntil);
  }

  /// The parts of the screen that a peeking character must not cover: the
  /// top bar, the number pad, each cell, and the equations of the active
  /// cell.
  List<Rect> _peekAvoid() {
    Rect? rectOf(GlobalKey? key) {
      final box = key?.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) return null;
      return box.localToGlobal(Offset.zero) & box.size;
    }

    final rects = <Rect>[?rectOf(_topBarKey), ?rectOf(_padKey)];
    // Each cell of the board: the character never hides a number.
    for (final key in _cellKeys.values) {
      final r = rectOf(key);
      if (r != null) rects.add(r);
    }
    final selected = controller.selected;
    if (selected != null) {
      for (final line in controller.puzzle.layout.linesOf(selected)) {
        Rect? union;
        for (final cell in line.cells) {
          final r = rectOf(_cellKeys[cell]);
          if (r != null) union = union == null ? r : union.expandToInclude(r);
        }
        if (union != null) rects.add(union);
      }
    }
    return rects;
  }

  /// Flies a star from [cell] to the star counter. The counter goes up by 1
  /// when the star arrives. When the system asks to reduce the motion, there
  /// is no flight: the counter goes up at once with a small bump.
  void _launchStar(Cell cell) {
    RenderBox? boxOf(GlobalKey? key) {
      final box = key?.currentContext?.findRenderObject();
      return box is RenderBox && box.attached && box.hasSize ? box : null;
    }

    final from = boxOf(_cellKeys[cell]);
    final to = boxOf(_counterStarKey);
    final overlay = Overlay.maybeOf(context);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;
    if (reduceMotion || from == null || to == null || overlay == null) {
      _bumpTick++;
      return;
    }
    Rect rectOf(RenderBox box) => box.localToGlobal(Offset.zero) & box.size;
    _inFlight++;
    _flights.launch(
      overlay: overlay,
      from: rectOf(from),
      to: rectOf(to),
      onArrive: () {
        if (!mounted) return;
        setState(() {
          _inFlight--;
          _bumpTick++;
        });
      },
    );
  }

  /// Opens the star store. The store changes the same progress object as
  /// the game, so a purchase is not lost at the next save of the game.
  Future<void> _openStore() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StoreScreen(
          progress: widget.progress,
          onSave: widget.onSave,
          source: 'cross_math',
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  GlobalKey _cellKey(Cell cell) => _cellKeys.putIfAbsent(cell, GlobalKey.new);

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
      c.gridComplete ? _nextGrid() : c.submit();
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
                    key: _topBarKey,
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
                        _StarCounter(
                          stars: c.stars - _inFlight,
                          bumpTick: _bumpTick,
                          starKey: _counterStarKey,
                          onTap: _openStore,
                        ),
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
              // An owned character peeks in from time to time.
              Positioned.fill(
                child: OwnedCharacterPeek(
                  owned: widget.progress.owned,
                  busy: _peekBusy,
                  avoid: _peekAvoid,
                  clock: widget.clock,
                ),
              ),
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
              key: _padKey,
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
                          onPressed: _nextGrid,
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
                      child: GridBoard(
                        controller: c,
                        cellSize: cellSize,
                        cellKey: _cellKey,
                      ),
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

/// The star counter in the top bar. It bumps when a star arrives.
class _StarCounter extends StatelessWidget {
  const _StarCounter({
    required this.stars,
    required this.bumpTick,
    required this.starKey,
    this.onTap,
  });

  final int stars;
  final int bumpTick;

  /// Opens the star store.
  final VoidCallback? onTap;

  /// The key of the star: the target of the flying stars.
  final GlobalKey starKey;

  @override
  Widget build(BuildContext context) {
    final counter = Stitched(
      color: Theme.of(context).colorScheme.surface,
      surface: StitchSurface.small,
      borderRadius: BorderRadius.circular(18),
      elevation: 1.5,
      padding: const EdgeInsets.fromLTRB(8, 4, 14, 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ChubbyStar(key: starKey, size: 44),
          const SizedBox(width: 6),
          Text(
            '$stars',
            key: const Key('starCount'),
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
    return Tooltip(
      message: AppLocalizations.of(context).storeOpenTooltip,
      child: GestureDetector(
        key: const Key('starCounter'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: _bumped(counter),
      ),
    );
  }

  // The bump is small and stays in place, so it also runs when the system
  // asks to reduce the motion. It is the only sign of a new star then.
  Widget _bumped(Widget counter) {
    if (bumpTick == 0) return counter;
    return TweenAnimationBuilder<double>(
      key: ValueKey(bumpTick),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 350),
      builder: (context, t, child) =>
          Transform.scale(scale: 1 + 0.18 * sin(t * pi), child: child),
      child: counter,
    );
  }
}
