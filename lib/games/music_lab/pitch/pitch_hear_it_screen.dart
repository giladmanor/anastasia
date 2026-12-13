import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_service.dart';
import '../../../core/theme/theme.dart';
import '../logic/instrument_library.dart';
import '../logic/pitch_tasks.dart';
import '../music_lab_data.dart';
import '../ui/felt_creatures.dart';
import '../ui/task_kit.dart';

/// "Hear it" of the pitch module (brief, section 13.2.5).
///
/// - The elevator: a note rises and falls, and the elevator moves with it.
/// - The bear and the bird: the bear sings a song low, the bird sings the
///   same song high.
///
/// One instrument, one velocity, and one note length, on MIDI channel 4.
class PitchHearItScreen extends StatefulWidget {
  const PitchHearItScreen({
    super.key,
    required this.session,
    required this.instrument,
  });

  final MusicLabSession session;
  final Instrument instrument;

  @override
  State<PitchHearItScreen> createState() => _PitchHearItScreenState();
}

enum _Demo { none, elevator, animals }

class _PitchHearItScreenState extends State<PitchHearItScreen>
    with MusicTaskMixin {
  @override
  MusicLabSession get session => widget.session;

  _Demo _demo = _Demo.none;

  /// The floor of the elevator (0 is the lowest).
  int _floor = 0;

  /// True while the note of the floor sounds.
  bool _sounding = false;

  bool get _reduceMotion =>
      MediaQuery.maybeDisableAnimationsOf(context) == true;

  /// The animal that sings now: 0 the bear, 1 the bird, or null.
  int? _singer;
  int _run = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(onStart: () => say((l10n, g) => l10n.pitchHearIntro(g)));
    midi.programChange(MidiChannels.demo, widget.instrument.midiProgram);
    // The picture of the instrument pops in when the demo plays.
    setLook(MidiChannels.demo, lookOf(widget.instrument));
  }

  /// The time of one move of the elevator. The note starts when the car
  /// stops at its floor.
  static const Duration _move = Duration(milliseconds: 200);

  Duration get _length =>
      Duration(milliseconds: session.data.pitch.hearIt.noteMs);

  Future<void> _elevator() async {
    final run = ++_run;
    final config = session.data.pitch.hearIt;
    setState(() {
      _demo = _Demo.elevator;
      _floor = 0;
      _sounding = false;
    });
    await say((l10n, g) => l10n.pitchElevatorLine(g));
    final shift = notesNearMiddle(config.elevator, widget.instrument);
    // Up, then down from the top.
    final floors = [
      for (var i = 0; i < shift.length; i++) i,
      for (var i = shift.length - 2; i >= 0; i--) i,
    ];
    for (var i = 0; i < floors.length; i++) {
      if (!mounted || run != _run) return;
      final floor = floors[i];
      if (floor != _floor) {
        // The car moves first, then the note of the new floor starts.
        setState(() => _floor = floor);
        if (!_reduceMotion && !await wait(_move)) return;
        if (run != _run) return;
      }
      setState(() => _sounding = true);
      player.play(MidiChannels.demo, shift[floor], config.velocity, _length);
      if (!await wait(_length)) return;
      if (run != _run) return;
      setState(() => _sounding = false);
    }
  }

  Future<void> _animals() async {
    final run = ++_run;
    final config = session.data.pitch.hearIt;
    setState(() {
      _demo = _Demo.animals;
      _singer = null;
    });
    await say((l10n, g) => l10n.pitchAnimalsLine(g));
    final low = songInRange(config.song, widget.instrument, high: false);
    final high = songInRange(config.song, widget.instrument, high: true);
    for (final (index, notes) in [(0, low), (1, high)]) {
      if (!mounted || run != _run) return;
      setState(() => _singer = index);
      final done = await player.sequence(
        MidiChannels.demo,
        notes,
        config.velocity,
        length: _length,
      );
      if (!done || !mounted) return;
      if (!await wait(const Duration(milliseconds: 400))) return;
    }
    if (mounted && run == _run) setState(() => _singer = null);
  }

  @override
  Widget build(BuildContext context) {
    final floors = session.data.pitch.hearIt.elevator.length;
    return TaskScaffold(
      title: (l10n, g) => l10n.musicHearIt(g),
      session: session,
      popIn: popIn,
      body: switch (_demo) {
        _Demo.animals => _AnimalsStage(singer: _singer),
        _ => _ElevatorStage(
          floor: _floor,
          floors: floors,
          sounding: _sounding,
          move: _move,
        ),
      },
      buttons: [
        FeltButton(
          key: const Key('hearElevator'),
          icon: Icons.elevator_rounded,
          label: (l10n, g) => l10n.pitchHearElevator(g),
          onTap: _elevator,
        ),
        FeltButton(
          key: const Key('hearAnimals'),
          icon: Icons.pets_rounded,
          label: (l10n, g) => l10n.pitchHearAnimals(g),
          onTap: _animals,
        ),
      ],
    );
  }
}

/// A felt building with a shaft and the elevator on a floor.
///
/// Each floor is a felt shelf at the bottom of the car when it stops there.
/// So the car always stands on the floor of the note that sounds. The floor
/// of the car lights up while its note sounds.
class _ElevatorStage extends StatelessWidget {
  const _ElevatorStage({
    required this.floor,
    required this.floors,
    required this.sounding,
    required this.move,
  });

  final int floor;
  final int floors;
  final bool sounding;
  final Duration move;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;
    return Center(
      child: LayoutBuilder(
        builder: (context, box) {
          final height = box.maxHeight * 0.9;
          final width = height * 0.45;
          const inset = 8.0;
          final inner = height - 2 * inset;
          final car = inner / (floors + 0.5);
          final step = (inner - car) / (floors - 1).clamp(1, 99);
          double bottomOf(int i) => inset + i * step;
          return SizedBox(
            width: width,
            height: height,
            child: Stitched(
              key: const Key('elevatorShaft'),
              color: const Color(0xFFD7CCC8),
              elevation: 2,
              child: Stack(
                children: [
                  for (var i = 0; i < floors; i++)
                    Positioned(
                      key: Key('elevatorFloor_$i'),
                      left: 0,
                      right: 0,
                      bottom: bottomOf(i) - 4,
                      child: Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: i == floor && sounding
                              ? const Color(0xFFFFD54F)
                              : const Color(0x33000000),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  AnimatedPositioned(
                    key: const Key('elevatorCar'),
                    duration: reduceMotion ? Duration.zero : move,
                    curve: Curves.easeInOut,
                    left: width * 0.15,
                    right: width * 0.15,
                    bottom: bottomOf(floor),
                    height: car,
                    child: Stitched(
                      color: sounding
                          ? const Color(0xFFF06292)
                          : const Color(0xFFF48FB1),
                      elevation: 3,
                      child: Center(
                        child: CreatureView(Creature.chick, size: car * 0.8),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The bear (low, on the left) and the bird (high, up on the right). The
/// animal that sings grows a little.
class _AnimalsStage extends StatelessWidget {
  const _AnimalsStage({required this.singer});

  final int? singer;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 200);
    Widget animal(int index, Creature creature, Alignment alignment) => Align(
      alignment: alignment,
      child: AnimatedScale(
        key: Key('singer_$index'),
        duration: duration,
        scale: singer == index ? 1.2 : 1,
        child: CreatureView(creature, size: 220),
      ),
    );
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          animal(0, Creature.bear, const Alignment(-0.6, 0.7)),
          animal(1, Creature.bird, const Alignment(0.6, -0.7)),
        ],
      ),
    );
  }
}
