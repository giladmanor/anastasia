import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_service.dart';
import '../logic/harmony.dart';
import '../logic/instrument_library.dart';
import '../logic/music_graph.dart';
import '../logic/tune.dart';
import '../music_lab_data.dart';
import '../ui/choice_task.dart';
import '../ui/demo_screen.dart';
import '../ui/felt_creatures.dart';
import '../ui/module_hub_screen.dart';
import '../ui/slot_task.dart';
import '../ui/task_kit.dart';
import '../ui/task_sound.dart';
import 'harmony_tasks.dart';

/// The screen of the harmony module (brief, section 13.2.15): "Hear it"
/// (one and together, happy and sad, a bass under the tune), "Play with
/// it" (the chord pads), and "Show it" (five tasks).
class HarmonyModuleScreen extends StatelessWidget {
  const HarmonyModuleScreen({
    super.key,
    required this.session,
    required this.module,
  });

  final MusicLabSession session;
  final MusicModule module;

  @override
  Widget build(BuildContext context) {
    Instrument pick(Instrument? i) =>
        i ?? session.data.instruments.defaultInstrument;
    return ModuleHubScreen(
      session: session,
      module: module,
      intro: (l10n, g) => l10n.harmonyModuleIntro(g),
      playIcon: Icons.dashboard_rounded,
      hearIt: (i) => harmonyHearIt(session, pick(i)),
      playWithIt: (i) => ChordPadsScreen(session: session, instrument: pick(i)),
      showIt: (i) => TaskMenuScreen(
        module: module,
        tasks: [
          TaskEntry(
            id: HarmonyTasks.oneOrMany,
            label: (l10n, g) => l10n.taskOneOrMany(g),
            icon: Icons.layers_rounded,
            level: 1,
            builder: (_) => ChoiceTaskScreen(
              session: session,
              task: OneOrManyTask(session),
            ),
          ),
          TaskEntry(
            id: HarmonyTasks.majorMinor,
            label: (l10n, g) => l10n.taskMajorMinor(g),
            icon: Icons.wb_sunny_rounded,
            level: 1,
            builder: (_) => ChoiceTaskScreen(
              session: session,
              task: MajorMinorTask(session),
            ),
          ),
          TaskEntry(
            id: HarmonyTasks.sameChord,
            label: (l10n, g) => l10n.taskSameChord(g),
            icon: Icons.compare_arrows_rounded,
            level: 1,
            builder: (_) => ChoiceTaskScreen(
              session: session,
              task: SameChordTask(session),
            ),
          ),
          TaskEntry(
            id: HarmonyTasks.matchChord,
            label: (l10n, g) => l10n.taskMatchChord(g),
            icon: Icons.search_rounded,
            level: 2,
            builder: (_) => ChoiceTaskScreen(
              session: session,
              task: MatchChordTask(session, pick(i)),
            ),
          ),
          TaskEntry(
            id: HarmonyTasks.chordSong,
            label: (l10n, g) => l10n.taskChordSong(g),
            icon: Icons.library_music_rounded,
            level: 3,
            builder: (_) => SlotTaskScreen(
              session: session,
              task: ChordSongTask(session, pick(i)),
            ),
          ),
        ],
      ),
    );
  }
}

/// The "Hear it" screen of the harmony module.
Widget harmonyHearIt(MusicLabSession session, Instrument instrument) {
  final config = session.data.harmony;
  final length = Duration(milliseconds: config.hearChordMs);
  final song = config.songBars.take(4).toList();
  final chords = [for (final id in config.songChords.take(4)) config.chord(id)];
  return DemoScreen(
    session: session,
    setup: (s) => setUpHarmony(s, instrument),
    demos: [
      DemoEntry.steps(
        id: 'harmOneMany',
        icon: Icons.layers_rounded,
        label: (l10n, g) => l10n.harmDemoOneMany(g),
        steps: [
          DemoStep(
            line: (l10n, g) => l10n.harmDemoOneManyLine1(g),
            run: (s) {
              s.light(0);
              return soundChord(s, [config.hearNote], length);
            },
          ),
          DemoStep(
            line: (l10n, g) => l10n.harmDemoOneManyLine2(g),
            run: (s) {
              s.light(1);
              return soundChord(s, config.hearChord, length);
            },
          ),
        ],
      ),
      DemoEntry.steps(
        id: 'harmDrone',
        icon: Icons.graphic_eq_rounded,
        label: (l10n, g) => l10n.harmDemoDrone(g),
        steps: [
          DemoStep(
            line: (l10n, g) => l10n.harmDemoDroneLine1(g),
            run: (s) {
              s.light(1);
              return playChord(
                s,
                MidiChannels.bass,
                config.hearDrone,
                length: length,
                velocity: config.velocity,
              );
            },
          ),
          DemoStep(
            line: (l10n, g) => l10n.harmDemoDroneLine2(g),
            run: (s) async {
              s.light(null);
              final tune = shiftTune(
                config.hearDroneTune,
                harmonyShift(instrument),
              );
              // The drone holds for the whole tune.
              final whole =
                  eighthNote(config.bpm) * tuneEighths(config.hearDroneTune);
              for (final key in config.hearDrone) {
                s.player.play(MidiChannels.bass, key, config.velocity, whole);
              }
              return playTune(
                s,
                MidiChannels.child,
                tune,
                bpm: config.bpm,
                velocity: config.velocity + 10,
              );
            },
          ),
        ],
      ),
      DemoEntry.steps(
        id: 'harmMode',
        icon: Icons.wb_sunny_rounded,
        label: (l10n, g) => l10n.harmDemoMode(g),
        steps: [
          DemoStep(
            line: (l10n, g) => l10n.harmDemoModeLine1(g),
            run: (s) {
              s.light(0);
              return soundChord(s, config.hearMajor, length);
            },
          ),
          DemoStep(
            line: (l10n, g) => l10n.harmDemoModeLine2(g),
            run: (s) {
              s.light(1);
              return soundChord(s, config.hearMinor, length);
            },
          ),
        ],
      ),
      DemoEntry.steps(
        id: 'harmBass',
        icon: Icons.music_note_rounded,
        label: (l10n, g) => l10n.harmDemoBass(g),
        steps: [
          DemoStep(
            line: (l10n, g) => l10n.harmDemoBassLine1(g),
            run: (s) {
              s.light(0);
              final none = [for (final _ in song) null];
              return playBars(s, song, none, tune: instrument);
            },
          ),
          DemoStep(
            line: (l10n, g) => l10n.harmDemoBassLine2(g),
            run: (s) {
              s.light(1);
              return playBars(s, song, chords, tune: instrument);
            },
          ),
        ],
      ),
    ],
    picture: (context, view) {
      Widget pair(Widget a, Widget b) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        textDirection: TextDirection.ltr,
        children: [
          for (final (i, w) in [(0, a), (1, b)])
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: AnimatedScale(
                scale: view.lit == i ? 1.15 : 1,
                duration: const Duration(milliseconds: 150),
                child: Opacity(
                  opacity: view.lit == null || view.lit == i ? 1 : 0.4,
                  child: w,
                ),
              ),
            ),
        ],
      );
      return switch (view.active) {
        'harmMode' => pair(
          const Icon(
            Icons.wb_sunny_rounded,
            size: 200,
            color: Color(0xFFF6C453),
          ),
          const Icon(Icons.cloud_rounded, size: 200, color: Color(0xFF90A4AE)),
        ),
        'harmDrone' => pair(
          const CreatureView(Creature.bird, size: 180),
          const NoteStack(count: 2, size: 200),
        ),
        'harmBass' => pair(
          const CreatureView(Creature.bird, size: 200),
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CreatureView(Creature.bird, size: 160),
              CreatureView(Creature.bear, size: 220),
            ],
          ),
        ),
        _ => pair(
          const NoteStack(count: 1, size: 200),
          const NoteStack(count: 3, size: 200),
        ),
      };
    },
  );
}

/// "Play with it" of the harmony module: four chord pads. A pad plays its
/// chord at once (on the pointer down) on channel 2, and its bass on
/// channel 3 if the bass is on. "The tune" plays the song, so the child can
/// play chords with it.
class ChordPadsScreen extends StatefulWidget {
  const ChordPadsScreen({
    super.key,
    required this.session,
    required this.instrument,
  });

  final MusicLabSession session;
  final Instrument instrument;

  @override
  State<ChordPadsScreen> createState() => _ChordPadsScreenState();
}

class _ChordPadsScreenState extends State<ChordPadsScreen>
    with MusicTaskMixin
    implements TaskSound {
  @override
  MusicLabSession get session => widget.session;

  HarmonyConfig get _config => session.data.harmony;

  @override
  List<int> get channels => const [1, 2, 3, 4, 10];

  bool _bass = true;
  bool _tune = false;
  String? _pad;

  @override
  void light(int? index, {double? level}) {}

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(
      onStart: () {
        setUpHarmony(this, widget.instrument);
        say((l10n, g) => l10n.harmonyPadsIntro(g));
      },
    );
  }

  void _play(ChordPad pad) {
    setState(() => _pad = pad.id);
    const length = Duration(milliseconds: 1500);
    for (final key in pad.notes) {
      player.play(MidiChannels.harmony, key, _config.velocity, length);
    }
    if (_bass) {
      player.play(MidiChannels.bass, pad.bass, _config.velocity, length);
    }
  }

  Future<void> _toggleTune() async {
    if (_tune) {
      player.stop(const [MidiChannels.child]);
      setState(() => _tune = false);
      return;
    }
    setState(() => _tune = true);
    await playTune(
      this,
      MidiChannels.child,
      shiftTune([
        for (final bar in _config.songBars) ...bar,
      ], harmonyShift(widget.instrument)),
      bpm: _config.bpm,
      velocity: _config.velocity + 10,
    );
    if (mounted) setState(() => _tune = false);
  }

  @override
  Widget build(BuildContext context) {
    return TaskScaffold(
      title: (l10n, g) => l10n.musicPlayWithIt(g),
      session: session,
      popIn: popIn,
      body: Center(
        child: Wrap(
          spacing: 28,
          runSpacing: 28,
          alignment: WrapAlignment.center,
          textDirection: TextDirection.ltr,
          children: [
            for (final pad in _config.chords)
              Listener(
                key: Key('chordPad_${pad.id}'),
                behavior: HitTestBehavior.opaque,
                onPointerDown: (_) => _play(pad),
                child: ChordPadView(pad: pad, size: 220, lit: _pad == pad.id),
              ),
          ],
        ),
      ),
      buttons: [
        FeltButton(
          key: const Key('harmonyTune'),
          icon: _tune ? Icons.stop_rounded : Icons.play_arrow_rounded,
          label: (l10n, g) => l10n.harmonyTune(g),
          onTap: _toggleTune,
        ),
        FeltButton(
          key: const Key('harmonyBass'),
          icon: _bass ? Icons.check_box_rounded : Icons.check_box_outline_blank,
          label: (l10n, g) => l10n.harmonyBass(g),
          big: false,
          onTap: () => setState(() => _bass = !_bass),
        ),
      ],
    );
  }
}
