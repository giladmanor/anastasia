import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../core/adapt/adaptation_rules.dart';
import '../../../core/adapt/level_mix.dart';
import '../../../core/audio/sound_effects.dart';
import '../../../core/curriculum/curriculum.dart';
import '../../../core/events/game_events.dart';
import '../../../core/progress/profile_progress.dart';
import '../../../core/ui/child_text.dart';
import '../logic/cross_math_settings.dart';
import '../logic/generator.dart';
import '../logic/hint_errors.dart';
import '../logic/hint_models.dart';
import '../logic/hint_progress.dart';
import '../logic/hint_scripts.dart';
import '../logic/hints.dart';
import '../logic/puzzle.dart';
import '../logic/round.dart';
import 'feedback_lines.dart';
import 'hint_line_text.dart';
import 'hint_panel.dart';

/// The ID of game 1 in the game events.
const String crossMathGameId = 'cross_math';

/// A text for the voice and the message banner.
class Utterance {
  const Utterance(
    this.lines, {
    this.tokens,
    this.number,
    this.trailing = const [],
  });

  /// The child text lines, in order.
  final List<GenderedString> lines;

  /// An expression to show and to read after the lines. A null token is a
  /// blank ("כמה").
  final List<String?>? tokens;

  /// The child text lines after the expression.
  final List<GenderedString> trailing;

  /// A number to read (a long press on a cell).
  final int? number;
}

/// A wrong value that the cell shows for a moment.
class WrongEffect {
  const WrongEffect(this.tick, this.value);

  final int tick;
  final int value;
}

/// The state of the cross-math game. The screen shows it.
///
/// The controller uses [CrossMathRound] for the rules of one grid. It gives
/// the feedback of each action (brief, section 5.8): the voice ([speak]), the
/// sound effects ([sounds]), the game events ([bus]), and the state for the
/// animations (the ticks).
///
/// The controller also records each answer in the [progress] of the profile
/// (the stars and the statistics), and calls [save] after each change. After
/// each grid, the [rules] move the position of the child (brief, section
/// 7.2). The position gives the level mix of the next grid.
class CrossMathController extends ChangeNotifier {
  CrossMathController({
    required this.curriculum,
    required double startPosition,
    required int seed,
    required this.speak,
    required this.progress,
    required this.rules,
    this.save,
    this.sounds = const SilentSoundEffects(),
    this.bus,
    HintProgressStore? hintStore,
    Puzzle? firstPuzzle,
    Random? random,
    DateTime Function()? clock,
  }) : _generator = PuzzleGenerator(curriculum),
       _seeds = Random(seed),
       _lines = LinePicker(random ?? Random(seed)),
       _clock = clock ?? DateTime.now,
       _position = startPosition.clamp(0, curriculum.maxStep.toDouble()),
       hintStore = hintStore ?? InMemoryHintProgressStore.shared {
    _level = AdaptationRules.levelAt(curriculum, _position);
    if (progress.position != _position || progress.levelId != _level.id) {
      progress.setPosition(_position, _level.id);
      _save();
    }
    _firstPuzzle = firstPuzzle;
    _fading = HintFading(this.hintStore, profileId, clock: _clock);
    _startGrid(seed, Utterance([FeedbackLines.fillMissing]));
  }

  /// The fade levels of the hints and the intro flag. The app can connect
  /// this store to the persistent progress of the profile.
  final HintProgressStore hintStore;
  late final HintFading _fading;
  Puzzle? _firstPuzzle;

  final Curriculum curriculum;
  final void Function(Utterance utterance) speak;

  /// The progress of the current profile. The controller changes it.
  final ProfileProgress progress;
  final AdaptationRules rules;

  /// Saves the progress. If null, the progress stays in memory only.
  final void Function(ProfileProgress progress)? save;
  final SoundEffects sounds;
  final GameEventBus? bus;
  final PuzzleGenerator _generator;
  final Random _seeds;
  final LinePicker _lines;
  final DateTime Function() _clock;

  double _position;
  late Level _level;
  late LevelMix _mix;
  late CrossMathSettings _settings;
  late CrossMathRound _round;
  int _tick = 0;
  int _correctCount = 0;
  DateTime? _selectedAt;

  /// The level of the position: it gives the settings of the grid.
  Level get level => _level;

  /// The position of the child (brief, section 7.2).
  double get position => _position;

  /// The level mix of the current grid.
  LevelMix get mix => _mix;
  CrossMathSettings get settings => _settings;
  CrossMathRound get round => _round;
  Puzzle get puzzle => _round.puzzle;

  /// The selected blank cell, or null.
  Cell? selected;

  /// The digits that the child typed in the selected cell.
  String typed = '';

  /// The line that a hint highlights, or null.
  Line? highlightedLine;

  /// The model hint that the panel plays, or null.
  HintShow? hintShow;

  /// True if the hint panel is on the screen.
  bool hintPanelOpen = false;

  /// True if the one-time intro of the hints is on the screen.
  bool introVisible = false;

  /// The hint stages of each cell.
  final Map<Cell, HintFlow> _flows = {};

  /// The scripts of the model hints, for the answer stage.
  final Map<Cell, HintScript> _scripts = {};

  /// The wrong values that got a targeted nudge, for each cell.
  final Map<Cell, Set<int>> _nudged = {};

  /// The cell of [hintShow].
  Cell? _hintCell;
  int _playId = 0;
  VoidCallback? _afterIntro;

  /// The skills of the equations where a hint showed the answer. The next
  /// grid has more equations of these skills (a similar equation comes
  /// later).
  final Set<String> _practiceSkills = {};

  /// The text of the message banner.
  Utterance message = const Utterance([]);

  /// The animation ticks. A new tick starts the animation again.
  final Map<Cell, int> correctTicks = {};
  final Map<Cell, WrongEffect> wrongEffects = {};
  final Map<Line, int> lineWaves = {};

  /// The cells that the child solved after a hint. They show a small star.
  final Set<Cell> starredCells = {};
  int streakTick = 0;
  int streakLength = 0;
  int celebrationTick = 0;
  int hintTick = 0;

  /// The star balance of the profile: the earned stars (one for each
  /// correct answer) minus the stars that the child spent in the store.
  int get stars => progress.starBalance;

  final List<Cell> _newStars = [];

  /// The position change after the last complete grid.
  PositionUpdate? decision;

  /// The answers of the current grid: the level step of the equation and
  /// the result.
  final List<GridAnswer> _gridAnswers = [];

  /// The move of [decision], or null.
  LevelMove? get nextMove => decision?.move;

  /// The random profile ID. Never the name of the child.
  String get profileId => progress.profileId;

  /// Returns the cells of the new stars since the last call, and clears the
  /// list. The screen flies a star from each cell to the star counter.
  List<Cell> takeNewStars() {
    final cells = List<Cell>.of(_newStars);
    _newStars.clear();
    return cells;
  }

  bool get gridComplete => _round.complete;

  /// True if the cell is a blank that the child can still fill.
  bool isOpen(Cell cell) => _round.open.contains(cell);

  void _emit(String type, Map<String, Object?> data) {
    bus?.emit(
      GameEvent(
        type: type,
        gameId: crossMathGameId,
        profileId: profileId,
        data: data,
        time: _clock(),
      ),
    );
  }

  void _save() => save?.call(progress);

  void _say(Utterance utterance) {
    message = utterance;
    speak(utterance);
  }

  void _startGrid(int seed, Utterance greeting) {
    _settings = CrossMathSettings.of(_level);
    // More equations of the skills that are hard for the child (brief, 7.2),
    // and of the skills where a hint showed the answer.
    _mix = LevelMix([
      for (final s in rules.mixAt(curriculum, _position, progress).shares)
        LevelShare(_practiceLevel(s.level), s.share),
    ]);
    final puzzle =
        _firstPuzzle ??
        _generator.generate(_level, seed, settings: _settings, mix: _mix);
    _firstPuzzle = null;
    _practiceSkills.clear();
    _round = CrossMathRound(puzzle, clock: _clock);
    selected = null;
    typed = '';
    highlightedLine = null;
    _closeHint();
    _flows.clear();
    _scripts.clear();
    _nudged.clear();
    correctTicks.clear();
    wrongEffects.clear();
    lineWaves.clear();
    starredCells.clear();
    _newStars.clear();
    decision = null;
    _gridAnswers.clear();
    _emit(GameEventType.gridStart, {
      'grid': puzzle.id,
      'level': _level.id,
      'step': _level.step,
      'position': double.parse(_position.toStringAsFixed(3)),
      'mix': _mix.percents,
      'equations': puzzle.equations.length,
      'skills': [for (final e in puzzle.equations) e.skillId],
      'levels': [for (final e in puzzle.equations) e.levelId ?? puzzle.levelId],
      'weights': {
        for (final s in _mix.shares)
          s.level.id: {for (final k in s.level.skills) k.skillId: k.weight},
      },
      'blanks': puzzle.blanks.length,
    });
    var lines = greeting.lines;
    if (_settings.hints == HintMode.always) {
      // Show the first equation, but do not count it as a hint.
      final plan = planHint(puzzle, _round.open);
      if (plan != null) {
        highlightedLine = plan.equation.line;
        _select(plan.cell, sound: false);
        lines = [...lines, _startLine(plan.equation.line)];
      }
    }
    _say(Utterance(lines));
  }

  /// The level for the next grid. A skill where a hint showed the answer
  /// gets three times its weight in [level] (the level with the weights of
  /// the adaptation rules).
  Level _practiceLevel(Level level) {
    if (_practiceSkills.isEmpty) return level;
    return level.withWeights({
      for (final s in level.skills)
        if (_practiceSkills.contains(s.skillId)) s.skillId: s.weight * 3,
    });
  }

  GenderedString _startLine(Line line) => line.axis == LineAxis.across
      ? FeedbackLines.hintStartRow
      : FeedbackLines.hintStartColumn;

  void _select(Cell cell, {bool sound = true}) {
    selected = cell;
    typed = '';
    _selectedAt = _clock();
    if (sound) sounds.play(SoundEffect.tap);
  }

  /// Selects a blank cell. A tap on a different cell does nothing.
  void select(Cell cell) {
    if (!isOpen(cell)) return;
    _select(cell);
    notifyListeners();
  }

  /// Moves the selection to the nearest open blank in a direction (the arrow
  /// keys). [dRow] and [dCol] are -1, 0, or 1. The grid is LTR.
  void moveSelection(int dRow, int dCol) {
    final open = _round.open.toList();
    if (open.isEmpty) return;
    final from = selected;
    if (from == null) {
      select(_firstOpen()!);
      return;
    }
    Cell? best;
    var bestScore = 1 << 30;
    for (final cell in open) {
      final dr = cell.row - from.row;
      final dc = cell.col - from.col;
      final along = dRow != 0 ? dr * dRow : dc * dCol;
      final across = dRow != 0 ? dc.abs() : dr.abs();
      if (along <= 0) continue;
      final score = along * 10 + across;
      if (score < bestScore) {
        bestScore = score;
        best = cell;
      }
    }
    if (best != null) select(best);
  }

  /// The next cell after a correct value in [cell]: the open cell of an
  /// equation of [cell], if that equation has only one open cell. The child
  /// can solve this cell now. If there is no such cell, returns null, and the
  /// child selects a cell.
  Cell? _nextAfter(Cell cell) {
    for (final equation in puzzle.equationsOf(cell)) {
      final open = equation.cells.where(isOpen).toList();
      if (open.length == 1) return open.single;
    }
    return null;
  }

  Cell? _firstOpen() {
    final open = _round.open.toList()
      ..sort((a, b) => a.row != b.row ? a.row - b.row : a.col - b.col);
    return open.isEmpty ? null : open.first;
  }

  /// Adds a digit to the selected cell. The maximum is 3 digits.
  ///
  /// The game accepts the value at once when it is correct: the child does
  /// not need "OK". When the value has as many digits as the correct value
  /// (or 3 digits) and is wrong, the game gives the wrong response.
  void typeDigit(int digit) {
    final cell = selected;
    if (cell == null || gridComplete) return;
    if (typed == '0') typed = '';
    if (typed.length >= 3) return;
    typed += '$digit';
    sounds.play(SoundEffect.tap);
    final expected = puzzle.solution[cell]!;
    final value = int.parse(typed);
    if (value == expected || typed.length >= '$expected'.length) {
      submit();
      return;
    }
    notifyListeners();
  }

  /// Removes the last digit of the selected cell.
  void deleteDigit() {
    if (typed.isEmpty) return;
    typed = typed.substring(0, typed.length - 1);
    notifyListeners();
  }

  /// Checks the value of the selected cell ("OK" or Enter).
  void submit() {
    final cell = selected;
    if (cell == null || typed.isEmpty || gridComplete) return;
    final source = _equationOf(cell);
    // The equation of the cell where it is the only open cell, before the
    // value fills it.
    final plan = _planFor(cell);
    final outcome = _round.enter(cell, int.parse(typed));
    typed = '';
    _emit(GameEventType.gridAnswer, {
      'correct': outcome.correct,
      'expression': outcome.expression,
      'cell': cell.id,
      'try': outcome.tryNumber,
    });
    if (outcome.correct) {
      _onCorrect(outcome, source, plan);
    } else {
      _onWrong(outcome, source, plan);
    }
    notifyListeners();
  }

  /// The equation of an answer in [cell]: an equation of [cell] that has no
  /// other open cell. The child can solve the cell with this equation. If
  /// there is no such equation, the first equation of [cell]. The answer
  /// counts for the skill and the level of this equation.
  Equation _equationOf(Cell cell) {
    final equations = puzzle.equationsOf(cell);
    for (final equation in equations) {
      if (equation.cells.every((c) => c == cell || !isOpen(c))) {
        return equation;
      }
    }
    return equations.first;
  }

  /// The level ID of [equation].
  String _levelIdOf(Equation equation) => equation.levelId ?? puzzle.levelId;

  /// The level step of [equation]. An unknown level gives the step of the
  /// level of the position.
  int _stepOf(Equation equation) {
    final id = _levelIdOf(equation);
    for (final level in curriculum.levels) {
      if (level.id == id) return level.step;
    }
    return _level.step;
  }

  void _onCorrect(EntryOutcome outcome, Equation source, HintPlan? plan) {
    final skill = source.skillId;
    final cell = outcome.cell;
    final seconds = _selectedAt == null
        ? 0.0
        : _clock().difference(_selectedAt!).inMilliseconds / 1000;
    correctTicks[cell] = ++_tick;
    // An answer after a hint still gets a star (also after stage 4).
    if (outcome.afterHint) starredCells.add(cell);
    if (plan != null) {
      if (!outcome.afterHint) {
        _fading.correctWithoutHint(plan.problem(puzzle.solution).family);
      }
      if (_round.answerShown.contains(cell)) {
        _practiceSkills.add(plan.equation.skillId);
      }
    }
    _flows.remove(cell);
    if (_hintCell == cell) _closeHint();
    sounds.play(SoundEffect.correct);
    // One star for each correct answer. The screen flies it to the counter.
    progress.stars += 1;
    _newStars.add(cell);
    final result = outcome.afterHint
        ? AnswerResult.afterHint
        : (outcome.tryNumber == 1
              ? AnswerResult.firstTry
              : AnswerResult.afterWrong);
    progress.recordAnswer(
      skill,
      result,
      seconds: seconds,
      levelId: _levelIdOf(source),
    );
    _gridAnswers.add(GridAnswer(_stepOf(source), result));
    _emit(GameEventType.cellCorrect, {
      'cell': cell.id,
      'skill': skill,
      'level': _levelIdOf(source),
      'try': outcome.tryNumber,
      'seconds': seconds,
      'stars': progress.stars,
    });

    final helped = outcome.afterHint || outcome.tryNumber > 1;
    // Not every correct cell gets a voice line, to keep it fresh.
    final praiseTurn = !helped && _correctCount++ % 2 == 0;
    final completed = outcome.completedLines.isNotEmpty;
    GenderedString? line;
    if (outcome.gridComplete) {
      // The celebration of the grid has its own line.
    } else if (outcome.streakMilestone) {
      line = FeedbackLines.streak(outcome.streak);
    } else if (completed || praiseTurn) {
      // A random compliment, never the same one two times in a row. A
      // complete equation always gets one. The game selects only a line
      // that it speaks, so the rule applies to the spoken lines.
      line = _lines.pick(FeedbackLines.compliments);
    } else if (helped) {
      line = FeedbackLines.praiseAfterHint;
    }

    for (final equation in outcome.completedLines) {
      lineWaves[equation.line] = ++_tick;
      _emit(GameEventType.equationComplete, {
        'equation': equation.line.id,
        'skill': equation.skillId,
      });
    }
    if (completed) sounds.play(SoundEffect.equationComplete);
    if (highlightedLine != null &&
        puzzle.equationOf(highlightedLine!)!.cells.every((c) => !isOpen(c))) {
      highlightedLine = null;
    }

    if (outcome.streakMilestone) {
      streakTick = ++_tick;
      streakLength = outcome.streak;
      _emit(GameEventType.streak, {'length': outcome.streak});
      sounds.play(
        SoundEffect.streak,
        intensity: streakMilestones.indexOf(outcome.streak) + 1,
      );
    }

    if (outcome.gridComplete) {
      _finishGrid();
      return;
    }
    _save();
    selected = null;
    final next = _nextAfter(cell);
    if (next != null) _select(next, sound: false);
    if (line != null) _say(Utterance([line]));
  }

  void _onWrong(EntryOutcome outcome, Equation source, HintPlan? plan) {
    final skill = source.skillId;
    final cell = outcome.cell;
    wrongEffects[cell] = WrongEffect(++_tick, outcome.value);
    sounds.play(SoundEffect.wrong);
    progress.recordWrong(skill, levelId: _levelIdOf(source));
    _save();
    _emit(GameEventType.cellWrong, {
      'cell': cell.id,
      'skill': skill,
      'value': outcome.value,
      'correct_value': outcome.expected,
      'try': outcome.tryNumber,
    });
    final flow = _flows[cell];
    final problem = plan?.problem(puzzle.solution);

    // A known error gets a targeted nudge, one time for each value
    // (docs/pedagogy/hints.md, section 4.4).
    final nudge = problem == null
        ? null
        : targetedNudge(problem, outcome.value);
    if (nudge != null && (_nudged[cell] ??= {}).add(outcome.value)) {
      final auto = flow?.wrongTry();
      if (auto == HintStage.answer) {
        _struggled(flow!, problem!);
        _giveStage(plan!, flow, auto!);
      } else {
        _emit(GameEventType.hintUsed, {
          'cell': cell.id,
          'step': 'targeted',
          'value': outcome.value,
        });
        _say(Utterance([hintLineText(nudge)]));
      }
      return;
    }

    if (flow != null && plan != null) {
      final auto = flow.wrongTry();
      if (flow.wrongAfterModel == HintFlow.wrongToAnswer) {
        _struggled(flow, problem!);
      }
      if (auto != null) {
        _giveStage(plan, flow, auto, prefix: _lines.pick(FeedbackLines.wrong));
      } else {
        _say(Utterance([_lines.pick(FeedbackLines.wrong)]));
      }
      return;
    }

    if (outcome.offerHint) {
      // The second wrong try gives more help (brief, section 5.8). At L0,
      // the child asks with the hint button.
      final target = planHint(puzzle, _round.open, preferred: cell);
      if (target != null) {
        final level = _fading.levelOf(target.problem(puzzle.solution).family);
        if (level != HintLevel.l0) {
          if (!_needsIntro(() => _autoHint(target))) _autoHint(target);
          return;
        }
      }
    }
    _say(Utterance([_lines.pick(FeedbackLines.wrong)]));
  }

  void _struggled(HintFlow flow, HintProblem problem) {
    if (flow.modelGiven) _fading.struggled(problem.family);
  }

  /// The hint of the second wrong try: the first stage of the level, with
  /// "רוצה רמז? הנה עזרה קטנה."
  void _autoHint(HintPlan plan) {
    final flow = _flowFor(plan);
    _giveStage(plan, flow, flow.firstStage, prefix: FeedbackLines.offerHint);
  }

  /// The hint plan of [cell] if an equation of [cell] has only this open
  /// cell. If not, returns null.
  HintPlan? _planFor(Cell cell) {
    final plan = planHint(puzzle, _round.open, preferred: cell);
    return plan?.cell == cell ? plan : null;
  }

  HintFlow _flowFor(HintPlan plan) => _flows.putIfAbsent(
    plan.cell,
    () => HintFlow(_fading.levelOf(plan.problem(puzzle.solution).family)),
  );

  /// Shows the one-time intro before the first hint. Returns true if the
  /// intro is on the screen; [then] runs after the intro.
  bool _needsIntro(VoidCallback then) {
    if (hintStore.introSeen(profileId)) return false;
    introVisible = true;
    _afterIntro = then;
    return true;
  }

  /// The child skipped the intro or finished it.
  void finishIntro() {
    if (!introVisible) return;
    hintStore.markIntroSeen(profileId);
    introVisible = false;
    final then = _afterIntro;
    _afterIntro = null;
    then?.call();
    notifyListeners();
  }

  /// Gives the next hint stage (the hint button). The next stage comes only
  /// after one more try or a short wait. Before that, the button shows the
  /// current stage again.
  void hint() {
    if (gridComplete) return;
    final plan = planHint(puzzle, _round.open, preferred: selected);
    if (plan == null) return;
    if (_needsIntro(hint)) {
      notifyListeners();
      return;
    }
    final flow = _flowFor(plan);
    switch (flow.request(_clock())) {
      case GiveStage(:final stage):
        _giveStage(plan, flow, stage);
      case RepeatStage(:final stage):
        _repeatStage(plan, stage);
    }
    notifyListeners();
  }

  String _equationText(HintPlan plan) =>
      _lineTokens(plan.equation).map((t) => t ?? '?').join(' ');

  void _giveStage(
    HintPlan plan,
    HintFlow flow,
    HintStage stage, {
    GenderedString? prefix,
  }) {
    final problem = plan.problem(puzzle.solution);
    final lead = <GenderedString>[?prefix];
    if (flow.stage == null) {
      // Stage 0: the game highlights the equation. The line is necessary only
      // if the child did not select the cell.
      if (selected != plan.cell) lead.add(_startLine(plan.equation.line));
      _fading.hintUsed(problem.family);
    }
    if (selected != plan.cell) _select(plan.cell, sound: false);
    highlightedLine = plan.equation.line;
    hintTick = ++_tick;
    sounds.play(SoundEffect.hint);
    flow.give(stage, _clock());
    _round.recordHint(plan.cell, stage);
    progress.recordHint(
      plan.equation.skillId,
      levelId: _levelIdOf(plan.equation),
    );
    _save();
    _emit(GameEventType.hintUsed, {
      'cell': plan.cell.id,
      'step': stage.number,
      'method': problem.method.name,
      'family': problem.family,
      'level': flow.level.name,
    });
    switch (stage) {
      case HintStage.highlight:
      case HintStage.guided:
      case HintStage.nudge:
        _closeHint();
        _say(
          Utterance(
            [...lead, FeedbackLines.hintListen],
            tokens: _lineTokens(plan.equation),
            trailing: [hintLineText(nudgeLine(problem))],
          ),
        );
      case HintStage.model:
        final script = buildHintScript(problem, level: flow.level);
        _scripts[plan.cell] = script;
        _openHint(
          plan,
          HintShow(
            beats: script.beats,
            playId: ++_playId,
            equation: _equationText(plan),
            lead: lead,
          ),
        );
      case HintStage.answer:
        final script =
            _scripts[plan.cell] ?? buildHintScript(problem, level: flow.level);
        _scripts[plan.cell] = script;
        _openHint(
          plan,
          HintShow(
            beats: [script.answerBeat],
            startModel: script.beats.last.model,
            playId: ++_playId,
            equation: _equationText(plan),
            lead: lead,
          ),
        );
    }
  }

  void _repeatStage(HintPlan plan, HintStage stage) {
    if (selected != plan.cell) _select(plan.cell, sound: false);
    highlightedLine = plan.equation.line;
    hintTick = ++_tick;
    if (stage == HintStage.nudge || stage == HintStage.highlight) {
      _say(Utterance([hintLineText(nudgeLine(plan.problem(puzzle.solution)))]));
    } else if (hintShow != null && _hintCell == plan.cell) {
      replayHint();
    }
  }

  void _openHint(HintPlan plan, HintShow show) {
    _hintCell = plan.cell;
    hintShow = show;
    hintPanelOpen = true;
    if (show.lead.isNotEmpty) message = Utterance(show.lead);
  }

  void _closeHint() {
    hintShow = null;
    hintPanelOpen = false;
    _hintCell = null;
  }

  /// Closes the hint panel. The hint stage stays.
  void closeHint() {
    hintPanelOpen = false;
    notifyListeners();
  }

  /// Plays the hint of the panel again from the start.
  void replayHint() {
    final show = hintShow;
    if (show == null) return;
    hintShow = HintShow(
      beats: show.beats,
      startModel: show.startModel,
      playId: ++_playId,
      equation: show.equation,
    );
    hintPanelOpen = true;
    notifyListeners();
  }

  /// The model reached its stop beat: stage 3, the child does the last step.
  void onHintStopped() {
    final cell = _hintCell;
    if (cell == null) return;
    final flow = _flows[cell];
    if (flow == null || flow.stage != HintStage.model) return;
    flow.reachGuided();
    _round.recordHint(cell, HintStage.guided);
    _emit(GameEventType.hintUsed, {
      'cell': cell.id,
      'step': HintStage.guided.number,
    });
  }

  /// The current hint stage of [cell], for the tests.
  HintStage? hintStageOf(Cell cell) => _flows[cell]?.stage;

  /// The tokens of an equation with the values that the child sees. An open
  /// blank gives null.
  List<String?> _lineTokens(Equation equation) =>
      equation.tokens(_round.values);

  /// Reads an equation aloud (a tap on a sign or on "=").
  void readLine(Line line) {
    final equation = puzzle.equationOf(line);
    if (equation == null) return;
    speak(Utterance(const [], tokens: _lineTokens(equation)));
  }

  /// Reads the number of a cell aloud (a long press).
  void readCell(Cell cell) {
    final value = _round.values[cell];
    if (value != null) speak(Utterance(const [], number: value));
  }

  /// Speaks the message of the banner again.
  void repeatMessage() => speak(message);

  void _finishGrid() {
    selected = null;
    highlightedLine = null;
    _closeHint();
    final result = _round.result();
    final made = rules.update(
      _position,
      _gridAnswers,
      maxStep: curriculum.maxStep,
      gridsDone: progress.grids.length,
    );
    decision = made;
    progress.recordGrid(
      GridRecord.fromResult(puzzle.id, result, _clock(), position: made.to),
    );
    // Save the new position at once, so a restart uses it.
    final next = AdaptationRules.levelAt(curriculum, made.to);
    progress.setPosition(made.to, next.id);
    if (made.move != LevelMove.stay) {
      _emit(GameEventType.levelChange, {
        ...made.toJson(),
        'from_level': _level.id,
        'to_level': next.id,
        'move': made.move.name,
        'source': 'rules',
      });
    }
    _save();
    celebrationTick = ++_tick;
    sounds.play(SoundEffect.gridComplete);
    _emit(GameEventType.gridComplete, {
      'grid': puzzle.id,
      ...result.toJson(),
      'stars': progress.stars,
      'next': made.move.name,
      'position': double.parse(made.to.toStringAsFixed(3)),
    });
    _say(
      Utterance([
        _lines.pick(FeedbackLines.gridComplete),
        FeedbackLines.nextGridPrompt,
      ]),
    );
  }

  /// Starts the next grid after a complete grid. The grid uses the new
  /// position of the rules.
  void nextGrid() {
    if (!gridComplete) return;
    var greeting = Utterance([FeedbackLines.newGrid]);
    final made = decision;
    if (made != null) {
      _position = made.to;
      final next = AdaptationRules.levelAt(curriculum, _position);
      if (next.step > _level.step) {
        greeting = Utterance([
          FeedbackLines.levelUp,
          FeedbackLines.fillMissing,
        ]);
      }
      _level = next;
    }
    _startGrid(_seeds.nextInt(1 << 31), greeting);
    notifyListeners();
  }
}
