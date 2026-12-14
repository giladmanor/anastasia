import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/theme.dart';
import '../../../core/ui/child_text.dart';
import '../logic/adaptive_ladder.dart';
import '../logic/module_rules.dart';
import '../music_lab_data.dart';
import 'task_kit.dart';
import 'task_sound.dart';

/// What the pictures of a choice task show now.
class ChoiceView {
  const ChoiceView({
    required this.answer,
    required this.reveal,
    required this.lit,
    required this.level,
    required this.selected,
    required this.listening,
  });

  /// The index of the correct option.
  final int answer;

  /// True after an answer: the correct option has a mark.
  final bool reveal;

  /// The part that sounds now (see [TaskSound.light]), or null.
  final int? lit;

  /// A loudness from 0 to 1 (see [TaskSound.light]), or null.
  final double? level;

  /// The option that the child selected (a task with [ChoiceTask.confirm]).
  final int? selected;

  /// True while the question plays.
  final bool listening;
}

/// A task in which the child hears a question and selects one of a few
/// pictures (brief, section 13.2.2).
///
/// The generic [ChoiceTaskScreen] runs the task: the intro, the question,
/// the ladder of the difficulty, the first answer that counts, the stars,
/// the mastery, and the gentle response to a wrong answer (the question
/// plays again, and the correct picture gets a mark).
abstract class ChoiceTask<Q> {
  const ChoiceTask();

  ModuleKit get kit;

  /// The task type, for example `which_instrument`.
  String get taskType;

  /// The level: 1 discriminate, 2 manipulate.
  int get level;

  /// The number of steps of the ladder.
  int get steps;

  GenderedString get title;
  GenderedString get intro;
  GenderedString get wrongLine;

  /// True: a tap on an option plays it and selects it, and the "Check"
  /// button gives the answer (a manipulate task). False: a tap is the
  /// answer.
  bool get confirm => false;

  /// Makes a question at [difficulty] (0 is the easiest).
  Q question(int difficulty, Random random);

  int answerOf(Q q);
  int optionCount(Q q);

  /// Selects the instruments. The screen calls it one time at the start.
  void setup(TaskSound s) {}

  /// Plays the question. Returns false if the sound stopped.
  Future<bool> play(TaskSound s, Q q);

  /// Plays the option [index] (a task with [confirm]).
  Future<bool> preview(TaskSound s, Q q, int index) async => true;

  /// Plays the difference after a wrong answer. The default plays the
  /// question again, then the correct option for a task with [confirm].
  Future<bool> explain(TaskSound s, Q q, int chosen) async {
    if (!await play(s, q)) return false;
    if (!confirm) return true;
    if (!await s.wait(const Duration(milliseconds: 400))) return false;
    return preview(s, q, answerOf(q));
  }

  /// The picture of the option [index].
  Widget option(BuildContext context, Q q, int index, ChoiceView view);

  /// An optional picture above the options.
  Widget? picture(BuildContext context, Q q, ChoiceView view) => null;
}

/// The screen of a [ChoiceTask].
class ChoiceTaskScreen<Q> extends StatefulWidget {
  const ChoiceTaskScreen({
    super.key,
    required this.session,
    required this.task,
    this.random,
  });

  final MusicLabSession session;
  final ChoiceTask<Q> task;
  final Random? random;

  @override
  State<ChoiceTaskScreen<Q>> createState() => _ChoiceTaskScreenState<Q>();
}

enum _Phase { listening, answering, correct, explaining, retry }

class _ChoiceTaskScreenState<Q> extends State<ChoiceTaskScreen<Q>>
    with MusicTaskMixin
    implements TaskSound {
  @override
  MusicLabSession get session => widget.session;

  ChoiceTask<Q> get task => widget.task;

  late final Random _random = widget.random ?? Random();
  late final ModuleRecord _record = loadModuleRecord(session, task.kit.module);
  late final AdaptiveLadder _ladder = AdaptiveLadder(
    steps: task.steps,
    stepUpAfter: task.kit.adaptive.stepUpAfter,
    stepDownAfter: task.kit.adaptive.stepDownAfter,
    level: _record.taskLevels[task.taskType] ?? 0,
  );
  _Phase _phase = _Phase.listening;
  Q? _question;
  bool _answered = false;
  int? _selected;
  int? _lit;
  double? _level;

  @override
  List<int> get channels => const [1, 2, 3, 4, 10];

  @override
  void light(int? index, {double? level}) {
    if (!mounted) return;
    setState(() {
      _lit = index;
      _level = level;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(
      onStart: () async {
        task.setup(this);
        await say(task.intro);
        if (mounted) await _ask();
      },
    );
  }

  Future<void> _ask() async {
    _question = task.question(_ladder.level, _random);
    _answered = false;
    _selected = null;
    await _run(_Phase.answering, (q) => task.play(this, q));
  }

  /// Stops the sound, runs [sound], then goes to [after].
  Future<void> _run(_Phase after, Future<bool> Function(Q q) sound) async {
    final q = _question;
    if (q == null) return;
    player.stop(channels);
    setState(() {
      _phase = after == _Phase.retry ? _Phase.explaining : _Phase.listening;
      _lit = null;
      _level = null;
    });
    final done = await sound(q);
    if (!done || !mounted) return;
    setState(() {
      _phase = after;
      _lit = null;
      _level = null;
    });
    if (after == _Phase.answering) startAnswerTimer();
  }

  bool get _canAnswer => _phase == _Phase.answering || _phase == _Phase.retry;

  void _onTap(int index) {
    final q = _question;
    if (q == null || !_canAnswer) return;
    if (task.confirm) {
      setState(() => _selected = index);
      player.stop(channels);
      task.preview(this, q, index);
      return;
    }
    _answer(index);
  }

  Future<void> _answer(int index) async {
    final q = _question;
    if (q == null || !_canAnswer) return;
    final correct = index == task.answerOf(q);
    var mastered = false;
    if (!_answered) {
      _answered = true;
      final difficulty = _ladder.level;
      _ladder.record(correct);
      _record.taskLevels[task.taskType] = _ladder.level;
      mastered = recordModuleAttempt(
        session,
        _record,
        task.kit,
        taskType: task.taskType,
        level: task.level,
        difficulty: difficulty,
        correct: correct,
        responseTimeMs: responseTimeMs,
      );
    }
    player.stop(channels);
    if (correct) {
      setState(() => _phase = _Phase.correct);
      await (mastered ? say(task.kit.masteredLine) : compliment());
      if (await wait(const Duration(milliseconds: 500))) await _ask();
      return;
    }
    setState(() => _phase = _Phase.explaining);
    await say(task.wrongLine);
    if (!mounted) return;
    await _run(_Phase.retry, (q) => task.explain(this, q, index));
  }

  @override
  Widget build(BuildContext context) {
    final q = _question;
    final theme = Theme.of(context);
    final view = q == null
        ? null
        : ChoiceView(
            answer: task.answerOf(q),
            reveal:
                _phase == _Phase.correct ||
                _phase == _Phase.explaining ||
                _phase == _Phase.retry,
            lit: _lit,
            level: _level,
            selected: _selected,
            listening:
                _phase == _Phase.listening || _phase == _Phase.explaining,
          );
    final picture = q == null || view == null
        ? null
        : task.picture(context, q, view);
    return TaskScaffold(
      title: task.title,
      session: session,
      popIn: popIn,
      body: q == null || view == null
          ? const SizedBox.shrink()
          : Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ?picture,
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 24,
                  runSpacing: 20,
                  textDirection: TextDirection.ltr,
                  children: [
                    for (var i = 0; i < task.optionCount(q); i++)
                      _option(theme, q, i, view),
                  ],
                ),
              ],
            ),
      buttons: [
        FeltButton(
          key: const Key('choiceReplay'),
          icon: Icons.volume_up_rounded,
          label: (l10n, g) => l10n.higherLowerReplay(g),
          big: false,
          enabled: _canAnswer,
          onTap: () => _run(
            _phase == _Phase.retry ? _Phase.retry : _Phase.answering,
            (q) => task.play(this, q),
          ),
        ),
        if (task.confirm)
          FeltButton(
            key: const Key('choiceCheck'),
            icon: Icons.check_rounded,
            label: (l10n, g) => l10n.higherLowerCheck(g),
            enabled: _canAnswer && _selected != null,
            onTap: () {
              final s = _selected;
              if (s != null) _answer(s);
            },
          ),
      ],
    );
  }

  Widget _option(ThemeData theme, Q q, int i, ChoiceView view) {
    final marked = view.reveal && view.answer == i;
    final selected = task.confirm && _selected == i;
    return Semantics(
      button: true,
      child: GestureDetector(
        key: Key('choice_$i'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _onTap(i),
        child: Opacity(
          opacity: _canAnswer || marked ? 1 : 0.6,
          child: Stitched(
            color: marked
                ? const Color(0xFFA5D6A7)
                : selected
                ? const Color(0xFFFFE082)
                : theme.colorScheme.surface,
            elevation: marked || selected ? 4 : 2,
            padding: const EdgeInsets.all(14),
            child: task.option(context, q, i, view),
          ),
        ),
      ),
    );
  }
}
