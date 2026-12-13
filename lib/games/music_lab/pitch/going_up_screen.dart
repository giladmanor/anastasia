import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_service.dart';
import '../logic/instrument_library.dart';
import '../logic/pitch_record.dart';
import '../logic/pitch_tasks.dart';
import '../logic/staircase.dart';
import '../music_lab_data.dart';
import '../ui/stairs_view.dart';
import '../ui/task_kit.dart';
import 'contour_screen.dart' show PitchPhase;
import 'pitch_attempts.dart';

/// "Make a going-up tune" (level 3, brief, section 13.2.5).
///
/// The child taps steps of the staircase to make a tune of four notes.
/// The number of each note shows on its step. "Done!" plays the tune and
/// checks that each note is higher than the note before it. If a note
/// does not go up, its step shows a ring, and the child can change the
/// tune.
class GoingUpScreen extends StatefulWidget {
  const GoingUpScreen({
    super.key,
    required this.session,
    required this.instrument,
  });

  final MusicLabSession session;
  final Instrument instrument;

  @override
  State<GoingUpScreen> createState() => _GoingUpScreenState();
}

class _GoingUpScreenState extends State<GoingUpScreen> with MusicTaskMixin {
  static const String _type = 'going_up';

  @override
  MusicLabSession get session => widget.session;

  late final PitchRecord _record = loadPitchRecord(session);
  late final Staircase _stairs = Staircase.forInstrument(
    session.data.pitch.staircase,
    widget.instrument,
  );
  final List<int> _tune = [];
  PitchPhase _phase = PitchPhase.answering;
  int? _ring;
  bool _answered = false;

  int get _length => session.data.pitch.tasks.tuneNotes;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(
      program: widget.instrument.midiProgram,
      onStart: () async {
        await say((l10n, g) => l10n.tuneIntro(g, _length));
        startAnswerTimer();
      },
    );
  }

  Duration get _noteLength =>
      Duration(milliseconds: session.data.pitch.staircase.noteMs);

  void _onStep(int step) {
    if (_phase == PitchPhase.listening) return;
    player.play(
      MidiChannels.child,
      _stairs.noteOf(step),
      session.data.pitch.staircase.velocity,
      _noteLength,
    );
    if (_tune.length >= _length) return;
    setState(() {
      _tune.add(step);
      _ring = null;
      _phase = PitchPhase.answering;
    });
  }

  void _undo() {
    if (_tune.isEmpty || _phase == PitchPhase.listening) return;
    setState(() {
      _tune.removeLast();
      _ring = null;
      _phase = PitchPhase.answering;
    });
  }

  Future<bool> _playTune() async {
    final before = _phase;
    setState(() => _phase = PitchPhase.listening);
    final done = await player.sequence(
      MidiChannels.child,
      [for (final step in _tune) _stairs.noteOf(step)],
      session.data.pitch.staircase.velocity,
      length: _noteLength,
      gap: const Duration(milliseconds: 80),
    );
    if (mounted) setState(() => _phase = before);
    return done && mounted;
  }

  Future<void> _submit() async {
    if (_phase == PitchPhase.listening) return;
    if (_tune.length < _length) {
      await say((l10n, g) => l10n.tuneNotFull(g, _length - _tune.length));
      return;
    }
    if (!await _playTune()) return;
    final bad = firstNotRising(_tune);
    final correct = bad == null;
    var mastered = false;
    if (!_answered) {
      _answered = true;
      mastered = recordPitchAttempt(
        session,
        _record,
        taskType: _type,
        level: 3,
        difficulty: 0,
        correct: correct,
        responseTimeMs: responseTimeMs,
      );
    }
    if (correct) {
      setState(() => _phase = PitchPhase.correct);
      await say(
        mastered
            ? (l10n, g) => l10n.pitchMasteredLine(g)
            : (l10n, g) => l10n.tuneCorrect(g),
      );
      if (!await wait(const Duration(milliseconds: 600))) return;
      setState(() {
        _tune.clear();
        _answered = false;
        _phase = PitchPhase.answering;
      });
      startAnswerTimer();
      return;
    }
    setState(() {
      _phase = PitchPhase.wrong;
      _ring = _tune[bad];
    });
    await say((l10n, g) => l10n.tuneWrong(g));
  }

  @override
  Widget build(BuildContext context) {
    final labels = <int, String>{};
    for (var i = 0; i < _tune.length; i++) {
      labels[_tune[i]] = labels.containsKey(_tune[i])
          ? '${labels[_tune[i]]},${i + 1}'
          : '${i + 1}';
    }
    final busy = _phase == PitchPhase.listening;
    return TaskScaffold(
      title: (l10n, g) => l10n.taskGoingUp(g),
      session: session,
      top: Padding(
        padding: const EdgeInsets.only(top: 16),
        child: _TuneDots(filled: _tune.length, total: _length),
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(48, 16, 48, 8),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: StairsView(
            stepCount: _stairs.stepCount,
            highlight: _ring,
            labels: labels,
            onStep: _onStep,
          ),
        ),
      ),
      buttons: [
        FeltButton(
          key: const Key('tuneUndo'),
          icon: Icons.backspace_rounded,
          label: (l10n, g) => l10n.tuneUndo(g),
          enabled: !busy && _tune.isNotEmpty,
          onTap: _undo,
        ),
        FeltButton(
          key: const Key('tunePlay'),
          icon: Icons.play_arrow_rounded,
          label: (l10n, g) => l10n.tunePlay(g),
          enabled: !busy && _tune.isNotEmpty,
          onTap: _playTune,
        ),
        FeltButton(
          key: const Key('tuneDone'),
          icon: Icons.check_rounded,
          label: (l10n, g) => l10n.musicDone(g),
          enabled: !busy && _phase != PitchPhase.correct,
          onTap: _submit,
        ),
      ],
    );
  }
}

/// A row of dots: one for each note of the tune. A filled dot is a note
/// that the child added.
class _TuneDots extends StatelessWidget {
  const _TuneDots({required this.filled, required this.total});

  final int filled;
  final int total;

  @override
  Widget build(BuildContext context) => Row(
    key: const Key('tuneDots'),
    mainAxisAlignment: MainAxisAlignment.center,
    textDirection: TextDirection.ltr,
    children: [
      for (var i = 0; i < total; i++)
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 8),
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: i < filled ? const Color(0xFFF6C453) : Colors.transparent,
            border: Border.all(color: const Color(0xFF3B2232), width: 3),
          ),
        ),
    ],
  );
}
