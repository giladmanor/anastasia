import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_service.dart';
import '../../../core/theme/theme.dart';
import '../../../core/ui/child_text.dart';
import '../logic/dynamics.dart';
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
import 'dynamics_tasks.dart';

/// The screen of the dynamics module (brief, section 13.2.13): "Hear it"
/// (the bear and the chick, louder and softer, a swell), "Play with it"
/// (the loudness slider), and "Show it" (five tasks).
class DynamicsModuleScreen extends StatelessWidget {
  const DynamicsModuleScreen({
    super.key,
    required this.session,
    required this.module,
  });

  final MusicLabSession session;
  final MusicModule module;

  @override
  Widget build(BuildContext context) {
    return ModuleHubScreen(
      session: session,
      module: module,
      intro: (l10n, g) => l10n.dynamicsModuleIntro(g),
      playIcon: Icons.tune_rounded,
      hearIt: (_) => dynamicsHearIt(session),
      playWithIt: (i) => LoudnessToyScreen(
        session: session,
        instrument: i ?? session.data.instruments.defaultInstrument,
      ),
      showIt: (_) => TaskMenuScreen(
        module: module,
        tasks: [
          TaskEntry(
            id: DynamicsTasks.loudSoft,
            label: (l10n, g) => l10n.taskLoudSoft(g),
            icon: Icons.volume_up_rounded,
            level: 1,
            builder: (_) =>
                ChoiceTaskScreen(session: session, task: LoudSoftTask(session)),
          ),
          TaskEntry(
            id: DynamicsTasks.louderSofter,
            label: (l10n, g) => l10n.taskLouderSofter(g),
            icon: Icons.trending_up_rounded,
            level: 1,
            builder: (_) => ChoiceTaskScreen(
              session: session,
              task: LouderSofterTask(session),
            ),
          ),
          TaskEntry(
            id: DynamicsTasks.accent,
            label: (l10n, g) => l10n.taskAccent(g),
            icon: Icons.priority_high_rounded,
            level: 1,
            builder: (_) =>
                ChoiceTaskScreen(session: session, task: AccentTask(session)),
          ),
          TaskEntry(
            id: DynamicsTasks.matchLevel,
            label: (l10n, g) => l10n.taskMatchLevel(g),
            icon: Icons.equalizer_rounded,
            level: 2,
            builder: (_) => ChoiceTaskScreen(
              session: session,
              task: MatchLevelTask(session),
            ),
          ),
          TaskEntry(
            id: DynamicsTasks.hill,
            label: (l10n, g) => l10n.taskHill(g),
            icon: Icons.landscape_rounded,
            level: 3,
            builder: (_) =>
                SlotTaskScreen(session: session, task: HillTask(session)),
          ),
        ],
      ),
    );
  }
}

/// The "Hear it" screen of the dynamics module. Each demonstration keeps
/// the notes and changes the loudness only.
Widget dynamicsHearIt(MusicLabSession session) {
  final config = session.data.dynamics;
  return DemoScreen(
    session: session,
    setup: setUpDynamics,
    demos: [
      DemoEntry.steps(
        id: 'dynLoudSoft',
        icon: Icons.pets_rounded,
        label: (l10n, g) => l10n.dynDemoLoudSoft(g),
        steps: [
          for (final (i, v, GenderedString line) in [
            (0, config.hearLoud, (l10n, g) => l10n.dynDemoLoudSoftLine1(g)),
            (1, config.hearSoft, (l10n, g) => l10n.dynDemoLoudSoftLine2(g)),
          ])
            DemoStep(
              line: line,
              run: (s) {
                s.light(i, level: loudnessOf(v));
                return playTune(
                  s,
                  MidiChannels.demo,
                  config.hearTune,
                  bpm: config.bpm,
                  velocity: v,
                );
              },
            ),
        ],
      ),
      DemoEntry(
        id: 'dynRamp',
        icon: Icons.trending_up_rounded,
        label: (l10n, g) => l10n.dynDemoRamp(g),
        line: (l10n, g) => l10n.dynDemoRampLine(g),
        run: (s) {
          final n = config.rampNotes;
          final from = config.ramp[0];
          final to = config.ramp[1];
          final up = [
            for (var i = 0; i < n; i++)
              velocityOf(from + (to - from) * i / (n - 1)),
          ];
          return playRepeated(s, config.rampKey, [
            ...up,
            ...up.reversed.skip(1),
          ]);
        },
      ),
      DemoEntry(
        id: 'dynSwell',
        icon: Icons.waves_rounded,
        label: (l10n, g) => l10n.dynDemoSwell(g),
        line: (l10n, g) => l10n.dynDemoSwellLine(g),
        run: (s) async {
          final values = swellValues(
            config.swell[0],
            config.swell[1],
            config.swellSteps,
          );
          final step = Duration(
            microseconds: config.swellMs * 1000 ~/ values.length,
          );
          s.midi.expression(MidiChannels.demo, values.first);
          s.player.play(
            MidiChannels.demo,
            config.swellKey,
            100,
            step * values.length,
          );
          var done = true;
          for (final v in values) {
            s.midi.expression(MidiChannels.demo, v);
            s.light(0, level: v / 127);
            if (!await s.wait(step)) {
              done = false;
              break;
            }
          }
          s.midi.expression(MidiChannels.demo, 127);
          return done;
        },
      ),
      DemoEntry.steps(
        id: 'dynSurprise',
        icon: Icons.celebration_rounded,
        label: (l10n, g) => l10n.dynDemoSurprise(g),
        steps: [
          DemoStep(
            line: (l10n, g) => l10n.dynDemoSurpriseLine1(g),
            run: (s) {
              s.light(0, level: loudnessOf(config.surpriseSoft));
              return playTune(
                s,
                MidiChannels.demo,
                config.surpriseTune,
                bpm: config.bpm,
                velocity: config.surpriseSoft,
              );
            },
          ),
          DemoStep(
            line: (l10n, g) => l10n.dynDemoSurpriseLine2(g),
            run: (s) async {
              final tune = config.surpriseTune;
              s.light(0, level: loudnessOf(config.surpriseSofter));
              // All the notes but the last, very soft.
              if (!await playTune(
                s,
                MidiChannels.demo,
                tune.sublist(0, tune.length - 1),
                bpm: config.bpm,
                velocity: config.surpriseSofter,
              )) {
                return false;
              }
              // The surprise: a loud chord in the place of the last note.
              s.light(0, level: loudnessOf(config.surpriseLoud));
              return playChord(
                s,
                MidiChannels.demo,
                config.surpriseChord,
                length: eighthNote(config.bpm) * (tune.last.eighths + 2),
                velocity: config.surpriseLoud,
              );
            },
          ),
          DemoStep(
            line: (l10n, g) => l10n.dynDemoSurpriseLine3(g),
            run: (s) async => true,
          ),
        ],
      ),
    ],
    picture: (context, view) => switch (view.active) {
      'dynLoudSoft' || null => loudSoftCreatures(view.lit),
      _ => LoudnessDot(
        level: view.level ?? 0.2,
        lit: view.lit != null,
        size: 320,
      ),
    },
  );
}

/// "Play with it" of the dynamics module: a loudness slider from the chick
/// (soft) to the bear (loud), six keys, and a pad that holds a long note.
///
/// A key plays with the velocity of the slider. While the child holds the
/// long note, the slider changes its expression (CC11) at once.
class LoudnessToyScreen extends StatefulWidget {
  const LoudnessToyScreen({
    super.key,
    required this.session,
    required this.instrument,
  });

  final MusicLabSession session;
  final Instrument instrument;

  @override
  State<LoudnessToyScreen> createState() => _LoudnessToyScreenState();
}

class _LoudnessToyScreenState extends State<LoudnessToyScreen>
    with MusicTaskMixin {
  @override
  MusicLabSession get session => widget.session;

  DynamicsConfig get _config => session.data.dynamics;

  double _value = 0.5;
  bool _holding = false;
  int? _key;

  late final List<int> _keys = tuneKeys(
    tuneInRange(
      [for (final k in _config.playKeys) MusicNote(k, 1)],
      widget.instrument.low,
      widget.instrument.high,
    ),
  );

  int get _velocity => velocityOf(
    _config.minVelocity + (_config.maxVelocity - _config.minVelocity) * _value,
  );

  int get _expression => (20 + 107 * _value).round();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(
      instrument: widget.instrument,
      onStart: () => say((l10n, g) => l10n.dynamicsPlayIntro(g)),
    );
  }

  @override
  void dispose() {
    if (_holding) midi.noteOff(MidiChannels.child, _keys[2]);
    midi.expression(MidiChannels.child, 127);
    super.dispose();
  }

  void _change(double value) {
    setState(() => _value = value);
    if (_holding) midi.expression(MidiChannels.child, _expression);
  }

  void _play(int index) {
    setState(() => _key = index);
    player.play(
      MidiChannels.child,
      _keys[index],
      _velocity,
      const Duration(milliseconds: 600),
    );
  }

  void _hold(bool down) {
    if (down == _holding) return;
    setState(() => _holding = down);
    if (down) {
      midi.expression(MidiChannels.child, _expression);
      midi.noteOn(MidiChannels.child, _keys[2], 100);
      popIn.sound(lookOf(widget.instrument), const Duration(seconds: 2));
    } else {
      midi.noteOff(MidiChannels.child, _keys[2]);
      midi.expression(MidiChannels.child, 127);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TaskScaffold(
      title: (l10n, g) => l10n.musicPlayWithIt(g),
      session: session,
      popIn: popIn,
      body: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 260),
            child: Row(
              textDirection: TextDirection.ltr,
              children: [
                const CreatureView(Creature.chick, size: 90),
                Expanded(
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 22,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 26,
                        ),
                      ),
                      child: Slider(
                        key: const Key('loudnessSlider'),
                        value: _value,
                        onChanged: _change,
                      ),
                    ),
                  ),
                ),
                const CreatureView(Creature.bear, size: 150),
              ],
            ),
          ),
          LoudnessDot(level: _value, lit: _holding, size: 150),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            textDirection: TextDirection.ltr,
            children: [
              for (var i = 0; i < _keys.length; i++)
                Listener(
                  key: Key('loudKey_$i'),
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (_) => _play(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: SizedBox(
                      width: 96,
                      height: 130,
                      child: Stitched(
                        color: _key == i
                            ? const Color(0xFFFFE082)
                            : const Color(0xFFF6C453),
                        elevation: 2,
                        borderRadius: BorderRadius.circular(18),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
              const SizedBox(width: 30),
              Listener(
                key: const Key('loudHold'),
                behavior: HitTestBehavior.opaque,
                onPointerDown: (_) => _hold(true),
                onPointerUp: (_) => _hold(false),
                onPointerCancel: (_) => _hold(false),
                child: SizedBox(
                  width: 200,
                  height: 130,
                  child: Stitched(
                    color: _holding
                        ? const Color(0xFFFFB74D)
                        : const Color(0xFFF48FB1),
                    elevation: _holding ? 4 : 2,
                    borderRadius: BorderRadius.circular(18),
                    child: Center(
                      child: ChildText(
                        (l10n, g) => l10n.dynamicsHold(g),
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
