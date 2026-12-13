import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_service.dart';
import '../logic/adaptive_ladder.dart';
import '../logic/instrument_library.dart';
import '../logic/pitch_record.dart';
import '../logic/pitch_tasks.dart';
import '../logic/staircase.dart';
import '../music_lab_data.dart';
import '../ui/stairs_view.dart';
import '../ui/task_kit.dart';
import 'contour_screen.dart' show PitchPhase;
import 'pitch_attempts.dart';

/// "Find my note" (level 2, brief, section 13.2.5).
///
/// A target note plays. The child taps the steps of the staircase to hear
/// them, then presses "This is it!". The number of steps that the child can
/// select grows with success. A correct first answer is a passed level 2
/// task (the mastery rule). After a wrong answer, the voice says if the
/// target is higher or lower, the chosen note and the target play, and the
/// target step shows a ring.
class FindNoteScreen extends StatefulWidget {
  const FindNoteScreen({
    super.key,
    required this.session,
    required this.instrument,
    this.random,
  });

  final MusicLabSession session;
  final Instrument instrument;
  final Random? random;

  @override
  State<FindNoteScreen> createState() => _FindNoteScreenState();
}

class _FindNoteScreenState extends State<FindNoteScreen> with MusicTaskMixin {
  static const String _type = 'find_note';

  @override
  MusicLabSession get session => widget.session;

  late final Random _random = widget.random ?? Random();
  late final PitchRecord _record = loadPitchRecord(session);
  late final AdaptiveLadder _ladder = AdaptiveLadder(
    steps: session.data.pitch.tasks.findChoices.length,
    stepUpAfter: session.data.pitch.tasks.stepUpAfter,
    stepDownAfter: session.data.pitch.tasks.stepDownAfter,
    level: _record.taskLevels[_type] ?? 0,
  );
  late final Staircase _stairs = Staircase.forInstrument(
    session.data.pitch.staircase,
    widget.instrument,
  );
  PitchPhase _phase = PitchPhase.listening;
  List<int> _choices = const [];
  int _target = 0;
  int? _selected;
  int? _ring;
  bool _answered = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(
      program: widget.instrument.midiProgram,
      onStart: () async {
        await say((l10n, g) => l10n.findNoteIntro(g));
        if (mounted) await _ask();
      },
    );
  }

  Duration get _length =>
      Duration(milliseconds: session.data.pitch.staircase.noteMs);

  void _note(int step) => player.play(
    MidiChannels.child,
    _stairs.noteOf(step),
    session.data.pitch.staircase.velocity,
    _length,
  );

  Future<void> _ask() async {
    _choices = findChoices(
      session.data.pitch.tasks.findChoices[_ladder.level],
      _stairs.stepCount,
    );
    _target = _choices[_random.nextInt(_choices.length)];
    _selected = null;
    _ring = null;
    _answered = false;
    await _playTarget();
  }

  Future<void> _playTarget() async {
    setState(() => _phase = PitchPhase.listening);
    _note(_target);
    if (!await wait(_length + const Duration(milliseconds: 200))) return;
    setState(() => _phase = PitchPhase.answering);
    startAnswerTimer();
  }

  void _onStep(int step) {
    if (_phase != PitchPhase.answering) return;
    _note(step);
    setState(() => _selected = step);
  }

  Future<void> _submit() async {
    final selected = _selected;
    if (_phase != PitchPhase.answering || selected == null) return;
    final correct = selected == _target;
    var mastered = false;
    if (!_answered) {
      _answered = true;
      final difficulty = _ladder.level;
      _ladder.record(correct);
      _record.taskLevels[_type] = _ladder.level;
      if (correct) _record.l2Passed++;
      mastered = recordPitchAttempt(
        session,
        _record,
        taskType: _type,
        level: 2,
        difficulty: difficulty,
        correct: correct,
        responseTimeMs: responseTimeMs,
      );
    }
    if (correct) {
      setState(() {
        _phase = PitchPhase.correct;
        _ring = _target;
      });
      await (mastered
          ? say((l10n, g) => l10n.pitchMasteredLine(g))
          : compliment());
      if (await wait(const Duration(milliseconds: 500))) await _ask();
      return;
    }
    setState(() => _phase = PitchPhase.wrong);
    await say(
      _target > selected
          ? (l10n, g) => l10n.findNoteHigher(g)
          : (l10n, g) => l10n.findNoteLower(g),
    );
    if (!mounted) return;
    // Play the chosen note, then the target, with a ring on the target.
    _note(selected);
    if (!await wait(_length + const Duration(milliseconds: 200))) return;
    setState(() => _ring = _target);
    _note(_target);
    await wait(_length);
  }

  @override
  Widget build(BuildContext context) {
    return TaskScaffold(
      title: (l10n, g) => l10n.taskFindNote(g),
      session: session,
      body: Padding(
        padding: const EdgeInsets.fromLTRB(48, 24, 48, 8),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: StairsView(
            stepCount: _stairs.stepCount,
            position: _selected,
            enabled: _choices.toSet(),
            highlight: _ring,
            onStep: _onStep,
          ),
        ),
      ),
      buttons: [
        FeltButton(
          key: const Key('findReplay'),
          icon: Icons.volume_up_rounded,
          label: (l10n, g) => l10n.higherLowerReplay(g),
          enabled: _phase == PitchPhase.answering,
          onTap: _playTarget,
        ),
        if (_phase == PitchPhase.wrong)
          FeltButton(
            key: const Key('taskRetry'),
            icon: Icons.replay_rounded,
            label: (l10n, g) => l10n.higherLowerRetry(g),
            onTap: () {
              setState(() => _ring = null);
              _playTarget();
            },
          )
        else
          FeltButton(
            key: const Key('findSubmit'),
            icon: Icons.check_rounded,
            label: (l10n, g) => l10n.findNoteSubmit(g),
            enabled: _phase == PitchPhase.answering && _selected != null,
            onTap: _submit,
          ),
      ],
    );
  }
}
