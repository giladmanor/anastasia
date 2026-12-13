import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_service.dart';
import '../../../core/theme/theme.dart';
import '../../../core/ui/child_text.dart';
import '../logic/adaptive_ladder.dart';
import '../logic/instrument_library.dart';
import '../logic/pitch_record.dart';
import '../logic/pitch_tasks.dart';
import '../music_lab_data.dart';
import '../ui/felt_creatures.dart';
import '../ui/task_kit.dart';
import 'contour_screen.dart' show PitchPhase;
import 'pitch_attempts.dart';

/// "Sort the animals" (level 2, brief, section 13.2.5).
///
/// Three animals sing one note each. The child taps an animal to hear it,
/// and taps the animals in order from the lowest to the highest. The
/// order shows in the three places of the row. The gap between the notes
/// gets smaller with success. After a wrong order, the animals sing from
/// the lowest to the highest, and the child can try again.
class SortAnimalsScreen extends StatefulWidget {
  const SortAnimalsScreen({
    super.key,
    required this.session,
    required this.instrument,
    this.random,
  });

  final MusicLabSession session;
  final Instrument instrument;
  final Random? random;

  @override
  State<SortAnimalsScreen> createState() => _SortAnimalsScreenState();
}

class _SortAnimalsScreenState extends State<SortAnimalsScreen>
    with MusicTaskMixin {
  static const String _type = 'sort_animals';
  static const List<Creature> _animals = [
    Creature.cat,
    Creature.frog,
    Creature.chick,
  ];

  @override
  MusicLabSession get session => widget.session;

  late final Random _random = widget.random ?? Random();
  late final PitchRecord _record = loadPitchRecord(session);
  late final AdaptiveLadder _ladder = AdaptiveLadder(
    steps: session.data.pitch.tasks.sortGaps.length,
    stepUpAfter: session.data.pitch.tasks.stepUpAfter,
    stepDownAfter: session.data.pitch.tasks.stepDownAfter,
    level: _record.taskLevels[_type] ?? 0,
  );
  PitchPhase _phase = PitchPhase.listening;
  List<int> _notes = const [60, 64, 67];

  /// The animals in the order of the child (indexes into [_notes]).
  final List<int> _order = [];
  int? _singing;
  bool _answered = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(
      program: widget.instrument.midiProgram,
      onStart: () async {
        await say((l10n, g) => l10n.sortIntro(g));
        if (mounted) _ask();
      },
    );
  }

  Duration get _length =>
      Duration(milliseconds: session.data.pitch.tasks.noteMs);

  void _ask() {
    final gap = session.data.pitch.tasks.sortGaps[_ladder.level];
    _notes =
        sortNotes(gap, widget.instrument, _random) ??
        [widget.instrument.low, widget.instrument.low, widget.instrument.low];
    _order.clear();
    _answered = false;
    setState(() => _phase = PitchPhase.answering);
    startAnswerTimer();
  }

  Future<void> _sing(int animal) async {
    setState(() => _singing = animal);
    player.play(
      MidiChannels.child,
      _notes[animal],
      session.data.pitch.higherLower.velocity,
      _length,
    );
    if (await wait(_length) && _singing == animal) {
      setState(() => _singing = null);
    }
  }

  void _onAnimal(int animal) {
    if (_phase != PitchPhase.answering) return;
    _sing(animal);
    setState(() {
      if (_order.contains(animal)) {
        _order.remove(animal);
      } else if (_order.length < 3) {
        _order.add(animal);
      }
    });
  }

  Future<void> _submit() async {
    if (_phase != PitchPhase.answering || _order.length < 3) return;
    final correct = isSortedLowToHigh(_notes, _order);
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
      if (await wait(const Duration(milliseconds: 500))) _ask();
      return;
    }
    setState(() => _phase = PitchPhase.wrong);
    await say((l10n, g) => l10n.sortWrong(g));
    if (!mounted) return;
    final sorted = [0, 1, 2]..sort((a, b) => _notes[a].compareTo(_notes[b]));
    for (final animal in sorted) {
      if (!mounted) return;
      await _sing(animal);
      if (!await wait(const Duration(milliseconds: 150))) return;
    }
  }

  void _retry() {
    setState(() {
      _order.clear();
      _phase = PitchPhase.answering;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.titleLarge?.copyWith(
      fontWeight: FontWeight.w700,
    );
    return TaskScaffold(
      title: (l10n, g) => l10n.taskSortAnimals(g),
      session: session,
      body: Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            // The animals to tap.
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < 3; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: GestureDetector(
                      key: Key('sortAnimal_$i'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _onAnimal(i),
                      child: Opacity(
                        opacity: _order.contains(i) ? 0.35 : 1,
                        child: AnimatedScale(
                          duration: const Duration(milliseconds: 150),
                          scale: _singing == i ? 1.15 : 1,
                          child: CreatureView(_animals[i], size: 150),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            // The row of three places, low to high.
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ChildText((l10n, g) => l10n.sortLow(g), style: labelStyle),
                const SizedBox(width: 12),
                for (var place = 0; place < 3; place++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Stitched(
                      key: Key('sortPlace_$place'),
                      color: stairTint(place),
                      elevation: 1.5,
                      child: SizedBox(
                        width: 130,
                        height: 80.0 + 30 * place,
                        child: place < _order.length
                            ? Center(
                                child: CreatureView(
                                  _animals[_order[place]],
                                  size: 76,
                                ),
                              )
                            : null,
                      ),
                    ),
                  ),
                const SizedBox(width: 12),
                ChildText((l10n, g) => l10n.sortHigh(g), style: labelStyle),
              ],
            ),
          ],
        ),
      ),
      buttons: [
        if (_phase == PitchPhase.wrong)
          FeltButton(
            key: const Key('taskRetry'),
            icon: Icons.replay_rounded,
            label: (l10n, g) => l10n.higherLowerRetry(g),
            onTap: _retry,
          )
        else
          FeltButton(
            key: const Key('sortDone'),
            icon: Icons.check_rounded,
            label: (l10n, g) => l10n.musicDone(g),
            enabled: _phase == PitchPhase.answering && _order.length == 3,
            onTap: _submit,
          ),
      ],
    );
  }
}

/// A soft color for place [i] of a row (low to high).
Color stairTint(int i) =>
    const [Color(0xFFF2A65A), Color(0xFFA5D6A7), Color(0xFF90CAF9)][i % 3];
