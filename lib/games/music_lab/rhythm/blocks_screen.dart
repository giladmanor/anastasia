import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/theme.dart';
import '../logic/adaptive_ladder.dart';
import '../logic/rhythm.dart';
import '../logic/rhythm_record.dart';
import '../music_lab_data.dart';
import '../ui/task_kit.dart';
import 'rhythm_kit.dart';

/// "Which blocks match?" (level 1, brief, section 13.2.11).
///
/// A pattern plays. The child selects the one of three block pictures that
/// matches it. With success, the other pictures are more like the answer.
/// After a wrong answer, the pattern plays again on the correct picture.
class BlocksScreen extends StatefulWidget {
  const BlocksScreen({super.key, required this.session, this.random});

  final MusicLabSession session;
  final Random? random;

  @override
  State<BlocksScreen> createState() => _BlocksScreenState();
}

enum _Phase { listening, answering, correct, wrong }

class _BlocksScreenState extends State<BlocksScreen>
    with MusicTaskMixin, RhythmTaskMixin {
  static const String _type = 'blocks';

  @override
  MusicLabSession get session => widget.session;

  late final Random _random = widget.random ?? Random();
  late final RhythmRecord _record = loadRhythmRecord(session);
  late final AdaptiveLadder _ladder = AdaptiveLadder(
    steps: session.data.rhythm.blocksChanges.length,
    stepUpAfter: session.data.rhythm.stepUpAfter,
    stepDownAfter: session.data.rhythm.stepDownAfter,
    level: _record.taskLevels[_type] ?? 0,
  );
  _Phase _phase = _Phase.listening;
  BlocksQuestion? _question;
  bool _answered = false;

  /// The block that sounds now, on the picture of the answer after a wrong
  /// answer.
  int? _block;
  int _run = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(
      onStart: () async {
        await say((l10n, g) => l10n.blocksIntro(g));
        if (mounted) await _ask();
      },
    );
  }

  Future<void> _ask() async {
    final config = session.data.rhythm;
    _question = blocksQuestion(
      config.blocksPatterns,
      config.blocksChanges[_ladder.level],
      _random,
    );
    _answered = false;
    await _play(_Phase.answering);
  }

  Future<void> _play(_Phase after) async {
    final q = _question;
    if (q == null) return;
    final run = ++_run;
    setState(() {
      // After a wrong answer, the answer stays on the screen.
      _phase = after == _Phase.wrong ? _Phase.wrong : _Phase.listening;
      _block = null;
    });
    await playPattern(
      q.pattern,
      session.data.rhythm.blocksBpm,
      onNote: after == _Phase.wrong
          ? (block) => setState(() => _block = block)
          : null,
    );
    if (!mounted || run != _run) return;
    setState(() => _phase = after);
    if (after == _Phase.answering) startAnswerTimer();
  }

  Future<void> _onAnswer(int choice) async {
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
    await say((l10n, g) => l10n.blocksWrong(g));
    if (mounted) await _play(_Phase.wrong);
  }

  @override
  Widget build(BuildContext context) {
    final q = _question;
    final reveal = _phase == _Phase.correct || _phase == _Phase.wrong;
    final theme = Theme.of(context);
    return TaskScaffold(
      title: (l10n, g) => l10n.taskBlocks(g),
      session: session,
      popIn: popIn,
      body: Center(
        child: q == null
            ? const SizedBox.shrink()
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < q.choices.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: GestureDetector(
                        key: Key('blocksChoice_$i'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _onAnswer(i),
                        child: Opacity(
                          opacity:
                              _phase == _Phase.answering ||
                                  (reveal && i == q.answer)
                              ? 1
                              : 0.6,
                          child: Stitched(
                            color: reveal && i == q.answer
                                ? const Color(0xFFA5D6A7)
                                : theme.colorScheme.surface,
                            elevation: reveal && i == q.answer ? 4 : 2,
                            padding: const EdgeInsets.all(14),
                            child: PatternBlocks(
                              pattern: q.choices[i],
                              active: reveal && i == q.answer ? _block : null,
                              eighthWidth: 64,
                              height: 56,
                              syllables: session.data.rhythm.syllables,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
      ),
      buttons: [
        FeltButton(
          key: const Key('blocksReplay'),
          icon: Icons.volume_up_rounded,
          label: (l10n, g) => l10n.higherLowerReplay(g),
          enabled: _phase == _Phase.answering || _phase == _Phase.wrong,
          onTap: () => _play(_Phase.answering),
        ),
      ],
    );
  }
}
