import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_service.dart';
import '../../../core/ui/child_text.dart';
import '../logic/form.dart';
import '../logic/instrument_library.dart';
import '../logic/transpose.dart';
import '../logic/tune.dart';
import '../music_lab_data.dart';
import '../ui/choice_task.dart';
import '../ui/slot_task.dart';
import '../ui/task_sound.dart';

/// The shared parts of the tasks of the form module.
ModuleKit formKit(MusicLabSession session) => ModuleKit(
  module: 'form',
  adaptive: session.data.form.adaptive,
  mastery: session.data.form.mastery,
  masteredLine: (l10n, g) => l10n.formMasteredLine(g),
);

/// The octave shift that puts the phrases into the range of [instrument].
int formShift(Instrument instrument) =>
    octaveShiftInto([60, 76], instrument.low, instrument.high) ??
    octaveShiftInto([62, 72], instrument.low, instrument.high) ??
    0;

/// Plays [tune] with the instrument of the child.
Future<bool> playPhraseTune(TaskSound s, Instrument instrument, Tune tune) {
  final config = s.session.data.form;
  return playTune(
    s,
    MidiChannels.child,
    shiftTune(tune, formShift(instrument)),
    bpm: config.bpm,
    velocity: config.velocity,
  );
}

/// Plays [phrases] one after the other. Marks each phrase with
/// [TaskSound.light].
Future<bool> playPhrases(
  TaskSound s,
  Instrument instrument,
  List<Phrase> phrases,
) async {
  for (var i = 0; i < phrases.length; i++) {
    s.light(i);
    if (!await playPhraseTune(s, instrument, phrases[i].notes)) return false;
  }
  return true;
}

/// A felt shape of a phrase.
class PhraseBadge extends StatelessWidget {
  const PhraseBadge({
    super.key,
    required this.shape,
    required this.color,
    this.size = 90,
    this.lit = false,
    this.unknown = false,
  });

  /// The badge of [phrase].
  PhraseBadge.of(Phrase phrase, {Key? key, double size = 90, bool lit = false})
    : this(
        key: key,
        shape: phrase.shape,
        color: phrase.color,
        size: size,
        lit: lit,
      );

  final PhraseShape shape;
  final int color;
  final double size;
  final bool lit;

  /// True to show an empty place with a "?".
  final bool unknown;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: AnimatedScale(
      scale: lit ? 1.15 : 1,
      duration: const Duration(milliseconds: 120),
      child: CustomPaint(
        painter: _BadgePainter(shape, Color(color), lit, unknown),
      ),
    ),
  );
}

class _BadgePainter extends CustomPainter {
  const _BadgePainter(this.shape, this.color, this.lit, this.unknown);

  final PhraseShape shape;
  final Color color;
  final bool lit;
  final bool unknown;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = size.center(Offset.zero);
    final r = s * 0.42;
    final ink = Paint()
      ..color = const Color(0xFF3B2232)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    if (unknown) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCircle(center: c, radius: r),
          Radius.circular(s * 0.15),
        ),
        Paint()
          ..color = const Color(0x553B2232)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
      final text = TextPainter(
        text: TextSpan(
          text: '?',
          style: TextStyle(
            color: const Color(0xFF3B2232),
            fontSize: s * 0.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, c - Offset(text.width / 2, text.height / 2));
      return;
    }
    final path = switch (shape) {
      PhraseShape.circle =>
        Path()..addOval(Rect.fromCircle(center: c, radius: r)),
      PhraseShape.square =>
        Path()..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromCircle(center: c, radius: r * 0.9),
            Radius.circular(s * 0.1),
          ),
        ),
      PhraseShape.triangle =>
        Path()
          ..moveTo(c.dx, c.dy - r)
          ..lineTo(c.dx + r, c.dy + r * 0.8)
          ..lineTo(c.dx - r, c.dy + r * 0.8)
          ..close(),
      PhraseShape.diamond =>
        Path()
          ..moveTo(c.dx, c.dy - r)
          ..lineTo(c.dx + r, c.dy)
          ..lineTo(c.dx, c.dy + r)
          ..lineTo(c.dx - r, c.dy)
          ..close(),
    };
    canvas.drawPath(
      path,
      Paint()..color = lit ? Color.lerp(color, Colors.white, 0.45)! : color,
    );
    canvas.drawPath(path, ink);
  }

  @override
  bool shouldRepaint(_BadgePainter old) =>
      old.shape != shape ||
      old.color != color ||
      old.lit != lit ||
      old.unknown != unknown;
}

/// A row of phrase badges, for a plan.
Widget badgeRow(List<Phrase?> phrases, {int? lit, double size = 80}) => Row(
  mainAxisSize: MainAxisSize.min,
  textDirection: TextDirection.ltr,
  children: [
    for (var i = 0; i < phrases.length; i++)
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: phrases[i] == null
            ? PhraseBadge(
                shape: PhraseShape.circle,
                color: 0,
                size: size,
                unknown: true,
              )
            : PhraseBadge.of(phrases[i]!, size: size, lit: lit == i),
      ),
  ],
);

Widget _answer(BuildContext context, Widget picture, GenderedString label) =>
    Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        picture,
        const SizedBox(height: 6),
        ChildText(
          label,
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );

/// The base of the choice tasks of the form module.
abstract class _FormTask<Q> extends ChoiceTask<Q> {
  _FormTask(this.session, this.instrument);

  final MusicLabSession session;
  final Instrument instrument;

  FormConfig get config => session.data.form;

  @override
  ModuleKit get kit => formKit(session);

  @override
  void setup(TaskSound s) => useInstrument(s, MidiChannels.child, instrument);
}

/// "Same or new?" (L1).
class SameNewTask extends _FormTask<SameNewQuestion> {
  SameNewTask(super.session, super.instrument);

  @override
  String get taskType => FormTasks.sameNew;

  @override
  int get level => 1;

  @override
  int get steps => config.sameChanges.length;

  @override
  GenderedString get title =>
      (l10n, g) => l10n.taskSameNew(g);

  @override
  GenderedString get intro =>
      (l10n, g) => l10n.sameNewIntro(g);

  @override
  GenderedString get wrongLine =>
      (l10n, g) => l10n.sameNewWrong(g);

  @override
  SameNewQuestion question(int difficulty, Random random) => sameNewQuestion(
    config.phrases,
    config.sameChanges[difficulty],
    config.sameRatio,
    random,
  );

  @override
  int answerOf(SameNewQuestion q) => q.answer;

  @override
  int optionCount(SameNewQuestion q) => 2;

  @override
  Future<bool> play(TaskSound s, SameNewQuestion q) async {
    s.light(0);
    if (!await playPhraseTune(s, instrument, q.first.notes)) return false;
    if (!await s.wait(const Duration(milliseconds: 400))) return false;
    s.light(1);
    return playPhraseTune(s, instrument, q.second.notes);
  }

  @override
  Widget? picture(BuildContext context, SameNewQuestion q, ChoiceView view) =>
      Row(
        mainAxisSize: MainAxisSize.min,
        textDirection: TextDirection.ltr,
        children: [
          for (final i in [0, 1])
            Opacity(
              opacity: view.lit == null || view.lit == i ? 1 : 0.4,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  '${i + 1}',
                  style: Theme.of(context).textTheme.displayMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
            ),
        ],
      );

  @override
  Widget option(
    BuildContext context,
    SameNewQuestion q,
    int index,
    ChoiceView view,
  ) {
    final a = config.phrases.first;
    final b = config.phrases[1];
    return index == 0
        ? _answer(
            context,
            badgeRow([a, a], size: 70),
            (l10n, g) => l10n.sameNewSame(g),
          )
        : _answer(
            context,
            badgeRow([a, b], size: 70),
            (l10n, g) => l10n.sameNewNew(g),
          );
  }
}

/// "Which plan?" (L1).
class WhichFormTask extends _FormTask<FormQuestion> {
  WhichFormTask(super.session, super.instrument);

  @override
  String get taskType => FormTasks.whichForm;

  @override
  int get level => 1;

  @override
  int get steps => config.formSteps.length;

  @override
  GenderedString get title =>
      (l10n, g) => l10n.taskWhichForm(g);

  @override
  GenderedString get intro =>
      (l10n, g) => l10n.whichFormIntro(g);

  @override
  GenderedString get wrongLine =>
      (l10n, g) => l10n.whichFormWrong(g);

  @override
  FormQuestion question(int difficulty, Random random) =>
      formQuestion(config.formSteps[difficulty], config.phrases, random);

  @override
  int answerOf(FormQuestion q) => q.answer;

  @override
  int optionCount(FormQuestion q) => q.options.length;

  @override
  Future<bool> play(TaskSound s, FormQuestion q) =>
      playPhrases(s, instrument, formPhrases(q.form, q.cast));

  @override
  Widget option(
    BuildContext context,
    FormQuestion q,
    int index,
    ChoiceView view,
  ) => badgeRow(
    formPhrases(q.options[index], q.cast),
    lit: view.reveal && index == q.answer ? view.lit : null,
    size: q.options[index].length > 3 ? 64 : 80,
  );
}

/// "Question or answer?" (L1).
class QuestionAnswerTask extends _FormTask<EndingQuestion> {
  QuestionAnswerTask(super.session, super.instrument);

  @override
  String get taskType => FormTasks.questionAnswer;

  @override
  int get level => 1;

  @override
  int get steps => config.lastEighths.length;

  @override
  GenderedString get title =>
      (l10n, g) => l10n.taskQuestionAnswer(g);

  @override
  GenderedString get intro =>
      (l10n, g) => l10n.questionAnswerIntro(g);

  @override
  GenderedString get wrongLine =>
      (l10n, g) => l10n.questionAnswerWrong(g);

  @override
  EndingQuestion question(int difficulty, Random random) => endingQuestion(
    config.questions,
    config.answers,
    config.lastEighths[difficulty],
    random,
  );

  @override
  int answerOf(EndingQuestion q) => q.answer;

  @override
  int optionCount(EndingQuestion q) => 2;

  @override
  Future<bool> play(TaskSound s, EndingQuestion q) =>
      playPhraseTune(s, instrument, q.tune);

  @override
  Widget option(
    BuildContext context,
    EndingQuestion q,
    int index,
    ChoiceView view,
  ) => index == 0
      ? _answer(
          context,
          const Icon(Icons.help_rounded, size: 100, color: Color(0xFF9CC5E8)),
          (l10n, g) => l10n.formQuestion(g),
        )
      : _answer(
          context,
          const Icon(Icons.home_rounded, size: 100, color: Color(0xFFF4A3A8)),
          (l10n, g) => l10n.formAnswer(g),
        );
}

/// "Finish the song" (L2): the child tries the phrases, then checks.
class FinishFormTask extends _FormTask<FinishFormQuestion> {
  FinishFormTask(super.session, super.instrument);

  @override
  String get taskType => FormTasks.finishForm;

  @override
  int get level => 2;

  @override
  bool get confirm => true;

  @override
  int get steps => config.finishOptions.length;

  @override
  GenderedString get title =>
      (l10n, g) => l10n.taskFinishForm(g);

  @override
  GenderedString get intro =>
      (l10n, g) => l10n.finishFormIntro(g);

  @override
  GenderedString get wrongLine =>
      (l10n, g) => l10n.finishFormWrong(g);

  @override
  FinishFormQuestion question(int difficulty, Random random) =>
      finishFormQuestion(
        config.finishForms,
        config.phrases,
        config.finishOptions[difficulty],
        random,
      );

  @override
  int answerOf(FinishFormQuestion q) => q.answer;

  @override
  int optionCount(FinishFormQuestion q) => q.choices.length;

  @override
  Future<bool> play(TaskSound s, FinishFormQuestion q) =>
      playPhrases(s, instrument, q.start);

  @override
  Future<bool> preview(TaskSound s, FinishFormQuestion q, int index) =>
      playPhrases(s, instrument, q.ending(index));

  @override
  Widget? picture(BuildContext context, FinishFormQuestion q, ChoiceView view) {
    final chosen = view.reveal ? q.answer : view.selected;
    return badgeRow(
      [...q.start, chosen == null ? null : q.choices[chosen]],
      lit: view.lit,
      size: 100,
    );
  }

  @override
  Widget option(
    BuildContext context,
    FinishFormQuestion q,
    int index,
    ChoiceView view,
  ) => PhraseBadge.of(q.choices[index], size: 110);
}

/// "Build a song" (L3): the value of a slot is an index into the phrases,
/// or -1 (no phrase yet).
class BuildFormTask extends SlotTask {
  BuildFormTask(this.session, this.instrument);

  final MusicLabSession session;
  final Instrument instrument;

  FormConfig get config => session.data.form;

  @override
  ModuleKit get kit => formKit(session);

  @override
  String get taskType => FormTasks.buildForm;

  @override
  GenderedString get title =>
      (l10n, g) => l10n.taskBuildForm(g);

  @override
  GenderedString get intro =>
      (l10n, g) => l10n.buildFormIntro(g);

  @override
  GenderedString get successLine =>
      (l10n, g) => l10n.buildFormOk(g);

  @override
  void setup(TaskSound s) => useInstrument(s, MidiChannels.child, instrument);

  @override
  List<int> initial() => List.filled(config.buildSlots, -1);

  @override
  int next(int slot, int value) => (value + 1) % config.phrases.length;

  @override
  Widget slot(BuildContext context, int slot, List<int> values, bool lit) {
    final v = values[slot];
    return v < 0
        ? const SizedBox.square(
            dimension: 130,
            child: Icon(Icons.add_rounded, size: 80),
          )
        : PhraseBadge.of(config.phrases[v], size: 130, lit: lit);
  }

  @override
  void preview(TaskSound s, int slot, int value, List<int> values) {
    s.player.stop(const [MidiChannels.child]);
    playPhraseTune(s, instrument, config.phrases[value].notes);
  }

  @override
  Future<bool> playAll(TaskSound s, List<int> values) =>
      playPhrases(s, instrument, [
        for (final v in values)
          if (v >= 0) config.phrases[v],
      ]);

  @override
  GenderedString? problem(List<int> values) =>
      switch (checkBuildForm(values, config.buildMinDifferent)) {
        BuildFormCheck.ok => null,
        BuildFormCheck.empty => (l10n, g) => l10n.buildFormEmpty(g),
        BuildFormCheck.ends => (l10n, g) => l10n.buildFormEnds(g),
        BuildFormCheck.contrast => (l10n, g) => l10n.buildFormContrast(g),
      };
}
