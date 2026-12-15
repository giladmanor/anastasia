import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_service.dart';
import '../logic/adaptive_ladder.dart';
import '../logic/instrument_library.dart';
import '../logic/pitch_config.dart';
import '../logic/pitch_record.dart';
import '../logic/pitch_tasks.dart';
import '../music_lab_data.dart';
import '../ui/task_kit.dart';
import '../ui/tone_circle.dart';
import 'contour_screen.dart' show PitchPhase;
import 'pitch_attempts.dart';

/// "Play it back" (level 3, brief, section 13.2.5): a memory game on a
/// round felt drum with tone fields.
///
/// The game plays the start of a well-known tune in the public domain
/// (`curriculum/music/pitch.yaml`, `memory.tunes`): folk tunes and themes
/// of classical composers, with their rhythm. Each step of the ladder asks
/// only for the tunes that fit it (the length and the first step of the
/// tune). After a correct answer, the voice says the name of the tune and
/// of its composer. Each field lights up
/// when its note plays. Then the child plays the notes back. The number of
/// notes grows with success and gets smaller after misses (an adaptive
/// ladder). After a wrong note, the voice says "listen again", the game
/// plays the notes again, and the child starts again. Only the first try
/// of each tune counts.
///
/// This task replaces "Make a going-up tune" (task key `going_up`). The
/// stored level of the old task stays in the progress, and the game does
/// not read it.
class TuneMemoryScreen extends StatefulWidget {
  const TuneMemoryScreen({
    super.key,
    required this.session,
    required this.instrument,
    this.random,
  });

  final MusicLabSession session;
  final Instrument instrument;
  final Random? random;

  @override
  State<TuneMemoryScreen> createState() => _TuneMemoryScreenState();
}

class _TuneMemoryScreenState extends State<TuneMemoryScreen>
    with MusicTaskMixin {
  static const String _type = 'tune_memory';

  @override
  MusicLabSession get session => widget.session;

  MemoryConfig get _config => session.data.pitch.tasks.memory;

  late final Random _random = widget.random ?? Random();
  late final PitchRecord _record = loadPitchRecord(session);
  late final AdaptiveLadder _ladder = AdaptiveLadder(
    steps: _config.lengths.length,
    stepUpAfter: _config.stepUpAfter,
    stepDownAfter: _config.stepDownAfter,
    level: _record.taskLevels[_type] ?? 0,
  );

  /// The notes of the fields, moved into the range of the instrument.
  late final List<int> _fieldNotes = notesNearMiddle(
    _config.fields,
    widget.instrument,
  );

  PitchPhase _phase = PitchPhase.listening;
  MemoryTune? _tune;

  /// The fields of the notes to play back.
  List<int> _target = const [];

  /// The time from the start of each note to the start of the next note.
  List<Duration> _lengths = const [];
  final List<int> _played = [];
  bool _answered = false;
  int? _lit;
  int _flash = 0;
  int _run = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(
      instrument: widget.instrument,
      onStart: () async {
        await say((l10n, g) => l10n.memoryIntro(g));
        if (mounted) await _next();
      },
    );
  }

  /// Selects a tune that fits the step of the ladder (its length and its
  /// first step), never the same tune two times in a row.
  Future<void> _next() async {
    final tune = pickMemoryTune(_config, _ladder.level, _random, _tune);
    _tune = tune;
    final length = _config.lengths[_ladder.level];
    final notes = tuneStart(tune.notes, length);
    _target = [for (final note in notes) _config.fields.indexOf(note)];
    _lengths = memoryNoteLengths(_config, tune, notes.length);
    _answered = false;
    await _playTarget();
  }

  Duration get _length => Duration(milliseconds: _config.noteMs);

  Future<void> _playTarget() async {
    final run = ++_run;
    setState(() {
      _phase = PitchPhase.listening;
      _played.clear();
    });
    if (!await wait(const Duration(milliseconds: 300))) return;
    for (var i = 0; i < _target.length; i++) {
      if (!mounted || run != _run) return;
      final field = _target[i];
      // The note sounds for most of its time, then a short silence.
      final time = _lengths[i];
      final sound = time * 0.82;
      setState(() => _lit = field);
      _sound(field, sound);
      if (!await wait(sound)) return;
      if (run != _run) return;
      setState(() => _lit = null);
      if (!await wait(time - sound)) return;
    }
    if (run != _run) return;
    setState(() => _phase = PitchPhase.answering);
    startAnswerTimer();
    await say((l10n, g) => l10n.memoryYourTurn(g));
  }

  void _sound(int field, [Duration? length]) => player.play(
    MidiChannels.child,
    _fieldNotes[field],
    session.data.pitch.higherLower.velocity,
    length ?? _length,
  );

  Future<void> _lightUp(int field) async {
    final flash = ++_flash;
    setState(() => _lit = field);
    if (!await wait(const Duration(milliseconds: 250))) return;
    if (flash == _flash) setState(() => _lit = null);
  }

  Future<void> _onField(int field) async {
    if (_phase != PitchPhase.answering) {
      // Free play while the game waits: the field only sounds.
      if (_phase == PitchPhase.correct) return;
      if (_phase == PitchPhase.listening) return;
    }
    _sound(field);
    _lightUp(field);
    _played.add(field);
    final good = playedSoFarCorrect(_played, _target);
    if (good && _played.length < _target.length) return;
    _phase = good ? PitchPhase.correct : PitchPhase.wrong;
    var mastered = false;
    var steppedUp = false;
    if (!_answered) {
      _answered = true;
      final difficulty = _ladder.level;
      steppedUp = _ladder.record(good).steppedUp;
      _record.taskLevels[_type] = _ladder.level;
      mastered = recordPitchAttempt(
        session,
        _record,
        taskType: _type,
        level: 3,
        difficulty: difficulty,
        correct: good,
        responseTimeMs: responseTimeMs,
      );
    }
    setState(() {});
    if (!await wait(_length)) return;
    if (good) {
      if (mastered) {
        await say((l10n, g) => l10n.pitchMasteredLine(g));
      } else {
        final tune = _tune!;
        final composer = tune.composerName;
        await say(
          composer == null
              ? (l10n, g) => l10n.memoryTuneDone(g, tune.name)
              : (l10n, g) => l10n.memoryTuneDoneBy(g, tune.name, composer),
        );
        if (steppedUp) await say((l10n, g) => l10n.memoryLonger(g));
      }
      if (await wait(const Duration(milliseconds: 400))) await _next();
      return;
    }
    await say((l10n, g) => l10n.memoryWrong(g));
    if (mounted) await _playTarget();
  }

  @override
  Widget build(BuildContext context) {
    return TaskScaffold(
      title: (l10n, g) => l10n.taskTuneMemory(g),
      session: session,
      popIn: popIn,
      top: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: _Progress(
          key: const Key('memoryProgress'),
          total: _target.length,
          done: _phase == PitchPhase.answering || _phase == PitchPhase.correct
              ? _played.length
              : 0,
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ToneCircle(
          fieldCount: _config.fields.length,
          lit: _lit,
          enabled: _phase == PitchPhase.answering,
          onField: _onField,
        ),
      ),
      buttons: [
        FeltButton(
          key: const Key('memoryReplay'),
          icon: Icons.volume_up_rounded,
          label: (l10n, g) => l10n.higherLowerReplay(g),
          enabled: _phase == PitchPhase.answering,
          onTap: _playTarget,
        ),
      ],
    );
  }
}

/// One small dot for each note to play back. A played note fills its dot.
class _Progress extends StatelessWidget {
  const _Progress({super.key, required this.total, required this.done});

  final int total;
  final int done;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      textDirection: TextDirection.ltr,
      children: [
        for (var i = 0; i < total; i++)
          Container(
            width: 18,
            height: 18,
            margin: const EdgeInsets.symmetric(horizontal: 5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < done ? scheme.primary : Colors.transparent,
              border: Border.all(color: scheme.primary, width: 2.5),
            ),
          ),
      ],
    );
  }
}
