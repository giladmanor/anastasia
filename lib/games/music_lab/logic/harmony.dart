/// The settings and the questions of the harmony module (brief, section
/// 13.2.15). Pure Dart.
///
/// The data is in `curriculum/music/harmony.yaml`. [HarmonyConfig.parse]
/// validates the data and gives all the errors in one
/// `MusicDataException`.
library;

import 'dart:math';

import 'module_rules.dart';
import 'music_yaml_reader.dart';
import 'tune.dart';

/// The task types of the harmony module.
abstract final class HarmonyTasks {
  static const String oneOrMany = 'one_or_many';
  static const String majorMinor = 'major_minor';
  static const String sameChord = 'same_chord';
  static const String matchChord = 'match_chord';
  static const String chordSong = 'chord_song';

  static const Set<String> all = {
    oneOrMany,
    majorMinor,
    sameChord,
    matchChord,
    chordSong,
  };
}

/// One chord pad.
class ChordPad {
  const ChordPad({
    required this.id,
    required this.name,
    required this.notes,
    required this.bass,
    required this.color,
  });

  final String id;
  final String name;
  final List<int> notes;
  final int bass;
  final int color;

  /// The pitch classes of the chord (0 to 11).
  Set<int> get pitchClasses => {for (final n in notes) n % 12};
}

/// One bar of "Find the chord": the notes and the ID of the chord.
class ChordBar {
  const ChordBar(this.notes, this.chord);

  final Tune notes;
  final String chord;
}

/// All the settings of the harmony module. See `harmony.yaml`.
class HarmonyConfig {
  const HarmonyConfig({
    required this.adaptive,
    required this.mastery,
    required this.bpm,
    required this.velocity,
    required this.chordInstrument,
    required this.bassInstrument,
    required this.chords,
    required this.songBars,
    required this.songChords,
    required this.hearNote,
    required this.hearChord,
    required this.hearMajor,
    required this.hearMinor,
    required this.hearChordMs,
    this.hearDrone = const [48, 55],
    this.hearDroneTune = const [],
    required this.oneSteps,
    required this.oneChordMs,
    required this.modeRoots,
    required this.modeChordMs,
    required this.rootChanges,
    required this.sameRatio,
    required this.sameRoots,
    required this.sameChordMs,
    required this.matchOptions,
    required this.matchBars,
    required this.songFrom,
    required this.songCount,
    required this.endChord,
  });

  final AdaptiveRule adaptive;
  final MasteryRule mastery;
  final int bpm;
  final int velocity;
  final String chordInstrument;
  final String bassInstrument;
  final List<ChordPad> chords;
  final List<Tune> songBars;
  final List<String> songChords;
  final int hearNote;
  final List<int> hearChord;
  final List<int> hearMajor;
  final List<int> hearMinor;
  final int hearChordMs;

  /// "The drone" (the Orff bordun): the home note and its fifth, held
  /// together on the bass channel under a pentatonic tune.
  final List<int> hearDrone;
  final Tune hearDroneTune;
  final List<List<int>> oneSteps;
  final int oneChordMs;
  final List<int> modeRoots;
  final List<int> modeChordMs;
  final List<int> rootChanges;
  final double sameRatio;
  final List<int> sameRoots;
  final int sameChordMs;
  final List<int> matchOptions;
  final List<ChordBar> matchBars;
  final int songFrom;
  final int songCount;
  final String endChord;

  /// The chord pad with [id], or the first pad.
  ChordPad chord(String id) =>
      chords.firstWhere((c) => c.id == id, orElse: () => chords.first);

  /// The bars of "Chords for a song".
  List<Tune> get taskBars => songBars.sublist(songFrom, songFrom + songCount);

  /// Parses and validates the harmony settings. Throws a
  /// `MusicDataException` with all the errors that it finds.
  static HarmonyConfig parse(String text, {String name = 'harmony.yaml'}) {
    final r = MusicYamlReader(name);
    final doc = r.load(text);
    final chords = <ChordPad>[];
    for (final (i, m) in r.maps(doc, 'chords', name, minLength: 2).indexed) {
      final where = 'chord ${i + 1}';
      chords.add(
        ChordPad(
          id: r.id(m, where),
          name: r.text(m, 'name', where),
          notes: r.keys(m, 'notes', where, minLength: 2),
          bass: r.midi(m, 'bass', where),
          color: r.color(m, where),
        ),
      );
    }
    final ids = {for (final c in chords) c.id};
    void checkChord(String id, String where) {
      if (!ids.contains(id)) r.error(where, 'unknown chord "$id"');
    }

    final song = r.map(doc, 'song', 'song');
    final songBars = r.tunes(song, 'bars', 'song');
    final songChords = r.ids(song, 'chords', 'song');
    if (songBars.length != songChords.length) {
      r.error('song', '"bars" and "chords" must have the same length');
    }
    for (final id in songChords) {
      checkChord(id, 'song');
    }
    final hear = r.map(doc, 'hear_it', 'hear_it');
    final tasks = r.map(doc, 'tasks', 'tasks');
    final one = r.map(tasks, 'one_or_many', 'tasks');
    final mode = r.map(tasks, 'major_minor', 'tasks');
    final same = r.map(tasks, 'same_chord', 'tasks');
    final match = r.map(tasks, 'match_chord', 'tasks');
    final chordSong = r.map(tasks, 'chord_song', 'tasks');
    final oneSteps = <List<int>>[];
    final rawSteps = one['steps'];
    if (rawSteps is List && rawSteps.isNotEmpty) {
      for (var i = 0; i < rawSteps.length; i++) {
        oneSteps.add(
          r.intsOf(
            rawSteps[i],
            'one_or_many, step ${i + 1}',
            max: 127,
            minLength: 2,
          ),
        );
      }
    } else {
      r.error('one_or_many', '"steps" must be a list');
    }
    final matchBars = <ChordBar>[];
    for (final (i, m) in r.maps(match, 'bars', 'match_chord').indexed) {
      final where = 'match_chord, bar ${i + 1}';
      final notes = r.tune(m, 'notes', where);
      final chord = m['chord'];
      if (chord is! String) {
        r.error(where, '"chord" must be a chord ID');
        continue;
      }
      checkChord(chord, where);
      final pad = chords.where((c) => c.id == chord).firstOrNull;
      if (pad != null &&
          !notes.every((n) => pad.pitchClasses.contains(n.key % 12))) {
        r.error(where, 'each note must be a note of the chord');
      }
      matchBars.add(ChordBar(notes, chord));
    }
    final instrument = doc['chord_instrument'];
    final bass = doc['bass_instrument'];
    if (instrument is! String || bass is! String) {
      r.error(name, '"chord_instrument" and "bass_instrument" must be IDs');
    }
    final endChord = chordSong['end_chord'];
    if (endChord is String) {
      checkChord(endChord, 'chord_song');
    } else {
      r.error('chord_song', '"end_chord" must be a chord ID');
    }
    final from = r.integer(chordSong, 'from_bar', 'chord_song', max: 64);
    final count = r.integer(chordSong, 'bars', 'chord_song', min: 2, max: 8);
    if (songBars.isNotEmpty && from + count > songBars.length) {
      r.error('chord_song', 'the bars must be bars of the song');
    }
    final matchOptions = r.ints(
      match,
      'options',
      'match_chord',
      min: 2,
      max: 8,
    );
    if (matchOptions.any((o) => o > chords.length)) {
      r.error('match_chord', 'more options than chords');
    }
    final config = HarmonyConfig(
      adaptive: AdaptiveRule.read(r, doc),
      mastery: MasteryRule.read(r, doc, HarmonyTasks.all),
      bpm: r.integer(doc, 'bpm', name, min: 40, max: 240),
      velocity: r.midi(doc, 'velocity', name),
      chordInstrument: instrument is String ? instrument : '',
      bassInstrument: bass is String ? bass : '',
      chords: chords,
      songBars: songBars,
      songChords: songChords,
      hearNote: r.midi(hear, 'note', 'hear_it'),
      hearChord: r.keys(hear, 'chord', 'hear_it', minLength: 2),
      hearMajor: r.keys(hear, 'major', 'hear_it', minLength: 3),
      hearMinor: r.keys(hear, 'minor', 'hear_it', minLength: 3),
      hearChordMs: r.integer(hear, 'chord_ms', 'hear_it', min: 200, max: 5000),
      hearDrone: r.keys(hear, 'drone', 'hear_it', minLength: 2),
      hearDroneTune: r.tune(hear, 'drone_tune', 'hear_it', minLength: 4),
      oneSteps: oneSteps,
      oneChordMs: r.integer(
        one,
        'chord_ms',
        'one_or_many',
        min: 200,
        max: 5000,
      ),
      modeRoots: r.keys(mode, 'roots', 'major_minor'),
      modeChordMs: r.ints(mode, 'chord_ms', 'major_minor', min: 200, max: 5000),
      rootChanges: r.ints(same, 'root_changes', 'same_chord', max: 11),
      sameRatio: r.number(same, 'same_ratio', 'same_chord', max: 1),
      sameRoots: r.keys(same, 'roots', 'same_chord'),
      sameChordMs: r.integer(
        same,
        'chord_ms',
        'same_chord',
        min: 200,
        max: 5000,
      ),
      matchOptions: matchOptions,
      matchBars: matchBars,
      songFrom: from,
      songCount: count,
      endChord: endChord is String ? endChord : '',
    );
    r.check();
    return config;
  }
}

/// The notes of a major or a minor triad on [root].
List<int> triad(int root, {required bool major}) => [
  root,
  root + (major ? 4 : 3),
  root + 7,
];

/// A question of "One or many?". Option 0 is one note, option 1 is many
/// notes.
class OneOrManyQuestion {
  const OneOrManyQuestion(this.notes);

  final List<int> notes;

  int get answer => notes.length > 1 ? 1 : 0;
}

/// Makes a question of "One or many?" with the chord [chord]. One note is
/// a note of the chord.
OneOrManyQuestion oneOrManyQuestion(List<int> chord, Random r) => r.nextBool()
    ? OneOrManyQuestion(chord)
    : OneOrManyQuestion([chord[r.nextInt(chord.length)]]);

/// A question of "Happy or sad?". Option 0 is major (happy), option 1 is
/// minor (sad).
class ModeQuestion {
  const ModeQuestion(this.root, this.major);

  final int root;
  final bool major;

  List<int> get notes => triad(root, major: major);
  int get answer => major ? 0 : 1;
}

ModeQuestion modeQuestion(List<int> roots, Random r) =>
    ModeQuestion(roots[r.nextInt(roots.length)], r.nextBool());

/// A question of "Same chord?". Option 0 is "the same", option 1 is
/// "another chord".
class SameChordQuestion {
  const SameChordQuestion(this.first, this.second);

  final List<int> first;
  final List<int> second;

  bool get same =>
      first.length == second.length &&
      [for (var i = 0; i < first.length; i++) first[i] == second[i]]
          .every((x) => x);

  int get answer => same ? 0 : 1;
}

/// Makes a question of "Same chord?". The other chord has its root
/// [rootChange] semitones away (up or down). A change of 0 keeps the root
/// and changes the mode.
SameChordQuestion sameChordQuestion(
  List<int> roots,
  int rootChange,
  double sameRatio,
  Random r,
) {
  final root = roots[r.nextInt(roots.length)];
  final major = r.nextBool();
  final first = triad(root, major: major);
  if (r.nextDouble() < sameRatio) return SameChordQuestion(first, first);
  if (rootChange == 0) {
    return SameChordQuestion(first, triad(root, major: !major));
  }
  final sign = r.nextBool() ? 1 : -1;
  return SameChordQuestion(
    first,
    triad(root + sign * rootChange, major: major),
  );
}

/// A question of "Find the chord": a bar, the chord pads to try, and the
/// index of the correct pad.
class MatchChordQuestion {
  const MatchChordQuestion(this.bar, this.options, this.answer);

  final ChordBar bar;
  final List<ChordPad> options;
  final int answer;
}

/// Makes a question of "Find the chord" with [count] pads. The wrong pads
/// do not have all the notes of the bar.
MatchChordQuestion matchChordQuestion(
  HarmonyConfig config,
  int count,
  Random r,
) {
  final bar = config.matchBars[r.nextInt(config.matchBars.length)];
  final correct = config.chord(bar.chord);
  final keys = {for (final n in bar.notes) n.key % 12};
  final wrong = [
    for (final c in config.chords)
      if (c.id != correct.id && !keys.every(c.pitchClasses.contains)) c,
  ];
  final options = [correct, ...pickDistinct(wrong, count - 1, r)]..shuffle(r);
  return MatchChordQuestion(bar, options, options.indexOf(correct));
}

/// True if [chord] fits [bar]: the notes of the chord sound for half of
/// the bar or more.
bool chordFits(ChordPad chord, Tune bar) {
  final inside = bar
      .where((n) => chord.pitchClasses.contains(n.key % 12))
      .fold(0, (sum, n) => sum + n.eighths);
  return inside * 2 >= tuneEighths(bar);
}

/// The result of the check of "Chords for a song".
enum ChordSongCheck { ok, empty, misfit, end }

/// Checks the chords of "Chords for a song". [chords] has one chord for
/// each bar, or null for no chord. Returns the result and the index of
/// the first bar with a problem (or null).
(ChordSongCheck, int?) checkChordSong(
  List<ChordPad?> chords,
  List<Tune> bars,
  String endChord,
) {
  for (var i = 0; i < chords.length; i++) {
    if (chords[i] == null) return (ChordSongCheck.empty, i);
  }
  for (var i = 0; i < chords.length; i++) {
    if (!chordFits(chords[i]!, bars[i])) return (ChordSongCheck.misfit, i);
  }
  if (chords.last!.id != endChord) {
    return (ChordSongCheck.end, chords.length - 1);
  }
  return (ChordSongCheck.ok, null);
}
