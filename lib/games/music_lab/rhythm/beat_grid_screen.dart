import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_service.dart';
import '../../../core/theme/theme.dart';
import '../logic/instrument_library.dart';
import '../logic/pitch_tasks.dart';
import '../logic/rhythm.dart';
import '../music_lab_data.dart';
import '../ui/felt_creatures.dart';
import '../ui/instrument_pop_in.dart';
import '../ui/task_kit.dart';
import 'rhythm_kit.dart';

/// "Play with it" of the rhythm module: the Beat Grid (brief, section
/// 13.2.11).
///
/// A sequencer of one bar with 8 steps (eighths) and 3 rows. The rows play
/// the drums (channel 10) or three notes of the instrument of the child.
/// The tempo dial goes from the turtle (slow) to the rabbit (fast). The
/// loop runs from the monotonic clock: each bar starts at the end of the
/// bar before it, so the beat does not drift.
class BeatGridScreen extends StatefulWidget {
  const BeatGridScreen({
    super.key,
    required this.session,
    required this.instrument,
  });

  final MusicLabSession session;
  final Instrument instrument;

  @override
  State<BeatGridScreen> createState() => _BeatGridScreenState();
}

class _BeatGridScreenState extends State<BeatGridScreen>
    with MusicTaskMixin, RhythmTaskMixin {
  @override
  MusicLabSession get session => widget.session;

  late final BeatGrid _grid = BeatGrid(
    rows: session.data.rhythm.gridDrums.length,
    steps: session.data.rhythm.gridSteps,
  );
  late int _bpm = session.data.rhythm.gridDefaultBpm;
  late final List<int> _notes = notesNearMiddle(
    session.data.rhythm.gridNotes,
    widget.instrument,
  );
  bool _drums = true;
  bool _playing = false;

  /// The number of the play run. Each start and each stop makes a new run.
  int _run = 0;
  int? _step;

  /// The clock time of the start of the next bar.
  Duration _nextBar = Duration.zero;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(
      instrument: widget.instrument,
      onStart: () => say((l10n, g) => l10n.beatGridIntro(g)),
    );
  }

  void _sound(int row) {
    final config = session.data.rhythm;
    if (_drums) {
      player.play(
        MidiChannels.drums,
        config.gridDrums[row],
        config.velocity,
        const Duration(milliseconds: 150),
      );
    } else {
      player.play(
        MidiChannels.child,
        _notes[row],
        config.velocity,
        eighthAt(_bpm) * 0.9,
      );
    }
  }

  void _toggle(int row, int step) {
    setState(() => _grid.toggle(row, step));
    if (_grid.isOn(row, step)) _sound(row);
  }

  void _start() {
    if (_playing) return;
    setState(() => _playing = true);
    _nextBar = session.clock.now + const Duration(milliseconds: 150);
    _bar(++_run);
  }

  void _bar(int run) {
    if (!_playing || !mounted || run != _run) return;
    final eighth = eighthAt(_bpm);
    final steps = _grid.steps;
    final lead = _nextBar - session.clock.now;
    _nextBar = _nextBar + eighth * steps;
    runEvents(
      [for (var i = 0; i < steps; i++) eighth * i],
      (step) {
        for (final row in _grid.rowsAt(step)) {
          _sound(row);
        }
        setState(() => _step = step);
      },
      lead: lead.isNegative ? Duration.zero : lead,
      tail: eighth,
    ).then((_) {
      // The next bar starts at the end of this bar. A stop completes the
      // future at once. Then the run is old, and the loop stops (see
      // StaircaseScreen).
      if (mounted && _playing && run == _run) _bar(run);
    });
  }

  void _stop() {
    _run++;
    setState(() {
      _playing = false;
      _step = null;
    });
    stopEvents();
  }

  @override
  void dispose() {
    _playing = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final config = session.data.rhythm;
    final theme = Theme.of(context);
    const rowColors = [Color(0xFF90CAF9), Color(0xFFF4A3A8), Color(0xFFA5D6A7)];
    final position =
        (_bpm - config.gridMinBpm) / (config.gridMaxBpm - config.gridMinBpm);
    return TaskScaffold(
      title: (l10n, g) => l10n.musicPlayWithIt(g),
      session: session,
      popIn: popIn,
      // The grid fills the top of the screen. The picture of the instrument
      // shows in the bottom left corner, left of the tempo dial.
      popInEdge: InstrumentPopInEdge.bottom,
      body: Directionality(
        textDirection: TextDirection.ltr,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
          child: Column(
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final size =
                        ((box.maxWidth - 16 * _grid.steps) / _grid.steps).clamp(
                          40.0,
                          (box.maxHeight - 12 * _grid.rows) / _grid.rows,
                        );
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var row = 0; row < _grid.rows; row++)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var step = 0; step < _grid.steps; step++)
                                Padding(
                                  padding: EdgeInsets.fromLTRB(
                                    // A larger gap after each beat.
                                    step.isEven ? 12 : 4,
                                    6,
                                    4,
                                    6,
                                  ),
                                  child: Listener(
                                    key: Key('gridCell_${row}_$step'),
                                    behavior: HitTestBehavior.opaque,
                                    onPointerDown: (_) => _toggle(row, step),
                                    child: SizedBox(
                                      width: size,
                                      height: size,
                                      child: Stitched(
                                        color: _grid.isOn(row, step)
                                            ? rowColors[row % 3]
                                            : theme.colorScheme.surface
                                                  .withValues(alpha: 0.6),
                                        elevation: step == _step ? 4 : 1.2,
                                        child: const SizedBox.expand(),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                      ],
                    );
                  },
                ),
              ),
              // The tempo dial: the turtle (slow) on the left, the rabbit
              // (fast) on the right.
              Row(
                children: [
                  // The space of the picture of the instrument (the body
                  // has a padding of 32).
                  const SizedBox(width: InstrumentPopIn.visibleWidth - 32),
                  const CreatureView(Creature.turtle, size: 72),
                  Expanded(
                    child: Slider(
                      key: const Key('tempoDial'),
                      value: position.clamp(0.0, 1.0),
                      onChanged: (value) => setState(
                        () => _bpm = tempoAt(
                          value,
                          config.gridMinBpm,
                          config.gridMaxBpm,
                        ),
                      ),
                    ),
                  ),
                  const CreatureView(Creature.rabbit, size: 72),
                ],
              ),
            ],
          ),
        ),
      ),
      buttons: [
        if (_playing)
          FeltButton(
            key: const Key('gridStop'),
            icon: Icons.stop_rounded,
            label: (l10n, g) => l10n.beatGridStop(g),
            onTap: _stop,
          )
        else
          FeltButton(
            key: const Key('gridPlay'),
            icon: Icons.play_arrow_rounded,
            label: (l10n, g) => l10n.beatGridPlay(g),
            onTap: _start,
          ),
        FeltButton(
          key: const Key('gridClear'),
          icon: Icons.delete_sweep_rounded,
          label: (l10n, g) => l10n.beatGridClear(g),
          big: false,
          onTap: () => setState(_grid.clear),
        ),
        FeltButton(
          key: const Key('gridDrums'),
          icon: Icons.album_rounded,
          label: (l10n, g) => l10n.beatGridDrums(g),
          big: false,
          color: _drums ? const Color(0xFFF6C453) : null,
          onTap: () => setState(() => _drums = true),
        ),
        FeltButton(
          key: const Key('gridInstrument'),
          icon: Icons.music_note_rounded,
          label: (l10n, g) => l10n.beatGridInstrument(g),
          big: false,
          color: _drums ? null : const Color(0xFFF6C453),
          onTap: () => setState(() => _drums = false),
        ),
      ],
    );
  }
}
