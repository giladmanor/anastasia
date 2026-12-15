import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_service.dart';
import '../logic/form.dart';
import '../logic/instrument_library.dart';
import '../logic/music_graph.dart';
import '../music_lab_data.dart';
import '../ui/choice_task.dart';
import '../ui/demo_screen.dart';
import '../ui/module_hub_screen.dart';
import '../ui/slot_task.dart';
import '../ui/task_kit.dart';
import '../ui/task_sound.dart';
import 'form_tasks.dart';

/// The screen of the form module (brief, section 13.2.16): "Hear it" (same
/// and new, the sandwich, a question and an answer), "Play with it" (the
/// form blocks), and "Show it" (five tasks).
class FormModuleScreen extends StatelessWidget {
  const FormModuleScreen({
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
      intro: (l10n, g) => l10n.formModuleIntro(g),
      playIcon: Icons.view_module_rounded,
      hearIt: (i) => formHearIt(session, pick(i)),
      playWithIt: (i) =>
          FormBlocksScreen(session: session, instrument: pick(i)),
      showIt: (i) => TaskMenuScreen(
        module: module,
        tasks: [
          TaskEntry(
            id: FormTasks.sameNew,
            label: (l10n, g) => l10n.taskSameNew(g),
            icon: Icons.copy_rounded,
            level: 1,
            builder: (_) => ChoiceTaskScreen(
              session: session,
              task: SameNewTask(session, pick(i)),
            ),
          ),
          TaskEntry(
            id: FormTasks.whichForm,
            label: (l10n, g) => l10n.taskWhichForm(g),
            icon: Icons.view_agenda_rounded,
            level: 1,
            builder: (_) => ChoiceTaskScreen(
              session: session,
              task: WhichFormTask(session, pick(i)),
            ),
          ),
          TaskEntry(
            id: FormTasks.questionAnswer,
            label: (l10n, g) => l10n.taskQuestionAnswer(g),
            icon: Icons.help_rounded,
            level: 1,
            builder: (_) => ChoiceTaskScreen(
              session: session,
              task: QuestionAnswerTask(session, pick(i)),
            ),
          ),
          TaskEntry(
            id: FormTasks.finishForm,
            label: (l10n, g) => l10n.taskFinishForm(g),
            icon: Icons.flag_rounded,
            level: 2,
            builder: (_) => ChoiceTaskScreen(
              session: session,
              task: FinishFormTask(session, pick(i)),
            ),
          ),
          TaskEntry(
            id: FormTasks.buildForm,
            label: (l10n, g) => l10n.taskBuildForm(g),
            icon: Icons.construction_rounded,
            level: 3,
            builder: (_) => SlotTaskScreen(
              session: session,
              task: BuildFormTask(session, pick(i)),
            ),
          ),
        ],
      ),
    );
  }
}

/// The "Hear it" screen of the form module.
Widget formHearIt(MusicLabSession session, Instrument instrument) {
  final config = session.data.form;
  List<Phrase> phrases(List<String> ids) => [
    for (final id in ids) config.phrase(id),
  ];
  var shown = phrases(config.hearSandwich);
  return DemoScreen(
    session: session,
    setup: (s) => useInstrument(s, MidiChannels.child, instrument),
    demos: [
      DemoEntry(
        id: 'formSameNew',
        icon: Icons.copy_rounded,
        label: (l10n, g) => l10n.formDemoSameNew(g),
        line: (l10n, g) => l10n.formDemoSameNewLine(g),
        run: (s) {
          shown = phrases(config.hearSameNew);
          return playPhrases(s, instrument, shown);
        },
      ),
      DemoEntry(
        id: 'formSandwich',
        icon: Icons.lunch_dining_rounded,
        label: (l10n, g) => l10n.formDemoSandwich(g),
        line: (l10n, g) => l10n.formDemoSandwichLine(g),
        run: (s) {
          shown = phrases(config.hearSandwich);
          return playPhrases(s, instrument, shown);
        },
      ),
      DemoEntry(
        id: 'formRondo',
        icon: Icons.replay_circle_filled_rounded,
        label: (l10n, g) => l10n.formDemoRondo(g),
        line: (l10n, g) => l10n.formDemoRondoLine(g),
        run: (s) {
          shown = phrases(config.hearRondo);
          return playPhrases(s, instrument, shown);
        },
      ),
      DemoEntry.steps(
        id: 'formQuestion',
        icon: Icons.help_rounded,
        label: (l10n, g) => l10n.formDemoQuestion(g),
        steps: [
          DemoStep(
            line: (l10n, g) => l10n.formDemoQuestionLine1(g),
            run: (s) {
              s.light(0);
              return playPhraseTune(s, instrument, config.hearQuestion);
            },
          ),
          DemoStep(
            line: (l10n, g) => l10n.formDemoQuestionLine2(g),
            run: (s) {
              s.light(1);
              return playPhraseTune(s, instrument, config.hearAnswer);
            },
          ),
        ],
      ),
    ],
    picture: (context, view) {
      if (view.active == 'formQuestion') {
        return Row(
          mainAxisSize: MainAxisSize.min,
          textDirection: TextDirection.ltr,
          children: [
            for (final (i, icon, color) in [
              (0, Icons.help_rounded, const Color(0xFF9CC5E8)),
              (1, Icons.home_rounded, const Color(0xFFF4A3A8)),
            ])
              Opacity(
                opacity: view.lit == null || view.lit == i ? 1 : 0.35,
                child: Icon(icon, size: 200, color: color),
              ),
          ],
        );
      }
      return badgeRow(shown, lit: view.lit, size: 160);
    },
  );
}

/// "Play with it" of the form module: the form blocks. A tap on a shape of
/// the palette plays its phrase and selects it. A tap on a place of the
/// row puts the selected phrase there, or takes it away. "Play" plays the
/// row.
class FormBlocksScreen extends StatefulWidget {
  const FormBlocksScreen({
    super.key,
    required this.session,
    required this.instrument,
  });

  final MusicLabSession session;
  final Instrument instrument;

  @override
  State<FormBlocksScreen> createState() => _FormBlocksScreenState();
}

class _FormBlocksScreenState extends State<FormBlocksScreen>
    with MusicTaskMixin
    implements TaskSound {
  @override
  MusicLabSession get session => widget.session;

  FormConfig get _config => session.data.form;

  static const int _places = 6;
  final List<int> _row = List.filled(_places, -1);
  int _selected = 0;
  bool _playing = false;
  int? _lit;
  int _run = 0;

  @override
  List<int> get channels => const [MidiChannels.child];

  @override
  void light(int? index, {double? level}) {
    if (mounted) setState(() => _lit = index);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(
      instrument: widget.instrument,
      onStart: () => say((l10n, g) => l10n.formBlocksIntro(g)),
    );
  }

  void _choose(int index) {
    setState(() => _selected = index);
    if (_playing) return;
    player.stop(channels);
    playPhraseTune(this, widget.instrument, _config.phrases[index].notes);
  }

  /// Puts the selected phrase on [place] and plays it, or takes the phrase
  /// away if it is there already.
  void _place(int place) {
    if (_playing) return;
    final put = _row[place] != _selected;
    setState(() => _row[place] = put ? _selected : -1);
    if (!put) return;
    player.stop(channels);
    playPhraseTune(this, widget.instrument, _config.phrases[_selected].notes);
  }

  Future<void> _play() async {
    if (_playing) {
      ++_run;
      player.stop(channels);
      setState(() {
        _playing = false;
        _lit = null;
      });
      return;
    }
    final run = ++_run;
    final places = [
      for (var i = 0; i < _places; i++)
        if (_row[i] >= 0) i,
    ];
    if (places.isEmpty) return;
    // A phrase of a tap can still sound. Stop it first.
    player.stop(channels);
    setState(() => _playing = true);
    for (final place in places) {
      if (!mounted || run != _run) return;
      setState(() => _lit = place);
      final phrase = _config.phrases[_row[place]];
      if (!await playPhraseTune(this, widget.instrument, phrase.notes)) break;
    }
    if (mounted && run == _run) {
      setState(() {
        _playing = false;
        _lit = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final phrases = _config.phrases;
    return TaskScaffold(
      title: (l10n, g) => l10n.musicPlayWithIt(g),
      session: session,
      popIn: popIn,
      body: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            textDirection: TextDirection.ltr,
            children: [
              for (var i = 0; i < phrases.length; i++)
                GestureDetector(
                  key: Key('formPalette_$i'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _choose(i),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Opacity(
                      opacity: _selected == i ? 1 : 0.55,
                      child: PhraseBadge.of(
                        phrases[i],
                        size: 120,
                        lit: _selected == i,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            textDirection: TextDirection.ltr,
            children: [
              for (var p = 0; p < _places; p++)
                GestureDetector(
                  key: Key('formPlace_$p'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _place(p),
                  child: Container(
                    margin: const EdgeInsets.all(8),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: const Color(0x553B2232),
                        width: 2,
                      ),
                    ),
                    child: _row[p] < 0
                        ? const SizedBox.square(dimension: 110)
                        : PhraseBadge.of(
                            phrases[_row[p]],
                            size: 110,
                            lit: _lit == p,
                          ),
                  ),
                ),
            ],
          ),
        ],
      ),
      buttons: [
        FeltButton(
          key: const Key('formPlay'),
          icon: _playing ? Icons.stop_rounded : Icons.play_arrow_rounded,
          label: _playing
              ? (l10n, g) => l10n.sequenceStop(g)
              : (l10n, g) => l10n.sequencePlay(g),
          onTap: _play,
        ),
      ],
    );
  }
}
