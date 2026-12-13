import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_service.dart';
import '../../../core/theme/theme.dart';
import '../../../core/ui/child_text.dart';
import '../logic/instrument_library.dart';
import '../logic/staircase.dart';
import '../music_lab_data.dart';
import '../rhythm/rhythm_kit.dart';
import '../ui/instrument_pop_in.dart';
import '../ui/module_hub_screen.dart';
import '../ui/stairs_view.dart';
import '../ui/task_kit.dart';

/// The pitch staircase ("Play with it", brief, section 13.2.5).
///
/// Free play: the screen shows 8 steps. A tap on a step moves the
/// character there and plays the note of the step at once (on the pointer
/// down). The arrow buttons move one step. The "giant leap" buttons move
/// all the steps one octave up or down, if the range of the instrument
/// permits it.
///
/// The step sequence: a grid with one column for each beat and one row for
/// each step (the highest row at the top). The child selects one step (or
/// none) for each beat, then plays the sequence. A marker moves on the
/// beats, and the character jumps to the step of each beat. The child can
/// select 4, 8, or 16 beats (`curriculum/music/pitch.yaml`). This is a
/// first step to make music on a computer: an instrument, notes on beats,
/// play, change.
///
/// The steps go from left (low) to right (high), as on a piano, also in
/// the right-to-left layout. The beats go from left to right.
class StaircaseScreen extends StatefulWidget {
  const StaircaseScreen({
    super.key,
    required this.session,
    required this.instrument,
  });

  final MusicLabSession session;
  final Instrument instrument;

  @override
  State<StaircaseScreen> createState() => _StaircaseScreenState();
}

class _StaircaseScreenState extends State<StaircaseScreen>
    with MusicTaskMixin, RhythmTaskMixin {
  @override
  MusicLabSession get session => widget.session;

  late Instrument _instrument = widget.instrument;
  late Staircase _stairs = _makeStairs();
  late final StepSequence _sequence = StepSequence(
    session.data.pitch.staircase.defaultBeats,
  );
  bool _playing = false;
  int? _beat;

  /// The number of the play run. Each start and each stop makes a new
  /// run. A loop of an old run does not continue.
  int _run = 0;

  /// The clock time of the start of the next loop of the sequence.
  Duration _nextLoop = Duration.zero;

  Staircase _makeStairs() =>
      Staircase.forInstrument(session.data.pitch.staircase, _instrument);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(
      instrument: _instrument,
      onStart: () => say((l10n, g) => l10n.staircaseIntro(g)),
    );
  }

  @override
  void dispose() {
    _playing = false;
    super.dispose();
  }

  Duration get _beatLength => Duration(
    microseconds: 60000000 ~/ session.data.pitch.staircase.sequenceBpm,
  );

  void _play(int? note, {Duration? length}) {
    if (note == null) return;
    final config = session.data.pitch.staircase;
    player.play(
      MidiChannels.child,
      note,
      config.velocity,
      length ?? Duration(milliseconds: config.noteMs),
    );
    setState(() {});
  }

  void _leap(bool up) {
    final note = up ? _stairs.leapUp() : _stairs.leapDown();
    if (note == null) {
      say((l10n, g) => l10n.staircaseLeapBlocked(g));
      return;
    }
    say(
      up
          ? (l10n, g) => l10n.staircaseLeapUp(g)
          : (l10n, g) => l10n.staircaseLeapDown(g),
    );
    _play(note);
  }

  Future<void> _changeInstrument() async {
    final instrument = await chooseInstrument(context, session);
    if (instrument == null || !mounted) return;
    midi.programChange(MidiChannels.child, instrument.midiProgram);
    final look = lookOf(instrument);
    setLook(MidiChannels.child, look);
    // The picture of the new instrument pops in.
    popIn.show(look);
    setState(() {
      _instrument = instrument;
      final position = _stairs.position;
      _stairs = _makeStairs()..position = position;
    });
  }

  void _toggleCell(int beat, int step) {
    final value = _sequence.toggle(beat, step);
    if (value != null) _play(_stairs.goTo(value));
    setState(() {});
  }

  void _setBeats(int beats) {
    if (beats == _sequence.beats) return;
    setState(() => _sequence.resize(beats));
    if (_playing) {
      _stop();
      _start();
    }
  }

  void _clear() => setState(_sequence.clear);

  void _start() {
    if (_playing) return;
    if (_sequence.isEmpty) {
      say((l10n, g) => l10n.sequenceEmpty(g));
      return;
    }
    setState(() => _playing = true);
    _nextLoop = session.clock.now + const Duration(milliseconds: 150);
    _loop(++_run);
  }

  void _loop(int run) {
    if (!_playing || !mounted || run != _run) return;
    final beat = _beatLength;
    final beats = _sequence.beats;
    final lead = _nextLoop - session.clock.now;
    _nextLoop = _nextLoop + beat * beats;
    runEvents(
      [for (var i = 0; i < beats; i++) beat * i],
      (index) {
        final step = index < _sequence.beats ? _sequence.stepAt(index) : null;
        if (step != null) _play(_stairs.goTo(step), length: beat * 0.9);
        setState(() => _beat = index);
      },
      lead: lead.isNegative ? Duration.zero : lead,
      tail: beat,
    ).then((_) {
      // The next loop starts at the end of this loop. A stop completes the
      // future at once. Then the run is old, and the loop stops. Without
      // this check, a stop and a start (for example a change of the number
      // of beats) gave two loops that completed the future of each other
      // without end, and the app froze.
      if (mounted && _playing && run == _run) _loop(run);
    });
  }

  void _stop() {
    _run++;
    setState(() {
      _playing = false;
      _beat = null;
    });
    stopEvents();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final config = session.data.pitch.staircase;
    return Scaffold(
      appBar: AppBar(
        title: ChildText((l10n, g) => l10n.musicPlayWithIt(g)),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 16),
            child: InstrumentChip(
              instrument: _instrument,
              onTap: _changeInstrument,
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: Column(
              children: [
                ValueListenableBuilder<MidiStatus>(
                  valueListenable: midi.status,
                  builder: (context, status, _) =>
                      status == MidiStatus.unavailable
                      ? Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: ChildText(
                            (l10n, g) => l10n.musicNoSound(g),
                            key: const Key('musicNoSound'),
                            style: theme.textTheme.titleMedium,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                Expanded(
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(flex: 4, child: _freePlay()),
                        Expanded(
                          flex: 5,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(8, 16, 24, 8),
                            child: _SequenceGrid(
                              sequence: _sequence,
                              stepCount: _stairs.stepCount,
                              beat: _beat,
                              onCell: _toggleCell,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 14,
                    runSpacing: 10,
                    children: [
                      if (_playing)
                        FeltButton(
                          key: const Key('sequenceStop'),
                          icon: Icons.stop_rounded,
                          label: (l10n, g) => l10n.sequenceStop(g),
                          onTap: _stop,
                        )
                      else
                        FeltButton(
                          key: const Key('sequencePlay'),
                          icon: Icons.play_arrow_rounded,
                          label: (l10n, g) => l10n.sequencePlay(g),
                          onTap: _start,
                        ),
                      for (final beats in config.sequenceBeats)
                        FeltButton(
                          key: Key('sequenceBeats_$beats'),
                          big: false,
                          color: beats == _sequence.beats
                              ? const Color(0xFFF6C453)
                              : null,
                          label: (l10n, g) => l10n.sequenceBeats(g, beats),
                          onTap: () => _setBeats(beats),
                        ),
                      FeltButton(
                        key: const Key('sequenceClear'),
                        icon: Icons.cleaning_services_rounded,
                        big: false,
                        label: (l10n, g) => l10n.sequenceClear(g),
                        onTap: _clear,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Positioned.fill(child: InstrumentPopIn(controller: popIn)),
        ],
      ),
    );
  }

  /// The free play: the octave meter, the steps, and the step buttons.
  Widget _freePlay() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 8, 8),
      child: Column(
        children: [
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: StairsView(
                    stepCount: _stairs.stepCount,
                    position: _stairs.position,
                    onStep: (step) => _play(_stairs.goTo(step)),
                  ),
                ),
                // The meter is on the right of the steps. The top left stays
                // free for the picture of the instrument.
                const SizedBox(width: 16),
                _OctaveMeter(stairs: _stairs),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // The space on the left is for the picture of the instrument, if
          // the screen is wide enough.
          LayoutBuilder(
            builder: (context, box) => Padding(
              padding: EdgeInsets.only(left: box.maxWidth > 600 ? 110 : 0),
              child: Wrap(
                // Low on the left, high on the right, as the steps. The text
                // in each button keeps the direction of the app.
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 8,
                children: [
                  _ControlButton(
                    key: const Key('stairsLeapDown'),
                    icon: Icons.keyboard_double_arrow_down_rounded,
                    label: (l10n, g) => l10n.staircaseLeapDown(g),
                    enabled: _stairs.canLeapDown,
                    onTap: () => _leap(false),
                  ),
                  _ControlButton(
                    key: const Key('stairsDown'),
                    icon: Icons.arrow_downward_rounded,
                    label: (l10n, g) => l10n.staircaseDown(g),
                    enabled: _stairs.canStepDown,
                    onTap: () => _play(_stairs.stepDown()),
                  ),
                  _ControlButton(
                    key: const Key('stairsUp'),
                    icon: Icons.arrow_upward_rounded,
                    label: (l10n, g) => l10n.staircaseUp(g),
                    enabled: _stairs.canStepUp,
                    onTap: () => _play(_stairs.stepUp()),
                  ),
                  _ControlButton(
                    key: const Key('stairsLeapUp'),
                    icon: Icons.keyboard_double_arrow_up_rounded,
                    label: (l10n, g) => l10n.staircaseLeapUp(g),
                    enabled: _stairs.canLeapUp,
                    onTap: () => _leap(true),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The grid of the step sequence: one column for each beat, one row for
/// each step (the highest step at the top). A selected cell has the color
/// of its step. The column of the beat that plays has a marker.
class _SequenceGrid extends StatelessWidget {
  const _SequenceGrid({
    required this.sequence,
    required this.stepCount,
    required this.beat,
    required this.onCell,
  });

  final StepSequence sequence;
  final int stepCount;
  final int? beat;
  final void Function(int beat, int step) onCell;

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    return LayoutBuilder(
      builder: (context, box) {
        final beats = sequence.beats;
        // A larger gap after each group of 4 beats.
        final groups = (beats - 1) ~/ 4;
        const gap = 4.0;
        const groupGap = 10.0;
        final cellW =
            (box.maxWidth - gap * (beats - 1) - groupGap * groups) / beats;
        final cellH = (box.maxHeight - gap * (stepCount - 1)) / stepCount;
        final cell = cellW < cellH ? cellW : cellH;
        final width = cell * beats + gap * (beats - 1) + groupGap * groups;
        return Center(
          child: SizedBox(
            key: const Key('sequenceGrid'),
            width: width,
            height: cell * stepCount + gap * (stepCount - 1),
            child: Stack(
              children: [
                for (var b = 0; b < beats; b++)
                  for (var s = 0; s < stepCount; s++)
                    Positioned(
                      left: b * (cell + gap) + (b ~/ 4) * groupGap,
                      top: (stepCount - 1 - s) * (cell + gap),
                      width: cell,
                      height: cell,
                      child: Listener(
                        key: Key('sequenceCell_${b}_$s'),
                        behavior: HitTestBehavior.opaque,
                        onPointerDown: (_) => onCell(b, s),
                        child: Stitched(
                          color: sequence.stepAt(b) == s
                              ? stairColors[s % stairColors.length]
                              : beat == b
                              ? const Color(0xFFFFF3C4)
                              : surface.withValues(alpha: 0.6),
                          elevation: beat == b ? 3 : 1,
                          borderRadius: BorderRadius.circular(cell * 0.2),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Shows the octave of the staircase inside the range of the instrument:
/// one dot for each octave, the current one full.
class _OctaveMeter extends StatelessWidget {
  const _OctaveMeter({required this.stairs});

  final Staircase stairs;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final below =
        ((stairs.steps.first + stairs.shift - stairs.low) ~/ stairs.leap).clamp(
          0,
          6,
        );
    final above =
        ((stairs.high - stairs.steps.last - stairs.shift) ~/ stairs.leap).clamp(
          0,
          6,
        );
    return Column(
      key: const Key('stairsOctaveMeter'),
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < above + below + 1; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i == above ? scheme.primary : Colors.transparent,
                border: Border.all(color: scheme.primary, width: 3),
              ),
            ),
          ),
      ],
    );
  }
}

/// A big felt button with an icon and a label. The child can tap it also
/// when it is not enabled: then it does nothing, and it looks pale.
class _ControlButton extends StatelessWidget {
  const _ControlButton({
    super.key,
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final GenderedString label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        // The note starts on the pointer down, with no delay.
        onPointerDown: (_) => onTap(),
        child: Stitched(
          color: theme.colorScheme.surface,
          elevation: 2,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 44),
              const SizedBox(width: 8),
              ChildText(
                label,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
