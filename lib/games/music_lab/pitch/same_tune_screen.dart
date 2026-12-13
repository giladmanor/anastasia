import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_service.dart';
import '../../../core/theme/theme.dart';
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

/// "Same tune?" (level 2, brief, section 13.2.5).
///
/// The game plays a short tune two times. The second time, one note can be
/// different. The child answers "the same" or "different". The tunes get
/// longer and the change gets smaller with success. After the answer, the
/// dots of the two tunes move to the height of their notes, and a changed
/// note gets a ring. After a wrong answer, the two tunes play again with
/// the picture. The child then selects the correct answer to continue. A
/// correct first answer is a passed level 2 task (the mastery rule).
class SameTuneScreen extends StatefulWidget {
  const SameTuneScreen({
    super.key,
    required this.session,
    required this.instrument,
    this.random,
  });

  final MusicLabSession session;
  final Instrument instrument;
  final Random? random;

  @override
  State<SameTuneScreen> createState() => _SameTuneScreenState();
}

class _SameTuneScreenState extends State<SameTuneScreen> with MusicTaskMixin {
  static const String _type = 'same_tune';

  @override
  MusicLabSession get session => widget.session;

  late final Random _random = widget.random ?? Random();
  late final PitchRecord _record = loadPitchRecord(session);
  late final AdaptiveLadder _ladder = AdaptiveLadder(
    steps: session.data.pitch.tasks.sameTune.length,
    stepUpAfter: session.data.pitch.tasks.stepUpAfter,
    stepDownAfter: session.data.pitch.tasks.stepDownAfter,
    level: _record.taskLevels[_type] ?? 0,
  );
  late final Staircase _stairs = Staircase.forInstrument(
    session.data.pitch.staircase,
    widget.instrument,
  );
  late final List<int> _scale = [
    for (var i = 0; i < _stairs.stepCount; i++) _stairs.noteOf(i),
  ];

  PitchPhase _phase = PitchPhase.listening;
  SameTuneQuestion _question = const SameTuneQuestion([], []);
  bool _answered = false;

  /// The tune that plays now (0 or 1) and its note, or null.
  (int, int)? _sounding;
  int _run = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(
      instrument: widget.instrument,
      onStart: () async {
        await say((l10n, g) => l10n.sameTuneIntro(g));
        if (mounted) await _ask();
      },
    );
  }

  Future<void> _ask() async {
    final tasks = session.data.pitch.tasks;
    final step = tasks.sameTune[_ladder.level];
    _question = sameTuneQuestion(
      scale: _scale,
      length: step.notes,
      change: step.change,
      same: _random.nextInt(100) < tasks.sameTunePercent,
      random: _random,
    );
    _answered = false;
    await _play(PitchPhase.answering);
  }

  Future<void> _play(PitchPhase after) async {
    final config = session.data.pitch.tasks;
    final run = ++_run;
    setState(() {
      if (after != PitchPhase.wrong) _phase = PitchPhase.listening;
    });
    final length = Duration(milliseconds: config.noteMs);
    for (final (tune, notes) in [(0, _question.first), (1, _question.second)]) {
      for (var i = 0; i < notes.length; i++) {
        if (!mounted || run != _run) return;
        setState(() => _sounding = (tune, i));
        player.play(
          MidiChannels.child,
          notes[i],
          session.data.pitch.higherLower.velocity,
          length,
        );
        if (!await wait(length + Duration(milliseconds: config.gapMs))) {
          return;
        }
      }
      if (run != _run) return;
      setState(() => _sounding = null);
      if (tune == 0 && !await wait(const Duration(milliseconds: 500))) return;
    }
    if (run != _run) return;
    setState(() => _phase = after);
    if (after == PitchPhase.answering) startAnswerTimer();
  }

  Future<void> _onAnswer(bool same) async {
    if (_phase != PitchPhase.answering && _phase != PitchPhase.wrong) return;
    final correct = same == _question.same;
    if (_phase == PitchPhase.wrong) {
      // After a wrong answer, the correct answer goes to the next question.
      // It does not count again.
      if (correct) {
        await _ask();
      } else {
        await _play(PitchPhase.wrong);
      }
      return;
    }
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
      setState(() => _phase = PitchPhase.correct);
      await (mastered
          ? say((l10n, g) => l10n.pitchMasteredLine(g))
          : compliment());
      // The picture of the two tunes stays a moment.
      if (await wait(const Duration(milliseconds: 1500))) await _ask();
      return;
    }
    setState(() => _phase = PitchPhase.wrong);
    await say(
      _question.same
          ? (l10n, g) => l10n.sameTuneWrongSame(g)
          : (l10n, g) => l10n.sameTuneWrongDifferent(g),
    );
    if (mounted) await _play(PitchPhase.wrong);
  }

  @override
  Widget build(BuildContext context) {
    final reveal = _phase == PitchPhase.correct || _phase == PitchPhase.wrong;
    final canAnswer =
        _phase == PitchPhase.answering ||
        (_phase == PitchPhase.wrong && _sounding == null);
    final low = _scale.first - 2;
    final high = _scale.last + 2;
    return TaskScaffold(
      title: (l10n, g) => l10n.taskSameTune(g),
      session: session,
      popIn: popIn,
      body: Directionality(
        // The first tune is on the left, as on paper.
        textDirection: TextDirection.ltr,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
          child: Row(
            children: [
              for (final tune in [0, 1]) ...[
                if (tune == 1) const SizedBox(width: 32),
                Expanded(
                  child: _TuneCard(
                    key: Key('sameTuneCard_$tune'),
                    notes: tune == 0 ? _question.first : _question.second,
                    sounding: _sounding?.$1 == tune ? _sounding!.$2 : null,
                    reveal: reveal,
                    low: low,
                    high: high,
                    changed: tune == 1 ? _question.changedIndex : null,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      buttons: [
        FeltButton(
          key: const Key('sameTuneSame'),
          icon: Icons.drag_handle_rounded,
          label: (l10n, g) => l10n.sameTuneSame(g),
          enabled: canAnswer,
          color: reveal && _question.same ? const Color(0xFFA5D6A7) : null,
          onTap: () => _onAnswer(true),
        ),
        FeltButton(
          key: const Key('sameTuneDifferent'),
          icon: Icons.change_circle_rounded,
          label: (l10n, g) => l10n.sameTuneDifferent(g),
          enabled: canAnswer,
          color: reveal && !_question.same ? const Color(0xFFA5D6A7) : null,
          onTap: () => _onAnswer(false),
        ),
        FeltButton(
          key: const Key('sameTuneReplay'),
          icon: Icons.volume_up_rounded,
          label: (l10n, g) => l10n.higherLowerReplay(g),
          big: false,
          enabled: canAnswer,
          onTap: () => _play(_phase),
        ),
      ],
    );
  }
}

/// A felt card with one dot for each note of a tune. The dot that sounds
/// grows. After the answer, each dot moves to the height of its note, and
/// the changed note gets a ring.
class _TuneCard extends StatelessWidget {
  const _TuneCard({
    super.key,
    required this.notes,
    required this.sounding,
    required this.reveal,
    required this.low,
    required this.high,
    required this.changed,
  });

  final List<int> notes;
  final int? sounding;
  final bool reveal;
  final int low;
  final int high;
  final int? changed;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 250);
    return Stitched(
      color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.85),
      elevation: 2,
      padding: const EdgeInsets.all(16),
      child: LayoutBuilder(
        builder: (context, box) {
          final n = notes.length;
          if (n == 0) return const SizedBox.expand();
          final dot = (box.maxWidth / (n * 1.6)).clamp(28.0, 72.0);
          final span = (high - low).clamp(1, 127);
          return Stack(
            children: [
              for (var i = 0; i < n; i++)
                AnimatedPositioned(
                  key: Key('sameTuneDot_$i'),
                  duration: duration,
                  curve: Curves.easeOut,
                  left: (box.maxWidth / n) * (i + 0.5) - dot / 2,
                  top: reveal
                      ? (box.maxHeight - dot) * (high - notes[i]) / span
                      : (box.maxHeight - dot) / 2,
                  width: dot,
                  height: dot,
                  child: AnimatedScale(
                    duration: duration,
                    scale: sounding == i ? 1.35 : 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: reveal
                            ? stairColors[((notes[i] - low) *
                                      stairColors.length ~/
                                      (span + 1))
                                  .clamp(0, stairColors.length - 1)]
                            : const Color(0xFFF6C453),
                        border: Border.all(
                          color: reveal && i == changed
                              ? const Color(0xFFD81B60)
                              : const Color(0xFF3B2232),
                          width: reveal && i == changed ? 6 : 2.5,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
