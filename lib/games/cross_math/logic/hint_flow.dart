/// The stages of a learning hint for one cell (docs/pedagogy/hints.md,
/// section 4.1). Pure Dart.
library;

import 'hint_models.dart';

/// The stages of a hint. Each stage gives more help.
enum HintStage {
  /// 0. The game highlights an equation with one blank.
  highlight,

  /// 1. The voice asks one question that points to the method.
  nudge,

  /// 2. The animation of the method on the real numbers. It stops before the
  /// last step.
  model,

  /// 3. The final picture stays. The child does the last step.
  guided,

  /// 4. Only after two more wrong tries: the hint shows the answer, and the
  /// child types it.
  answer;

  /// The stage number for the game events (0 to 4).
  int get number => index;
}

/// What a hint request gives.
sealed class HintAction {
  const HintAction();
}

/// Give a new stage.
class GiveStage extends HintAction {
  const GiveStage(this.stage);

  final HintStage stage;
}

/// Show the current stage again. The next stage needs one more try or a
/// short wait (no tap-through).
class RepeatStage extends HintAction {
  const RepeatStage(this.stage);

  final HintStage stage;
}

/// The hint stages of one cell, with the rule against a tap-through of all
/// the stages: the next stage comes only after one more try, or after
/// [wait] (hints.md, section 4.1).
class HintFlow {
  HintFlow(this.level, {this.wait = const Duration(seconds: 5)});

  /// The fade level of the family when the hint started.
  final HintLevel level;
  final Duration wait;

  /// Wrong tries after the model that give the answer stage.
  static const int wrongToAnswer = 2;

  HintStage? _stage;
  DateTime? _since;
  int _triesSinceStage = 0;
  int _wrongAfterModel = 0;
  final Set<int> _nudgedValues = {};

  /// The current stage, or null before the first hint.
  HintStage? get stage => _stage;

  /// The wrong tries after the model started.
  int get wrongAfterModel => _wrongAfterModel;

  /// True if the model (stage 2) started for this cell.
  bool get modelGiven =>
      _stage != null && _stage!.index >= HintStage.model.index;

  /// The first stage at this level: the full model at L3, the nudge at the
  /// other levels.
  HintStage get firstStage =>
      level == HintLevel.l3 ? HintStage.model : HintStage.nudge;

  /// True if the game offers a hint at the second wrong try. At L0, the
  /// child asks with the hint button.
  bool get offersAtSecondTry => level != HintLevel.l0;

  /// The result of a request with the hint button at [now].
  HintAction request(DateTime now) {
    final current = _stage;
    if (current == null || current == HintStage.highlight) {
      return GiveStage(firstStage);
    }
    final ready = _triesSinceStage > 0 || now.difference(_since!) >= wait;
    if (!ready) return RepeatStage(current);
    return switch (current) {
      HintStage.highlight ||
      HintStage.nudge => const GiveStage(HintStage.model),
      HintStage.model || HintStage.guided =>
        _wrongAfterModel >= wrongToAnswer
            ? const GiveStage(HintStage.answer)
            : RepeatStage(current),
      HintStage.answer => const RepeatStage(HintStage.answer),
    };
  }

  /// Records that the game gave [stage] at [now].
  void give(HintStage stage, DateTime now) {
    _stage = stage;
    _since = now;
    _triesSinceStage = 0;
  }

  /// The model reached its stop beat: the child does the last step.
  void reachGuided() {
    if (_stage == HintStage.model) _stage = HintStage.guided;
  }

  /// Records a wrong try. Returns the stage that the game gives at once, or
  /// null.
  ///
  /// - After the nudge at L3 and L2, the model comes on the next try.
  /// - After the model, two more wrong tries give the answer.
  HintStage? wrongTry() {
    _triesSinceStage++;
    final current = _stage;
    if (current == null) return null;
    if (current.index >= HintStage.model.index) _wrongAfterModel++;
    switch (current) {
      case HintStage.highlight:
      case HintStage.nudge:
        return level.index >= HintLevel.l2.index ? HintStage.model : null;
      case HintStage.model:
      case HintStage.guided:
        return _wrongAfterModel >= wrongToAnswer ? HintStage.answer : null;
      case HintStage.answer:
        return null;
    }
  }

  /// True one time for each wrong value: the game gives the targeted nudge
  /// of a value only one time.
  bool firstNudgeFor(int value) => _nudgedValues.add(value);
}
