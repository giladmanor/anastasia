import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../logic/adaptive_ladder.dart';
import '../logic/rhythm.dart';
import '../logic/rhythm_record.dart';
import '../music_lab_data.dart';
import '../ui/task_kit.dart';
import 'rhythm_kit.dart';

/// "Echo me" (level 2, brief, section 13.2.11).
///
/// The game plays a pattern of 4 beats. Then the child taps it back on the
/// drum. The first tap is the start of the echo, so the latency does not
/// change the score. The patterns start with quarters, then come eighths,
/// then rests. After a wrong echo, the pattern plays again with its blocks,
/// and the child can try again.
class EchoScreen extends StatefulWidget {
  const EchoScreen({super.key, required this.session, this.random});

  final MusicLabSession session;
  final Random? random;

  @override
  State<EchoScreen> createState() => _EchoScreenState();
}

enum _EchoPhase { idle, listening, tapping, correct, wrong }

class _EchoScreenState extends State<EchoScreen>
    with MusicTaskMixin, RhythmTaskMixin {
  static const String _type = 'echo';

  /// The time for the first tap. After it, the turn ends.
  static const Duration _firstTapTimeout = Duration(seconds: 5);

  @override
  MusicLabSession get session => widget.session;

  late final Random _random = widget.random ?? Random();
  late final RhythmRecord _record = loadRhythmRecord(session);
  late final AdaptiveLadder _ladder = AdaptiveLadder(
    steps: session.data.rhythm.echoLevels.length,
    stepUpAfter: session.data.rhythm.stepUpAfter,
    stepDownAfter: session.data.rhythm.stepDownAfter,
    level: _record.taskLevels[_type] ?? 0,
  );
  _EchoPhase _phase = _EchoPhase.idle;
  RhythmPattern _pattern = const [];
  int? _block;
  bool _lit = false;
  bool _answered = false;
  final List<Duration> _taps = [];
  Duration _turnStart = Duration.zero;
  Timer? _endTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(
      onStart: () async {
        await say((l10n, g) => l10n.echoIntro(g));
        if (mounted) await _ask();
      },
    );
  }

  @override
  void dispose() {
    _endTimer?.cancel();
    super.dispose();
  }

  Future<void> _ask() async {
    final patterns = session.data.rhythm.echoLevels[_ladder.level];
    _pattern = patterns[_random.nextInt(patterns.length)];
    _answered = false;
    await _listen();
  }

  Future<void> _listen() async {
    _endTimer?.cancel();
    setState(() {
      _phase = _EchoPhase.listening;
      _block = null;
    });
    await playPattern(
      _pattern,
      session.data.rhythm.echoBpm,
      onNote: (block) => setState(() => _block = block),
    );
    if (!mounted) return;
    await say((l10n, g) => l10n.echoYourTurn(g));
    if (!mounted) return;
    _taps.clear();
    _turnStart = session.clock.now;
    setState(() => _phase = _EchoPhase.tapping);
    _endTimer = Timer(_firstTapTimeout, _endTurn);
  }

  Future<void> _tap() async {
    if (_phase != _EchoPhase.tapping) return;
    final now = session.clock.now;
    _taps.add(now);
    patternHit();
    if (_taps.length == 1) {
      // The turn ends one beat after the end of the pattern.
      final config = session.data.rhythm;
      final length =
          eighthAt(config.echoBpm) * patternEighths(_pattern) +
          beatAt(config.echoBpm);
      _endTimer?.cancel();
      _endTimer = Timer(length, _endTurn);
    }
    setState(() => _lit = true);
    if (await wait(const Duration(milliseconds: 100))) {
      setState(() => _lit = false);
    }
  }

  Future<void> _endTurn() async {
    if (!mounted || _phase != _EchoPhase.tapping) return;
    final config = session.data.rhythm;
    final score = scoreEcho(
      _pattern,
      config.echoBpm,
      _taps,
      windowMs: config.echoWindowMs,
    );
    final correct = score.correct;
    var mastered = false;
    if (!_answered) {
      _answered = true;
      final difficulty = _ladder.level;
      _ladder.record(correct);
      _record
        ..recordEcho(correct)
        ..taskLevels[_type] = _ladder.level;
      mastered = recordRhythmAttempt(
        session,
        _record,
        taskType: _type,
        level: 2,
        difficulty: difficulty,
        correct: correct,
        responseTimeMs: _taps.isEmpty
            ? 0
            : (_taps.first - _turnStart).inMilliseconds,
      );
    }
    if (correct) {
      setState(() => _phase = _EchoPhase.correct);
      await (mastered
          ? say((l10n, g) => l10n.rhythmMasteredLine(g))
          : compliment());
      if (await wait(const Duration(milliseconds: 500))) await _ask();
      return;
    }
    setState(() => _phase = _EchoPhase.wrong);
    await say((l10n, g) => l10n.echoWrong(g));
    if (!mounted) return;
    setState(() => _block = null);
    await playPattern(
      _pattern,
      config.echoBpm,
      onNote: (block) => setState(() => _block = block),
    );
    // The Kodály syllables of the pattern (ta, ti-ti) help the child to
    // remember it.
    if (mounted && _phase == _EchoPhase.wrong) {
      await say((l10n, g) => config.syllables.spoken(_pattern));
    }
  }

  @override
  Widget build(BuildContext context) {
    // The blocks show while the pattern plays and after an answer.
    final showBlocks = _phase != _EchoPhase.tapping;
    return TaskScaffold(
      title: (l10n, g) => l10n.taskEcho(g),
      session: session,
      popIn: popIn,
      top: Padding(
        padding: const EdgeInsets.only(top: 24),
        child: SizedBox(
          height: 80,
          child: Center(
            child: showBlocks && _pattern.isNotEmpty
                ? PatternBlocks(
                    key: const Key('echoBlocks'),
                    pattern: _pattern,
                    active: _block,
                    syllables: session.data.rhythm.syllables,
                  )
                : BeatDots(count: _taps.length),
          ),
        ),
      ),
      body: Center(
        child: DrumPad(
          onTap: _tap,
          enabled: _phase == _EchoPhase.tapping,
          lit: _lit,
        ),
      ),
      buttons: [
        if (_phase == _EchoPhase.wrong)
          FeltButton(
            key: const Key('taskRetry'),
            icon: Icons.replay_rounded,
            label: (l10n, g) => l10n.higherLowerRetry(g),
            onTap: _listen,
          ),
      ],
    );
  }
}
