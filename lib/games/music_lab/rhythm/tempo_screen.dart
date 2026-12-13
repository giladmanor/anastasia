import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/theme.dart';
import '../../../core/ui/child_text.dart';
import '../logic/adaptive_ladder.dart';
import '../logic/rhythm.dart';
import '../logic/rhythm_record.dart';
import '../music_lab_data.dart';
import '../ui/felt_creatures.dart';
import '../ui/task_kit.dart';
import 'rhythm_kit.dart';

/// "Faster or slower?" (level 1, brief, section 13.2.11).
///
/// The same pattern plays two times. The child says if the second time is
/// faster (the rabbit) or slower (the turtle). With success, the change of
/// the tempo gets smaller. After a wrong answer, the two times play again
/// and the correct animal shows.
class TempoScreen extends StatefulWidget {
  const TempoScreen({super.key, required this.session, this.random});

  final MusicLabSession session;
  final Random? random;

  @override
  State<TempoScreen> createState() => _TempoScreenState();
}

enum _Phase { listening, answering, correct, wrong }

class _TempoScreenState extends State<TempoScreen>
    with MusicTaskMixin, RhythmTaskMixin {
  static const String _type = 'tempo';

  @override
  MusicLabSession get session => widget.session;

  late final Random _random = widget.random ?? Random();
  late final RhythmRecord _record = loadRhythmRecord(session);
  late final AdaptiveLadder _ladder = AdaptiveLadder(
    steps: session.data.rhythm.tempoRatios.length,
    stepUpAfter: session.data.rhythm.stepUpAfter,
    stepDownAfter: session.data.rhythm.stepDownAfter,
    level: _record.taskLevels[_type] ?? 0,
  );
  _Phase _phase = _Phase.listening;
  TempoQuestion? _question;
  bool _answered = false;

  /// The time that plays now: 0 the first, 1 the second, or null.
  int? _sounding;
  int? _block;
  int _run = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(
      onStart: () async {
        await say((l10n, g) => l10n.tempoIntro(g));
        if (mounted) await _ask();
      },
    );
  }

  Future<void> _ask() async {
    final config = session.data.rhythm;
    _question = tempoQuestion(
      config.tempoBaseBpm.toDouble(),
      config.tempoRatios[_ladder.level],
      _random,
    );
    _answered = false;
    await _play(_Phase.answering);
  }

  Future<void> _play(_Phase after) async {
    final q = _question;
    if (q == null) return;
    final run = ++_run;
    // After a wrong answer, the answer stays on the screen.
    setState(
      () => _phase = after == _Phase.wrong ? _Phase.wrong : _Phase.listening,
    );
    for (final (index, bpm) in [(0, q.firstBpm), (1, q.secondBpm)]) {
      if (!mounted || run != _run) return;
      setState(() => _sounding = index);
      await playPattern(
        session.data.rhythm.tempoPattern,
        bpm,
        onNote: (block) => setState(() => _block = block),
      );
    }
    if (!mounted || run != _run) return;
    setState(() {
      _sounding = null;
      _phase = after;
    });
    if (after == _Phase.answering) startAnswerTimer();
  }

  Future<void> _onAnswer(TempoChange choice) async {
    final q = _question;
    if (q == null || _phase != _Phase.answering) return;
    final correct = choice == q.answer;
    var mastered = false;
    if (!_answered) {
      _answered = true;
      final difficulty = _ladder.level;
      _ladder.record(correct);
      _record.taskLevels[_type] = _ladder.level;
      mastered = recordRhythmAttempt(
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
      setState(() => _phase = _Phase.correct);
      await (mastered
          ? say((l10n, g) => l10n.rhythmMasteredLine(g))
          : compliment());
      if (await wait(const Duration(milliseconds: 500))) await _ask();
      return;
    }
    setState(() => _phase = _Phase.wrong);
    await say((l10n, g) => l10n.tempoWrong(g));
    if (mounted) await _play(_Phase.wrong);
  }

  @override
  Widget build(BuildContext context) {
    final q = _question;
    final reveal = _phase == _Phase.correct || _phase == _Phase.wrong;
    final theme = Theme.of(context);
    Widget answer(TempoChange change, Creature creature, GenderedString label) {
      final marked = reveal && q?.answer == change;
      return GestureDetector(
        key: Key('tempo_${change.name}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _onAnswer(change),
        child: Opacity(
          opacity: _phase == _Phase.answering || marked ? 1 : 0.6,
          child: Stitched(
            color: marked ? const Color(0xFFA5D6A7) : theme.colorScheme.surface,
            elevation: marked ? 4 : 2,
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CreatureView(creature, size: 120),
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

    return TaskScaffold(
      title: (l10n, g) => l10n.taskTempo(g),
      session: session,
      popIn: popIn,
      body: Center(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          textDirection: TextDirection.ltr,
          children: [
            for (final index in [0, 1])
              Padding(
                padding: const EdgeInsets.all(24),
                child: Opacity(
                  opacity: _sounding == null || _sounding == index ? 1 : 0.4,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${index + 1}',
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      PatternBlocks(
                        pattern: session.data.rhythm.tempoPattern,
                        active: _sounding == index ? _block : null,
                        eighthWidth: 44,
                        height: 52,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
      buttons: [
        answer(
          TempoChange.slower,
          Creature.turtle,
          (l10n, g) => l10n.tempoSlower(g),
        ),
        answer(
          TempoChange.faster,
          Creature.rabbit,
          (l10n, g) => l10n.tempoFaster(g),
        ),
        if (_phase == _Phase.answering || _phase == _Phase.wrong)
          FeltButton(
            key: const Key('tempoReplay'),
            icon: Icons.volume_up_rounded,
            label: (l10n, g) => l10n.higherLowerReplay(g),
            big: false,
            onTap: () => _play(_Phase.answering),
          ),
      ],
    );
  }
}
