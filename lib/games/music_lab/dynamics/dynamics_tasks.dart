import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_service.dart';
import '../../../core/ui/child_text.dart';
import '../logic/dynamics.dart';
import '../logic/instrument_library.dart';
import '../logic/tune.dart';
import '../music_lab_data.dart';
import '../ui/choice_task.dart';
import '../ui/felt_creatures.dart';
import '../ui/slot_task.dart';
import '../ui/task_sound.dart';

/// The shared parts of the tasks of the dynamics module.
ModuleKit dynamicsKit(MusicLabSession session) => ModuleKit(
  module: 'dynamics',
  adaptive: session.data.dynamics.adaptive,
  mastery: session.data.dynamics.mastery,
  masteredLine: (l10n, g) => l10n.dynamicsMasteredLine(g),
);

/// The instrument of the questions of the dynamics module.
Instrument dynamicsInstrument(MusicLabSession session) =>
    session.data.instruments.instrument(session.data.dynamics.taskInstrument) ??
    session.data.instruments.defaultInstrument;

/// Selects the instrument of the questions on the demonstration channel,
/// with the full expression.
void setUpDynamics(TaskSound s) {
  useInstrument(s, MidiChannels.demo, dynamicsInstrument(s.session));
  s.midi.expression(MidiChannels.demo, 127);
}

/// A loudness from 0 to 1 for a velocity.
double loudnessOf(int velocity) => (velocity / 127).clamp(0.0, 1.0);

/// Plays one note [notes] times with the [velocities]. Marks each note.
Future<bool> playRepeated(TaskSound s, int key, List<int> velocities) async {
  final config = s.session.data.dynamics;
  return playTune(
    s,
    MidiChannels.demo,
    [for (final _ in velocities) MusicNote(key, 2)],
    bpm: config.bpm,
    velocities: velocities,
    onNote: (i) =>
        s.light(i, level: i == null ? null : loudnessOf(velocities[i])),
  );
}

/// A felt circle. Its size and its sound waves show a loudness from 0 to
/// 1.
class LoudnessDot extends StatelessWidget {
  const LoudnessDot({
    super.key,
    required this.level,
    this.size = 120,
    this.lit = false,
  });

  final double level;
  final double size;
  final bool lit;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _LoudnessPainter(level, lit)),
  );
}

class _LoudnessPainter extends CustomPainter {
  const _LoudnessPainter(this.level, this.lit);

  final double level;
  final bool lit;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final full = size.shortestSide / 2;
    final r = full * (0.22 + 0.4 * level);
    canvas.drawCircle(
      c,
      r,
      Paint()..color = lit ? const Color(0xFFFFB74D) : const Color(0xFFF48FB1),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = const Color(0xFF3B2232)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    final waves = (level * 3).round();
    final wave = Paint()
      ..color = const Color(0xAA3B2232)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var i = 1; i <= waves; i++) {
      final wr = r + i * full * 0.12;
      for (final start in [-0.6, pi - 0.6]) {
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: wr),
          start,
          1.2,
          false,
          wave,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_LoudnessPainter old) =>
      old.level != level || old.lit != lit;
}

/// A row of felt bars. The height of each bar is a loudness from 0 to 1.
class LoudnessBars extends StatelessWidget {
  const LoudnessBars({
    super.key,
    required this.levels,
    this.lit,
    this.width = 140,
    this.height = 90,
  });

  final List<double> levels;
  final int? lit;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final bar = width / levels.length;
    return SizedBox(
      width: width,
      height: height,
      child: Row(
        textDirection: TextDirection.ltr,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < levels.length; i++)
            Container(
              width: bar - 6,
              height: height * (0.15 + 0.85 * levels[i]),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: i == lit
                    ? const Color(0xFFFFB74D)
                    : const Color(0xFFF6C453),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF3B2232), width: 2),
              ),
            ),
        ],
      ),
    );
  }
}

/// A big number for "the first time" and "the second time".
Widget bigNumber(BuildContext context, int n) => Text(
  '$n',
  style: Theme.of(context).textTheme.displayMedium
      ?.copyWith(fontWeight: FontWeight.w800),
);

/// The base of the choice tasks of the dynamics module.
abstract class _DynamicsTask<Q> extends ChoiceTask<Q> {
  _DynamicsTask(this.session);

  final MusicLabSession session;

  DynamicsConfig get config => session.data.dynamics;

  @override
  ModuleKit get kit => dynamicsKit(session);

  @override
  void setup(TaskSound s) => setUpDynamics(s);
}

/// "Which is louder?" (L1): the tune plays two times.
class LoudSoftTask extends _DynamicsTask<LoudSoftQuestion> {
  LoudSoftTask(super.session);

  @override
  String get taskType => DynamicsTasks.loudSoft;

  @override
  int get level => 1;

  @override
  int get steps => config.loudSoftDifferences.length;

  @override
  GenderedString get title =>
      (l10n, g) => l10n.taskLoudSoft(g);

  @override
  GenderedString get intro =>
      (l10n, g) => l10n.loudSoftIntro(g);

  @override
  GenderedString get wrongLine =>
      (l10n, g) => l10n.loudSoftWrong(g);

  @override
  LoudSoftQuestion question(int difficulty, Random random) => loudSoftQuestion(
    config.loudSoftCenter,
    config.loudSoftDifferences[difficulty],
    random,
  );

  @override
  int answerOf(LoudSoftQuestion q) => q.answer;

  @override
  int optionCount(LoudSoftQuestion q) => 2;

  @override
  Future<bool> play(TaskSound s, LoudSoftQuestion q) async {
    final tune = config.loudSoftTune;
    for (final (i, v) in [(0, q.first), (1, q.second)]) {
      if (i == 1 && !await s.wait(const Duration(milliseconds: 500))) {
        return false;
      }
      s.light(i, level: loudnessOf(v));
      if (!await playTune(
        s,
        MidiChannels.demo,
        tune,
        bpm: config.bpm,
        velocity: v,
      )) {
        return false;
      }
    }
    return true;
  }

  @override
  Widget option(
    BuildContext context,
    LoudSoftQuestion q,
    int index,
    ChoiceView view,
  ) {
    final v = index == 0 ? q.first : q.second;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LoudnessDot(
          level: view.reveal ? loudnessOf(v) : 0.5,
          lit: view.lit == index,
          size: 150,
        ),
        bigNumber(context, index + 1),
      ],
    );
  }
}

/// "Louder or softer?" (L1): one note repeats.
class LouderSofterTask extends _DynamicsTask<RampQuestion> {
  LouderSofterTask(super.session);

  @override
  String get taskType => DynamicsTasks.louderSofter;

  @override
  int get level => 1;

  @override
  int get steps => config.rampTaskChanges.length;

  @override
  GenderedString get title =>
      (l10n, g) => l10n.taskLouderSofter(g);

  @override
  GenderedString get intro =>
      (l10n, g) => l10n.louderSofterIntro(g);

  @override
  GenderedString get wrongLine =>
      (l10n, g) => l10n.louderSofterWrong(g);

  @override
  RampQuestion question(int difficulty, Random random) => rampQuestion(
    config.rampTaskNotes,
    config.rampTaskMiddle,
    config.rampTaskChanges[difficulty],
    difficulty >= config.steadyFrom,
    random,
  );

  @override
  int answerOf(RampQuestion q) => q.options.indexOf(q.answer);

  @override
  int optionCount(RampQuestion q) => q.options.length;

  @override
  Future<bool> play(TaskSound s, RampQuestion q) =>
      playRepeated(s, config.rampTaskKey, q.velocities);

  @override
  Widget? picture(BuildContext context, RampQuestion q, ChoiceView view) =>
      LoudnessDot(level: view.level ?? 0.3, lit: view.lit != null, size: 200);

  @override
  Widget option(
    BuildContext context,
    RampQuestion q,
    int index,
    ChoiceView view,
  ) {
    final answer = q.options[index];
    final n = config.rampTaskNotes;
    final levels = [
      for (var i = 0; i < n; i++)
        switch (answer) {
          RampAnswer.louder => (i + 1) / n,
          RampAnswer.softer => (n - i) / n,
          RampAnswer.steady => 0.55,
        },
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LoudnessBars(levels: levels),
        const SizedBox(height: 8),
        ChildText(
          switch (answer) {
            RampAnswer.louder => (l10n, g) => l10n.dynLouder(g),
            RampAnswer.softer => (l10n, g) => l10n.dynSofter(g),
            RampAnswer.steady => (l10n, g) => l10n.dynSteady(g),
          },
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

/// "Find the loud note" (L1).
class AccentTask extends _DynamicsTask<AccentQuestion> {
  AccentTask(super.session);

  @override
  String get taskType => DynamicsTasks.accent;

  @override
  int get level => 1;

  @override
  int get steps => config.accents.length;

  @override
  GenderedString get title =>
      (l10n, g) => l10n.taskAccent(g);

  @override
  GenderedString get intro =>
      (l10n, g) => l10n.accentIntro(g);

  @override
  GenderedString get wrongLine =>
      (l10n, g) => l10n.accentWrong(g);

  @override
  AccentQuestion question(int difficulty, Random random) => accentQuestion(
    config.accentNotes,
    config.accentBase,
    config.accents[difficulty],
    random,
  );

  @override
  int answerOf(AccentQuestion q) => q.answer;

  @override
  int optionCount(AccentQuestion q) => q.velocities.length;

  @override
  Future<bool> play(TaskSound s, AccentQuestion q) =>
      playRepeated(s, config.accentKey, q.velocities);

  @override
  Widget option(
    BuildContext context,
    AccentQuestion q,
    int index,
    ChoiceView view,
  ) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      LoudnessDot(
        level: view.reveal ? loudnessOf(q.velocities[index]) : 0.4,
        lit: view.lit == index,
        size: 120,
      ),
      bigNumber(context, index + 1),
    ],
  );
}

/// "Match the loudness" (L2): the child tries the buttons, then checks.
class MatchLevelTask extends _DynamicsTask<LevelQuestion> {
  MatchLevelTask(super.session);

  @override
  String get taskType => DynamicsTasks.matchLevel;

  @override
  int get level => 2;

  @override
  bool get confirm => true;

  @override
  int get steps => config.matchLevels.length;

  @override
  GenderedString get title =>
      (l10n, g) => l10n.taskMatchLevel(g);

  @override
  GenderedString get intro =>
      (l10n, g) => l10n.matchLevelIntro(g);

  @override
  GenderedString get wrongLine =>
      (l10n, g) => l10n.matchLevelWrong(g);

  @override
  LevelQuestion question(int difficulty, Random random) =>
      levelQuestion(config.matchLevels[difficulty], random);

  @override
  int answerOf(LevelQuestion q) => q.answer;

  @override
  int optionCount(LevelQuestion q) => q.levels.length;

  Future<bool> _note(TaskSound s, int velocity) =>
      playRepeated(s, config.matchKey, [velocity]);

  @override
  Future<bool> play(TaskSound s, LevelQuestion q) =>
      _note(s, q.levels[q.answer]);

  @override
  Future<bool> preview(TaskSound s, LevelQuestion q, int index) =>
      _note(s, q.levels[index]);

  @override
  Widget? picture(BuildContext context, LevelQuestion q, ChoiceView view) =>
      Icon(
        Icons.volume_up_rounded,
        size: 120,
        color: view.listening ? const Color(0xFFFFB74D) : null,
      );

  @override
  Widget option(
    BuildContext context,
    LevelQuestion q,
    int index,
    ChoiceView view,
  ) => LoudnessDot(level: loudnessOf(q.levels[index]), size: 140);
}

/// "The loudness hill" (L3): the value of a slot is an index into the
/// loudness steps.
class HillTask extends SlotTask {
  HillTask(this.session);

  final MusicLabSession session;

  DynamicsConfig get config => session.data.dynamics;

  @override
  ModuleKit get kit => dynamicsKit(session);

  @override
  String get taskType => DynamicsTasks.hill;

  @override
  GenderedString get title =>
      (l10n, g) => l10n.taskHill(g);

  @override
  GenderedString get intro =>
      (l10n, g) => l10n.hillIntro(g);

  @override
  GenderedString get successLine =>
      (l10n, g) => l10n.hillOk(g);

  @override
  void setup(TaskSound s) => setUpDynamics(s);

  @override
  List<int> initial() => List.filled(config.hillTune.length, 0);

  @override
  int next(int slot, int value) => (value + 1) % config.hillLevels.length;

  double _level(int value) => (value + 1) / config.hillLevels.length;

  @override
  Widget goal(BuildContext context) =>
      const LoudnessBars(levels: [0.2, 0.6, 1, 0.6, 0.2], width: 220);

  @override
  Widget slot(BuildContext context, int slot, List<int> values, bool lit) =>
      SizedBox(
        width: 110,
        height: 200,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            LoudnessBars(
              levels: [_level(values[slot])],
              lit: lit ? 0 : null,
              width: 70,
              height: 170,
            ),
          ],
        ),
      );

  @override
  void preview(TaskSound s, int slot, int value, List<int> values) {
    s.player.stop(const [MidiChannels.demo]);
    s.player.play(
      MidiChannels.demo,
      config.hillTune[slot].key,
      config.hillLevels[value],
      const Duration(milliseconds: 500),
    );
  }

  @override
  Future<bool> playAll(TaskSound s, List<int> values) => playTune(
    s,
    MidiChannels.demo,
    config.hillTune,
    bpm: config.bpm,
    velocities: [for (final v in values) config.hillLevels[v]],
    onNote: s.light,
  );

  @override
  GenderedString? problem(List<int> values) =>
      switch (checkHill([for (final v in values) config.hillLevels[v]])) {
        HillCheck.ok => null,
        HillCheck.flat => (l10n, g) => l10n.hillFlat(g),
        HillCheck.notHill => (l10n, g) => l10n.hillNotHill(g),
      };
}

/// The bear (loud) and the chick (soft) of the dynamics module.
Widget loudSoftCreatures(int? active) => Row(
  mainAxisAlignment: MainAxisAlignment.center,
  textDirection: TextDirection.ltr,
  children: [
    for (final (i, creature, size) in [
      (0, Creature.bear, 260.0),
      (1, Creature.chick, 130.0),
    ])
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: AnimatedScale(
          scale: active == i ? 1.12 : 1,
          duration: const Duration(milliseconds: 150),
          child: Opacity(
            opacity: active == null || active == i ? 1 : 0.4,
            child: CreatureView(creature, size: size),
          ),
        ),
      ),
  ],
);
