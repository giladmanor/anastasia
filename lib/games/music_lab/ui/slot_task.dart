import 'package:material_ui/material_ui.dart';

import '../../../core/theme/theme.dart';
import '../../../core/ui/child_text.dart';
import '../logic/module_rules.dart';
import '../music_lab_data.dart';
import 'task_kit.dart';
import 'task_sound.dart';

/// A "create" task (level 3, brief, section 13.2.2): the child fills a row
/// of slots, plays the result, and checks it against a rule.
///
/// A tap on a slot changes its value to the next value and plays it. "Play"
/// plays all the slots. "Done" plays all the slots, then checks the rule.
/// The first check of each creation counts. After a correct creation, the
/// slots start again.
abstract class SlotTask {
  const SlotTask();

  ModuleKit get kit;
  String get taskType;
  int get level => 3;

  GenderedString get title;
  GenderedString get intro;

  /// The voice line after a correct creation.
  GenderedString get successLine;

  /// The values at the start of a creation.
  List<int> initial();

  /// The value after [value] for a tap on [slot].
  int next(int slot, int value);

  /// The picture of [slot]. [values] are the values of all the slots.
  /// [lit] is true while the slot sounds.
  Widget slot(BuildContext context, int slot, List<int> values, bool lit);

  /// Selects the instruments. The screen calls it one time at the start.
  void setup(TaskSound s) {}

  /// Plays [value] of [slot] after a tap.
  void preview(TaskSound s, int slot, int value, List<int> values);

  /// Plays all the slots. Calls [TaskSound.light] with the slot that
  /// sounds. Returns false if the sound stopped.
  Future<bool> playAll(TaskSound s, List<int> values);

  /// The voice line that tells what is missing, or null if [values] meet
  /// the rule.
  GenderedString? problem(List<int> values);

  /// An optional picture above the slots (for example the goal).
  Widget? goal(BuildContext context) => null;
}

/// The screen of a [SlotTask].
class SlotTaskScreen extends StatefulWidget {
  const SlotTaskScreen({super.key, required this.session, required this.task});

  final MusicLabSession session;
  final SlotTask task;

  @override
  State<SlotTaskScreen> createState() => _SlotTaskScreenState();
}

class _SlotTaskScreenState extends State<SlotTaskScreen>
    with MusicTaskMixin
    implements TaskSound {
  @override
  MusicLabSession get session => widget.session;

  SlotTask get task => widget.task;

  late final ModuleRecord _record = loadModuleRecord(session, task.kit.module);
  late List<int> _values = task.initial();
  bool _playing = false;
  bool _answered = false;
  int? _lit;
  int _run = 0;

  @override
  List<int> get channels => const [1, 2, 3, 4, 10];

  @override
  void light(int? index, {double? level}) {
    if (mounted) setState(() => _lit = index);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(
      onStart: () async {
        task.setup(this);
        await say(task.intro);
        startAnswerTimer();
      },
    );
  }

  void _tap(int slot) {
    if (_playing) return;
    setState(() => _values[slot] = task.next(slot, _values[slot]));
    task.preview(this, slot, _values[slot], _values);
  }

  Future<bool> _playAll() async {
    final run = ++_run;
    player.stop(channels);
    setState(() => _playing = true);
    final done = await task.playAll(this, List.of(_values));
    if (!mounted || run != _run) return false;
    setState(() {
      _playing = false;
      _lit = null;
    });
    return done;
  }

  Future<void> _done() async {
    if (_playing) return;
    if (!await _playAll()) return;
    final problem = task.problem(_values);
    final correct = problem == null;
    var mastered = false;
    if (!_answered) {
      _answered = true;
      mastered = recordModuleAttempt(
        session,
        _record,
        task.kit,
        taskType: task.taskType,
        level: task.level,
        difficulty: 0,
        correct: correct,
        responseTimeMs: responseTimeMs,
      );
    }
    if (problem != null) {
      await say(problem);
      return;
    }
    await say(mastered ? task.kit.masteredLine : task.successLine);
    if (!mounted) return;
    setState(() {
      _values = task.initial();
      _answered = false;
    });
    startAnswerTimer();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goal = task.goal(context);
    return TaskScaffold(
      title: task.title,
      session: session,
      popIn: popIn,
      body: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          ?goal,
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 16,
            runSpacing: 16,
            textDirection: TextDirection.ltr,
            children: [
              for (var i = 0; i < _values.length; i++)
                Semantics(
                  button: true,
                  child: GestureDetector(
                    key: Key('slot_$i'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _tap(i),
                    child: Stitched(
                      color: _lit == i
                          ? const Color(0xFFFFE082)
                          : theme.colorScheme.surface,
                      elevation: _lit == i ? 4 : 2,
                      padding: const EdgeInsets.all(10),
                      child: task.slot(context, i, _values, _lit == i),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      buttons: [
        FeltButton(
          key: const Key('slotPlay'),
          icon: Icons.play_arrow_rounded,
          label: (l10n, g) => l10n.sequencePlay(g),
          big: false,
          enabled: !_playing,
          onTap: _playAll,
        ),
        FeltButton(
          key: const Key('slotDone'),
          icon: Icons.check_rounded,
          label: (l10n, g) => l10n.musicDone(g),
          enabled: !_playing,
          onTap: _done,
        ),
      ],
    );
  }
}
