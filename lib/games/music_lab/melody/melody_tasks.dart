import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_service.dart';
import '../../../core/ui/child_text.dart';
import '../logic/instrument_library.dart';
import '../logic/melody.dart';
import '../logic/transpose.dart';
import '../logic/tune.dart';
import '../music_lab_data.dart';
import '../ui/choice_task.dart';
import '../ui/melody_roll.dart';
import '../ui/slot_task.dart';
import '../ui/task_sound.dart';

/// The shared parts of the tasks of the melody module.
ModuleKit melodyKit(MusicLabSession session) => ModuleKit(
  module: 'melody',
  adaptive: session.data.melody.adaptive,
  mastery: session.data.melody.mastery,
  masteredLine: (l10n, g) => l10n.melodyMasteredLine(g),
);

/// The octave shift that puts the melodies (about MIDI 57 to 76) into the
/// range of [instrument].
int melodyShift(Instrument instrument) =>
    octaveShiftInto([57, 76], instrument.low, instrument.high) ??
    octaveShiftInto([60, 72], instrument.low, instrument.high) ??
    0;

/// Plays [tune] with the instrument of the child, moved into its range.
/// Marks each note with [TaskSound.light].
Future<bool> playMelody(
  TaskSound s,
  Instrument instrument,
  Tune tune, {
  bool light = true,
}) {
  final config = s.session.data.melody;
  return playTune(
    s,
    MidiChannels.child,
    shiftTune(tune, melodyShift(instrument)),
    bpm: config.bpm,
    velocity: config.velocity,
    onNote: light ? s.light : null,
  );
}

/// A big speaker that lights up while the question plays.
Widget listenPicture(ChoiceView view) => Icon(
  Icons.volume_up_rounded,
  size: 110,
  color: view.listening ? const Color(0xFFB388E0) : const Color(0x553B2232),
);

/// The base of the choice tasks of the melody module.
abstract class _MelodyTask<Q> extends ChoiceTask<Q> {
  _MelodyTask(this.session, this.instrument);

  final MusicLabSession session;
  final Instrument instrument;

  MelodyConfig get config => session.data.melody;

  @override
  ModuleKit get kit => melodyKit(session);

  @override
  void setup(TaskSound s) => useInstrument(s, MidiChannels.child, instrument);
}

/// "Which line?" (L1): the shape of a melody.
class MelodyContourTask extends _MelodyTask<ContourQuestion> {
  MelodyContourTask(super.session, super.instrument);

  @override
  String get taskType => MelodyTasks.contour;

  @override
  int get level => 1;

  @override
  int get steps => config.contourSteps.length;

  @override
  GenderedString get title =>
      (l10n, g) => l10n.taskMelodyContour(g);

  @override
  GenderedString get intro =>
      (l10n, g) => l10n.melContourIntro(g);

  @override
  GenderedString get wrongLine =>
      (l10n, g) => l10n.melContourWrong(g);

  @override
  ContourQuestion question(int difficulty, Random random) => contourQuestion(
    config.contourSteps[difficulty],
    config.scale,
    config.contourLengths,
    config.contourLast,
    random,
  );

  @override
  int answerOf(ContourQuestion q) => q.answer;

  @override
  int optionCount(ContourQuestion q) => q.options.length;

  @override
  Future<bool> play(TaskSound s, ContourQuestion q) =>
      playMelody(s, instrument, q.tune);

  @override
  Widget? picture(BuildContext context, ContourQuestion q, ChoiceView view) =>
      view.reveal
      ? MelodyRoll(tune: q.tune, lit: view.lit, width: 360)
      : listenPicture(view);

  @override
  Widget option(
    BuildContext context,
    ContourQuestion q,
    int index,
    ChoiceView view,
  ) => ShapeLine(shape: q.options[index]);
}

/// "What changed?" (L1): the rhythm, the notes, or nothing.
class WhatChangedTask extends _MelodyTask<ChangeQuestion> {
  WhatChangedTask(super.session, super.instrument);

  @override
  String get taskType => MelodyTasks.whatChanged;

  @override
  int get level => 1;

  @override
  int get steps => config.pitchChanges.length;

  @override
  GenderedString get title =>
      (l10n, g) => l10n.taskWhatChanged(g);

  @override
  GenderedString get intro =>
      (l10n, g) => l10n.whatChangedIntro(g);

  @override
  GenderedString get wrongLine =>
      (l10n, g) => l10n.whatChangedWrong(g);

  @override
  ChangeQuestion question(int difficulty, Random random) => changeQuestion(
    config.changedTunes,
    config.pitchChanges[difficulty],
    difficulty >= config.sameFrom,
    random,
  );

  @override
  int answerOf(ChangeQuestion q) => q.options.indexOf(q.answer);

  @override
  int optionCount(ChangeQuestion q) => q.options.length;

  @override
  Future<bool> play(TaskSound s, ChangeQuestion q) async {
    if (!await playMelody(s, instrument, q.first, light: false)) return false;
    if (!await s.wait(const Duration(milliseconds: 600))) return false;
    return playMelody(s, instrument, q.second, light: false);
  }

  @override
  Widget? picture(BuildContext context, ChangeQuestion q, ChoiceView view) {
    if (!view.reveal) return listenPicture(view);
    final keys = [...tuneKeys(q.first), ...tuneKeys(q.second)];
    final low = keys.reduce(min) - 1;
    final high = keys.reduce(max) + 1;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      textDirection: TextDirection.ltr,
      children: [
        for (final tune in [q.first, q.second])
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: MelodyRoll(tune: tune, low: low, high: high, width: 300),
          ),
      ],
    );
  }

  @override
  Widget option(
    BuildContext context,
    ChangeQuestion q,
    int index,
    ChoiceView view,
  ) {
    final change = q.options[index];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(switch (change) {
          MelodyChange.rhythm => Icons.view_week_rounded,
          MelodyChange.notes => Icons.stairs_rounded,
          MelodyChange.nothing => Icons.drag_handle_rounded,
        }, size: 80),
        ChildText(
          switch (change) {
            MelodyChange.rhythm => (l10n, g) => l10n.whatChangedRhythm(g),
            MelodyChange.notes => (l10n, g) => l10n.whatChangedNotes(g),
            MelodyChange.nothing => (l10n, g) => l10n.whatChangedNothing(g),
          },
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

/// "Which picture?" (L1): the piano roll of a melody.
class WhichTuneTask extends _MelodyTask<PictureQuestion> {
  WhichTuneTask(super.session, super.instrument);

  @override
  String get taskType => MelodyTasks.whichTune;

  @override
  int get level => 1;

  @override
  int get steps => config.whichOptions.length;

  @override
  GenderedString get title =>
      (l10n, g) => l10n.taskWhichTune(g);

  @override
  GenderedString get intro =>
      (l10n, g) => l10n.whichTuneIntro(g);

  @override
  GenderedString get wrongLine =>
      (l10n, g) => l10n.whichTuneWrong(g);

  @override
  PictureQuestion question(int difficulty, Random random) => pictureQuestion(
    config.whichTunes,
    config.whichOptions[difficulty],
    config.whichChanges[difficulty],
    random,
  );

  @override
  int answerOf(PictureQuestion q) => q.answer;

  @override
  int optionCount(PictureQuestion q) => q.options.length;

  @override
  Future<bool> play(TaskSound s, PictureQuestion q) =>
      playMelody(s, instrument, q.tune);

  @override
  Widget? picture(BuildContext context, PictureQuestion q, ChoiceView view) =>
      listenPicture(view);

  @override
  Widget option(
    BuildContext context,
    PictureQuestion q,
    int index,
    ChoiceView view,
  ) {
    final keys = [for (final t in q.options) ...tuneKeys(t)];
    return MelodyRoll(
      tune: q.options[index],
      low: keys.reduce(min) - 1,
      high: keys.reduce(max) + 1,
      lit: view.reveal && index == q.answer ? view.lit : null,
      width: 300,
    );
  }
}

/// "Finish the tune" (L2): the child tries the last notes, then checks.
class FinishTuneTask extends _MelodyTask<FinishQuestion> {
  FinishTuneTask(super.session, super.instrument);

  @override
  String get taskType => MelodyTasks.finishTune;

  @override
  int get level => 2;

  @override
  bool get confirm => true;

  @override
  int get steps => config.finishOptions.length;

  @override
  GenderedString get title =>
      (l10n, g) => l10n.taskFinishTune(g);

  @override
  GenderedString get intro =>
      (l10n, g) => l10n.finishTuneIntro(g);

  @override
  GenderedString get wrongLine =>
      (l10n, g) => l10n.finishTuneWrong(g);

  @override
  FinishQuestion question(int difficulty, Random random) => finishQuestion(
    config.finishTunes,
    config.scale,
    config.finishOptions[difficulty],
    random,
  );

  @override
  int answerOf(FinishQuestion q) => q.answer;

  @override
  int optionCount(FinishQuestion q) => q.choices.length;

  @override
  Future<bool> play(TaskSound s, FinishQuestion q) =>
      playMelody(s, instrument, q.start);

  @override
  Future<bool> preview(TaskSound s, FinishQuestion q, int index) =>
      playMelody(s, instrument, q.ending(index));

  @override
  Widget? picture(BuildContext context, FinishQuestion q, ChoiceView view) {
    final keys = [...tuneKeys(q.tune), ...q.choices];
    return MelodyRoll(
      tune: view.reveal ? q.tune : q.ending(view.selected ?? q.answer),
      hideLast: !view.reveal && view.selected == null,
      low: keys.reduce(min) - 1,
      high: keys.reduce(max) + 1,
      lit: view.lit,
      width: 520,
      height: 150,
    );
  }

  @override
  Widget option(
    BuildContext context,
    FinishQuestion q,
    int index,
    ChoiceView view,
  ) => StepDot(
    step: config.scale.indexOf(q.choices[index]),
    count: config.scale.length,
  );
}

/// "My melody" (L3): one bar of eighths on the steps of the scale. A value
/// of 0 holds the note before it; a value of k (1 or more) is the step
/// k - 1 of the scale.
class MakeTuneTask extends SlotTask {
  MakeTuneTask(this.session, this.instrument);

  final MusicLabSession session;
  final Instrument instrument;

  MelodyConfig get config => session.data.melody;

  @override
  ModuleKit get kit => melodyKit(session);

  @override
  String get taskType => MelodyTasks.makeTune;

  @override
  GenderedString get title =>
      (l10n, g) => l10n.taskMakeTune(g);

  @override
  GenderedString get intro =>
      (l10n, g) => l10n.makeTuneIntro(g);

  @override
  GenderedString get successLine =>
      (l10n, g) => l10n.makeTuneOk(g);

  @override
  void setup(TaskSound s) => useInstrument(s, MidiChannels.child, instrument);

  @override
  List<int> initial() => [
    config.scale.indexOf(config.home) + 1,
    for (var i = 1; i < config.makeEighths; i++) 0,
  ];

  @override
  int next(int slot, int value) {
    final rows = config.scale.length;
    if (slot == 0) return value % rows + 1;
    return (value + 1) % (rows + 1);
  }

  /// The step of the note that sounds in [slot] (a held note too), or
  /// null.
  int? _stepAt(List<int> values, int slot) {
    for (var i = slot; i >= 0; i--) {
      if (values[i] > 0) return values[i] - 1;
    }
    return null;
  }

  @override
  Widget slot(BuildContext context, int slot, List<int> values, bool lit) {
    final rows = config.scale.length;
    final step = _stepAt(values, slot);
    final held = values[slot] == 0;
    return SizedBox(
      width: 86,
      height: 260,
      child: Column(
        children: [
          for (var row = rows - 1; row >= 0; row--)
            Expanded(
              child: Center(
                child: row != step
                    ? Container(
                        width: 50,
                        height: 3,
                        color: const Color(0x333B2232),
                      )
                    : held
                    ? Container(
                        width: 76,
                        height: 12,
                        decoration: BoxDecoration(
                          color: const Color(0xFFC9A7E4),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      )
                    : Container(
                        width: 44,
                        height: 34,
                        decoration: BoxDecoration(
                          color: lit
                              ? const Color(0xFFE1CFF2)
                              : const Color(0xFFC9A7E4),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFF3B2232),
                            width: 2.5,
                          ),
                        ),
                      ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  void preview(TaskSound s, int slot, int value, List<int> values) {
    final step = _stepAt(values, slot);
    if (step == null) return;
    s.player.stop(const [MidiChannels.child]);
    s.player.play(
      MidiChannels.child,
      config.scale[step] + melodyShift(instrument),
      config.velocity,
      const Duration(milliseconds: 400),
    );
  }

  @override
  Future<bool> playAll(TaskSound s, List<int> values) async {
    final eighth = eighthNote(config.bpm);
    final shift = melodyShift(instrument);
    for (var i = 0; i < values.length; i++) {
      if (!s.mounted) return false;
      s.light(i);
      if (values[i] > 0) {
        var length = 1;
        while (i + length < values.length && values[i + length] == 0) {
          length++;
        }
        s.player.play(
          MidiChannels.child,
          config.scale[values[i] - 1] + shift,
          config.velocity,
          eighth * length * 0.9,
        );
      }
      if (!await s.wait(eighth)) return false;
    }
    return true;
  }

  @override
  GenderedString? problem(List<int> values) => switch (checkMakeTune(
    slotsToTune(values, config.scale),
    config.home,
    config.makeMinDifferent,
  )) {
    MakeTuneCheck.ok => null,
    MakeTuneCheck.home => (l10n, g) => l10n.makeTuneHome(g),
    MakeTuneCheck.more => (l10n, g) => l10n.makeTuneMore(g),
    MakeTuneCheck.longShort => (l10n, g) => l10n.makeTuneLongShort(g),
  };
}
