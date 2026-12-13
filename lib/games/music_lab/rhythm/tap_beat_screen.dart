import 'package:material_ui/material_ui.dart';

import '../../../core/ui/child_text.dart';
import '../logic/adaptive_ladder.dart';
import '../logic/rhythm.dart';
import '../logic/rhythm_record.dart';
import '../music_lab_data.dart';
import '../ui/task_kit.dart';
import 'rhythm_kit.dart';

/// "Tap the beat" (level 2, brief, section 13.2.11).
///
/// A count-in plays, then 8 beats with a click. The child taps the drum on
/// each beat. A beat is a hit if a tap is inside the window (±150 ms at
/// the start, down to ±80 ms with success). The latency of the device
/// comes off each tap. A run passes with 80% of the beats or more.
class TapBeatScreen extends StatefulWidget {
  const TapBeatScreen({super.key, required this.session});

  final MusicLabSession session;

  @override
  State<TapBeatScreen> createState() => _TapBeatScreenState();
}

class _TapBeatScreenState extends State<TapBeatScreen>
    with MusicTaskMixin, RhythmTaskMixin {
  static const String _type = 'tap_beat';

  @override
  MusicLabSession get session => widget.session;

  late final RhythmRecord _record = loadRhythmRecord(session);
  late final AdaptiveLadder _ladder = AdaptiveLadder(
    steps: session.data.rhythm.tapWindowsMs.length,
    stepUpAfter: session.data.rhythm.stepUpAfter,
    stepDownAfter: session.data.rhythm.stepDownAfter,
    level: _record.taskLevels[_type] ?? 0,
  );
  bool _running = false;
  bool _lit = false;
  int? _current;
  List<bool>? _hits;
  final List<Duration> _taps = [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(onStart: () => say((l10n, g) => l10n.tapBeatIntro(g)));
  }

  Future<void> _start() async {
    if (_running) return;
    final latency = await ensureLatency(context, session);
    if (latency == null || !mounted) return;
    final config = session.data.rhythm;
    final beat = beatAt(config.tapBpm);
    final countIn = config.tapCountIn;
    _taps.clear();
    setState(() {
      _running = true;
      _hits = null;
      _current = null;
    });
    final times = [
      for (var i = 0; i < countIn + config.tapBeats; i++) beat * i,
    ];
    await runEvents(
      times,
      (index) {
        click(accent: index < countIn);
        setState(() => _current = index - countIn);
      },
      lead: const Duration(milliseconds: 400),
      tail: beat,
    );
    if (!mounted) return;
    final beats = [for (final t in times.skip(countIn)) origin + t];
    final window = config.tapWindowsMs[_ladder.level];
    final score = scoreBeatTaps(
      beats,
      _taps,
      latencyMs: latency,
      windowMs: window,
    );
    final passed = score.ratio >= config.tapPassRatio;
    final difficulty = _ladder.level;
    _ladder.record(passed);
    _record
      ..recordTapRun(score.ratio)
      ..taskLevels[_type] = _ladder.level;
    // The response time: from the first beat to the first tap.
    final first = _taps.where((t) => t >= beats.first - beat * 0.5);
    final mastered = recordRhythmAttempt(
      session,
      _record,
      taskType: _type,
      level: 2,
      difficulty: difficulty,
      correct: passed,
      responseTimeMs: first.isEmpty
          ? 0
          : (first.first - beats.first).inMilliseconds.abs(),
    );
    setState(() {
      _running = false;
      _current = null;
      _hits = score.hits;
    });
    await say((l10n, g) => l10n.tapBeatResult(g, score.hitCount, beats.length));
    await say(
      mastered
          ? (l10n, g) => l10n.rhythmMasteredLine(g)
          : passed
          ? (l10n, g) => l10n.tapBeatPass(g)
          : (l10n, g) => l10n.tapBeatTryAgain(g),
    );
  }

  Future<void> _tap() async {
    if (!_running) return;
    _taps.add(session.clock.now);
    patternHit();
    setState(() => _lit = true);
    if (await wait(const Duration(milliseconds: 100))) {
      setState(() => _lit = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = session.data.rhythm;
    final hits = _hits;
    return TaskScaffold(
      title: (l10n, g) => l10n.taskTapBeat(g),
      session: session,
      popIn: popIn,
      top: Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Column(
          children: [
            BeatDots(count: config.tapBeats, current: _current, hits: hits),
            if (hits != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: ChildText(
                  (l10n, g) => l10n.tapBeatResult(
                    g,
                    hits.where((h) => h).length,
                    hits.length,
                  ),
                  key: const Key('tapBeatResult'),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
          ],
        ),
      ),
      body: Center(
        child: DrumPad(onTap: _tap, enabled: _running, lit: _lit),
      ),
      buttons: [
        FeltButton(
          key: const Key('rhythmReady'),
          icon: Icons.play_arrow_rounded,
          label: (l10n, g) => l10n.musicReady(g),
          enabled: !_running,
          onTap: _start,
        ),
      ],
    );
  }
}
