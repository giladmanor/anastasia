import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_service.dart';
import '../../../core/theme/theme.dart';
import '../../../core/ui/child_text.dart';
import '../logic/instrument_library.dart';
import '../logic/melody.dart';
import '../logic/music_graph.dart';
import '../logic/tune.dart';
import '../music_lab_data.dart';
import '../ui/choice_task.dart';
import '../ui/demo_screen.dart';
import '../ui/melody_roll.dart';
import '../ui/module_hub_screen.dart';
import '../ui/slot_task.dart';
import '../ui/task_kit.dart';
import '../ui/task_sound.dart';
import 'melody_tasks.dart';

/// The screen of the melody module (brief, section 13.2.14): "Hear it"
/// (the rhythm joins, the notes join, the line), "Play with it" (the melody
/// maker), and "Show it" (five tasks).
class MelodyModuleScreen extends StatelessWidget {
  const MelodyModuleScreen({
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
      intro: (l10n, g) => l10n.melodyModuleIntro(g),
      playIcon: Icons.grid_on_rounded,
      hearIt: (i) => melodyHearIt(session, pick(i)),
      playWithIt: (i) =>
          MelodyMakerScreen(session: session, instrument: pick(i)),
      showIt: (i) => TaskMenuScreen(
        module: module,
        tasks: [
          TaskEntry(
            id: MelodyTasks.contour,
            label: (l10n, g) => l10n.taskMelodyContour(g),
            icon: Icons.show_chart_rounded,
            level: 1,
            builder: (_) => ChoiceTaskScreen(
              session: session,
              task: MelodyContourTask(session, pick(i)),
            ),
          ),
          TaskEntry(
            id: MelodyTasks.whatChanged,
            label: (l10n, g) => l10n.taskWhatChanged(g),
            icon: Icons.compare_rounded,
            level: 1,
            builder: (_) => ChoiceTaskScreen(
              session: session,
              task: WhatChangedTask(session, pick(i)),
            ),
          ),
          TaskEntry(
            id: MelodyTasks.whichTune,
            label: (l10n, g) => l10n.taskWhichTune(g),
            icon: Icons.image_rounded,
            level: 1,
            builder: (_) => ChoiceTaskScreen(
              session: session,
              task: WhichTuneTask(session, pick(i)),
            ),
          ),
          TaskEntry(
            id: MelodyTasks.finishTune,
            label: (l10n, g) => l10n.taskFinishTune(g),
            icon: Icons.flag_rounded,
            level: 2,
            builder: (_) => ChoiceTaskScreen(
              session: session,
              task: FinishTuneTask(session, pick(i)),
            ),
          ),
          TaskEntry(
            id: MelodyTasks.makeTune,
            label: (l10n, g) => l10n.taskMakeTune(g),
            icon: Icons.edit_note_rounded,
            level: 3,
            builder: (_) => SlotTaskScreen(
              session: session,
              task: MakeTuneTask(session, pick(i)),
            ),
          ),
        ],
      ),
    );
  }
}

/// The "Hear it" screen of the melody module. The first demonstration
/// keeps the notes and changes the rhythm. The second keeps the rhythm and
/// changes the notes. The third shows the line of a melody.
Widget melodyHearIt(MusicLabSession session, Instrument instrument) {
  final config = session.data.melody;
  final keys = config.hearKeys;
  final lengths = config.hearLengths;
  final even = [for (final k in keys) MusicNote(k, config.evenLength)];
  final tune = [
    for (var i = 0; i < keys.length; i++) MusicNote(keys[i], lengths[i]),
  ];
  final flat = [for (final l in lengths) MusicNote(config.flatKey, l)];
  var shown = <Tune>[];

  /// Two steps: the line [first] and the tune [a], then the line [second]
  /// and the tune [b]. The picture shows the two tunes.
  List<DemoStep> both(
    Tune a,
    Tune b,
    GenderedString first,
    GenderedString second,
  ) => [
    DemoStep(
      line: first,
      run: (s) {
        shown = [a, b];
        s.light(0);
        return playMelody(s, instrument, a, light: false);
      },
    ),
    DemoStep(
      line: second,
      run: (s) {
        s.light(1);
        return playMelody(s, instrument, b, light: false);
      },
    ),
  ];

  return DemoScreen(
    session: session,
    setup: (s) => useInstrument(s, MidiChannels.child, instrument),
    demos: [
      DemoEntry.steps(
        id: 'melRhythm',
        icon: Icons.view_week_rounded,
        label: (l10n, g) => l10n.melDemoRhythm(g),
        steps: both(
          even,
          tune,
          (l10n, g) => l10n.melDemoRhythmLine1(g),
          (l10n, g) => l10n.melDemoRhythmLine2(g),
        ),
      ),
      DemoEntry.steps(
        id: 'melNotes',
        icon: Icons.stairs_rounded,
        label: (l10n, g) => l10n.melDemoNotes(g),
        steps: both(
          flat,
          tune,
          (l10n, g) => l10n.melDemoNotesLine1(g),
          (l10n, g) => l10n.melDemoNotesLine2(g),
        ),
      ),
      DemoEntry(
        id: 'melLine',
        icon: Icons.show_chart_rounded,
        label: (l10n, g) => l10n.melDemoLine(g),
        line: (l10n, g) => l10n.melDemoLineLine(g),
        run: (s) {
          shown = [config.hearLine];
          return playMelody(s, instrument, config.hearLine);
        },
      ),
    ],
    picture: (context, view) {
      if (view.active == null || shown.isEmpty) {
        return MelodyRoll(tune: tune, width: 520, height: 220);
      }
      if (shown.length == 1) {
        return MelodyRoll(
          tune: shown.single,
          lit: view.lit,
          width: 620,
          height: 240,
        );
      }
      final all = [...tuneKeys(shown[0]), ...tuneKeys(shown[1])];
      final low = all.reduce((a, b) => a < b ? a : b) - 1;
      final high = all.reduce((a, b) => a > b ? a : b) + 1;
      final eighths = [
        tuneEighths(shown[0]),
        tuneEighths(shown[1]),
      ].reduce((a, b) => a > b ? a : b);
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 2; i++)
            Padding(
              padding: const EdgeInsets.all(10),
              child: Opacity(
                opacity: view.lit == null || view.lit == i ? 1 : 0.35,
                child: MelodyRoll(
                  tune: shown[i],
                  low: low,
                  high: high,
                  eighths: eighths,
                  width: 560,
                  height: 140,
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// "Play with it" of the melody module: the melody maker. A grid of 8
/// eighth notes (the columns) and the steps of the scale (the rows). A tap
/// on a cell puts a note there and plays it. An empty column after a note
/// holds the note, so the note gets long. "Play" plays the bar in a loop.
class MelodyMakerScreen extends StatefulWidget {
  const MelodyMakerScreen({
    super.key,
    required this.session,
    required this.instrument,
  });

  final MusicLabSession session;
  final Instrument instrument;

  @override
  State<MelodyMakerScreen> createState() => _MelodyMakerScreenState();
}

class _MelodyMakerScreenState extends State<MelodyMakerScreen>
    with MusicTaskMixin {
  @override
  MusicLabSession get session => widget.session;

  MelodyConfig get _config => session.data.melody;

  late final List<int> _values = List.filled(_config.playSteps, 0);
  bool _playing = false;
  int? _column;

  int get _shift => melodyShift(widget.instrument);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(
      instrument: widget.instrument,
      onStart: () => say((l10n, g) => l10n.melodyMakerIntro(g)),
    );
  }

  void _tap(int column, int row) {
    setState(() {
      _values[column] = _values[column] == row + 1 ? 0 : row + 1;
    });
    if (_values[column] > 0 && !_playing) {
      player.play(
        MidiChannels.child,
        _config.scale[row] + _shift,
        _config.velocity,
        const Duration(milliseconds: 400),
      );
    }
  }

  Future<void> _toggle() async {
    if (_playing) {
      player.stop(const [MidiChannels.child]);
      setState(() {
        _playing = false;
        _column = null;
      });
      return;
    }
    setState(() => _playing = true);
    final eighth = eighthNote(_config.bpm);
    while (mounted && _playing) {
      for (var i = 0; i < _values.length; i++) {
        if (!mounted || !_playing) return;
        setState(() => _column = i);
        if (_values[i] > 0) {
          var length = 1;
          while (i + length < _values.length && _values[i + length] == 0) {
            length++;
          }
          player.play(
            MidiChannels.child,
            _config.scale[_values[i] - 1] + _shift,
            _config.velocity,
            eighth * length * 0.9,
          );
        }
        if (!await wait(eighth)) return;
      }
    }
  }

  int? _stepAt(int column) {
    for (var i = column; i >= 0; i--) {
      if (_values[i] > 0) return _values[i] - 1;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final rows = _config.scale.length;
    return TaskScaffold(
      title: (l10n, g) => l10n.musicPlayWithIt(g),
      session: session,
      popIn: popIn,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(260, 16, 24, 16),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            textDirection: TextDirection.ltr,
            children: [
              for (var c = 0; c < _values.length; c++)
                Container(
                  key: Key('makerColumn_$c'),
                  width: 92,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: _column == c
                        ? const Color(0x33B388E0)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var row = rows - 1; row >= 0; row--) _cell(c, row),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
      buttons: [
        FeltButton(
          key: const Key('makerPlay'),
          icon: _playing ? Icons.stop_rounded : Icons.play_arrow_rounded,
          label: _playing
              ? (l10n, g) => l10n.sequenceStop(g)
              : (l10n, g) => l10n.sequencePlay(g),
          onTap: _toggle,
        ),
      ],
    );
  }

  Widget _cell(int column, int row) {
    final note = _values[column] == row + 1;
    final held = _values[column] == 0 && _stepAt(column) == row;
    return GestureDetector(
      key: Key('maker_${column}_$row'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _tap(column, row),
      child: SizedBox(
        height: 64,
        child: Center(
          child: note
              ? Stitched(
                  color: const Color(0xFFC9A7E4),
                  elevation: 2,
                  borderRadius: BorderRadius.circular(12),
                  child: const SizedBox(width: 70, height: 48),
                )
              : Container(
                  width: held ? 92 : 70,
                  height: held ? 16 : 48,
                  decoration: BoxDecoration(
                    color: held
                        ? const Color(0xFFC9A7E4)
                        : const Color(0x14000000),
                    borderRadius: BorderRadius.circular(held ? 6 : 12),
                  ),
                ),
        ),
      ),
    );
  }
}
