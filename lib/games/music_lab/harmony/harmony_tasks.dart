import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_service.dart';
import '../../../core/theme/theme.dart';
import '../../../core/ui/child_text.dart';
import '../logic/harmony.dart';
import '../logic/instrument_library.dart';
import '../logic/transpose.dart';
import '../logic/tune.dart';
import '../music_lab_data.dart';
import '../ui/choice_task.dart';
import '../ui/slot_task.dart';
import '../ui/task_sound.dart';

/// The shared parts of the tasks of the harmony module.
ModuleKit harmonyKit(MusicLabSession session) => ModuleKit(
  module: 'harmony',
  adaptive: session.data.harmony.adaptive,
  mastery: session.data.harmony.mastery,
  masteredLine: (l10n, g) => l10n.harmonyMasteredLine(g),
);

/// Selects the instruments of the chords (channel 2), the bass (channel
/// 3), and the tune (channel 1, the instrument of the child).
void setUpHarmony(TaskSound s, Instrument? tune) {
  final config = s.session.data.harmony;
  final library = s.session.data.instruments;
  final chord =
      library.instrument(config.chordInstrument) ?? library.defaultInstrument;
  useInstrument(s, MidiChannels.harmony, chord);
  final bass = library.instrument(config.bassInstrument);
  if (bass != null) useInstrument(s, MidiChannels.bass, bass);
  if (tune != null) useInstrument(s, MidiChannels.child, tune);
}

/// The octave shift that puts the tunes of the module into the range of
/// [instrument].
int harmonyShift(Instrument instrument) =>
    octaveShiftInto([60, 77], instrument.low, instrument.high) ?? 0;

/// Plays a chord on channel 2 for [length].
Future<bool> soundChord(TaskSound s, List<int> notes, Duration length) =>
    playChord(
      s,
      MidiChannels.harmony,
      notes,
      length: length,
      velocity: s.session.data.harmony.velocity,
    );

/// Plays [bars] one after the other. Each bar has its chord on channel 2
/// and its bass on channel 3 (if [bass] is true), and the notes of the bar
/// with [tune] on channel 1 (if [tune] is not null). [onBar] gets the
/// index of each bar, and null at the end.
Future<bool> playBars(
  TaskSound s,
  List<Tune> bars,
  List<ChordPad?> chords, {
  Instrument? tune,
  bool bass = true,
  void Function(int? bar)? onBar,
}) async {
  final config = s.session.data.harmony;
  final eighth = eighthNote(config.bpm);
  for (var i = 0; i < bars.length; i++) {
    if (!s.mounted) return false;
    onBar?.call(i);
    final length = eighth * tuneEighths(bars[i]);
    final chord = chords[i];
    if (chord != null) {
      for (final key in chord.notes) {
        s.player.play(MidiChannels.harmony, key, config.velocity, length);
      }
      if (bass) {
        s.player.play(MidiChannels.bass, chord.bass, config.velocity, length);
      }
    }
    if (tune == null) {
      if (!await s.wait(length)) return false;
    } else if (!await playTune(
      s,
      MidiChannels.child,
      shiftTune(bars[i], harmonyShift(tune)),
      bpm: config.bpm,
      velocity: config.velocity + 10,
    )) {
      return false;
    }
  }
  if (s.mounted) onBar?.call(null);
  return true;
}

/// A felt chord pad with the name of the chord.
class ChordPadView extends StatelessWidget {
  const ChordPadView({
    super.key,
    required this.pad,
    this.size = 150,
    this.lit = false,
  });

  final ChordPad pad;
  final double size;
  final bool lit;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Stitched(
      color: lit
          ? Color.lerp(Color(pad.color), Colors.white, 0.5)!
          : Color(pad.color),
      elevation: lit ? 4 : 2,
      borderRadius: BorderRadius.circular(size * 0.2),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          NoteStack(count: pad.notes.length, size: size * 0.4),
          Text(
            pad.name,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    ),
  );
}

/// A stack of [count] dots: one note, or the notes of a chord.
class NoteStack extends StatelessWidget {
  const NoteStack({super.key, required this.count, this.size = 90});

  final int count;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          Container(
            width: size * 0.42,
            height: size * 0.26,
            margin: EdgeInsets.all(size * 0.02),
            decoration: BoxDecoration(
              color: const Color(0xFFF2B880),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF3B2232), width: 2.5),
            ),
          ),
      ],
    ),
  );
}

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

/// The base of the choice tasks of the harmony module.
abstract class _HarmonyTask<Q> extends ChoiceTask<Q> {
  _HarmonyTask(this.session);

  final MusicLabSession session;

  HarmonyConfig get config => session.data.harmony;

  @override
  ModuleKit get kit => harmonyKit(session);

  @override
  void setup(TaskSound s) => setUpHarmony(s, null);
}

/// "One or many?" (L1).
class OneOrManyTask extends _HarmonyTask<OneOrManyQuestion> {
  OneOrManyTask(super.session);

  @override
  String get taskType => HarmonyTasks.oneOrMany;

  @override
  int get level => 1;

  @override
  int get steps => config.oneSteps.length;

  @override
  GenderedString get title =>
      (l10n, g) => l10n.taskOneOrMany(g);

  @override
  GenderedString get intro =>
      (l10n, g) => l10n.oneOrManyIntro(g);

  @override
  GenderedString get wrongLine =>
      (l10n, g) => l10n.oneOrManyWrong(g);

  @override
  OneOrManyQuestion question(int difficulty, Random random) =>
      oneOrManyQuestion(config.oneSteps[difficulty], random);

  @override
  int answerOf(OneOrManyQuestion q) => q.answer;

  @override
  int optionCount(OneOrManyQuestion q) => 2;

  @override
  Future<bool> play(TaskSound s, OneOrManyQuestion q) =>
      soundChord(s, q.notes, Duration(milliseconds: config.oneChordMs));

  @override
  Widget option(
    BuildContext context,
    OneOrManyQuestion q,
    int index,
    ChoiceView view,
  ) => index == 0
      ? _answer(
          context,
          const NoteStack(count: 1),
          (l10n, g) => l10n.oneNote(g),
        )
      : _answer(
          context,
          const NoteStack(count: 3),
          (l10n, g) => l10n.manyNotes(g),
        );
}

/// "Happy or sad?" (L1): a major or a minor chord.
class MajorMinorTask extends _HarmonyTask<ModeQuestion> {
  MajorMinorTask(super.session);

  @override
  String get taskType => HarmonyTasks.majorMinor;

  @override
  int get level => 1;

  @override
  int get steps => config.modeChordMs.length;

  @override
  GenderedString get title =>
      (l10n, g) => l10n.taskMajorMinor(g);

  @override
  GenderedString get intro =>
      (l10n, g) => l10n.majorMinorIntro(g);

  @override
  GenderedString get wrongLine =>
      (l10n, g) => l10n.majorMinorWrong(g);

  int _difficulty = 0;

  @override
  ModeQuestion question(int difficulty, Random random) {
    _difficulty = difficulty;
    return modeQuestion(config.modeRoots, random);
  }

  @override
  int answerOf(ModeQuestion q) => q.answer;

  @override
  int optionCount(ModeQuestion q) => 2;

  @override
  Future<bool> play(TaskSound s, ModeQuestion q) => soundChord(
    s,
    q.notes,
    Duration(milliseconds: config.modeChordMs[_difficulty]),
  );

  @override
  Widget option(
    BuildContext context,
    ModeQuestion q,
    int index,
    ChoiceView view,
  ) => index == 0
      ? _answer(
          context,
          const Icon(
            Icons.wb_sunny_rounded,
            size: 100,
            color: Color(0xFFF6C453),
          ),
          (l10n, g) => l10n.chordHappy(g),
        )
      : _answer(
          context,
          const Icon(Icons.cloud_rounded, size: 100, color: Color(0xFF90A4AE)),
          (l10n, g) => l10n.chordSad(g),
        );
}

/// "Same chord?" (L1).
class SameChordTask extends _HarmonyTask<SameChordQuestion> {
  SameChordTask(super.session);

  @override
  String get taskType => HarmonyTasks.sameChord;

  @override
  int get level => 1;

  @override
  int get steps => config.rootChanges.length;

  @override
  GenderedString get title =>
      (l10n, g) => l10n.taskSameChord(g);

  @override
  GenderedString get intro =>
      (l10n, g) => l10n.sameChordIntro(g);

  @override
  GenderedString get wrongLine =>
      (l10n, g) => l10n.sameChordWrong(g);

  @override
  SameChordQuestion question(int difficulty, Random random) =>
      sameChordQuestion(
        config.sameRoots,
        config.rootChanges[difficulty],
        config.sameRatio,
        random,
      );

  @override
  int answerOf(SameChordQuestion q) => q.answer;

  @override
  int optionCount(SameChordQuestion q) => 2;

  @override
  Future<bool> play(TaskSound s, SameChordQuestion q) async {
    final length = Duration(milliseconds: config.sameChordMs);
    s.light(0);
    if (!await soundChord(s, q.first, length)) return false;
    if (!await s.wait(const Duration(milliseconds: 300))) return false;
    s.light(1);
    return soundChord(s, q.second, length);
  }

  @override
  Widget? picture(BuildContext context, SameChordQuestion q, ChoiceView view) =>
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        textDirection: TextDirection.ltr,
        children: [
          for (final i in [0, 1])
            Opacity(
              opacity: view.lit == null || view.lit == i ? 1 : 0.35,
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
    SameChordQuestion q,
    int index,
    ChoiceView view,
  ) => index == 0
      ? _answer(
          context,
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: [NoteStack(count: 3), NoteStack(count: 3)],
          ),
          (l10n, g) => l10n.sameChordSame(g),
        )
      : _answer(
          context,
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: [NoteStack(count: 3), NoteStack(count: 2)],
          ),
          (l10n, g) => l10n.sameChordOther(g),
        );
}

/// "Find the chord" (L2): the child tries the pads, then checks.
class MatchChordTask extends _HarmonyTask<MatchChordQuestion> {
  MatchChordTask(super.session, this.instrument);

  final Instrument instrument;

  @override
  void setup(TaskSound s) => setUpHarmony(s, instrument);

  @override
  String get taskType => HarmonyTasks.matchChord;

  @override
  int get level => 2;

  @override
  bool get confirm => true;

  @override
  int get steps => config.matchOptions.length;

  @override
  GenderedString get title =>
      (l10n, g) => l10n.taskMatchChord(g);

  @override
  GenderedString get intro =>
      (l10n, g) => l10n.matchChordIntro(g);

  @override
  GenderedString get wrongLine =>
      (l10n, g) => l10n.matchChordWrong(g);

  @override
  MatchChordQuestion question(int difficulty, Random random) =>
      matchChordQuestion(config, config.matchOptions[difficulty], random);

  @override
  int answerOf(MatchChordQuestion q) => q.answer;

  @override
  int optionCount(MatchChordQuestion q) => q.options.length;

  @override
  Future<bool> play(TaskSound s, MatchChordQuestion q) =>
      playBars(s, [q.bar.notes], [config.chord(q.bar.chord)], tune: instrument);

  @override
  Future<bool> preview(TaskSound s, MatchChordQuestion q, int index) =>
      playBars(s, [q.bar.notes], [q.options[index]], tune: instrument);

  @override
  Widget option(
    BuildContext context,
    MatchChordQuestion q,
    int index,
    ChoiceView view,
  ) => ChordPadView(pad: q.options[index]);
}

/// "Chords for a song" (L3): the value of a slot is an index into the
/// chord pads, or -1 (no chord yet).
class ChordSongTask extends SlotTask {
  ChordSongTask(this.session, this.instrument);

  final MusicLabSession session;
  final Instrument instrument;

  HarmonyConfig get config => session.data.harmony;

  @override
  ModuleKit get kit => harmonyKit(session);

  @override
  String get taskType => HarmonyTasks.chordSong;

  @override
  GenderedString get title =>
      (l10n, g) => l10n.taskChordSong(g);

  @override
  GenderedString get intro =>
      (l10n, g) => l10n.chordSongIntro(g, config.chord(config.endChord).name);

  @override
  GenderedString get successLine =>
      (l10n, g) => l10n.chordSongOk(g);

  @override
  void setup(TaskSound s) => setUpHarmony(s, instrument);

  @override
  List<int> initial() => List.filled(config.songCount, -1);

  @override
  int next(int slot, int value) => (value + 1) % config.chords.length;

  ChordPad? _pad(int value) =>
      value >= 0 && value < config.chords.length ? config.chords[value] : null;

  @override
  Widget slot(BuildContext context, int slot, List<int> values, bool lit) {
    final pad = _pad(values[slot]);
    return pad == null
        ? const SizedBox.square(
            dimension: 150,
            child: Icon(Icons.add_rounded, size: 80),
          )
        : ChordPadView(pad: pad, lit: lit);
  }

  @override
  void preview(TaskSound s, int slot, int value, List<int> values) {
    s.player.stop(const [1, 2, 3]);
    playBars(s, [config.taskBars[slot]], [_pad(value)], tune: instrument);
  }

  @override
  Future<bool> playAll(TaskSound s, List<int> values) => playBars(
    s,
    config.taskBars,
    [for (final v in values) _pad(v)],
    tune: instrument,
    onBar: s.light,
  );

  @override
  GenderedString? problem(List<int> values) {
    final (check, _) = checkChordSong(
      [for (final v in values) _pad(v)],
      config.taskBars,
      config.endChord,
    );
    final home = config.chord(config.endChord).name;
    return switch (check) {
      ChordSongCheck.ok => null,
      ChordSongCheck.empty => (l10n, g) => l10n.chordSongEmpty(g),
      ChordSongCheck.misfit => (l10n, g) => l10n.chordSongMisfit(g),
      ChordSongCheck.end => (l10n, g) => l10n.chordSongEnd(g, home),
    };
  }
}
