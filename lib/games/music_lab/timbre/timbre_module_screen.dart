import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_service.dart';
import '../../../core/theme/theme.dart';
import '../../../core/tts/tts_scope.dart';
import '../logic/instrument_library.dart';
import '../logic/music_graph.dart';
import '../logic/timbre.dart';
import '../logic/tune.dart';
import '../music_lab_data.dart';
import '../ui/choice_task.dart';
import '../ui/demo_screen.dart';
import '../ui/felt_creatures.dart';
import '../ui/instrument_pop_in.dart';
import '../ui/task_sound.dart';
import '../ui/module_hub_screen.dart';
import '../ui/slot_task.dart';
import '../ui/task_kit.dart';
import 'timbre_tasks.dart';

/// The screen of the timbre module (brief, section 13.2.12): "Hear it"
/// (the parade, a family, one note), "Play with it" (the instrument
/// board), and "Show it" (five tasks).
class TimbreModuleScreen extends StatelessWidget {
  const TimbreModuleScreen({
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
      intro: (l10n, g) => l10n.timbreModuleIntro(g),
      playIcon: Icons.piano_rounded,
      needsInstrument: false,
      hearIt: (_) => timbreHearIt(session),
      playWithIt: (i) => InstrumentBoardScreen(
        session: session,
        instrument: i ?? session.data.instruments.defaultInstrument,
      ),
      showIt: (_) => TaskMenuScreen(
        module: module,
        tasks: [
          TaskEntry(
            id: TimbreTasks.whichInstrument,
            label: (l10n, g) => l10n.taskWhichInstrument(g),
            icon: Icons.hearing_rounded,
            level: 1,
            builder: (_) => ChoiceTaskScreen(
              session: session,
              task: InstrumentChoiceTask(session),
            ),
          ),
          TaskEntry(
            id: TimbreTasks.sameInstrument,
            label: (l10n, g) => l10n.taskSameInstrument(g),
            icon: Icons.compare_arrows_rounded,
            level: 1,
            builder: (_) => ChoiceTaskScreen(
              session: session,
              task: SameInstrumentTask(session),
            ),
          ),
          TaskEntry(
            id: TimbreTasks.whichFamily,
            label: (l10n, g) => l10n.taskWhichFamily(g),
            icon: Icons.groups_rounded,
            level: 1,
            builder: (_) => ChoiceTaskScreen(
              session: session,
              task: WhichFamilyTask(session),
            ),
          ),
          TaskEntry(
            id: TimbreTasks.matchSound,
            label: (l10n, g) => l10n.taskMatchSound(g),
            icon: Icons.search_rounded,
            level: 2,
            builder: (_) => ChoiceTaskScreen(
              session: session,
              task: InstrumentChoiceTask(session, confirm: true),
            ),
          ),
          TaskEntry(
            id: TimbreTasks.parade,
            label: (l10n, g) => l10n.taskParade(g),
            icon: Icons.celebration_rounded,
            level: 3,
            builder: (_) =>
                SlotTaskScreen(session: session, task: ParadeTask(session)),
          ),
        ],
      ),
    );
  }
}

/// The "Hear it" screen of the timbre module. Each demonstration changes
/// only the instrument: the notes, the velocity, and the lengths stay.
Widget timbreHearIt(MusicLabSession session) {
  final config = session.data.timbre;
  final library = session.data.instruments;
  final parade = [for (final id in config.parade) ?library.instrument(id)];
  var family = -1;
  List<Instrument> members() =>
      family < 0 ? const [] : library.families[family].instruments;
  final one = [
    for (final i in [parade.first, parade[parade.length ~/ 2], parade.last]) i,
  ];
  final story = config.story;
  // The demonstration that the picture shows.
  var shown = <Instrument>[];

  Future<bool> playAll(TaskSound s, List<Instrument> list, Tune tune) async {
    shown = list;
    for (var i = 0; i < list.length; i++) {
      s.light(i);
      if (!await playWith(s, list[i], tune, show: true)) return false;
      if (!await s.wait(const Duration(milliseconds: 250))) return false;
    }
    return true;
  }

  return DemoScreen(
    session: session,
    demos: [
      DemoEntry(
        id: 'timbreParade',
        icon: Icons.queue_music_rounded,
        label: (l10n, g) => l10n.timbreDemoParade(g),
        line: (l10n, g) => l10n.timbreDemoParadeLine(g),
        run: (s) => playAll(s, parade, config.tunes.first),
      ),
      DemoEntry(
        id: 'timbreFamily',
        icon: Icons.groups_rounded,
        label: (l10n, g) => l10n.timbreDemoFamily(g),
        line: (l10n, g) => l10n.timbreDemoFamilyLine(g),
        run: (s) {
          // Each tap shows the next family.
          family = (family + 1) % library.families.length;
          return playAll(s, members(), config.tunes.first);
        },
      ),
      DemoEntry(
        id: 'timbreNote',
        icon: Icons.music_note_rounded,
        label: (l10n, g) => l10n.timbreDemoNote(g),
        line: (l10n, g) => l10n.timbreDemoNoteLine(g),
        run: (s) => playAll(s, one, const [MusicNote(67, 6)]),
      ),
      DemoEntry.steps(
        id: 'timbreStory',
        icon: Icons.auto_stories_rounded,
        label: (l10n, g) => l10n.timbreDemoStory(g),
        steps: [
          DemoStep(
            line: (l10n, g) => l10n.timbreStoryIntro(g),
            run: (s) async => true,
          ),
          for (var i = 0; i < story.length; i++)
            DemoStep(
              line: (l10n, g) => story[i].line,
              run: (s) async {
                final instrument = library.instrument(story[i].instrument);
                if (instrument == null) return true;
                s.light(i);
                final done = await playWith(
                  s,
                  instrument,
                  story[i].tune,
                  show: true,
                );
                return done && await s.wait(const Duration(milliseconds: 300));
              },
            ),
        ],
      ),
    ],
    picture: (context, view) {
      if (view.active == 'timbreStory') {
        return StoryStage(characters: story, lit: view.lit, library: library);
      }
      final list = view.active == null ? parade : shown;
      return Wrap(
        alignment: WrapAlignment.center,
        spacing: 16,
        runSpacing: 16,
        textDirection: TextDirection.ltr,
        children: [
          for (var i = 0; i < list.length; i++)
            AnimatedScale(
              scale: view.lit == i ? 1.15 : 1,
              duration: const Duration(milliseconds: 150),
              child: Opacity(
                opacity: view.lit == null || view.lit == i ? 1 : 0.45,
                child: NamedCard(
                  look: InstrumentLook.of(library, list[i]),
                  size: 140,
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// "Play with it" of the timbre module: the instrument board. The child
/// selects an instrument card and plays six felt keys with it. A key plays
/// on the pointer down. No right or wrong.
class InstrumentBoardScreen extends StatefulWidget {
  const InstrumentBoardScreen({
    super.key,
    required this.session,
    required this.instrument,
  });

  final MusicLabSession session;
  final Instrument instrument;

  @override
  State<InstrumentBoardScreen> createState() => _InstrumentBoardScreenState();
}

class _InstrumentBoardScreenState extends State<InstrumentBoardScreen>
    with MusicTaskMixin {
  @override
  MusicLabSession get session => widget.session;

  late Instrument _instrument = widget.instrument;
  int? _key;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(
      instrument: _instrument,
      onStart: () => say((l10n, g) => l10n.timbreBoardIntro(g)),
    );
  }

  void _select(Instrument instrument) {
    setState(() => _instrument = instrument);
    midi.programChange(MidiChannels.child, instrument.midiProgram);
    setLook(MidiChannels.child, lookOf(instrument));
    TtsScope.of(context).speak(instrument.name);
  }

  void _play(int index) {
    final keys = session.data.timbre.playKeys;
    final notes = tuneInRange(
      [for (final k in keys) MusicNote(k, 1)],
      _instrument.low,
      _instrument.high,
    );
    setState(() => _key = index);
    player.play(
      MidiChannels.child,
      notes[index].key,
      session.data.timbre.velocity,
      const Duration(milliseconds: 600),
    );
  }

  @override
  Widget build(BuildContext context) {
    final library = session.data.instruments;
    final keys = session.data.timbre.playKeys;
    return TaskScaffold(
      title: (l10n, g) => l10n.musicPlayWithIt(g),
      session: session,
      popIn: popIn,
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(260, 16, 24, 16),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final instrument in library.instruments)
                    GestureDetector(
                      key: Key('board_${instrument.id}'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _select(instrument),
                      child: Opacity(
                        opacity: instrument.id == _instrument.id ? 1 : 0.7,
                        child: AnimatedScale(
                          scale: instrument.id == _instrument.id ? 1.1 : 1,
                          duration: const Duration(milliseconds: 150),
                          child: InstrumentCard(
                            look: InstrumentLook.of(library, instrument),
                            size: 104,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              textDirection: TextDirection.ltr,
              children: [
                for (var i = 0; i < keys.length; i++)
                  Listener(
                    key: Key('boardKey_$i'),
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (_) => _play(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: SizedBox(
                        width: 110,
                        height: 150,
                        child: Stitched(
                          color: _key == i
                              ? const Color(0xFFFFE082)
                              : Color(
                                  library.family(_instrument.familyId)?.color ??
                                      0xFFFFFFFF,
                                ),
                          elevation: _key == i ? 4 : 2,
                          borderRadius: BorderRadius.circular(18),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The picture of the animal orchestra: one felt animal for each character
/// of the story. The animal that plays grows, and the card of its
/// instrument shows under it.
class StoryStage extends StatelessWidget {
  const StoryStage({
    super.key,
    required this.characters,
    required this.lit,
    required this.library,
  });

  final List<StoryCharacter> characters;
  final int? lit;
  final InstrumentLibrary library;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;
    final instruments = [
      for (final c in characters) library.instrument(c.instrument),
    ];
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 20,
      runSpacing: 12,
      textDirection: TextDirection.ltr,
      children: [
        for (var i = 0; i < characters.length; i++)
          Column(
            key: Key('storyCharacter_$i'),
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                scale: lit == i ? 1.2 : 1,
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 150),
                child: Opacity(
                  opacity: lit == null || lit == i ? 1 : 0.45,
                  child: CreatureView(
                    Creature.values.firstWhere(
                      (c) => c.name == characters[i].creature,
                      orElse: () => Creature.chick,
                    ),
                    size: 120,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Visibility(
                visible: lit == i && instruments[i] != null,
                maintainSize: true,
                maintainAnimation: true,
                maintainState: true,
                child: instruments[i] == null
                    ? const SizedBox(width: 100, height: 100)
                    : NamedCard(
                        look: InstrumentLook.of(library, instruments[i]!),
                        size: 100,
                      ),
              ),
            ],
          ),
      ],
    );
  }
}
