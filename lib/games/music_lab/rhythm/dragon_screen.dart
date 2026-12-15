import 'package:material_ui/material_ui.dart';

import '../logic/rhythm.dart';
import '../logic/rhythm_record.dart';
import '../music_lab_data.dart';
import '../ui/felt_creatures.dart';
import '../ui/task_kit.dart';
import 'rhythm_kit.dart';

/// "Make a rhythm the dragon can dance to" (level 3, brief, section
/// 13.2.11).
///
/// The child adds long and short blocks to a bar. "Done!" plays the
/// rhythm and checks that it fills the bar and has at least one long note
/// and one short note. The dragon dances on each note.
class DragonScreen extends StatefulWidget {
  const DragonScreen({super.key, required this.session});

  final MusicLabSession session;

  @override
  State<DragonScreen> createState() => _DragonScreenState();
}

class _DragonScreenState extends State<DragonScreen>
    with MusicTaskMixin, RhythmTaskMixin {
  static const String _type = 'dragon';

  @override
  MusicLabSession get session => widget.session;

  late final RhythmRecord _record = loadRhythmRecord(session);
  final List<int> _pattern = [];
  bool _playing = false;
  bool _answered = false;
  int? _block;
  int _dance = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(
      onStart: () async {
        await say((l10n, g) => l10n.dragonIntro(g));
        startAnswerTimer();
      },
    );
  }

  int get _bar => session.data.rhythm.dragonBarEighths;

  void _add(int eighths) {
    if (_playing) return;
    if (patternEighths(_pattern) + eighths > _bar) return;
    patternHit();
    setState(() => _pattern.add(eighths));
  }

  Future<void> _play() async {
    if (_playing || _pattern.isEmpty) return;
    setState(() => _playing = true);
    await playPattern(
      _pattern,
      session.data.rhythm.dragonBpm,
      onNote: (block) => setState(() {
        _block = block;
        if (block != null) _dance++;
      }),
    );
    if (mounted) setState(() => _playing = false);
  }

  Future<void> _done() async {
    if (_playing) return;
    final config = session.data.rhythm;
    final check = checkDragon(
      _pattern,
      barEighths: config.dragonBarEighths,
      long: config.dragonLong,
      short: config.dragonShort,
    );
    if (check == DragonCheck.notFull) {
      await say((l10n, g) => l10n.dragonNotFull(g));
      return;
    }
    await _play();
    if (!mounted) return;
    final correct = check == DragonCheck.ok;
    var mastered = false;
    if (!_answered) {
      _answered = true;
      mastered = recordRhythmAttempt(
        session,
        _record,
        taskType: _type,
        level: 3,
        difficulty: 0,
        correct: correct,
        responseTimeMs: responseTimeMs,
      );
    }
    switch (check) {
      case DragonCheck.ok:
        await say(
          mastered
              ? (l10n, g) => l10n.rhythmMasteredLine(g)
              : (l10n, g) => l10n.dragonOk(g),
        );
        if (!mounted) return;
        setState(() {
          _pattern.clear();
          _answered = false;
        });
        startAnswerTimer();
      case DragonCheck.needLong:
        await say((l10n, g) => l10n.dragonNeedLong(g));
      case DragonCheck.needShort:
        await say((l10n, g) => l10n.dragonNeedShort(g));
      case DragonCheck.notFull:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;
    final config = session.data.rhythm;
    final full = patternEighths(_pattern) >= _bar;
    return TaskScaffold(
      title: (l10n, g) => l10n.taskDragon(g),
      session: session,
      popIn: popIn,
      body: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          AnimatedRotation(
            key: const Key('dragon'),
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 120),
            turns: _playing ? (_dance.isEven ? 0.03 : -0.03) : 0,
            child: const CreatureView(Creature.dragon, size: 240),
          ),
          // The bar: the blocks of the child, then an empty space.
          Directionality(
            textDirection: TextDirection.ltr,
            child: Container(
              key: const Key('dragonBar'),
              width: 64.0 * _bar + 22,
              height: 90,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFF3B2232), width: 3),
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: PatternBlocks(
                  pattern: _pattern,
                  active: _block,
                  eighthWidth: 64,
                  height: 68,
                  color: const Color(0xFF81C784),
                  syllables: session.data.rhythm.syllables,
                ),
              ),
            ),
          ),
        ],
      ),
      buttons: [
        FeltButton(
          key: const Key('dragonLong'),
          icon: Icons.horizontal_rule_rounded,
          label: (l10n, g) => l10n.dragonLong(g),
          enabled:
              !_playing && patternEighths(_pattern) + config.dragonLong <= _bar,
          onTap: () => _add(config.dragonLong),
        ),
        FeltButton(
          key: const Key('dragonShort'),
          icon: Icons.more_horiz_rounded,
          label: (l10n, g) => l10n.dragonShort(g),
          enabled:
              !_playing &&
              patternEighths(_pattern) + config.dragonShort <= _bar,
          onTap: () => _add(config.dragonShort),
        ),
        FeltButton(
          key: const Key('dragonUndo'),
          icon: Icons.backspace_rounded,
          label: (l10n, g) => l10n.tuneUndo(g),
          big: false,
          enabled: !_playing && _pattern.isNotEmpty,
          onTap: () => setState(_pattern.removeLast),
        ),
        FeltButton(
          key: const Key('dragonPlay'),
          icon: Icons.play_arrow_rounded,
          label: (l10n, g) => l10n.tunePlay(g),
          big: false,
          enabled: !_playing && _pattern.isNotEmpty,
          onTap: _play,
        ),
        FeltButton(
          key: const Key('dragonDone'),
          icon: Icons.check_rounded,
          label: (l10n, g) => l10n.musicDone(g),
          enabled: !_playing && full,
          onTap: _done,
        ),
      ],
    );
  }
}
