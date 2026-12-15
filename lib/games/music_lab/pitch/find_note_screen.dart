import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_service.dart';
import '../logic/adaptive_ladder.dart';
import '../logic/instrument_library.dart';
import '../logic/pitch_record.dart';
import '../logic/staircase.dart';
import '../music_lab_data.dart';
import '../ui/stairs_view.dart';
import '../ui/task_kit.dart';
import 'contour_screen.dart' show PitchPhase;
import 'pitch_attempts.dart';

/// "Find my note" (level 2, brief, section 13.2.5).
///
/// A target note plays. The child taps a step of the staircase. The step
/// sounds at once, and the tap is the answer: one tap for each try. The
/// correct step gets a ring and the character jumps on it. After a wrong
/// step, an arrow on the step shows if the target is higher or lower, the
/// voice says it, and the target plays again. The child can tap again at
/// once. "Hear again" plays the target at any time. The number of steps
/// that the child can select grows with success, in the Kodály order: sol
/// and mi, then la, then do, then the pentatonic scale, then all the steps
/// (`find_steps` in the data). Each step that the child can select shows
/// the name of its note, and the voice says the name after a correct tap.
/// Only the first tap of a question counts. A correct first tap is a
/// passed level 2 task (the mastery rule).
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
    steps: session.data.pitch.tasks.findSteps.length,
    stepUpAfter: session.data.pitch.tasks.stepUpAfter,
    stepDownAfter: session.data.pitch.tasks.stepDownAfter,
    level: _record.taskLevels[_type] ?? 0,
  );
  late final List<String> _names = session.data.pitch.staircase.names;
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

  /// The last wrong step and true if the target is higher than it.
  (int, bool)? _hint;
  int _hints = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(
      instrument: widget.instrument,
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
    _choices = [
      for (final step in session.data.pitch.tasks.findSteps[_ladder.level])
        if (step < _stairs.stepCount) step,
    ];
    _target = _choices[_random.nextInt(_choices.length)];
    _selected = null;
    _ring = null;
    _hint = null;
    _answered = false;
    await _playTarget();
  }

  Future<void> _playTarget() async {
    setState(() => _phase = PitchPhase.listening);
    _note(_target);
    if (!await wait(_length + const Duration(milliseconds: 200))) return;
    setState(() => _phase = PitchPhase.answering);
    if (!_answered) startAnswerTimer();
  }

  /// Plays the target again. The child can tap a step at once.
  void _replay() {
    if (_phase != PitchPhase.answering) return;
    _note(_target);
  }

  Future<void> _onStep(int step) async {
    if (_phase != PitchPhase.answering) return;
    _note(step);
    final correct = step == _target;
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
        _selected = step;
        _ring = _target;
        _hint = null;
      });
      final name = session.data.pitch.staircase.nameOf(_stairs.steps[step]);
      await (mastered
          ? say((l10n, g) => l10n.pitchMasteredLine(g))
          : name != null
          ? say((l10n, g) => l10n.findNoteNamed(g, name))
          : compliment());
      if (await wait(const Duration(milliseconds: 500))) await _ask();
      return;
    }
    final higher = _target > step;
    final hint = ++_hints;
    setState(() {
      _selected = step;
      _hint = (step, higher);
    });
    await say(
      higher
          ? (l10n, g) => l10n.findNoteHigher(g)
          : (l10n, g) => l10n.findNoteLower(g),
    );
    // Play the target again, if the child did not tap again meanwhile.
    if (!mounted || hint != _hints || _phase != PitchPhase.answering) return;
    if (await wait(const Duration(milliseconds: 150)) &&
        hint == _hints &&
        _phase == PitchPhase.answering) {
      _note(_target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hint = _hint;
    return TaskScaffold(
      title: (l10n, g) => l10n.taskFindNote(g),
      session: session,
      popIn: popIn,
      body: Padding(
        padding: const EdgeInsets.fromLTRB(48, 24, 48, 8),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: StairsView(
            stepCount: _stairs.stepCount,
            position: _selected,
            enabled: _choices.toSet(),
            highlight: _ring,
            // The names of the notes that the child can select (Kodály:
            // the child connects the sound to its name).
            labels: {
              for (final step in _choices)
                if (_names.length > step) step: _names[step],
            },
            // An arrow on the last wrong step: the target is higher (up)
            // or lower (down).
            marks: hint == null
                ? const {}
                : {
                    hint.$1: hint.$2
                        ? Icons.arrow_upward_rounded
                        : Icons.arrow_downward_rounded,
                  },
            onStep: _onStep,
          ),
        ),
      ),
      buttons: [
        FeltButton(
          key: const Key('findReplay'),
          icon: Icons.hearing_rounded,
          label: (l10n, g) => l10n.higherLowerReplay(g),
          enabled: _phase == PitchPhase.answering,
          onPointerDown: true,
          onTap: _replay,
        ),
      ],
    );
  }
}
