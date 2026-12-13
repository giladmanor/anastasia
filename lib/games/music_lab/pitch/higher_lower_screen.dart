import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_service.dart';
import '../../../core/theme/theme.dart';
import '../../../core/ui/child_text.dart';
import '../logic/higher_lower.dart';
import '../logic/instrument_library.dart';
import '../logic/pitch_record.dart';
import '../music_lab_data.dart';
import '../ui/felt_creatures.dart';
import '../ui/task_kit.dart';
import 'contour_screen.dart' show PitchPhase;
import 'pitch_attempts.dart';

/// The task "Higher or lower?" ("Show it", level 1, brief, section
/// 13.2.5).
///
/// Two notes play on the instrument of the child. The screen shows
/// "first ? second" as a left-to-right run. The child moves a knob on a
/// track. The sign between the notes changes with the knob: "<" (the second
/// note is higher), "=" (the same note), ">" (the second note is lower).
/// Small bar pictures at the stops of the track show the meaning: a short
/// bar is a low note, a tall bar is a high note. The arrow keys also move
/// the knob. "Check" gives the answer.
///
/// The interval gets smaller after correct answers in a row (octave, fifth,
/// third, whole step), and larger after misses in a row. From
/// [HigherLowerConfig.sameFrom], some questions play the same note two
/// times. After the answer, the notes show their height: a bear on a short
/// bar (low), a bird on a tall bar (high), or two chicks (the same). After a
/// wrong answer, both notes play again, and the child can move the knob and
/// check again. Only the first answer counts (the mastery rule counts only
/// questions with two different notes). There is never a harsh sound.
class HigherLowerScreen extends StatefulWidget {
  const HigherLowerScreen({
    super.key,
    required this.session,
    required this.instrument,
    this.task,
  });

  final MusicLabSession session;
  final Instrument instrument;

  /// The task. Tests give a task with a fixed random seed. If null, the
  /// screen makes a task at the saved difficulty.
  final HigherLowerTask? task;

  @override
  State<HigherLowerScreen> createState() => _HigherLowerScreenState();
}

/// The stops of the knob, from left to right.
const List<PitchDirection> _stops = [
  PitchDirection.higher,
  PitchDirection.same,
  PitchDirection.lower,
];

class _HigherLowerScreenState extends State<HigherLowerScreen>
    with MusicTaskMixin {
  @override
  MusicLabSession get session => widget.session;

  late final PitchRecord _record = loadPitchRecord(session);
  late final HigherLowerTask _task =
      widget.task ??
      HigherLowerTask(
        config: session.data.pitch.higherLower,
        instrument: widget.instrument,
        level: _record.level.clamp(
          0,
          session.data.pitch.higherLower.intervals.length - 1,
        ),
      );
  HigherLowerQuestion? _question;
  PitchPhase _phase = PitchPhase.listening;
  bool _answered = false;

  /// The knob: -1 ("<"), 0 ("="), or 1 (">"). Between the stops while the
  /// child drags it.
  double _knob = 0;
  bool _moved = false;

  /// The note that sounds now: 0 (the first), 1 (the second), or null.
  int? _sounding;
  int _run = 0;
  final FocusNode _focus = FocusNode(debugLabel: 'higherLowerKnob');

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(
      instrument: widget.instrument,
      onStart: () async {
        _focus.requestFocus();
        await say((l10n, g) => l10n.higherLowerIntro(g));
        if (mounted) await _ask();
      },
    );
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  PitchDirection get _choice => _stops[_knob.round() + 1];

  Future<void> _ask() async {
    _question = _task.next();
    _answered = false;
    _knob = 0;
    _moved = false;
    await _playBoth(PitchPhase.answering);
  }

  /// Plays the two notes, then goes to [after].
  Future<void> _playBoth(PitchPhase after) async {
    final q = _question;
    if (q == null || !mounted) return;
    final run = ++_run;
    final config = session.data.pitch.higherLower;
    final length = Duration(milliseconds: config.noteMs);
    setState(() {
      if (after == PitchPhase.answering) _phase = PitchPhase.listening;
    });
    for (final (index, note) in [(0, q.first), (1, q.second)]) {
      if (!mounted || run != _run) return;
      setState(() => _sounding = index);
      player.play(MidiChannels.child, note, config.velocity, length);
      if (!await wait(length)) return;
      if (run != _run) return;
      setState(() => _sounding = null);
      if (index == 0 && !await wait(Duration(milliseconds: config.gapMs))) {
        return;
      }
    }
    if (run != _run) return;
    setState(() => _phase = after);
    if (after == PitchPhase.answering && !_answered) startAnswerTimer();
  }

  bool get _canMove =>
      _phase == PitchPhase.answering || _phase == PitchPhase.wrong;

  void _moveTo(double value, {bool snap = false}) {
    if (!_canMove) return;
    final before = _knob.round();
    setState(() {
      _knob = snap ? value.roundToDouble() : value.clamp(-1.0, 1.0);
      _moved = true;
    });
    if (snap && _knob.round() != before) _speakChoice();
  }

  void _speakChoice() {
    final GenderedString line = switch (_choice) {
      PitchDirection.higher => (l10n, g) => l10n.higherLowerHigher(g),
      PitchDirection.same => (l10n, g) => l10n.higherLowerSame(g),
      PitchDirection.lower => (l10n, g) => l10n.higherLowerLower(g),
    };
    say(line);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowLeft) {
      _moveTo((_knob.round() - 1).clamp(-1, 1).toDouble(), snap: true);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      _moveTo((_knob.round() + 1).clamp(-1, 1).toDouble(), snap: true);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space) {
      _check();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _check() async {
    final q = _question;
    if (q == null || !_canMove) return;
    if (!_moved) {
      await say((l10n, g) => l10n.higherLowerMoveKnob(g));
      return;
    }
    final answer = _choice;
    final correct = q.answer == answer;
    if (_phase == PitchPhase.wrong) {
      // A second try after a wrong answer. It does not count again.
      if (correct) {
        setState(() => _phase = PitchPhase.correct);
        await compliment();
        if (await wait(const Duration(milliseconds: 500))) await _ask();
      } else {
        await say((l10n, g) => l10n.higherLowerWrong(g));
        await _playBoth(PitchPhase.wrong);
      }
      return;
    }
    HigherLowerOutcome? outcome;
    var masteredNow = false;
    if (!_answered) {
      _answered = true;
      final difficulty = _task.level;
      outcome = _task.answer(q, answer);
      // A question with the same note two times does not count for the
      // mastery rule (the rule is about the size of the interval).
      if (q.interval > 0) _record.recordAnswer(q.interval, outcome.correct);
      _record.level = _task.level;
      masteredNow = recordPitchAttempt(
        session,
        _record,
        taskType: 'higher_lower',
        level: 1,
        difficulty: difficulty,
        correct: outcome.correct,
        responseTimeMs: responseTimeMs,
      );
    }
    if (correct) {
      setState(() => _phase = PitchPhase.correct);
      if (masteredNow) {
        await say((l10n, g) => l10n.pitchMasteredLine(g));
      } else if (outcome?.steppedUp ?? false) {
        await say((l10n, g) => l10n.higherLowerHarder(g));
      } else {
        await compliment();
      }
      if (await wait(const Duration(milliseconds: 500))) await _ask();
      return;
    }
    setState(() => _phase = PitchPhase.wrong);
    await say((l10n, g) => l10n.higherLowerWrong(g));
    if (!mounted) return;
    await _playBoth(PitchPhase.wrong);
    if (outcome?.replayDemo ?? false) {
      await say((l10n, g) => l10n.higherLowerEasier(g));
      await _demo();
    }
  }

  /// The demonstration again: a note that goes up, then a note that goes
  /// down.
  Future<void> _demo() async {
    final q = _question;
    if (q == null || !mounted) return;
    final config = session.data.pitch.higherLower;
    final low = q.first < q.second ? q.first : q.second;
    final high = low + _task.interval;
    await player.sequence(
      MidiChannels.child,
      [low, high, high, low],
      config.velocity,
      length: Duration(milliseconds: config.noteMs),
      gap: Duration(milliseconds: config.gapMs),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _question;
    final reveal =
        q != null &&
        (_phase == PitchPhase.correct || _phase == PitchPhase.wrong);
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: TaskScaffold(
        title: (l10n, g) => l10n.taskHigherLower(g),
        session: session,
        popIn: popIn,
        body: Directionality(
          // The first note is on the left, as in a melody on paper. The
          // knob and the sign are also left to right.
          textDirection: TextDirection.ltr,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 8),
            child: Column(
              children: [
                Expanded(
                  child: _Comparison(
                    question: q,
                    sounding: _sounding,
                    reveal: reveal,
                    knob: _knob,
                  ),
                ),
                const SizedBox(height: 12),
                _KnobTrack(
                  value: _knob,
                  enabled: _canMove,
                  marked: reveal ? q.answer : null,
                  onChanged: (v) => _moveTo(v),
                  onDone: () => _moveTo(_knob, snap: true),
                  onStop: (v) => _moveTo(v, snap: true),
                ),
              ],
            ),
          ),
        ),
        buttons: [
          FeltButton(
            key: const Key('higherLowerCheck'),
            icon: Icons.check_rounded,
            label: (l10n, g) => l10n.higherLowerCheck(g),
            enabled: _canMove,
            onTap: _check,
          ),
          FeltButton(
            key: const Key('higherLowerReplay'),
            icon: Icons.volume_up_rounded,
            label: (l10n, g) => l10n.higherLowerReplay(g),
            big: false,
            enabled: _canMove,
            onTap: () => _playBoth(_phase),
          ),
        ],
      ),
    );
  }
}

/// The two notes and the sign between them: "first ? second", left to
/// right.
class _Comparison extends StatelessWidget {
  const _Comparison({
    required this.question,
    required this.sounding,
    required this.reveal,
    required this.knob,
  });

  final HigherLowerQuestion? question;
  final int? sounding;
  final bool reveal;
  final double knob;

  @override
  Widget build(BuildContext context) {
    final q = question;
    return LayoutBuilder(
      builder: (context, box) {
        final size = (box.maxHeight * 0.9).clamp(60.0, 260.0);
        double? heightOf(int index) {
          if (!reveal || q == null) return null;
          final note = index == 0 ? q.first : q.second;
          final other = index == 0 ? q.second : q.first;
          if (note == other) return 0.55;
          return note > other ? 0.9 : 0.35;
        }

        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _NoteColumn(
              key: const Key('pitchNote_0'),
              size: size,
              sounding: sounding == 0,
              height: heightOf(0),
              creature: _creatureOf(q, 0),
            ),
            SizedBox(
              width: size * 0.7,
              height: size,
              child: CustomPaint(
                key: const Key('higherLowerSign'),
                painter: SignPainter(knob),
              ),
            ),
            _NoteColumn(
              key: const Key('pitchNote_1'),
              size: size,
              sounding: sounding == 1,
              height: heightOf(1),
              creature: _creatureOf(q, 1),
            ),
          ],
        );
      },
    );
  }

  Creature _creatureOf(HigherLowerQuestion? q, int index) {
    if (q == null || q.first == q.second) return Creature.chick;
    final note = index == 0 ? q.first : q.second;
    final other = index == 0 ? q.second : q.first;
    return note > other ? Creature.bird : Creature.bear;
  }
}

/// One note: a felt dot that grows while it sounds. After the answer, a bar
/// with the height of the note and an animal on it.
class _NoteColumn extends StatelessWidget {
  const _NoteColumn({
    super.key,
    required this.size,
    required this.sounding,
    required this.height,
    required this.creature,
  });

  final double size;
  final bool sounding;

  /// The height of the bar (a part of [size]), or null before the answer.
  final double? height;
  final Creature creature;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 250);
    final h = height;
    return SizedBox(
      width: size * 0.7,
      height: size,
      child: h == null
          ? Center(
              child: AnimatedScale(
                duration: duration,
                scale: sounding ? 1.3 : 1,
                child: Stitched(
                  color: const Color(0xFFF6C453),
                  elevation: sounding ? 4 : 2,
                  borderRadius: BorderRadius.circular(size),
                  child: SizedBox.square(dimension: size * 0.4),
                ),
              ),
            )
          : Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                AnimatedScale(
                  duration: duration,
                  scale: sounding ? 1.2 : 1,
                  child: CreatureView(creature, size: size * 0.3),
                ),
                AnimatedContainer(
                  duration: duration,
                  width: size * 0.4,
                  height: (size * 0.65) * h,
                  child: const Stitched(
                    color: Color(0xFF90CAF9),
                    elevation: 2,
                    child: SizedBox.expand(),
                  ),
                ),
              ],
            ),
    );
  }
}

/// Paints a sign that changes with [knob]: "<" at -1, "=" at 0, ">" at 1.
/// The two lines move between the shapes.
class SignPainter extends CustomPainter {
  const SignPainter(this.knob);

  final double knob;

  @override
  void paint(Canvas canvas, Size size) {
    final t = knob.clamp(-1.0, 1.0);
    final half = size.height * 0.22;
    const equal = 0.4;
    double lerp(double a, double b, double x) => a + (b - a) * x;
    // The half gap at the left end and at the right end.
    final left = t <= 0
        ? lerp(0, equal * half, t + 1)
        : lerp(equal * half, half, t);
    final right = t <= 0
        ? lerp(half, equal * half, t + 1)
        : lerp(equal * half, 0, t);
    final mid = size.height / 2;
    final x0 = size.width * 0.2;
    final x1 = size.width * 0.8;
    final paint = Paint()
      ..color = const Color(0xFF3B2232)
      ..strokeWidth = size.width * 0.09
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(x0, mid - left), Offset(x1, mid - right), paint);
    canvas.drawLine(Offset(x0, mid + left), Offset(x1, mid + right), paint);
  }

  @override
  bool shouldRepaint(SignPainter oldDelegate) => oldDelegate.knob != knob;
}

/// The track with the knob and three stops. Each stop shows two small bars:
/// short then tall ("<", the second note is higher), equal ("="), and tall
/// then short (">", the second note is lower).
class _KnobTrack extends StatelessWidget {
  const _KnobTrack({
    required this.value,
    required this.enabled,
    required this.marked,
    required this.onChanged,
    required this.onDone,
    required this.onStop,
  });

  final double value;
  final bool enabled;

  /// The correct stop after the answer, or null.
  final PitchDirection? marked;
  final ValueChanged<double> onChanged;
  final VoidCallback onDone;
  final ValueChanged<double> onStop;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth.clamp(200.0, 640.0);
        const knob = 64.0;
        // The stops are wider than the knob: keep them inside the track.
        const inset = 44.0;
        final travel = width - 2 * inset;
        // The center of the knob at the value [v].
        double xOf(double v) => inset + (v + 1) / 2 * travel;
        double valueAt(double x) => (x - inset) / travel * 2 - 1;
        return Center(
          child: Opacity(
            opacity: enabled ? 1 : 0.6,
            child: SizedBox(
              width: width,
              height: 150,
              child: GestureDetector(
                key: const Key('higherLowerTrack'),
                behavior: HitTestBehavior.opaque,
                onHorizontalDragUpdate: enabled
                    ? (d) => onChanged(valueAt(d.localPosition.dx))
                    : null,
                onHorizontalDragEnd: enabled ? (_) => onDone() : null,
                onTapUp: enabled
                    ? (d) => onStop(valueAt(d.localPosition.dx))
                    : null,
                child: Stack(
                  children: [
                    for (var i = 0; i < 3; i++)
                      Positioned(
                        left: xOf(i - 1.0) - 40,
                        top: 0,
                        width: 80,
                        height: 62,
                        child: Stitched(
                          key: Key('higherLowerStop_${_stops[i].name}'),
                          color: marked == _stops[i]
                              ? const Color(0xFFA5D6A7)
                              : theme.colorScheme.surface,
                          elevation: marked == _stops[i] ? 4 : 1.5,
                          padding: const EdgeInsets.all(8),
                          child: CustomPaint(painter: _BarsPainter(_stops[i])),
                        ),
                      ),
                    Positioned(
                      left: inset,
                      right: inset,
                      top: 100,
                      height: 14,
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFFBCAAA4),
                          borderRadius: BorderRadius.circular(7),
                        ),
                      ),
                    ),
                    AnimatedPositioned(
                      key: const Key('higherLowerKnob'),
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 90),
                      left: xOf(value) - knob / 2,
                      top: 75,
                      width: knob,
                      height: knob,
                      child: Stitched(
                        color: const Color(0xFFF48FB1),
                        elevation: 4,
                        borderRadius: BorderRadius.circular(knob / 2),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Two small bars: the first note and the second note.
class _BarsPainter extends CustomPainter {
  const _BarsPainter(this.direction);

  final PitchDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final (a, b) = switch (direction) {
      PitchDirection.higher => (0.4, 1.0),
      PitchDirection.same => (0.7, 0.7),
      PitchDirection.lower => (1.0, 0.4),
    };
    final paint = Paint()..color = const Color(0xFF64B5F6);
    final w = size.width * 0.3;
    for (final (i, h) in [(0, a), (1, b)]) {
      final left = size.width * (i == 0 ? 0.12 : 0.58);
      canvas.drawRRect(
        RRect.fromLTRBR(
          left,
          size.height * (1 - h),
          left + w,
          size.height,
          const Radius.circular(4),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter oldDelegate) =>
      oldDelegate.direction != direction;
}
