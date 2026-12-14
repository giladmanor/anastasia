/// The settings of the capstone, "compose a theme" (brief, section
/// 13.2.17), and the theme of the child. Pure Dart.
///
/// The data is in `curriculum/music/capstone.yaml`. [CapstoneConfig.parse]
/// validates the data and gives all the errors in one
/// `MusicDataException`.
library;

import 'package:yaml/yaml.dart';

import 'music_yaml_reader.dart';
import 'tune.dart';

/// One part of the theme: a bar of a melody with its chord and bass.
class ThemePart {
  const ThemePart({
    required this.id,
    required this.notes,
    required this.chord,
    required this.bass,
  });

  final String id;
  final Tune notes;
  final List<int> chord;
  final int bass;
}

/// A rhythm of the drums for one bar.
class Groove {
  const Groove({required this.id, required this.name, required this.hits});

  final String id;
  final String name;

  /// The hits: (eighth of the bar, GM drum key).
  final List<(int, int)> hits;
}

/// A loudness: the velocity goes from [from] to [to] over the theme.
class ThemeDynamic {
  const ThemeDynamic({
    required this.id,
    required this.name,
    required this.from,
    required this.to,
  });

  final String id;
  final String name;
  final int from;
  final int to;
}

/// The choices of the child: one theme.
class MusicTheme {
  const MusicTheme({
    required this.instrument,
    required this.partA,
    required this.partB,
    required this.form,
    required this.groove,
    required this.dynamic,
    required this.harmony,
  });

  final String instrument;
  final String partA;
  final String partB;
  final String form;
  final String groove;
  final String dynamic;
  final bool harmony;

  MusicTheme copyWith({
    String? instrument,
    String? partA,
    String? partB,
    String? form,
    String? groove,
    String? dynamic,
    bool? harmony,
  }) => MusicTheme(
    instrument: instrument ?? this.instrument,
    partA: partA ?? this.partA,
    partB: partB ?? this.partB,
    form: form ?? this.form,
    groove: groove ?? this.groove,
    dynamic: dynamic ?? this.dynamic,
    harmony: harmony ?? this.harmony,
  );

  /// The number of the bars.
  int get bars => form.length;

  Map<String, Object?> toJson() => {
    'instrument': instrument,
    'part_a': partA,
    'part_b': partB,
    'form': form,
    'groove': groove,
    'dynamic': dynamic,
    'harmony': harmony,
  };

  /// Reads a stored theme. Returns null if a value is not valid.
  static MusicTheme? fromJson(Object? json) {
    if (json is! Map) return null;
    final values = [
      for (final key in [
        'instrument',
        'part_a',
        'part_b',
        'form',
        'groove',
        'dynamic',
      ])
        json[key],
    ];
    if (values.any((v) => v is! String) || json['harmony'] is! bool) {
      return null;
    }
    return MusicTheme(
      instrument: values[0] as String,
      partA: values[1] as String,
      partB: values[2] as String,
      form: values[3] as String,
      groove: values[4] as String,
      dynamic: values[5] as String,
      harmony: json['harmony'] as bool,
    );
  }
}

/// All the settings of the capstone. See `capstone.yaml`.
class CapstoneConfig {
  const CapstoneConfig({
    required this.bpm,
    required this.partsA,
    required this.partsB,
    required this.forms,
    required this.grooves,
    required this.dynamics,
    required this.chordInstrument,
    required this.bassInstrument,
    required this.drumVelocity,
    required this.example,
    required this.maxThemes,
  });

  final int bpm;
  final List<ThemePart> partsA;
  final List<ThemePart> partsB;
  final List<String> forms;
  final List<Groove> grooves;
  final List<ThemeDynamic> dynamics;
  final String chordInstrument;
  final String bassInstrument;
  final int drumVelocity;
  final MusicTheme example;
  final int maxThemes;

  ThemePart partA(String id) =>
      partsA.firstWhere((p) => p.id == id, orElse: () => partsA.first);
  ThemePart partB(String id) =>
      partsB.firstWhere((p) => p.id == id, orElse: () => partsB.first);
  Groove groove(String id) =>
      grooves.firstWhere((g) => g.id == id, orElse: () => grooves.first);
  ThemeDynamic dynamic(String id) =>
      dynamics.firstWhere((d) => d.id == id, orElse: () => dynamics.first);

  /// A theme with the first choices and [instrument].
  MusicTheme start(String instrument) => MusicTheme(
    instrument: instrument,
    partA: partsA.first.id,
    partB: partsB.first.id,
    form: forms.first,
    groove: grooves.first.id,
    dynamic: dynamics.first.id,
    harmony: false,
  );

  /// The parts of [theme] in the order of its plan.
  List<ThemePart> partsOf(MusicTheme theme) => [
    for (final letter in theme.form.split(''))
      letter == 'a' ? partA(theme.partA) : partB(theme.partB),
  ];

  /// The velocity of each note of [theme], from the loudness of the theme.
  List<int> velocitiesOf(MusicTheme theme) {
    final d = dynamic(theme.dynamic);
    final count = partsOf(theme).fold(0, (sum, p) => sum + p.notes.length);
    return [
      for (var i = 0; i < count; i++)
        (d.from + (d.to - d.from) * (count < 2 ? 0 : i / (count - 1)))
            .round()
            .clamp(1, 127),
    ];
  }

  /// Parses and validates the capstone settings. Throws a
  /// `MusicDataException` with all the errors that it finds.
  static CapstoneConfig parse(String text, {String name = 'capstone.yaml'}) {
    final r = MusicYamlReader(name);
    final doc = r.load(text);
    List<ThemePart> parts(String key) => [
      for (final (i, m) in r.maps(doc, key, name, minLength: 2).indexed)
        _part(r, m, '$key ${i + 1}'),
    ];
    final partsA = parts('parts_a');
    final partsB = parts('parts_b');
    final forms = <String>[];
    final rawForms = doc['forms'];
    if (rawForms is List && rawForms.isNotEmpty) {
      for (final f in rawForms) {
        if (f is String &&
            RegExp(r'^[ab]{2,8}$').hasMatch(f) &&
            f.contains('a') &&
            f.contains('b')) {
          forms.add(f);
        } else {
          r.error(
            'forms',
            'a plan must be 2 to 8 letters a and b, with '
                'both letters',
          );
        }
      }
    } else {
      r.error('forms', '"forms" must be a list');
    }
    final grooves = <Groove>[];
    for (final (i, m) in r.maps(doc, 'grooves', name).indexed) {
      final where = 'groove ${i + 1}';
      final hits = <(int, int)>[];
      final raw = m['hits'];
      if (raw is YamlList) {
        for (final h in raw) {
          if (h is YamlList &&
              h.length == 2 &&
              h[0] is int &&
              h[1] is int &&
              (h[0] as int) >= 0 &&
              (h[0] as int) < 8 &&
              (h[1] as int) >= 27 &&
              (h[1] as int) <= 87) {
            hits.add((h[0] as int, h[1] as int));
          } else {
            r.error(where, 'a hit must be [eighth 0-7, drum key 27-87]');
          }
        }
      } else {
        r.error(where, '"hits" must be a list');
      }
      grooves.add(
        Groove(id: r.id(m, where), name: r.text(m, 'name', where), hits: hits),
      );
    }
    final dynamics = <ThemeDynamic>[
      for (final (i, m) in r.maps(doc, 'dynamics', name).indexed)
        ThemeDynamic(
          id: r.id(m, 'dynamic ${i + 1}'),
          name: r.text(m, 'name', 'dynamic ${i + 1}'),
          from: r.integer(m, 'from', 'dynamic ${i + 1}', min: 1, max: 127),
          to: r.integer(m, 'to', 'dynamic ${i + 1}', min: 1, max: 127),
        ),
    ];
    final ex = r.map(doc, 'example', 'example');
    String exampleId(String key, Iterable<String> ids) {
      final v = ex[key];
      if (v is String && (ids.isEmpty || ids.contains(v))) return v;
      r.error('example', '"$key" must be one of ${ids.join(', ')}');
      return '';
    }

    final instrument = ex['instrument'];
    if (instrument is! String) {
      r.error('example', '"instrument" must be an instrument ID');
    }
    final harmony = ex['harmony'];
    if (harmony is! bool) r.error('example', '"harmony" must be true or false');
    final example = MusicTheme(
      instrument: instrument is String ? instrument : '',
      partA: exampleId('part_a', partsA.map((p) => p.id)),
      partB: exampleId('part_b', partsB.map((p) => p.id)),
      form: exampleId('form', forms),
      groove: exampleId('groove', grooves.map((g) => g.id)),
      dynamic: exampleId('dynamic', dynamics.map((d) => d.id)),
      harmony: harmony is bool && harmony,
    );
    final chordInstrument = doc['chord_instrument'];
    final bassInstrument = doc['bass_instrument'];
    if (chordInstrument is! String || bassInstrument is! String) {
      r.error(name, '"chord_instrument" and "bass_instrument" must be IDs');
    }
    final config = CapstoneConfig(
      bpm: r.integer(doc, 'bpm', name, min: 40, max: 240),
      partsA: partsA,
      partsB: partsB,
      forms: forms,
      grooves: grooves,
      dynamics: dynamics,
      chordInstrument: chordInstrument is String ? chordInstrument : '',
      bassInstrument: bassInstrument is String ? bassInstrument : '',
      drumVelocity: r.midi(doc, 'drum_velocity', name),
      example: example,
      maxThemes: r.integer(doc, 'max_themes', name, min: 1, max: 100),
    );
    r.check();
    return config;
  }

  static ThemePart _part(MusicYamlReader r, YamlMap m, String where) {
    final notes = r.tune(m, 'notes', where);
    if (notes.isNotEmpty && tuneEighths(notes) != 8) {
      r.error(where, 'a part must be 8 eighths long');
    }
    return ThemePart(
      id: r.id(m, where),
      notes: notes,
      chord: r.keys(m, 'chord', where, minLength: 2),
      bass: r.midi(m, 'bass', where),
    );
  }
}

/// The stored progress of the capstone: the themes of the child, the
/// newest last. The capstone is mastered after the first saved theme.
class CapstoneRecord {
  CapstoneRecord({this.mastered = false, List<MusicTheme>? themes})
    : themes = themes ?? [];

  factory CapstoneRecord.fromJson(Map<String, Object?>? json) {
    if (json == null) return CapstoneRecord();
    final list = json['themes'];
    return CapstoneRecord(
      mastered: json['mastered'] == true,
      themes: [
        if (list is List)
          for (final item in list) ?MusicTheme.fromJson(item),
      ],
    );
  }

  bool mastered;
  final List<MusicTheme> themes;

  /// Adds [theme] and keeps the newest [max] themes. Returns true if the
  /// capstone became mastered now.
  bool add(MusicTheme theme, int max) {
    themes.add(theme);
    if (themes.length > max) themes.removeRange(0, themes.length - max);
    if (mastered) return false;
    mastered = true;
    return true;
  }

  Map<String, Object?> toJson() => {
    'mastered': mastered,
    'themes': [for (final t in themes) t.toJson()],
  };
}
