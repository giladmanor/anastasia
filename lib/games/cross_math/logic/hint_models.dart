/// The model states and the beats of a hint script
/// (docs/pedagogy/hints.md, section 6.1). Pure Dart.
///
/// A beat holds the full state of the model at its end, one voice line, and
/// a flag "stop for the child". A painter draws the change from the state of
/// the previous beat to the state of the beat. The painter has no math.
library;

import 'hint_lines.dart';
import 'hint_problem.dart';
import 'puzzle.dart';

export 'hint_lines.dart';

/// The places of the base-ten blocks.
abstract final class Place {
  static const int units = 0;
  static const int tens = 1;
  static const int hundreds = 2;
}

/// The state of a hint model at the end of a beat.
sealed class HintModel {
  const HintModel();
}

/// Where the pieces of a new block group come from: [count] pieces of the
/// group [groupId], from the piece index [first].
class PieceSource {
  const PieceSource(this.groupId, this.first, this.count);

  final String groupId;
  final int first;
  final int count;

  @override
  bool operator ==(Object other) =>
      other is PieceSource &&
      other.groupId == groupId &&
      other.first == first &&
      other.count == count;

  @override
  int get hashCode => Object.hash(groupId, first, count);
}

/// A group of equal pieces in one place: cubes (units), sticks (tens), or
/// flats (hundreds).
///
/// Each piece has an ID (`group#index`). The same ID in two beats is the same
/// piece, so the painter can move it.
class BlockGroup {
  const BlockGroup({
    required this.id,
    required this.place,
    required this.count,
    this.first = 0,
    this.glow = 0,
    this.ghost = 0,
    this.outlines = 0,
    this.label = false,
    this.bornFrom = const [],
  });

  final String id;
  final int place;

  /// The number of pieces, with the ghost pieces.
  final int count;

  /// The index of the first piece. A group that loses its first pieces keeps
  /// the IDs of the other pieces.
  final int first;

  /// The first [glow] pieces glow.
  final int glow;

  /// The last [ghost] pieces are taken away. They stay as faint shapes.
  final int ghost;

  /// Dashed outlines after the pieces: pieces that are missing.
  final int outlines;

  /// True if the count shows under the group.
  final bool label;

  /// The pieces of the previous beat that become the pieces of this group
  /// (a new ten from ten units, or ten units from a ten).
  final List<PieceSource> bornFrom;

  /// The pieces that are not taken away.
  int get visible => count - ghost;

  List<String> get pieceIds => [
    for (var i = first; i < first + count; i++) '$id#$i',
  ];

  BlockGroup copyWith({
    int? count,
    int? first,
    int? glow,
    int? ghost,
    int? outlines,
    bool? label,
    List<PieceSource>? bornFrom,
  }) => BlockGroup(
    id: id,
    place: place,
    count: count ?? this.count,
    first: first ?? this.first,
    glow: glow ?? this.glow,
    ghost: ghost ?? this.ghost,
    outlines: outlines ?? this.outlines,
    label: label ?? this.label,
    bornFrom: bornFrom ?? this.bornFrom,
  );

  @override
  String toString() =>
      'BlockGroup($id p$place n$count'
      '${glow > 0 ? ' glow$glow' : ''}${ghost > 0 ? ' ghost$ghost' : ''}'
      '${outlines > 0 ? ' outline$outlines' : ''})';
}

/// Base-ten blocks in place-value columns (hundreds, tens, units from left
/// to right).
class BlocksModel extends HintModel {
  const BlocksModel({
    required this.places,
    required this.groups,
    this.merged = const {},
    this.glow = const {},
    this.digits = const {},
    this.tags = const {},
  });

  /// The number of columns (1 to 3).
  final int places;
  final List<BlockGroup> groups;

  /// The places where all the groups lie in one row, as one group.
  final Set<int> merged;

  /// The places that glow.
  final Set<int> glow;

  /// The result digit under a column.
  final Map<int, int> digits;

  /// A tag above a column, for example "−8".
  final Map<int, String> tags;

  /// The groups of [place], in order.
  List<BlockGroup> inPlace(int place) =>
      groups.where((g) => g.place == place).toList();

  /// The number of pieces in [place] that are not taken away.
  int countIn(int place) => inPlace(place).fold(0, (sum, g) => sum + g.visible);

  /// The value of the blocks that are not taken away.
  int get value {
    var total = 0;
    for (var p = 0; p < places; p++) {
      total += countIn(p) * placeValues[p];
    }
    return total;
  }

  BlockGroup? group(String id) {
    for (final g in groups) {
      if (g.id == id) return g;
    }
    return null;
  }

  BlocksModel copyWith({
    List<BlockGroup>? groups,
    Set<int>? merged,
    Set<int>? glow,
    Map<int, int>? digits,
    Map<int, String>? tags,
  }) => BlocksModel(
    places: places,
    groups: groups ?? this.groups,
    merged: merged ?? this.merged,
    glow: glow ?? this.glow,
    digits: digits ?? this.digits,
    tags: tags ?? this.tags,
  );
}

/// One jump on the number line, as the painter draws it.
class LineJump {
  const LineJump(
    this.from,
    this.to, {
    this.dashed = false,
    this.unknownEnd = false,
    this.glow = false,
  });

  final int from;
  final int to;

  /// A dashed arc: the jump that the child does.
  final bool dashed;

  /// The end of the arc shows "?" and not a number.
  final bool unknownEnd;
  final bool glow;

  /// The label on the arc, for example "+30".
  String get label => '+${to - from}';

  LineJump copyWith({bool? dashed, bool? unknownEnd, bool? glow}) => LineJump(
    from,
    to,
    dashed: dashed ?? this.dashed,
    unknownEnd: unknownEnd ?? this.unknownEnd,
    glow: glow ?? this.glow,
  );
}

/// An open number line with jumps. Small numbers are on the left.
class NumberLineModel extends HintModel {
  const NumberLineModel({
    required this.stops,
    this.marks = const [],
    this.start,
    this.target,
    this.jumps = const [],
    this.sum,
    this.bar,
  });

  /// All the values of the script, in order. The painter gives each value
  /// the same position in each beat.
  final List<int> stops;

  /// The values that show a tick and a number.
  final List<int> marks;

  /// The value where the jumps start. It has a large dot.
  final int? start;

  /// The value that the jumps go to. It has a flag.
  final int? target;
  final List<LineJump> jumps;

  /// The total of the jumps, shown only in the answer beat.
  final int? sum;

  /// A small bar model above the line.
  final BarModel? bar;

  NumberLineModel copyWith({
    List<int>? marks,
    List<LineJump>? jumps,
    int? sum,
    BarModel? bar,
  }) => NumberLineModel(
    stops: stops,
    marks: marks ?? this.marks,
    start: start,
    target: target,
    jumps: jumps ?? this.jumps,
    sum: sum ?? this.sum,
    bar: bar ?? this.bar,
  );
}

/// The caption of a part of the bar model.
enum BarCaption { none, left, removed }

/// One part of the bar model.
class BarPart {
  const BarPart(this.value, {this.unknown = false, this.caption});

  /// The real value. It gives the width of the part, also when the part
  /// shows "?".
  final int value;

  /// The part shows "?" and a dashed outline.
  final bool unknown;
  final BarCaption? caption;

  String get text => unknown ? '?' : '$value';

  BarPart reveal() => BarPart(value, caption: caption);
}

/// The bar model: the whole on top, the two parts below it (hints.md,
/// section 2.1, "part-part-whole").
class BarModel extends HintModel {
  const BarModel({
    required this.whole,
    required this.left,
    required this.right,
    this.joined = false,
    this.glowUnknown = false,
  });

  final BarPart whole;
  final BarPart left;
  final BarPart right;

  /// The two parts slid up into the whole bar, with "left + right" in it.
  final bool joined;

  /// The unknown part pulses.
  final bool glowUnknown;

  String get joinedText => '${left.text} + ${right.text}';

  BarModel copyWith({
    BarPart? whole,
    BarPart? left,
    BarPart? right,
    bool? joined,
    bool? glowUnknown,
  }) => BarModel(
    whole: whole ?? this.whole,
    left: left ?? this.left,
    right: right ?? this.right,
    joined: joined ?? this.joined,
    glowUnknown: glowUnknown ?? this.glowUnknown,
  );
}

/// The vertical (column) form, with a small mark for a new ten and a crossed
/// digit for a broken ten. It is the advanced hint at a high fade level.
class ColumnModel extends HintModel {
  const ColumnModel({
    required this.a,
    required this.b,
    required this.op,
    required this.places,
    this.carries = const {},
    this.newTop = const {},
    this.result = const {},
    this.focus,
  });

  final int a;
  final int b;
  final Operation op;
  final int places;

  /// A small digit above a place: a new ten or a new hundred.
  final Map<int, int> carries;

  /// The new value of a top digit after a borrow. The old digit is crossed.
  final Map<int, int> newTop;

  /// The result digits that the hint shows.
  final Map<int, int> result;

  /// The place that glows.
  final int? focus;

  ColumnModel copyWith({
    Map<int, int>? carries,
    Map<int, int>? newTop,
    Map<int, int>? result,
    int? focus,
  }) => ColumnModel(
    a: a,
    b: b,
    op: op,
    places: places,
    carries: carries ?? this.carries,
    newTop: newTop ?? this.newTop,
    result: result ?? this.result,
    focus: focus,
  );
}

/// The movement of a beat. The painter uses it for the emphasis. The state
/// change itself comes from the two models.
enum HintMotion {
  /// The model appears.
  appear,

  /// Pieces move, join, break, or fade.
  change,

  /// A new jump arc grows.
  jump,

  /// The important part pulses. The model does not change.
  pulse,
}

/// One beat of a hint: one sentence and one movement.
class HintBeat {
  const HintBeat({
    required this.model,
    required this.line,
    this.motion = HintMotion.change,
    this.stop = false,
    this.showsAnswer = false,
  });

  /// The state at the end of the beat.
  final HintModel model;
  final HintLine line;
  final HintMotion motion;

  /// The animation stops here, and the child does the next step.
  final bool stop;

  /// The beat shows the answer (stage 4 only).
  final bool showsAnswer;

  @override
  String toString() =>
      'HintBeat(${line.key.name}${line.args}${stop ? ' stop' : ''})';
}

/// The fade level of a hint family (hints.md, section 4.3).
enum HintLevel {
  /// Independent: the hint button only.
  l0,

  /// The nudge only, on request. The model is the column form (A, B) or the
  /// short animation (C, D, E).
  l1,

  /// The nudge first, then a short animation (backward fading).
  l2,

  /// New: the full animation as a worked example.
  l3;

  HintLevel get up => HintLevel.values[index < 3 ? index + 1 : 3];
  HintLevel get down => HintLevel.values[index > 0 ? index - 1 : 0];
}

/// The beats of one hint for one problem.
class HintScript {
  const HintScript({
    required this.problem,
    required this.level,
    required this.beats,
    required this.answerBeat,
  });

  final HintProblem problem;
  final HintLevel level;

  /// The beats of the model (stage 2). The last beat stops for the child
  /// (stage 3).
  final List<HintBeat> beats;

  /// The beat that shows the answer (stage 4). It follows the last beat.
  final HintBeat answerBeat;

  HintMethod get method => problem.method;
}
