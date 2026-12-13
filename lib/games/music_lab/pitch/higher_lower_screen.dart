import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_scope.dart';
import '../../../core/midi/midi_service.dart';
import '../../../core/theme/theme.dart';
import '../../../core/tts/tts_scope.dart';
import '../../../core/ui/child_text.dart';
import '../../../core/ui/chubby_star.dart';
import '../logic/higher_lower.dart';
import '../logic/instrument_library.dart';
import '../logic/pitch_record.dart';
import '../music_lab_data.dart';
import '../ui/note_player.dart';
import '../ui/task_kit.dart';
import 'pitch_attempts.dart';

/// The steps of one question.
enum _Phase {
  /// The two notes play. The answer buttons wait.
  listening,

  /// The child can answer.
  answering,

  /// The answer was correct. The next question comes soon.
  correct,

  /// The answer was wrong. The game played both notes again and shows the
  /// difference. The child can try again.
  wrong,
}

/// The task "Higher or lower?" ("Show it", level 1, brief, section
/// 13.2.5).
///
/// Two notes play on the instrument of the child. The child answers if the
/// second note is higher or lower. The interval gets smaller after correct
/// answers in a row (octave, fifth, third, whole step), and larger after
/// misses in a row. After a wrong answer, the game plays both notes again,
/// shows the difference, and offers a retry. There is never a harsh sound.
/// The first answer to each question goes to the progress (the mastery
/// rule).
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

class _HigherLowerScreenState extends State<HigherLowerScreen> {
  late final PitchRecord _record = PitchRecord.fromJson(
    widget.session.progress.musicModules['pitch'],
  );
  late final HigherLowerTask _task =
      widget.task ??
      HigherLowerTask(
        config: widget.session.data.pitch.higherLower,
        instrument: widget.instrument,
        level: _record.level.clamp(
          0,
          widget.session.data.pitch.higherLower.intervals.length - 1,
        ),
      );
  NotePlayer? _player;
  HigherLowerQuestion? _question;
  _Phase _phase = _Phase.listening;
  bool _answered = false;
  int _complimentIndex = 0;

  /// The note that sounds now: 0 (the first), 1 (the second), or null.
  int? _sounding;
  bool _started = false;

  /// The time when the child could first answer the question.
  Duration? _answerStart;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final midi = MidiScope.of(context);
    _player = NotePlayer(midi);
    midi.ensureReady();
    midi.programChange(MidiChannels.child, widget.instrument.midiProgram);
    WidgetsBinding.instance.addPostFrameCallback((_) => _intro());
  }

  @override
  void dispose() {
    _player?.stop(const [MidiChannels.child, MidiChannels.demo]);
    super.dispose();
  }

  Future<void> _say(GenderedString line) async {
    if (!mounted) return;
    await TtsScope.of(context).speak(ChildText.resolve(context, line));
  }

  Future<void> _intro() async {
    await _say((l10n, g) => l10n.higherLowerIntro(g));
    if (mounted) await _ask();
  }

  Future<void> _ask() async {
    _question = _task.next();
    _answered = false;
    _answerStart = null;
    await _playQuestion();
  }

  Future<void> _playQuestion() async {
    final q = _question;
    final player = _player;
    if (q == null || player == null || !mounted) return;
    final config = widget.session.data.pitch.higherLower;
    setState(() => _phase = _Phase.listening);
    for (final (index, note) in [(0, q.first), (1, q.second)]) {
      if (!mounted) return;
      setState(() => _sounding = index);
      final done = await player.sequence(
        MidiChannels.child,
        [note],
        config.velocity,
        length: Duration(milliseconds: config.noteMs),
      );
      if (!done || !mounted) return;
      if (index == 0) {
        setState(() => _sounding = null);
        if (!await player.pause(Duration(milliseconds: config.gapMs))) return;
      }
    }
    if (!mounted) return;
    setState(() {
      _sounding = null;
      if (_phase == _Phase.listening) _phase = _Phase.answering;
    });
    _answerStart ??= widget.session.clock.now;
  }

  Future<void> _onAnswer(PitchDirection answer) async {
    final q = _question;
    if (q == null || _phase != _Phase.answering) return;
    final correct = q.answer == answer;
    HigherLowerOutcome? outcome;
    var masteredNow = false;
    if (!_answered) {
      // Only the first answer to a question counts.
      _answered = true;
      final difficulty = _task.level;
      outcome = _task.answer(q, answer);
      _record
        ..recordAnswer(q.interval, outcome.correct)
        ..level = _task.level;
      final start = _answerStart;
      masteredNow = recordPitchAttempt(
        widget.session,
        _record,
        taskType: 'higher_lower',
        level: 1,
        difficulty: difficulty,
        correct: outcome.correct,
        responseTimeMs: start == null
            ? 0
            : (widget.session.clock.now - start).inMilliseconds,
      );
    }
    if (correct) {
      setState(() => _phase = _Phase.correct);
      if (masteredNow) {
        await _say((l10n, g) => l10n.pitchMasteredLine(g));
      } else if (outcome?.steppedUp ?? false) {
        await _say((l10n, g) => l10n.higherLowerHarder(g));
      } else {
        _complimentIndex = 1 - _complimentIndex;
        await _say(
          _complimentIndex == 0
              ? (l10n, g) => l10n.higherLowerCorrect1(g)
              : (l10n, g) => l10n.higherLowerCorrect2(g),
        );
      }
      final player = _player;
      if (player == null || !mounted) return;
      if (!await player.pause(const Duration(milliseconds: 500))) return;
      if (mounted) await _ask();
      return;
    }
    // A wrong answer: play both notes again and show the difference.
    setState(() => _phase = _Phase.wrong);
    await _say((l10n, g) => l10n.higherLowerWrong(g));
    if (!mounted) return;
    await _replayBoth();
    if (outcome?.replayDemo ?? false) {
      await _say((l10n, g) => l10n.higherLowerEasier(g));
      await _demo();
    }
  }

  /// Plays the two notes again, with the difference on the screen.
  Future<void> _replayBoth() async {
    final q = _question;
    final player = _player;
    if (q == null || player == null) return;
    final config = widget.session.data.pitch.higherLower;
    for (final (index, note) in [(0, q.first), (1, q.second)]) {
      if (!mounted) return;
      setState(() => _sounding = index);
      final done = await player.sequence(
        MidiChannels.child,
        [note],
        config.velocity,
        length: Duration(milliseconds: config.noteMs),
      );
      if (!done) return;
    }
    if (mounted) setState(() => _sounding = null);
  }

  /// The demonstration again: a note that goes up, then a note that goes
  /// down, on the demonstration channel with the same instrument.
  Future<void> _demo() async {
    final player = _player;
    final q = _question;
    if (player == null || q == null || !mounted) return;
    final config = widget.session.data.pitch.higherLower;
    final midi = MidiScope.of(context);
    midi.programChange(MidiChannels.demo, widget.instrument.midiProgram);
    final low = q.first < q.second ? q.first : q.second;
    final high = low + _task.interval;
    final length = Duration(milliseconds: config.noteMs);
    await player.sequence(
      MidiChannels.demo,
      [low, high, high, low],
      config.velocity,
      length: length,
      gap: Duration(milliseconds: config.gapMs),
    );
  }

  Future<void> _retry() async {
    if (_phase != _Phase.wrong) return;
    await _playQuestion();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = _question;
    final reveal =
        q != null && (_phase == _Phase.correct || _phase == _Phase.wrong);
    return Scaffold(
      appBar: AppBar(
        title: ChildText((l10n, g) => l10n.taskHigherLower(g)),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 16),
            child: Center(
              child: Text(
                widget.instrument.name,
                style: theme.textTheme.titleMedium,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 16),
            child: Center(
              child: MusicStarChip(stars: widget.session.progress.starBalance),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Directionality(
              // The first note is on the left, as in a melody on paper.
              textDirection: TextDirection.ltr,
              child: _NotesView(
                question: q,
                sounding: _sounding,
                reveal: reveal,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 24,
              runSpacing: 16,
              children: [
                _AnswerButton(
                  key: const Key('answerHigher'),
                  icon: Icons.arrow_upward_rounded,
                  label: (l10n, g) => l10n.higherLowerHigher(g),
                  enabled: _phase == _Phase.answering,
                  onTap: () => _onAnswer(PitchDirection.higher),
                ),
                _AnswerButton(
                  key: const Key('answerLower'),
                  icon: Icons.arrow_downward_rounded,
                  label: (l10n, g) => l10n.higherLowerLower(g),
                  enabled: _phase == _Phase.answering,
                  onTap: () => _onAnswer(PitchDirection.lower),
                ),
                if (_phase == _Phase.wrong)
                  _AnswerButton(
                    key: const Key('higherLowerRetry'),
                    icon: Icons.replay_rounded,
                    label: (l10n, g) => l10n.higherLowerRetry(g),
                    enabled: true,
                    onTap: _retry,
                  )
                else
                  IconButton(
                    key: const Key('higherLowerReplay'),
                    iconSize: 48,
                    tooltip: ChildText.resolve(
                      context,
                      (l10n, g) => l10n.higherLowerReplay(g),
                    ),
                    icon: const Icon(Icons.volume_up_rounded),
                    onPressed: _phase == _Phase.answering
                        ? _playQuestion
                        : null,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Two felt notes. The sounding note grows. After the answer, the second
/// note moves up or down to show the difference.
class _NotesView extends StatelessWidget {
  const _NotesView({
    required this.question,
    required this.sounding,
    required this.reveal,
  });

  final HigherLowerQuestion? question;
  final int? sounding;
  final bool reveal;

  @override
  Widget build(BuildContext context) {
    final q = question;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 220);
    return LayoutBuilder(
      builder: (context, box) {
        final size = (box.maxHeight * 0.3).clamp(48.0, 140.0);
        final shift = !reveal || q == null
            ? 0.0
            : (q.answer == PitchDirection.higher ? -1 : 1) *
                  box.maxHeight *
                  0.22;
        Widget note(int index, double dy) => AnimatedContainer(
          key: Key('pitchNote_$index'),
          duration: duration,
          transform: Matrix4.translationValues(0, dy, 0),
          child: AnimatedScale(
            duration: duration,
            scale: sounding == index ? 1.25 : 1,
            child: ChubbyStar(size: size),
          ),
        );
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [note(0, 0), note(1, shift)],
        );
      },
    );
  }
}

class _AnswerButton extends StatelessWidget {
  const _AnswerButton({
    super.key,
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final GenderedString label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: Stitched(
          color: theme.colorScheme.surface,
          elevation: 2,
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 52),
              const SizedBox(width: 10),
              ChildText(
                label,
                style: theme.textTheme.headlineSmall?.copyWith(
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
