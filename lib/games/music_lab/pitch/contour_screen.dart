import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_service.dart';
import '../../../core/theme/theme.dart';
import '../../../core/ui/child_text.dart';
import '../logic/adaptive_ladder.dart';
import '../logic/instrument_library.dart';
import '../logic/pitch_record.dart';
import '../logic/pitch_tasks.dart';
import '../music_lab_data.dart';
import '../ui/task_kit.dart';
import 'pitch_attempts.dart';

/// The steps of one question of a pitch task.
enum PitchPhase { listening, answering, correct, wrong }

/// "Up, down, or same?" (level 1, brief, section 13.2.5).
///
/// Three notes play. The child selects one of three pictures: the notes go
/// up, go down, or stay the same. The step between the notes gets smaller
/// with success. After a wrong answer, the notes play again, the correct
/// picture shows, and the child can try again.
class ContourScreen extends StatefulWidget {
  const ContourScreen({
    super.key,
    required this.session,
    required this.instrument,
    this.random,
  });

  final MusicLabSession session;
  final Instrument instrument;
  final Random? random;

  @override
  State<ContourScreen> createState() => _ContourScreenState();
}

class _ContourScreenState extends State<ContourScreen> with MusicTaskMixin {
  static const String _type = 'contour';

  @override
  MusicLabSession get session => widget.session;

  late final Random _random = widget.random ?? Random();
  late final PitchRecord _record = loadPitchRecord(session);
  late final AdaptiveLadder _ladder = AdaptiveLadder(
    steps: session.data.pitch.tasks.contourSteps.length,
    stepUpAfter: session.data.pitch.tasks.stepUpAfter,
    stepDownAfter: session.data.pitch.tasks.stepDownAfter,
    level: _record.taskLevels[_type] ?? 0,
  );
  PitchPhase _phase = PitchPhase.listening;
  Contour _answer = Contour.up;
  List<int> _notes = const [];
  bool _answered = false;
  int? _sounding;
  int _run = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(
      instrument: widget.instrument,
      onStart: () async {
        await say((l10n, g) => l10n.contourIntro(g));
        if (mounted) await _ask();
      },
    );
  }

  Future<void> _ask() async {
    final step = session.data.pitch.tasks.contourSteps[_ladder.level];
    _answer = Contour.values[_random.nextInt(Contour.values.length)];
    _notes = contourNotes(_answer, step, widget.instrument, _random);
    _answered = false;
    await _play(PitchPhase.answering);
  }

  Future<void> _play(PitchPhase after) async {
    final config = session.data.pitch.tasks;
    final run = ++_run;
    // After a wrong answer, the answer stays on the screen.
    setState(
      () => _phase = after == PitchPhase.wrong
          ? PitchPhase.wrong
          : PitchPhase.listening,
    );
    for (var i = 0; i < _notes.length; i++) {
      if (!mounted || run != _run) return;
      setState(() => _sounding = i);
      player.play(
        MidiChannels.child,
        _notes[i],
        session.data.pitch.higherLower.velocity,
        Duration(milliseconds: config.noteMs),
      );
      if (!await wait(Duration(milliseconds: config.noteMs + config.gapMs))) {
        return;
      }
    }
    if (run != _run) return;
    setState(() {
      _sounding = null;
      _phase = after;
    });
    if (after == PitchPhase.answering) startAnswerTimer();
  }

  Future<void> _onAnswer(Contour choice) async {
    if (_phase != PitchPhase.answering) return;
    final correct = choice == _answer;
    var mastered = false;
    var steppedDown = false;
    if (!_answered) {
      _answered = true;
      final difficulty = _ladder.level;
      final step = _ladder.record(correct);
      steppedDown = step.steppedDown;
      _record.taskLevels[_type] = _ladder.level;
      mastered = recordPitchAttempt(
        session,
        _record,
        taskType: _type,
        level: 1,
        difficulty: difficulty,
        correct: correct,
        responseTimeMs: responseTimeMs,
      );
    }
    if (correct) {
      setState(() => _phase = PitchPhase.correct);
      await (mastered
          ? say((l10n, g) => l10n.pitchMasteredLine(g))
          : compliment());
      if (await wait(const Duration(milliseconds: 500))) await _ask();
      return;
    }
    setState(() => _phase = PitchPhase.wrong);
    await say((l10n, g) => l10n.musicListenAgain(g));
    if (!mounted) return;
    if (steppedDown) {
      // An easier step: make the same shape again with the larger step.
      final step = session.data.pitch.tasks.contourSteps[_ladder.level];
      _notes = contourNotes(_answer, step, widget.instrument, _random);
    }
    await _play(PitchPhase.wrong);
  }

  @override
  Widget build(BuildContext context) {
    final reveal = _phase == PitchPhase.wrong || _phase == PitchPhase.correct;
    return TaskScaffold(
      title: (l10n, g) => l10n.taskContour(g),
      session: session,
      popIn: popIn,
      body: Center(child: _Dots(count: 3, sounding: _sounding)),
      buttons: [
        for (final (contour, label) in <(Contour, GenderedString)>[
          (Contour.up, (l10n, g) => l10n.contourUp(g)),
          (Contour.down, (l10n, g) => l10n.contourDown(g)),
          (Contour.same, (l10n, g) => l10n.contourSame(g)),
        ])
          _ContourCard(
            key: Key('contour_${contour.name}'),
            contour: contour,
            label: label,
            enabled: _phase == PitchPhase.answering,
            marked: reveal && contour == _answer,
            onTap: () => _onAnswer(contour),
          ),
        if (_phase == PitchPhase.wrong)
          FeltButton(
            key: const Key('taskRetry'),
            icon: Icons.replay_rounded,
            label: (l10n, g) => l10n.higherLowerRetry(g),
            onTap: () => _play(PitchPhase.answering),
          ),
      ],
    );
  }
}

/// A row of felt dots. The dot that sounds grows.
class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.sounding});

  final int count;
  final int? sounding;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      textDirection: TextDirection.ltr,
      children: [
        for (var i = 0; i < count; i++)
          Padding(
            padding: const EdgeInsets.all(24),
            child: AnimatedScale(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 150),
              scale: sounding == i ? 1.4 : 1,
              child: const Stitched(
                color: Color(0xFFF6C453),
                elevation: 2,
                borderRadius: BorderRadius.all(Radius.circular(40)),
                child: SizedBox(width: 80, height: 80),
              ),
            ),
          ),
      ],
    );
  }
}

/// A card with a picture of a contour (three dots and a line) and a label.
class _ContourCard extends StatelessWidget {
  const _ContourCard({
    super.key,
    required this.contour,
    required this.label,
    required this.enabled,
    required this.marked,
    required this.onTap,
  });

  final Contour contour;
  final GenderedString label;
  final bool enabled;
  final bool marked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Opacity(
      opacity: enabled || marked ? 1 : 0.6,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: Stitched(
          color: marked ? const Color(0xFFA5D6A7) : theme.colorScheme.surface,
          elevation: marked ? 4 : 2,
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 150,
                height: 90,
                child: CustomPaint(painter: ContourPainter(contour)),
              ),
              ChildText(
                label,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Paints three dots that go up, go down, or stay level, with arrows.
class ContourPainter extends CustomPainter {
  const ContourPainter(this.contour);

  final Contour contour;

  @override
  void paint(Canvas canvas, Size size) {
    final ys = switch (contour) {
      Contour.up => [0.8, 0.5, 0.2],
      Contour.down => [0.2, 0.5, 0.8],
      Contour.same => [0.5, 0.5, 0.5],
    };
    final points = [
      for (var i = 0; i < 3; i++)
        Offset(size.width * (0.15 + 0.35 * i), size.height * ys[i]),
    ];
    final line = Paint()
      ..color = const Color(0xFF3B2232)
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(Path()..addPolygon(points, false), line);
    for (final p in points) {
      canvas.drawCircle(
        p,
        size.height * 0.11,
        Paint()..color = const Color(0xFFF6C453),
      );
      canvas.drawCircle(p, size.height * 0.11, line..strokeWidth = 2.5);
    }
  }

  @override
  bool shouldRepaint(ContourPainter oldDelegate) =>
      oldDelegate.contour != contour;
}
