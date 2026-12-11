import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../core/adapt/grid_result.dart';
import '../../../core/adapt/level_rules.dart';
import '../../../core/audio/sound_effects.dart';
import '../../../core/curriculum/curriculum.dart';
import '../../../core/events/game_events.dart';
import '../../../core/ui/child_text.dart';
import '../logic/cross_math_settings.dart';
import '../logic/generator.dart';
import '../logic/hints.dart';
import '../logic/puzzle.dart';
import '../logic/round.dart';
import 'feedback_lines.dart';

/// The ID of game 1 in the game events.
const String crossMathGameId = 'cross_math';

/// A text for the voice and the message banner.
class Utterance {
  const Utterance(this.lines, {this.tokens, this.number});

  /// The child text lines, in order.
  final List<GenderedString> lines;

  /// An expression to show and to read after the lines. A null token is a
  /// blank ("כמה").
  final List<String?>? tokens;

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
class CrossMathController extends ChangeNotifier {
  CrossMathController({
    required this.curriculum,
    required Level startLevel,
    required int seed,
    required this.speak,
    required this.profileId,
    this.sounds = const SilentSoundEffects(),
    this.bus,
    this.rules = const LevelRules(),
    Random? random,
    DateTime Function()? clock,
  }) : _generator = PuzzleGenerator(curriculum),
       _seeds = Random(seed),
       _lines = LinePicker(random ?? Random(seed)),
       _clock = clock ?? DateTime.now,
       _level = startLevel {
    _startGrid(seed, Utterance([FeedbackLines.fillMissing]));
  }

  final Curriculum curriculum;
  final void Function(Utterance utterance) speak;
  final String profileId;
  final SoundEffects sounds;
  final GameEventBus? bus;
  final LevelRules rules;
  final PuzzleGenerator _generator;
  final Random _seeds;
  final LinePicker _lines;
  final DateTime Function() _clock;

  Level _level;
  late CrossMathSettings _settings;
  late CrossMathRound _round;
  final List<GridResult> _history = [];
  int _tick = 0;
  int _correctCount = 0;
  DateTime? _selectedAt;

  Level get level => _level;
  CrossMathSettings get settings => _settings;
  CrossMathRound get round => _round;
  Puzzle get puzzle => _round.puzzle;

  /// The selected blank cell, or null.
  Cell? selected;

  /// The digits that the child typed in the selected cell.
  String typed = '';

  /// The line that a hint highlights, or null.
  Line? highlightedLine;

  /// The helper expression of hint step 3, or null.
  List<String?>? helperTokens;

  /// The first digit that hint step 4 shows in a cell.
  final Map<Cell, String> firstDigits = {};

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

  /// The stars of the session: one for each complete grid.
  int stars = 0;

  /// The level decision after the last complete grid.
  LevelMove? nextMove;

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

  void _say(Utterance utterance) {
    message = utterance;
    speak(utterance);
  }

  void _startGrid(int seed, Utterance greeting) {
    _settings = CrossMathSettings.of(_level);
    _round = CrossMathRound(
      _generator.generate(_level, seed, settings: _settings),
      clock: _clock,
    );
    selected = null;
    typed = '';
    highlightedLine = null;
    helperTokens = null;
    firstDigits.clear();
    correctTicks.clear();
    wrongEffects.clear();
    lineWaves.clear();
    starredCells.clear();
    nextMove = null;
    _emit(GameEventType.gridStart, {
      'grid': puzzle.id,
      'level': _level.id,
      'equations': puzzle.equations.length,
      'skills': [for (final e in puzzle.equations) e.skillId],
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
    final outcome = _round.enter(cell, int.parse(typed));
    typed = '';
    final skill = puzzle.equationsOf(cell).first.skillId;
    _emit(GameEventType.gridAnswer, {
      'correct': outcome.correct,
      'expression': outcome.expression,
      'cell': cell.id,
      'try': outcome.tryNumber,
    });
    if (outcome.correct) {
      _onCorrect(outcome, skill);
    } else {
      _onWrong(outcome, skill);
    }
    notifyListeners();
  }

  void _onCorrect(EntryOutcome outcome, String skill) {
    final cell = outcome.cell;
    final seconds = _selectedAt == null
        ? 0
        : _clock().difference(_selectedAt!).inMilliseconds / 1000;
    correctTicks[cell] = ++_tick;
    firstDigits.remove(cell);
    if (outcome.afterHint) starredCells.add(cell);
    sounds.play(SoundEffect.correct);
    _emit(GameEventType.cellCorrect, {
      'cell': cell.id,
      'skill': skill,
      'try': outcome.tryNumber,
      'seconds': seconds,
    });

    GenderedString? line;
    if (outcome.afterHint || outcome.tryNumber > 1) {
      line = FeedbackLines.praiseAfterHint;
    } else if (_correctCount++ % 2 == 0) {
      // Not every correct cell gets a voice line, to keep it fresh.
      line = _lines.pick(FeedbackLines.praise);
    }

    for (final equation in outcome.completedLines) {
      lineWaves[equation.line] = ++_tick;
      _emit(GameEventType.equationComplete, {
        'equation': equation.line.id,
        'skill': equation.skillId,
      });
      line = FeedbackLines.equationComplete;
    }
    if (outcome.completedLines.isNotEmpty) {
      sounds.play(SoundEffect.equationComplete);
    }
    if (highlightedLine != null &&
        puzzle.equationOf(highlightedLine!)!.cells.every((c) => !isOpen(c))) {
      highlightedLine = null;
    }
    helperTokens = null;

    if (outcome.streakMilestone) {
      streakTick = ++_tick;
      streakLength = outcome.streak;
      _emit(GameEventType.streak, {'length': outcome.streak});
      sounds.play(
        SoundEffect.streak,
        intensity: streakMilestones.indexOf(outcome.streak) + 1,
      );
      line = FeedbackLines.streak(outcome.streak);
    }

    if (outcome.gridComplete) {
      _finishGrid();
      return;
    }
    selected = null;
    final next = _nextAfter(cell);
    if (next != null) _select(next, sound: false);
    if (line != null) _say(Utterance([line]));
  }

  void _onWrong(EntryOutcome outcome, String skill) {
    final cell = outcome.cell;
    wrongEffects[cell] = WrongEffect(++_tick, outcome.value);
    sounds.play(SoundEffect.wrong);
    _emit(GameEventType.cellWrong, {
      'cell': cell.id,
      'skill': skill,
      'value': outcome.value,
      'correct_value': outcome.expected,
      'try': outcome.tryNumber,
    });
    if (outcome.offerHint) {
      // The second wrong try gives more help (brief, section 5.8).
      _giveHint(prefix: FeedbackLines.offerHint);
    } else {
      _say(Utterance([_lines.pick(FeedbackLines.wrong)]));
    }
  }

  /// Gives the next hint step (the hint button).
  void hint() {
    if (gridComplete) return;
    _giveHint();
    notifyListeners();
  }

  void _giveHint({GenderedString? prefix}) {
    final given = _round.nextHint(selected: selected);
    if (given == null) return;
    final plan = given.plan;
    if (selected != plan.cell) _select(plan.cell, sound: false);
    highlightedLine = plan.equation.line;
    hintTick = ++_tick;
    sounds.play(SoundEffect.hint);
    _emit(GameEventType.hintUsed, {
      'cell': plan.cell.id,
      'step': given.step.number,
    });
    final lines = <GenderedString>[?prefix];
    List<String?>? tokens;
    switch (given.step) {
      case HintStep.highlight:
        lines.add(_startLine(plan.equation.line));
      case HintStep.read:
        lines.add(FeedbackLines.hintListen);
        tokens = _lineTokens(plan.equation);
      case HintStep.helper:
        helperTokens = plan.helperTokens(_round.values);
        lines.add(FeedbackLines.hintHelper);
        tokens = helperTokens;
      case HintStep.firstDigit:
        firstDigits[plan.cell] = plan.firstDigit;
        lines.add(FeedbackLines.hintFirstDigit(plan.firstDigit));
    }
    _say(Utterance(lines, tokens: tokens));
  }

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
    helperTokens = null;
    final result = _round.result();
    _history.add(result);
    nextMove = rules.decide(_history);
    stars++;
    celebrationTick = ++_tick;
    sounds.play(SoundEffect.gridComplete);
    _emit(GameEventType.gridComplete, {
      'grid': puzzle.id,
      ...result.toJson(),
      'next': nextMove!.name,
    });
    _say(
      Utterance([
        _lines.pick(FeedbackLines.gridComplete),
        FeedbackLines.nextGridPrompt,
      ]),
    );
  }

  /// Starts the next grid after a complete grid. The level moves by the
  /// decision of the rules.
  void nextGrid() {
    if (!gridComplete) return;
    final move = nextMove ?? LevelMove.stay;
    var greeting = Utterance([FeedbackLines.newGrid]);
    if (move != LevelMove.stay) {
      final next = curriculum.neighbour(_level, move.direction);
      if (next.id != _level.id) {
        _level = next;
        _history.clear();
        if (move == LevelMove.up) {
          greeting = Utterance([
            FeedbackLines.levelUp,
            FeedbackLines.fillMissing,
          ]);
        }
      }
    }
    _startGrid(_seeds.nextInt(1 << 31), greeting);
    notifyListeners();
  }
}
