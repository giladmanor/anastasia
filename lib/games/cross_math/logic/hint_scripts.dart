/// The hint scripts: the beats of the model for one problem
/// (docs/pedagogy/hints.md, sections 4 and 5). Pure Dart.
///
/// Each script uses the real numbers of the equation. The model stops before
/// the last step, and the child does that step. The answer beat comes only
/// in stage 4.
library;

import 'hint_models.dart';
import 'hint_problem.dart';

/// Makes the script of the model for [problem] at the fade [level].
///
/// - L3: the full animation.
/// - L2: a short animation (backward fading). The child does the last two
///   steps.
/// - L1 and L0: the column form for the block types (A, B), and the short
///   animation for the other types.
HintScript buildHintScript(
  HintProblem problem, {
  HintLevel level = HintLevel.l3,
}) {
  final columnForm =
      level.index <= HintLevel.l1.index &&
      problem.method == HintMethod.blocks &&
      problem.places >= 2;
  if (columnForm) return _ColumnScript(problem, level).build();
  final short = level != HintLevel.l3;
  return switch (problem.method) {
    HintMethod.blocks =>
      problem.isAdd
          ? _BlocksAddScript(problem, level, short).build()
          : _BlocksSubScript(problem, level, short).build(),
    HintMethod.countUp ||
    HintMethod.barCountUp => _CountUpScript(problem, level, short).build(),
    HintMethod.barAdd => _BarAddScript(problem, level, short).build(),
    HintMethod.skipCount ||
    HintMethod.countJumps => _EqualJumpsScript(problem, level, short).build(),
  };
}

/// The nudge of stage 1: one question that points to the method, with no
/// picture (hints.md, section 5.8).
HintLine nudgeLine(HintProblem p) {
  final a = p.a, b = p.b, c = p.c;
  return switch (p.kind) {
    EquationKind.sumUnknown =>
      p.regroup
          ? HintLine(HintLineKey.nudgeAddUnits, [digitAt(a, 0), digitAt(b, 0)])
          : const HintLine(HintLineKey.nudgeAddPlain),
    EquationKind.differenceUnknown =>
      p.method == HintMethod.countUp
          ? HintLine(HintLineKey.lineHowMuch, [b, a])
          : HintLine(HintLineKey.nudgeSubCheck, [digitAt(b, 0)]),
    EquationKind.addendUnknown => HintLine(HintLineKey.nudgeMissingAdd, [
      p.knownAddend,
      c,
    ]),
    EquationKind.subtrahendUnknown => HintLine(HintLineKey.nudgeMissingSub, [
      a,
      c,
    ]),
    EquationKind.startUnknown => HintLine(HintLineKey.nudgeStart, [b, c]),
    EquationKind.productUnknown || EquationKind.dividendUnknown => HintLine(
      HintLineKey.nudgeMul,
      [p.equalJumps.count, p.equalJumps.step],
    ),
    EquationKind.factorUnknown ||
    EquationKind.quotientUnknown ||
    EquationKind.divisorUnknown => HintLine(HintLineKey.nudgeDiv, [
      p.equalJumps.step,
      p.equalJumps.step * p.equalJumps.count,
    ]),
  };
}

HintBeat _answer(HintModel model, int answer) => HintBeat(
  model: model,
  line: HintLine(HintLineKey.answerIs, [answer]),
  motion: HintMotion.change,
  showsAnswer: true,
);

/// Base-ten blocks for `a + b = ?` (storyboards 5.1 and 5.6).
class _BlocksAddScript {
  _BlocksAddScript(this.p, this.level, this.short);

  final HintProblem p;
  final HintLevel level;
  final bool short;

  HintScript build() {
    final a = p.a, b = p.b;
    final places = p.places;
    final groups = <BlockGroup>[
      for (var q = 0; q < places; q++) ...[
        if (q < digitCount(a))
          BlockGroup(id: 'a$q', place: q, count: digitAt(a, q), label: true),
        if (q < digitCount(b))
          BlockGroup(id: 'b$q', place: q, count: digitAt(b, q), label: true),
      ],
    ];
    var m = BlocksModel(places: places, groups: groups);
    final full = <HintBeat>[
      HintBeat(
        model: m,
        line: HintLine(
          places >= 3 ? HintLineKey.blocksBuild3 : HintLineKey.blocksBuild,
        ),
        motion: HintMotion.appear,
      ),
    ];
    // The short script starts with the units: it shows only the first
    // column, then the child does the rest.
    final unitsCarry = digitAt(a, 0) + digitAt(b, 0) >= 10;
    final shortBeats = <HintBeat>[
      HintBeat(
        model: m.copyWith(glow: {0}),
        line: unitsCarry
            ? HintLine(HintLineKey.unitsSum, [digitAt(a, 0), digitAt(b, 0)])
            : const HintLine(HintLineKey.nudgeAddPlain),
        motion: HintMotion.appear,
      ),
    ];

    var carryIn = 0;
    final digits = <int, int>{};
    for (var q = 0; q < places; q++) {
      final x = digitAt(a, q), y = digitAt(b, q);
      final hasA = q < digitCount(a), hasB = q < digitCount(b);
      final sum = x + y + carryIn;
      final sumLine = _sumLine(q, x, y, carryIn, hasA, hasB);
      if (q == places - 1) {
        // The last column: the blocks pulse, and the child counts them.
        m = m.copyWith(glow: {q});
        full.add(HintBeat(model: m, line: sumLine, motion: HintMotion.pulse));
        final stop = HintBeat(
          model: m,
          line: HintLine(_stopKey(q)),
          motion: HintMotion.pulse,
          stop: true,
        );
        full.add(stop);
        if (q == 0) shortBeats.add(stop);
        digits[q] = sum;
        break;
      }
      final mergedLabelsOff = [
        for (final g in m.groups)
          g.place == q ? g.copyWith(label: false, glow: 0) : g,
      ];
      if (sum >= 10) {
        // Ten pieces glow, then they join into one piece of the next place.
        var left = 10;
        final glowing = [
          for (final g in mergedLabelsOff)
            if (g.place == q && left > 0)
              () {
                final n = g.count < left ? g.count : left;
                left -= n;
                return g.copyWith(glow: n);
              }()
            else
              g,
        ];
        final lined = m.copyWith(
          groups: glowing,
          merged: {...m.merged, q},
          glow: {q},
        );
        full.add(HintBeat(model: lined, line: sumLine));
        final sources = [
          for (final g in glowing)
            if (g.place == q && g.glow > 0) PieceSource(g.id, g.first, g.glow),
        ];
        final joined = <BlockGroup>[
          for (final g in glowing)
            if (g.place != q)
              g.copyWith(glow: 0)
            else if (g.count - g.glow > 0)
              g.copyWith(
                first: g.first + g.glow,
                count: g.count - g.glow,
                glow: 0,
              ),
          BlockGroup(
            id: 'n${q + 1}',
            place: q + 1,
            count: 1,
            glow: 1,
            bornFrom: sources,
          ),
        ];
        digits[q] = sum - 10;
        m = lined.copyWith(
          groups: _sortByPlace(joined),
          glow: {},
          digits: {...digits},
        );
        final joinLine = q == 0
            ? (sum == 10
                  ? const HintLine(HintLineKey.joinTenNone)
                  : HintLine(HintLineKey.joinTen, [sum - 10]))
            : (sum == 10
                  ? const HintLine(HintLineKey.joinHundredNone)
                  : HintLine(HintLineKey.joinHundred, [sum - 10]));
        final joinBeat = HintBeat(model: m, line: joinLine);
        full.add(joinBeat);
        if (q == 0) {
          // The short script joins the units from their first place.
          shortBeats.add(
            HintBeat(
              model: m.copyWith(merged: {}),
              line: joinLine,
            ),
          );
        }
        carryIn = 1;
      } else {
        digits[q] = sum;
        m = m.copyWith(
          groups: mergedLabelsOff,
          merged: {...m.merged, q},
          glow: {q},
          digits: {...digits},
        );
        full.add(HintBeat(model: m, line: sumLine));
        if (q == 0) {
          shortBeats.add(
            HintBeat(
              model: m,
              line: HintLine(HintLineKey.sumFact, [x, y, sum]),
            ),
          );
        }
        carryIn = 0;
      }
      if (q == 0 && places >= 2) {
        shortBeats.add(
          HintBeat(
            model: m.copyWith(glow: {}),
            line: HintLine(
              places >= 3
                  ? HintLineKey.yourTurnAddTensHundreds
                  : HintLineKey.yourTurnAddTens,
            ),
            motion: HintMotion.pulse,
            stop: true,
          ),
        );
      }
    }
    final answerModel = m.copyWith(
      glow: {},
      digits: {for (var q = 0; q < places; q++) q: digitAt(p.c, q)},
    );
    return HintScript(
      problem: p,
      level: level,
      beats: short ? shortBeats : full,
      answerBeat: _answer(answerModel, p.c),
    );
  }

  static HintLine _sumLine(
    int place,
    int x,
    int y,
    int carryIn,
    bool hasA,
    bool hasB,
  ) {
    if (place == 0) return HintLine(HintLineKey.unitsSum, [x, y]);
    final tens = place == 1;
    final both = hasA && hasB;
    final one = hasA ? x : y;
    if (carryIn > 0) {
      if (!hasA && !hasB) {
        return HintLine(
          tens ? HintLineKey.tensOnlyNew : HintLineKey.hundredsOnlyNew,
        );
      }
      if (!both) {
        return HintLine(
          tens ? HintLineKey.tensOneNew : HintLineKey.hundredsOneNew,
          [one],
        );
      }
      return HintLine(
        tens ? HintLineKey.tensSumNew : HintLineKey.hundredsSumNew,
        [x, y],
      );
    }
    if (!both) {
      return HintLine(tens ? HintLineKey.tensOne : HintLineKey.hundredsOne, [
        one,
      ]);
    }
    return HintLine(tens ? HintLineKey.tensSum : HintLineKey.hundredsSum, [
      x,
      y,
    ]);
  }

  static HintLineKey _stopKey(int place) => switch (place) {
    1 => HintLineKey.stopTens,
    2 => HintLineKey.stopHundreds,
    _ => HintLineKey.stopTotal,
  };
}

List<BlockGroup> _sortByPlace(List<BlockGroup> groups) {
  final indexed = [for (var i = 0; i < groups.length; i++) (i, groups[i])];
  indexed.sort(
    (x, y) => x.$2.place != y.$2.place ? x.$2.place - y.$2.place : x.$1 - y.$1,
  );
  return [for (final e in indexed) e.$2];
}

/// Base-ten blocks for `a − b = ?` (storyboard 5.2). Each column has the
/// check "is there enough?" first, also when no borrow is necessary.
class _BlocksSubScript {
  _BlocksSubScript(this.p, this.level, this.short);

  final HintProblem p;
  final HintLevel level;
  final bool short;

  HintScript build() {
    final a = p.a, b = p.b;
    final places = digitCount(a);
    var m = BlocksModel(
      places: places,
      groups: [
        for (var q = 0; q < places; q++)
          BlockGroup(id: 'a$q', place: q, count: digitAt(a, q), label: true),
      ],
    );
    final full = <HintBeat>[
      HintBeat(
        model: m,
        line: HintLine(
          places >= 3 ? HintLineKey.subBuild3 : HintLineKey.subBuild,
          [a],
        ),
        motion: HintMotion.appear,
      ),
    ];
    final shortBeats = <HintBeat>[];
    final digits = <int, int>{};
    final tags = <int, String>{};
    for (var q = 0; q < places; q++) {
      final need = digitAt(b, q);
      final top = m.countIn(q);
      if (q == places - 1) {
        if (q > 0) tags[q] = need > 0 ? '−$need' : '−0';
        m = m.copyWith(glow: {q}, tags: {...tags});
        final stop = HintBeat(
          model: m,
          line: _stopLine(q, need),
          motion: HintMotion.pulse,
          stop: true,
        );
        full.add(stop);
        if (q == 0) shortBeats.add(stop);
        // The answer: the child takes away the last column.
        m = _takeAway(m, q, need, false);
        digits[q] = top - need;
        break;
      }
      final isShort = need > top;
      tags[q] = '−$need';
      final checkGroups = _withLastInPlace(
        m.groups,
        q,
        (g) => g.copyWith(outlines: isShort ? need - top : 0),
      );
      m = m.copyWith(
        groups: [
          for (final g in checkGroups)
            g.place == q ? g.copyWith(label: false) : g,
        ],
        glow: {q},
        tags: {...tags},
      );
      final checkLine = HintLine(
        q == 0
            ? (isShort ? HintLineKey.checkUnitsShort : HintLineKey.checkUnitsOk)
            : (isShort ? HintLineKey.checkTensShort : HintLineKey.checkTensOk),
        [need, top],
      );
      full.add(HintBeat(model: m, line: checkLine));
      if (q == 0) {
        shortBeats.add(
          HintBeat(model: m, line: checkLine, motion: HintMotion.appear),
        );
      }
      var have = top;
      if (isShort) {
        // Break one piece of the next place into ten pieces of this place.
        final source = m.inPlace(q + 1).lastWhere((g) => g.visible > 0);
        final groups = <BlockGroup>[
          for (final g in m.groups)
            if (g.id == source.id)
              g.copyWith(count: g.count - 1)
            else if (g.place == q)
              g.copyWith(outlines: 0)
            else
              g,
          BlockGroup(
            id: 'n$q',
            place: q,
            count: 10,
            glow: 10,
            bornFrom: [
              PieceSource(source.id, source.first + source.count - 1, 1),
            ],
          ),
        ];
        m = m.copyWith(groups: _sortByPlace(groups));
        have = top + 10;
        final breakLine = HintLine(
          q == 0 ? HintLineKey.breakTen : HintLineKey.breakHundred,
          [have],
        );
        full.add(HintBeat(model: m, line: breakLine));
        if (q == 0) shortBeats.add(HintBeat(model: m, line: breakLine));
      }
      m = _takeAway(m, q, need, isShort);
      digits[q] = have - need;
      m = m.copyWith(glow: {}, digits: {...digits});
      full.add(
        HintBeat(
          model: m,
          line: HintLine(HintLineKey.takeAway, [have, need, have - need]),
        ),
      );
      if (q == 0) {
        shortBeats.add(
          HintBeat(
            model: shortBeats.last.model,
            line: const HintLine(HintLineKey.yourTurnSub),
            motion: HintMotion.pulse,
            stop: true,
          ),
        );
      }
    }
    final answerModel = m.copyWith(
      glow: {},
      digits: {for (var q = 0; q < places; q++) q: digitAt(p.c, q)},
    );
    return HintScript(
      problem: p,
      level: level,
      beats: short && shortBeats.isNotEmpty ? shortBeats : full,
      answerBeat: _answer(answerModel, p.c),
    );
  }

  /// Takes away [need] pieces of [place]: from the new group of ten after a
  /// borrow, or from the last group.
  static BlocksModel _takeAway(
    BlocksModel m,
    int place,
    int need,
    bool fromNew,
  ) {
    if (need == 0) return m;
    var left = need;
    final groups = [...m.groups];
    for (var i = groups.length - 1; i >= 0 && left > 0; i--) {
      final g = groups[i];
      if (g.place != place) continue;
      if (fromNew && g.id != 'n$place') continue;
      final free = g.visible;
      final n = free < left ? free : left;
      groups[i] = g.copyWith(ghost: g.ghost + n, glow: 0);
      left -= n;
    }
    return m.copyWith(groups: groups);
  }

  static List<BlockGroup> _withLastInPlace(
    List<BlockGroup> groups,
    int place,
    BlockGroup Function(BlockGroup) change,
  ) {
    final index = groups.lastIndexWhere((g) => g.place == place);
    return [
      for (var i = 0; i < groups.length; i++)
        i == index ? change(groups[i]) : groups[i],
    ];
  }

  static HintLine _stopLine(int place, int need) => switch (place) {
    1 =>
      need > 0
          ? HintLine(HintLineKey.subStopTens, [need])
          : const HintLine(HintLineKey.subStopTensNone),
    2 =>
      need > 0
          ? HintLine(HintLineKey.subStopHundreds, [need])
          : const HintLine(HintLineKey.subStopHundredsNone),
    _ => const HintLine(HintLineKey.yourTurn),
  };
}

/// Counting up on the open number line: types C and D with a bar model
/// first (storyboards 5.3 and 5.4), and type B across a zero (5.7).
class _CountUpScript {
  _CountUpScript(this.p, this.level, this.short);

  final HintProblem p;
  final HintLevel level;
  final bool short;

  HintScript build() {
    final kind = p.kind;
    final (from, to) = switch (kind) {
      EquationKind.addendUnknown => (p.knownAddend, p.c),
      EquationKind.subtrahendUnknown => (p.c, p.a),
      _ => (p.b, p.a),
    };
    final jumps = countUpJumps(from, to);
    final stops = [from, for (final j in jumps) j.to];
    if (stops.length == 1) stops.add(to);
    final BarModel? bar = switch (kind) {
      EquationKind.addendUnknown => BarModel(
        whole: BarPart(p.c),
        left: BarPart(p.a, unknown: p.missing == 0),
        right: BarPart(p.b, unknown: p.missing == 1),
      ),
      EquationKind.subtrahendUnknown => BarModel(
        whole: BarPart(p.a),
        left: BarPart(p.c, caption: BarCaption.left),
        right: BarPart(p.b, unknown: true, caption: BarCaption.removed),
      ),
      _ => null,
    };
    var line = NumberLineModel(
      stops: stops,
      marks: [from, to],
      start: from,
      target: to,
      bar: bar,
    );
    final full = <HintBeat>[];
    if (bar != null) {
      full.add(
        HintBeat(
          model: bar,
          line: kind == EquationKind.addendUnknown
              ? HintLine(HintLineKey.barHave, [from, to])
              : HintLine(HintLineKey.barRemovedSome, [p.a, p.c]),
          motion: HintMotion.appear,
        ),
      );
      full.add(
        HintBeat(
          model: line,
          line: HintLine(HintLineKey.countUpFrom, [from, to]),
        ),
      );
    } else {
      full.add(
        HintBeat(
          model: line,
          line: HintLine(HintLineKey.lineHowMuch, [from, to]),
          motion: HintMotion.appear,
        ),
      );
    }
    final shortBeats = <HintBeat>[
      HintBeat(
        model: line,
        line: HintLine(HintLineKey.countUpFrom, [from, to]),
        motion: HintMotion.appear,
      ),
    ];
    for (var i = 0; i < jumps.length; i++) {
      final j = jumps[i];
      line = line.copyWith(
        jumps: [...line.jumps, LineJump(j.from, j.to)],
        marks: [...line.marks, j.to],
      );
      final beat = HintBeat(
        model: line,
        line: _jumpLine(i, jumps, to),
        motion: HintMotion.jump,
      );
      full.add(beat);
      if (i == 0 && jumps.length > 1) shortBeats.add(beat);
    }
    final glowing = line.copyWith(
      jumps: [for (final j in line.jumps) j.copyWith(glow: true)],
      bar: bar?.copyWith(glowUnknown: true),
    );
    full.add(
      HintBeat(
        model: glowing,
        line: HintLine(
          kind == EquationKind.subtrahendUnknown
              ? HintLineKey.sumJumpsRemovedStop
              : HintLineKey.sumJumpsStop,
        ),
        motion: HintMotion.pulse,
        stop: true,
      ),
    );
    shortBeats.add(
      HintBeat(
        model: shortBeats.last.model,
        line: HintLine(HintLineKey.countUpYourTurn, [to]),
        motion: HintMotion.pulse,
        stop: true,
      ),
    );
    final answerModel = NumberLineModel(
      stops: stops,
      marks: [from, for (final j in jumps) j.to, to],
      start: from,
      target: to,
      jumps: [for (final j in jumps) LineJump(j.from, j.to)],
      sum: p.answer,
      bar: bar == null
          ? null
          : BarModel(
              whole: bar.whole.reveal(),
              left: bar.left.reveal(),
              right: bar.right.reveal(),
            ),
    );
    return HintScript(
      problem: p,
      level: level,
      beats: short ? shortBeats : full,
      answerBeat: _answer(answerModel, p.answer),
    );
  }

  static HintLine _jumpLine(int i, List<Jump> jumps, int to) {
    final j = jumps[i];
    if (jumps.length > 1 && i == jumps.length - 1) {
      return HintLine(HintLineKey.jumpLast, [j.size, j.to]);
    }
    if (jumps.length > 1 && j.to % 100 == 0 && j.from % 100 != 0) {
      return HintLine(HintLineKey.jumpToHundred, [j.size, j.to]);
    }
    if (jumps.length > 1 && i == 0 && j.from % 10 != 0 && j.to % 10 == 0) {
      return HintLine(HintLineKey.jumpToTen, [j.size, j.to]);
    }
    return HintLine(HintLineKey.jumpBy, [j.size, j.to]);
  }
}

/// Type E, `? − b = c`: a bar model, then `c + b` on the number line
/// (storyboard 5.5). The last jump is dashed and ends with "?".
class _BarAddScript {
  _BarAddScript(this.p, this.level, this.short);

  final HintProblem p;
  final HintLevel level;
  final bool short;

  HintScript build() {
    final b = p.b, c = p.c;
    final bar = BarModel(
      whole: BarPart(p.a, unknown: true),
      left: BarPart(c, caption: BarCaption.left),
      right: BarPart(b, caption: BarCaption.removed),
    );
    final joinedBar = bar.copyWith(joined: true);
    final jumps = addOnJumps(c, b);
    final stops = [c, for (final j in jumps) j.to];
    if (stops.length == 1) stops.add(p.a);
    final first = HintBeat(
      model: bar,
      line: HintLine(HintLineKey.barRemovedLeft, [b, c]),
      motion: HintMotion.appear,
    );
    final second = HintBeat(
      model: joinedBar,
      line: const HintLine(HintLineKey.barJoin),
    );
    final yourTurn = HintBeat(
      model: joinedBar.copyWith(glowUnknown: true),
      line: HintLine(HintLineKey.addYourTurn, [c, b]),
      motion: HintMotion.pulse,
      stop: true,
    );
    final full = <HintBeat>[first, second];
    var line = NumberLineModel(
      stops: stops,
      marks: [c],
      start: c,
      bar: joinedBar,
    );
    for (var i = 0; i < jumps.length; i++) {
      final j = jumps[i];
      final last = i == jumps.length - 1;
      if (last) {
        line = line.copyWith(
          jumps: [
            ...line.jumps,
            LineJump(j.from, j.to, dashed: true, unknownEnd: true),
          ],
          bar: joinedBar.copyWith(glowUnknown: true),
        );
        full.add(
          HintBeat(
            model: line,
            line: HintLine(HintLineKey.addLastUnknown, [j.size]),
            motion: HintMotion.jump,
            stop: true,
          ),
        );
      } else {
        line = line.copyWith(
          jumps: [...line.jumps, LineJump(j.from, j.to)],
          marks: [...line.marks, j.to],
        );
        final HintLine text;
        if (i == 0) {
          text = HintLine(HintLineKey.addJump, [c, j.size, j.to]);
        } else if (j.to % 10 == 0) {
          text = HintLine(HintLineKey.addJumpTen, [j.size, j.to]);
        } else {
          text = HintLine(HintLineKey.addJumpMore, [j.size, j.to]);
        }
        full.add(HintBeat(model: line, line: text, motion: HintMotion.jump));
      }
    }
    if (jumps.isEmpty) full.add(yourTurn);
    final answerModel = NumberLineModel(
      stops: stops,
      marks: [c, for (final j in jumps) j.to],
      start: c,
      jumps: [for (final j in jumps) LineJump(j.from, j.to)],
      bar: BarModel(
        whole: bar.whole.reveal(),
        left: bar.left,
        right: bar.right,
        joined: true,
      ),
    );
    return HintScript(
      problem: p,
      level: level,
      beats: short ? [first, second, yourTurn] : full,
      answerBeat: _answer(answerModel, p.a),
    );
  }
}

/// The column form (hints.md, section 4.3, L1): the digits in columns, a
/// small mark for a new ten, and a crossed digit for a broken ten. The hint
/// shows the units only, and the child does the other columns.
class _ColumnScript {
  _ColumnScript(this.p, this.level);

  final HintProblem p;
  final HintLevel level;

  HintScript build() {
    final a = p.a, b = p.b;
    final places = p.places;
    final base = ColumnModel(a: a, b: b, op: p.op, places: places);
    final beats = <HintBeat>[
      HintBeat(
        model: base,
        line: const HintLine(HintLineKey.columnWrite),
        motion: HintMotion.appear,
      ),
    ];
    final x = digitAt(a, 0), y = digitAt(b, 0);
    if (p.isAdd) {
      final sum = x + y;
      beats.add(
        HintBeat(
          model: base.copyWith(
            focus: 0,
            carries: sum >= 10 ? {1: 1} : {},
            result: {0: sum % 10},
          ),
          line: sum >= 10
              ? HintLine(HintLineKey.columnCarryTen, [x, y, sum, sum % 10])
              : HintLine(HintLineKey.sumFact, [x, y, sum]),
        ),
      );
    } else {
      var top = x;
      var m = base.copyWith(focus: 0);
      if (x < y) {
        top = x + 10;
        m = m.copyWith(newTop: {1: digitAt(a, 1) - 1, 0: top}, focus: 0);
        beats.add(
          HintBeat(
            model: m,
            line: HintLine(HintLineKey.columnBorrow, [y, x, top]),
          ),
        );
      }
      beats.add(
        HintBeat(
          model: m.copyWith(result: {0: top - y}, focus: 0),
          line: HintLine(HintLineKey.takeAway, [top, y, top - y]),
        ),
      );
    }
    beats.add(
      HintBeat(
        model: (beats.last.model as ColumnModel).copyWith(),
        line: const HintLine(HintLineKey.yourTurn),
        motion: HintMotion.pulse,
        stop: true,
      ),
    );
    return HintScript(
      problem: p,
      level: level,
      beats: beats,
      answerBeat: _answer(_fullColumn(), p.c),
    );
  }

  /// The column form with all the marks and all the result digits.
  ColumnModel _fullColumn() {
    final a = p.a, b = p.b;
    final carries = <int, int>{};
    final newTop = <int, int>{};
    if (p.isAdd) {
      var carry = 0;
      for (var q = 0; q < p.places; q++) {
        final sum = digitAt(a, q) + digitAt(b, q) + carry;
        carry = sum >= 10 ? 1 : 0;
        if (carry > 0) carries[q + 1] = 1;
      }
    } else {
      var borrow = 0;
      for (var q = 0; q < digitCount(a); q++) {
        var top = digitAt(a, q) - borrow;
        final changed = borrow > 0;
        borrow = 0;
        if (top < digitAt(b, q)) {
          top += 10;
          borrow = 1;
        }
        if (changed || borrow > 0) newTop[q] = top;
      }
    }
    return ColumnModel(
      a: a,
      b: b,
      op: p.op,
      places: p.places,
      carries: carries,
      newTop: newTop,
      result: {for (var q = 0; q < digitCount(p.c); q++) q: digitAt(p.c, q)},
    );
  }
}

/// The jumps of [count] equal jumps of [step] from 0 (hints.md, section
/// 5.9). For 10 or more jumps, each 10 jumps come as one large jump of
/// 10 × [step] first, so the line stays short: 23 jumps of 4 give 40, 40,
/// then 3 jumps of 4.
List<Jump> equalJumps(int step, int count) {
  final jumps = <Jump>[];
  var x = 0;
  var left = count;
  while (left >= 10 && count > 10) {
    jumps.add(Jump(x, x + 10 * step));
    x += 10 * step;
    left -= 10;
  }
  for (var i = 0; i < left; i++) {
    jumps.add(Jump(x, x + step));
    x += step;
  }
  return jumps;
}

/// Equal jumps on the number line for `×` and `:` (hints.md, section 5.9).
///
/// - Skip counting (`4 × 6 = ?`, `? : 6 = 4`): jumps of 6 from 0. The model
///   stops before the last jump, and the child finds where it ends.
/// - Counting the jumps (`4 × ? = 24`, `24 : 6 = ?`, `24 : ? = 4`): jumps of
///   the known number from 0 to the total. The child counts the jumps.
class _EqualJumpsScript {
  _EqualJumpsScript(this.p, this.level, this.short);

  final HintProblem p;
  final HintLevel level;
  final bool short;

  HintScript build() {
    final (:step, :count) = p.equalJumps;
    final total = step * count;
    final skip = p.method == HintMethod.skipCount;
    final jumps = equalJumps(step, count);
    final stops = [0, for (final j in jumps) j.to];
    var line = NumberLineModel(
      stops: stops,
      marks: skip ? [0] : [0, total],
      start: 0,
      target: skip ? null : total,
    );
    final intro = HintBeat(
      model: line,
      line: skip
          ? HintLine(HintLineKey.skipIntro, [count, step])
          : HintLine(HintLineKey.countIntro, [step, total]),
      motion: HintMotion.appear,
    );
    final full = <HintBeat>[intro];
    final shortBeats = <HintBeat>[intro];
    // Skip counting stops before the last jump. Counting shows all jumps.
    final shown = skip ? jumps.length - 1 : jumps.length;
    for (var i = 0; i < shown; i++) {
      final j = jumps[i];
      line = line.copyWith(
        jumps: [...line.jumps, LineJump(j.from, j.to)],
        marks: [...line.marks, if (!line.marks.contains(j.to)) j.to],
      );
      final beat = HintBeat(
        model: line,
        line: j.size == step
            ? HintLine(HintLineKey.skipJump, [j.to])
            : HintLine(HintLineKey.skipTen, [step, j.to]),
        motion: HintMotion.jump,
      );
      full.add(beat);
      if (i == 0 && jumps.length > 1) shortBeats.add(beat);
    }
    if (skip) {
      final last = jumps.last;
      full.add(
        HintBeat(
          model: line.copyWith(
            jumps: [
              ...line.jumps,
              LineJump(last.from, last.to, dashed: true, unknownEnd: true),
            ],
          ),
          line: HintLine(HintLineKey.skipLastStop, [last.size]),
          motion: HintMotion.jump,
          stop: true,
        ),
      );
    } else {
      full.add(
        HintBeat(
          model: line.copyWith(
            jumps: [for (final j in line.jumps) j.copyWith(glow: true)],
          ),
          line: const HintLine(HintLineKey.countJumpsStop),
          motion: HintMotion.pulse,
          stop: true,
        ),
      );
    }
    shortBeats.add(
      HintBeat(
        model: shortBeats.last.model,
        line: skip
            ? HintLine(HintLineKey.skipYourTurn, [step, count])
            : HintLine(HintLineKey.countYourTurn, [step, total]),
        motion: HintMotion.pulse,
        stop: true,
      ),
    );
    final answerModel = NumberLineModel(
      stops: stops,
      marks: stops,
      start: 0,
      target: total,
      jumps: [for (final j in jumps) LineJump(j.from, j.to)],
      sum: p.answer,
    );
    return HintScript(
      problem: p,
      level: level,
      beats: short ? shortBeats : full,
      answerBeat: _answer(answerModel, p.answer),
    );
  }
}
