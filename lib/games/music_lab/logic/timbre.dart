/// The settings and the questions of the timbre module (brief, section
/// 13.2.12). Pure Dart.
///
/// The data is in `curriculum/music/timbre.yaml`. [TimbreConfig.parse]
/// validates the data and gives all the errors in one
/// `MusicDataException`.
library;

import 'dart:math';

import 'instrument_library.dart';
import 'module_rules.dart';
import 'music_yaml_reader.dart';
import 'tune.dart';

/// The task types of the timbre module.
abstract final class TimbreTasks {
  static const String whichInstrument = 'which_instrument';
  static const String sameInstrument = 'same_instrument';
  static const String whichFamily = 'which_family';
  static const String matchSound = 'match_sound';
  static const String parade = 'parade';

  static const Set<String> all = {
    whichInstrument,
    sameInstrument,
    whichFamily,
    matchSound,
    parade,
  };
}

/// The kind of the second instrument of "Same instrument?".
enum TimbreContrast { otherFamily, sameFamily }

/// All the settings of the timbre module. See `timbre.yaml`.
/// One character of the story of "Hear it" (the animal orchestra): an
/// animal, its instrument, its tune, and the voice line of the story.
class StoryCharacter {
  const StoryCharacter({
    required this.creature,
    required this.instrument,
    required this.line,
    required this.tune,
  });

  /// The name of a felt animal of the app (for example `bird`).
  final String creature;

  /// The ID of the instrument in `instruments.yaml`.
  final String instrument;

  /// The Hebrew line of the story. The voice speaks it.
  final String line;

  /// The tune of the character. It shows the character: fast and high
  /// for a bird, slow and low for a bear.
  final Tune tune;
}

/// The felt animals that a story character can use.
const List<String> storyCreatures = [
  'bear',
  'bird',
  'turtle',
  'rabbit',
  'dragon',
  'cat',
  'frog',
  'chick',
];

class TimbreConfig {
  const TimbreConfig({
    required this.adaptive,
    required this.mastery,
    required this.bpm,
    required this.velocity,
    required this.tunes,
    required this.parade,
    required this.playKeys,
    required this.whichOptions,
    required this.pool,
    required this.sameSteps,
    required this.sameRatio,
    required this.familyOptions,
    required this.matchOptions,
    required this.paradeParts,
    required this.paradeChoices,
    this.story = const [],
  });

  /// The animal orchestra: a short story in which each animal has its own
  /// instrument (the idea of "Peter and the Wolf").
  final List<StoryCharacter> story;

  final AdaptiveRule adaptive;
  final MasteryRule mastery;
  final int bpm;
  final int velocity;
  final List<Tune> tunes;
  final List<String> parade;
  final List<int> playKeys;
  final List<int> whichOptions;
  final List<String> pool;
  final List<TimbreContrast> sameSteps;
  final double sameRatio;
  final List<int> familyOptions;
  final List<int> matchOptions;
  final List<Tune> paradeParts;
  final List<String> paradeChoices;

  /// All the instrument IDs of the data. A test checks that each one is in
  /// the instrument library.
  Set<String> get instrumentIds => {
    ...parade,
    ...pool,
    ...paradeChoices,
    for (final c in story) c.instrument,
  };

  /// Parses and validates the timbre settings. Throws a
  /// `MusicDataException` with all the errors that it finds.
  static TimbreConfig parse(String text, {String name = 'timbre.yaml'}) {
    final r = MusicYamlReader(name);
    final doc = r.load(text);
    final adaptive = AdaptiveRule.read(r, doc);
    final mastery = MasteryRule.read(r, doc, TimbreTasks.all);
    final hear = r.map(doc, 'hear_it', 'hear_it');
    final play = r.map(doc, 'play', 'play');
    final tasks = r.map(doc, 'tasks', 'tasks');
    const t = 'tasks';
    final which = r.map(tasks, 'which_instrument', t);
    final same = r.map(tasks, 'same_instrument', t);
    final family = r.map(tasks, 'which_family', t);
    final match = r.map(tasks, 'match_sound', t);
    final parade = r.map(tasks, 'parade', t);
    final steps = <TimbreContrast>[];
    final rawSteps = same['steps'];
    if (rawSteps is List && rawSteps.isNotEmpty) {
      for (final s in rawSteps) {
        switch (s) {
          case 'other_family':
            steps.add(TimbreContrast.otherFamily);
          case 'same_family':
            steps.add(TimbreContrast.sameFamily);
          default:
            r.error('same_instrument', 'unknown step "$s"');
        }
      }
    } else {
      r.error('same_instrument', '"steps" must be a list');
    }
    final story = <StoryCharacter>[];
    final storyMaps = r.maps(hear, 'story', 'hear_it', minLength: 2);
    for (var i = 0; i < storyMaps.length; i++) {
      final m = storyMaps[i];
      final where = 'hear_it, story ${i + 1}';
      final creature = r.text(m, 'creature', where);
      if (creature.isNotEmpty && !storyCreatures.contains(creature)) {
        r.error(where, 'unknown creature "$creature"');
      }
      story.add(
        StoryCharacter(
          creature: creature,
          instrument: r.text(m, 'instrument', where),
          line: r.text(m, 'line', where),
          tune: r.tune(m, 'tune', where),
        ),
      );
    }
    final config = TimbreConfig(
      story: List.unmodifiable(story),
      adaptive: adaptive,
      mastery: mastery,
      bpm: r.integer(doc, 'bpm', name, min: 40, max: 240),
      velocity: r.midi(doc, 'velocity', name),
      tunes: r.tunes(doc, 'tunes', name),
      parade: r.ids(hear, 'parade', 'hear_it', minLength: 2),
      playKeys: r.keys(play, 'keys', 'play', minLength: 3),
      whichOptions: r.ints(
        which,
        'options',
        'which_instrument',
        min: 2,
        max: 7,
      ),
      pool: r.ids(which, 'pool', 'which_instrument', minLength: 4),
      sameSteps: steps,
      sameRatio: r.number(same, 'same_ratio', 'same_instrument', max: 1),
      familyOptions: r.ints(family, 'options', 'which_family', min: 2, max: 7),
      matchOptions: r.ints(match, 'options', 'match_sound', min: 2, max: 8),
      paradeParts: r.tunes(parade, 'parts', 'parade', minLength: 2),
      paradeChoices: r.ids(parade, 'choices', 'parade', minLength: 3),
    );
    r.check();
    return config;
  }
}

/// A question with instrument options: "Which instrument?" and "Find the
/// instrument".
class InstrumentQuestion {
  const InstrumentQuestion(this.options, this.answer, this.tune);

  final List<Instrument> options;
  final int answer;
  final Tune tune;
}

/// Makes a question with [count] instruments of [pool], each of a
/// different family if the pool permits it.
InstrumentQuestion instrumentQuestion(
  InstrumentLibrary library,
  List<String> pool,
  List<Tune> tunes,
  int count,
  Random r,
) {
  final byFamily = <String, List<Instrument>>{};
  for (final id in pool) {
    final instrument = library.instrument(id);
    if (instrument != null) {
      byFamily.putIfAbsent(instrument.familyId, () => []).add(instrument);
    }
  }
  final families = pickDistinct(byFamily.keys.toList(), count, r);
  final options = [
    for (final f in families) byFamily[f]![r.nextInt(byFamily[f]!.length)],
  ];
  // A small pool: more instruments of the families that are there.
  final rest = [
    for (final list in byFamily.values)
      for (final i in list)
        if (!options.contains(i)) i,
  ]..shuffle(r);
  while (options.length < count && rest.isNotEmpty) {
    options.add(rest.removeLast());
  }
  return InstrumentQuestion(
    options,
    r.nextInt(options.length),
    tunes[r.nextInt(tunes.length)],
  );
}

/// A question of "Same instrument?". Option 0 is "the same", option 1 is
/// "different".
class SameInstrumentQuestion {
  const SameInstrumentQuestion(this.first, this.second, this.tune);

  final Instrument first;
  final Instrument second;
  final Tune tune;

  bool get same => first.id == second.id;
  int get answer => same ? 0 : 1;
}

/// Makes a question of "Same instrument?" with [contrast]. If the family
/// of the first instrument has only one instrument, the second instrument
/// comes from another family.
SameInstrumentQuestion sameInstrumentQuestion(
  InstrumentLibrary library,
  TimbreContrast contrast,
  double sameRatio,
  List<Tune> tunes,
  Random r,
) {
  final all = library.instruments.toList();
  final first = all[r.nextInt(all.length)];
  final tune = tunes[r.nextInt(tunes.length)];
  if (r.nextDouble() < sameRatio) {
    return SameInstrumentQuestion(first, first, tune);
  }
  final kin = [
    for (final i in all)
      if (i.familyId == first.familyId && i.id != first.id) i,
  ];
  final others = contrast == TimbreContrast.sameFamily && kin.isNotEmpty
      ? kin
      : [
          for (final i in all)
            if (i.familyId != first.familyId) i,
        ];
  return SameInstrumentQuestion(first, others[r.nextInt(others.length)], tune);
}

/// A question of "Which family?".
class FamilyQuestion {
  const FamilyQuestion(this.options, this.answer, this.instrument, this.tune);

  final List<InstrumentFamily> options;
  final int answer;
  final Instrument instrument;
  final Tune tune;
}

/// Makes a question of "Which family?" with [count] family cards.
FamilyQuestion familyQuestion(
  InstrumentLibrary library,
  List<Tune> tunes,
  int count,
  Random r,
) {
  final families = pickDistinct(library.families, count, r);
  final answer = r.nextInt(families.length);
  final members = families[answer].instruments;
  return FamilyQuestion(
    families,
    answer,
    members[r.nextInt(members.length)],
    tunes[r.nextInt(tunes.length)],
  );
}

/// True if all the [instruments] are of different families.
bool allFamiliesDifferent(List<Instrument> instruments) =>
    instruments.map((i) => i.familyId).toSet().length == instruments.length;
