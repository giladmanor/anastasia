import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_service.dart';
import '../../../core/ui/child_text.dart';
import '../logic/instrument_library.dart';
import '../logic/timbre.dart';
import '../logic/tune.dart';
import '../music_lab_data.dart';
import '../ui/choice_task.dart';
import '../ui/instrument_pop_in.dart';
import '../ui/slot_task.dart';
import '../ui/task_sound.dart';

/// The shared parts of the tasks of the timbre module.
ModuleKit timbreKit(MusicLabSession session) => ModuleKit(
  module: 'timbre',
  adaptive: session.data.timbre.adaptive,
  mastery: session.data.timbre.mastery,
  masteredLine: (l10n, g) => l10n.timbreMasteredLine(g),
);

/// Plays [tune] with [instrument] on the demonstration channel. The picture
/// of the instrument pops in only if [show] is true: in a question, the
/// picture would give the answer.
Future<bool> playWith(
  TaskSound s,
  Instrument instrument,
  Tune tune, {
  bool show = false,
  void Function(int? index)? onNote,
}) async {
  final config = s.session.data.timbre;
  // A new instrument loads first. Its first note then sounds on time.
  await useInstrument(s, MidiChannels.demo, instrument, show: show);
  if (!s.mounted) return false;
  return playTune(
    s,
    MidiChannels.demo,
    tuneInRange(tune, instrument.low, instrument.high),
    bpm: config.bpm,
    velocity: config.velocity,
    onNote: onNote,
  );
}

/// The look of a family card.
InstrumentLook familyLook(InstrumentFamily family) => InstrumentLook(
  id: family.id,
  image: family.image,
  color: family.color,
  name: family.name,
);

/// A picture card with a name under it.
class NamedCard extends StatelessWidget {
  const NamedCard({super.key, required this.look, this.size = 150});

  final InstrumentLook look;
  final double size;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      InstrumentCard(look: look, size: size),
      const SizedBox(height: 6),
      SizedBox(
        width: size + 20,
        child: Text(
          look.name,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    ],
  );
}

/// "Which instrument?" (L1) and "Find the instrument" (L2, [confirm]).
class InstrumentChoiceTask extends ChoiceTask<InstrumentQuestion> {
  InstrumentChoiceTask(this.session, {this.confirm = false});

  final MusicLabSession session;

  @override
  final bool confirm;

  TimbreConfig get _config => session.data.timbre;
  List<int> get _options =>
      confirm ? _config.matchOptions : _config.whichOptions;

  @override
  ModuleKit get kit => timbreKit(session);

  @override
  String get taskType =>
      confirm ? TimbreTasks.matchSound : TimbreTasks.whichInstrument;

  @override
  int get level => confirm ? 2 : 1;

  @override
  int get steps => _options.length;

  @override
  GenderedString get title => confirm
      ? (l10n, g) => l10n.taskMatchSound(g)
      : (l10n, g) => l10n.taskWhichInstrument(g);

  @override
  GenderedString get intro => confirm
      ? (l10n, g) => l10n.matchSoundIntro(g)
      : (l10n, g) => l10n.whichInstrumentIntro(g);

  @override
  GenderedString get wrongLine => confirm
      ? (l10n, g) => l10n.matchSoundWrong(g)
      : (l10n, g) => l10n.whichInstrumentWrong(g);

  @override
  InstrumentQuestion question(int difficulty, Random random) =>
      instrumentQuestion(
        session.data.instruments,
        confirm
            ? [for (final i in session.data.instruments.instruments) i.id]
            : _config.pool,
        _config.tunes,
        _options[difficulty],
        random,
      );

  @override
  int answerOf(InstrumentQuestion q) => q.answer;

  @override
  int optionCount(InstrumentQuestion q) => q.options.length;

  @override
  Future<bool> play(TaskSound s, InstrumentQuestion q) =>
      playWith(s, q.options[q.answer], q.tune);

  @override
  Future<bool> preview(TaskSound s, InstrumentQuestion q, int index) =>
      playWith(s, q.options[index], q.tune);

  @override
  Widget option(
    BuildContext context,
    InstrumentQuestion q,
    int index,
    ChoiceView view,
  ) => NamedCard(
    look: InstrumentLook.of(session.data.instruments, q.options[index]),
    size: q.options.length > 4 ? 130 : 160,
  );
}

/// "Same instrument?" (L1).
class SameInstrumentTask extends ChoiceTask<SameInstrumentQuestion> {
  SameInstrumentTask(this.session);

  final MusicLabSession session;

  TimbreConfig get _config => session.data.timbre;

  @override
  ModuleKit get kit => timbreKit(session);

  @override
  String get taskType => TimbreTasks.sameInstrument;

  @override
  int get level => 1;

  @override
  int get steps => _config.sameSteps.length;

  @override
  GenderedString get title =>
      (l10n, g) => l10n.taskSameInstrument(g);

  @override
  GenderedString get intro =>
      (l10n, g) => l10n.sameInstrumentIntro(g);

  @override
  GenderedString get wrongLine =>
      (l10n, g) => l10n.sameInstrumentWrong(g);

  @override
  SameInstrumentQuestion question(int difficulty, Random random) =>
      sameInstrumentQuestion(
        session.data.instruments,
        _config.sameSteps[difficulty],
        _config.sameRatio,
        _config.tunes,
        random,
      );

  @override
  int answerOf(SameInstrumentQuestion q) => q.answer;

  @override
  int optionCount(SameInstrumentQuestion q) => 2;

  @override
  Future<bool> play(TaskSound s, SameInstrumentQuestion q) async {
    s.light(0);
    if (!await playWith(s, q.first, q.tune)) return false;
    s.light(null);
    if (!await s.wait(const Duration(milliseconds: 500))) return false;
    s.light(1);
    return playWith(s, q.second, q.tune);
  }

  @override
  Widget? picture(
    BuildContext context,
    SameInstrumentQuestion q,
    ChoiceView view,
  ) {
    final library = session.data.instruments;
    Widget card(int index, Instrument instrument) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Opacity(
        opacity: view.lit == null || view.lit == index ? 1 : 0.4,
        child: view.reveal
            ? InstrumentCard(
                look: InstrumentLook.of(library, instrument),
                size: 150,
              )
            : SizedBox.square(
                dimension: 150,
                child: Center(
                  child: Text(
                    '${index + 1}',
                    style: Theme.of(context).textTheme.displayMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
      ),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      textDirection: TextDirection.ltr,
      children: [card(0, q.first), card(1, q.second)],
    );
  }

  @override
  Widget option(
    BuildContext context,
    SameInstrumentQuestion q,
    int index,
    ChoiceView view,
  ) {
    final same = index == 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          textDirection: TextDirection.ltr,
          children: [
            const Icon(
              Icons.music_note_rounded,
              size: 72,
              color: Color(0xFF9CC5E8),
            ),
            Icon(
              Icons.music_note_rounded,
              size: 72,
              color: same ? const Color(0xFF9CC5E8) : const Color(0xFFF4A3A8),
            ),
          ],
        ),
        ChildText(
          same
              ? (l10n, g) => l10n.sameInstrumentSame(g)
              : (l10n, g) => l10n.sameInstrumentDifferent(g),
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

/// "Which family?" (L1).
class WhichFamilyTask extends ChoiceTask<FamilyQuestion> {
  WhichFamilyTask(this.session);

  final MusicLabSession session;

  TimbreConfig get _config => session.data.timbre;

  @override
  ModuleKit get kit => timbreKit(session);

  @override
  String get taskType => TimbreTasks.whichFamily;

  @override
  int get level => 1;

  @override
  int get steps => _config.familyOptions.length;

  @override
  GenderedString get title =>
      (l10n, g) => l10n.taskWhichFamily(g);

  @override
  GenderedString get intro =>
      (l10n, g) => l10n.whichFamilyIntro(g);

  @override
  GenderedString get wrongLine =>
      (l10n, g) => l10n.whichFamilyWrong(g);

  @override
  FamilyQuestion question(int difficulty, Random random) => familyQuestion(
    session.data.instruments,
    _config.tunes,
    _config.familyOptions[difficulty],
    random,
  );

  @override
  int answerOf(FamilyQuestion q) => q.answer;

  @override
  int optionCount(FamilyQuestion q) => q.options.length;

  @override
  Future<bool> play(TaskSound s, FamilyQuestion q) =>
      playWith(s, q.instrument, q.tune);

  @override
  Widget option(
    BuildContext context,
    FamilyQuestion q,
    int index,
    ChoiceView view,
  ) => NamedCard(look: familyLook(q.options[index]), size: 160);
}

/// "The small orchestra" (L3): an instrument for each part of a tune, each
/// of a different family. The value of a slot is an index into the
/// choices, or -1 (no instrument yet).
class ParadeTask extends SlotTask {
  ParadeTask(this.session);

  final MusicLabSession session;

  TimbreConfig get _config => session.data.timbre;

  List<Instrument> get _choices => [
    for (final id in _config.paradeChoices)
      ?session.data.instruments.instrument(id),
  ];

  @override
  ModuleKit get kit => timbreKit(session);

  @override
  String get taskType => TimbreTasks.parade;

  @override
  GenderedString get title =>
      (l10n, g) => l10n.taskParade(g);

  @override
  GenderedString get intro =>
      (l10n, g) => l10n.paradeIntro(g);

  @override
  GenderedString get successLine =>
      (l10n, g) => l10n.paradeOk(g);

  @override
  List<int> initial() => List.filled(_config.paradeParts.length, -1);

  @override
  int next(int slot, int value) => (value + 1) % _choices.length;

  @override
  Widget slot(BuildContext context, int slot, List<int> values, bool lit) {
    final value = values[slot];
    final choices = _choices;
    return SizedBox(
      width: 200,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (value < 0 || value >= choices.length)
            const SizedBox.square(
              dimension: 170,
              child: Icon(Icons.add_rounded, size: 96),
            )
          else
            NamedCard(
              look: InstrumentLook.of(session.data.instruments, choices[value]),
              size: 170,
            ),
        ],
      ),
    );
  }

  @override
  void preview(TaskSound s, int slot, int value, List<int> values) {
    final choices = _choices;
    if (value < 0 || value >= choices.length) return;
    s.player.stop(const [MidiChannels.demo]);
    playWith(s, choices[value], _config.paradeParts[slot], show: true);
  }

  @override
  Future<bool> playAll(TaskSound s, List<int> values) async {
    final choices = _choices;
    for (var i = 0; i < values.length; i++) {
      if (values[i] < 0 || values[i] >= choices.length) continue;
      s.light(i);
      final part = _config.paradeParts[i];
      if (!await playWith(s, choices[values[i]], part, show: true)) {
        return false;
      }
    }
    return true;
  }

  @override
  GenderedString? problem(List<int> values) {
    final choices = _choices;
    if (values.any((v) => v < 0 || v >= choices.length)) {
      return (l10n, g) => l10n.paradeEmpty(g);
    }
    if (!allFamiliesDifferent([for (final v in values) choices[v]])) {
      return (l10n, g) => l10n.paradeSameFamily(g);
    }
    return null;
  }
}
