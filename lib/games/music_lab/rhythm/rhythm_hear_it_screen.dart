import 'package:material_ui/material_ui.dart';

import '../../../core/theme/theme.dart';
import '../../../core/ui/child_text.dart';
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
///   long and short blocks with the Kodály syllables (ta, ti). The voice
///   says the syllables, and the pattern plays again.
/// - Move to the beat: the beat plays, and the voice asks the child to
///   clap, to pat the knees, to march, and to stamp with it (Orff body
///   percussion, Dalcroze movement).
class RhythmHearItScreen extends StatefulWidget {
  const RhythmHearItScreen({super.key, required this.session});

  final MusicLabSession session;

  @override
  State<RhythmHearItScreen> createState() => _RhythmHearItScreenState();
}

enum _Demo { ball, animals, blocks, move }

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

  /// The body move now, and the beat of the move (for the flash).
  BodyMove? _move;
  int _moveBeat = -1;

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
    // The syllables: the voice says them, then the pattern plays again.
    if (!mounted || run != _run) return;
    await say((l10n, g) => l10n.rhythmSyllablesLine(g));
    if (!mounted || run != _run) return;
    await say((l10n, g) => config.syllables.spoken(config.hearPattern));
    if (!mounted || run != _run) return;
    await playPattern(
      config.hearPattern,
      config.hearBpm,
      onNote: (block) => setState(() => _block = block),
    );
  }

  /// Move to the beat: for each move of the data, the voice says the move,
  /// then the beat plays [RhythmConfig.moveBeats] clicks.
  Future<void> _moveToBeat() async {
    final run = ++_run;
    stopEvents();
    setState(() {
      _demo = _Demo.move;
      _move = null;
      _moveBeat = -1;
    });
    await say((l10n, g) => l10n.rhythmMoveIntro(g));
    final config = session.data.rhythm;
    final beat = beatAt(config.hearBpm);
    for (final move in config.moves) {
      if (!mounted || run != _run) return;
      setState(() {
        _move = move;
        _moveBeat = -1;
      });
      await say(_moveLine(move));
      if (!mounted || run != _run) return;
      await runEvents([for (var i = 0; i < config.moveBeats; i++) beat * i], (
        index,
      ) {
        click(accent: index == 0);
        setState(() => _moveBeat = index);
      }, tail: beat);
    }
    if (mounted && run == _run) {
      setState(() {
        _move = null;
        _moveBeat = -1;
      });
    }
  }

  static GenderedString _moveLine(BodyMove move) => switch (move) {
    BodyMove.clap => (l10n, g) => l10n.rhythmMoveClap(g),
    BodyMove.pat => (l10n, g) => l10n.rhythmMovePat(g),
    BodyMove.march => (l10n, g) => l10n.rhythmMoveMarch(g),
    BodyMove.stamp => (l10n, g) => l10n.rhythmMoveStamp(g),
  };

  static IconData _moveIcon(BodyMove move) => switch (move) {
    BodyMove.clap => Icons.sign_language_rounded,
    BodyMove.pat => Icons.back_hand_rounded,
    BodyMove.march => Icons.directions_walk_rounded,
    BodyMove.stamp => Icons.do_not_step_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;
    final config = session.data.rhythm;
    final halfBeat = Duration(
      microseconds: beatAt(config.hearBpm).inMicroseconds ~/ 2,
    );
    final move = _move;
    final Widget stage = switch (_demo) {
      _Demo.move => Center(
        child: AnimatedScale(
          key: const Key('rhythmMove'),
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 90),
          // The picture grows a little on each beat.
          scale: _moveBeat >= 0 && _moveBeat.isEven ? 1.08 : 1,
          child: Stitched(
            color: const Color(0xFFF4A3A8),
            elevation: 3,
            borderRadius: BorderRadius.circular(160),
            child: SizedBox(
              width: 300,
              height: 300,
              child: Icon(
                move == null ? Icons.music_note_rounded : _moveIcon(move),
                key: Key('rhythmMove_${move?.name ?? 'none'}'),
                size: 180,
                color: const Color(0xFF3B2232),
              ),
            ),
          ),
        ),
      ),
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
          syllables: config.syllables,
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
          big: false,
          icon: Icons.sports_volleyball_rounded,
          label: (l10n, g) => l10n.rhythmHearBall(g),
          onTap: _ball,
        ),
        FeltButton(
          key: const Key('hearTurtleRabbit'),
          big: false,
          icon: Icons.pets_rounded,
          label: (l10n, g) => l10n.rhythmHearAnimals(g),
          onTap: _animals,
        ),
        FeltButton(
          key: const Key('hearBlocks'),
          big: false,
          icon: Icons.view_week_rounded,
          label: (l10n, g) => l10n.rhythmHearBlocks(g),
          onTap: _blocks,
        ),
        FeltButton(
          key: const Key('hearMove'),
          big: false,
          icon: Icons.directions_walk_rounded,
          label: (l10n, g) => l10n.rhythmHearMove(g),
          onTap: _moveToBeat,
        ),
      ],
    );
  }
}
