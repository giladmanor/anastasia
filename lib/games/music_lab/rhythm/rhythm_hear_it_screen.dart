import 'package:material_ui/material_ui.dart';

import '../../../core/theme/theme.dart';
import '../logic/rhythm.dart';
import '../music_lab_data.dart';
import '../ui/felt_creatures.dart';
import '../ui/task_kit.dart';
import 'rhythm_kit.dart';

/// "Hear it" of the rhythm module (brief, section 13.2.11).
///
/// - The bouncing ball: the ball touches the floor on each beat.
/// - The turtle and the rabbit: the turtle plays a pattern slowly, then
///   the rabbit plays the same pattern fast.
/// - Long and short: a pattern plays, and its long and short notes show as
///   long and short blocks.
class RhythmHearItScreen extends StatefulWidget {
  const RhythmHearItScreen({super.key, required this.session});

  final MusicLabSession session;

  @override
  State<RhythmHearItScreen> createState() => _RhythmHearItScreenState();
}

enum _Demo { ball, animals, blocks }

class _RhythmHearItScreenState extends State<RhythmHearItScreen>
    with MusicTaskMixin, RhythmTaskMixin {
  @override
  MusicLabSession get session => widget.session;

  _Demo _demo = _Demo.ball;
  bool _ballDown = false;
  int? _block;

  /// The animal that plays now: 0 the turtle, 1 the rabbit, or null.
  int? _player;
  int _run = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(onStart: () => say((l10n, g) => l10n.pitchHearIntro(g)));
  }

  Future<void> _ball() async {
    final run = ++_run;
    stopEvents();
    setState(() {
      _demo = _Demo.ball;
      _ballDown = false;
    });
    await say((l10n, g) => l10n.rhythmBallLine(g));
    if (!mounted || run != _run) return;
    final config = session.data.rhythm;
    final beat = beatAt(config.hearBpm);
    // Two events for each beat: down (with the click), then up.
    final times = [
      for (var i = 0; i < config.hearBeats; i++) ...[
        beat * i,
        beat * i + beat * 0.5,
      ],
    ];
    await runEvents(times, (index) {
      final down = index.isEven;
      if (down) click(accent: index == 0);
      setState(() => _ballDown = down);
    });
  }

  Future<void> _animals() async {
    final run = ++_run;
    stopEvents();
    setState(() {
      _demo = _Demo.animals;
      _player = null;
      _block = null;
    });
    await say((l10n, g) => l10n.rhythmAnimalsLine(g));
    final config = session.data.rhythm;
    for (final (index, bpm) in [(0, config.turtleBpm), (1, config.rabbitBpm)]) {
      if (!mounted || run != _run) return;
      setState(() => _player = index);
      await playPattern(
        config.hearPattern,
        bpm,
        onNote: (block) => setState(() => _block = block),
      );
    }
    if (mounted && run == _run) setState(() => _player = null);
  }

  Future<void> _blocks() async {
    final run = ++_run;
    stopEvents();
    setState(() {
      _demo = _Demo.blocks;
      _block = null;
    });
    await say((l10n, g) => l10n.rhythmBlocksLine(g));
    if (!mounted || run != _run) return;
    final config = session.data.rhythm;
    await playPattern(
      config.hearPattern,
      config.hearBpm,
      onNote: (block) => setState(() => _block = block),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;
    final config = session.data.rhythm;
    final halfBeat = Duration(
      microseconds: beatAt(config.hearBpm).inMicroseconds ~/ 2,
    );
    final Widget stage = switch (_demo) {
      _Demo.ball => Center(
        child: SizedBox(
          width: 360,
          height: 420,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 24,
                child: Stitched(
                  color: const Color(0xFFA1887F),
                  elevation: 1,
                  borderRadius: BorderRadius.circular(12),
                  child: const SizedBox.expand(),
                ),
              ),
              AnimatedAlign(
                key: const Key('rhythmBall'),
                duration: reduceMotion ? Duration.zero : halfBeat,
                curve: _ballDown ? Curves.easeIn : Curves.easeOut,
                alignment: _ballDown
                    ? const Alignment(0, 0.88)
                    : const Alignment(0, -1),
                child: Stitched(
                  color: const Color(0xFFF48FB1),
                  elevation: 3,
                  borderRadius: BorderRadius.circular(60),
                  child: const SizedBox(width: 120, height: 120),
                ),
              ),
            ],
          ),
        ),
      ),
      _Demo.animals => Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        textDirection: TextDirection.ltr,
        children: [
          for (final (index, creature) in [
            (0, Creature.turtle),
            (1, Creature.rabbit),
          ])
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedScale(
                  key: Key('rhythmAnimal_$index'),
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 200),
                  scale: _player == index ? 1.15 : 1,
                  child: CreatureView(creature, size: 200),
                ),
                const SizedBox(height: 24),
                PatternBlocks(
                  pattern: config.hearPattern,
                  active: _player == index ? _block : null,
                  eighthWidth: 40,
                  height: 48,
                ),
              ],
            ),
        ],
      ),
      _Demo.blocks => Center(
        child: PatternBlocks(
          key: const Key('rhythmHearBlocks'),
          pattern: config.hearPattern,
          active: _block,
          eighthWidth: 90,
          height: 100,
        ),
      ),
    };
    return TaskScaffold(
      title: (l10n, g) => l10n.musicHearIt(g),
      session: session,
      popIn: popIn,
      body: stage,
      buttons: [
        FeltButton(
          key: const Key('hearBall'),
          icon: Icons.sports_volleyball_rounded,
          label: (l10n, g) => l10n.rhythmHearBall(g),
          onTap: _ball,
        ),
        FeltButton(
          key: const Key('hearTurtleRabbit'),
          icon: Icons.pets_rounded,
          label: (l10n, g) => l10n.rhythmHearAnimals(g),
          onTap: _animals,
        ),
        FeltButton(
          key: const Key('hearBlocks'),
          icon: Icons.view_week_rounded,
          label: (l10n, g) => l10n.rhythmHearBlocks(g),
          onTap: _blocks,
        ),
      ],
    );
  }
}
