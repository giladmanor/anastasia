/// The instrument library of the music lab (brief, section 13.2.6). Pure
/// Dart.
///
/// The data is in `curriculum/music/instruments.yaml`. To add or change an
/// instrument, edit the data. [InstrumentLibrary.parse] validates the data
/// and gives all the errors in one [MusicDataException].
library;

import 'package:yaml/yaml.dart';

import 'music_data_errors.dart';

/// The General MIDI families that version 1 does not permit: Synth Effects
/// (13) and Sound Effects (16).
const Set<int> excludedGmFamilies = {13, 16};

/// The General MIDI program "Gunshot" (1-based). Never permitted.
const int gunshotProgram = 128;

/// The smallest range of an instrument, in semitones. The toys need one
/// octave.
const int minInstrumentSpan = 12;

/// The folder of the instrument pictures (1x files, with `2.0x/` files).
const String instrumentPicturesDir = 'assets/instruments/';

/// Reads the optional or required `image` value: a PNG file name in
/// [instrumentPicturesDir], for example `trumpet.png`.
String? _readImage(
  YamlMap map,
  String where,
  List<String> errors, {
  required bool required,
}) {
  final value = map['image'];
  if (value == null) {
    if (required) errors.add('$where: "image" is missing');
    return null;
  }
  if (value is! String || !RegExp(r'^[a-z0-9_]+\.png$').hasMatch(value)) {
    errors.add('$where: "image" must be a PNG file name, for example a.png');
    return null;
  }
  return value;
}

/// One instrument.
class Instrument {
  const Instrument({
    required this.id,
    required this.name,
    required this.familyId,
    required this.program,
    required this.low,
    required this.high,
    this.image = '',
  });

  final String id;

  /// The Hebrew name. The voice speaks it.
  final String name;
  final String familyId;

  /// The asset path of the picture. The picture of the family if the
  /// instrument has no picture of its own.
  final String image;

  /// The General MIDI program, 1-based (1 to 128), as in the data.
  final int program;

  /// The 0-based program that the code sends to the synthesizer.
  int get midiProgram => program - 1;

  /// The lowest MIDI note that sounds good.
  final int low;

  /// The highest MIDI note that sounds good.
  final int high;
}

/// One family of instruments: one General MIDI family.
class InstrumentFamily {
  const InstrumentFamily({
    required this.id,
    required this.name,
    required this.gmFamily,
    required this.color,
    required this.instruments,
    this.image = '',
  });

  /// The asset path of the picture of the family.
  final String image;

  final String id;

  /// The Hebrew name. The voice speaks it.
  final String name;

  /// The General MIDI family, 1 to 16.
  final int gmFamily;

  /// The color of the felt card (ARGB).
  final int color;
  final List<Instrument> instruments;
}

/// One drum kit. It plays on MIDI channel 10.
class DrumKit {
  const DrumKit({required this.id, required this.name, required this.program});

  final String id;
  final String name;

  /// The program in the drum bank, 1-based.
  final int program;

  int get midiProgram => program - 1;
}

/// The drum kits of the library.
class DrumFamily {
  const DrumFamily({
    required this.id,
    required this.name,
    required this.color,
    required this.kits,
    this.image = '',
  });

  /// The asset path of the picture of the drum kit.
  final String image;

  final String id;
  final String name;
  final int color;
  final List<DrumKit> kits;
}

/// The families and instruments of the music lab.
class InstrumentLibrary {
  InstrumentLibrary({required List<InstrumentFamily> families, this.drums})
    : families = List.unmodifiable(families);

  /// The families with a pitch, in the order of the data.
  final List<InstrumentFamily> families;

  /// The drum kits. Null if the data has none.
  final DrumFamily? drums;

  /// All the instruments with a pitch.
  Iterable<Instrument> get instruments =>
      families.expand((family) => family.instruments);

  /// The first instrument of the first family.
  Instrument get defaultInstrument => families.first.instruments.first;

  /// Returns the instrument with [id], or null.
  Instrument? instrument(String? id) {
    for (final instrument in instruments) {
      if (instrument.id == id) return instrument;
    }
    return null;
  }

  /// Returns the family with [id], or null.
  InstrumentFamily? family(String id) {
    for (final family in families) {
      if (family.id == id) return family;
    }
    return null;
  }

  /// Parses and validates the instrument data. Throws a
  /// [MusicDataException] with all the errors that it finds.
  static InstrumentLibrary parse(
    String text, {
    String name = 'instruments.yaml',
  }) {
    final errors = <String>[];
    final doc = loadMusicYaml(text, name, errors);
    if (doc == null) throw MusicDataException(errors);
    final ids = <String, String>{};
    void checkUnique(String? id, String where) {
      if (id == null) return;
      if (ids.containsKey(id)) {
        errors.add('$where: the ID "$id" is also in ${ids[id]}');
      } else {
        ids[id] = where;
      }
    }

    final families = <InstrumentFamily>[];
    final list = doc['families'];
    if (list is! YamlList || list.isEmpty) {
      errors.add('$name: the file must have a "families" list');
    } else {
      for (var f = 0; f < list.length; f++) {
        final where = '$name, family ${f + 1}';
        final entry = list[f];
        if (entry is! YamlMap) {
          errors.add('$where: a family must be a map');
          continue;
        }
        final before = errors.length;
        final id = readId(entry, where, errors);
        checkUnique(id, where);
        final familyName = readText(entry, 'name', where, errors);
        final gm = readInt(entry, 'gm_family', where, errors, min: 1, max: 16);
        if (gm != null && excludedGmFamilies.contains(gm)) {
          errors.add('$where: the GM family $gm is not permitted');
        }
        final color = readColor(entry, where, errors);
        final familyImage = _readImage(entry, where, errors, required: true);
        final instruments = <Instrument>[];
        final items = entry['instruments'];
        if (items is! YamlList || items.isEmpty) {
          errors.add('$where: the family must have an "instruments" list');
        } else {
          for (var i = 0; i < items.length; i++) {
            final instrument = _instrument(
              items[i],
              '$where, instrument ${i + 1}',
              id ?? '',
              gm,
              familyImage == null ? '' : '$instrumentPicturesDir$familyImage',
              errors,
              checkUnique,
            );
            if (instrument != null) instruments.add(instrument);
          }
        }
        if (errors.length != before) continue;
        families.add(
          InstrumentFamily(
            id: id!,
            name: familyName!,
            gmFamily: gm!,
            color: color!,
            instruments: List.unmodifiable(instruments),
            image: '$instrumentPicturesDir$familyImage',
          ),
        );
      }
    }

    DrumFamily? drums;
    final drumMap = doc['drums'];
    if (drumMap != null) {
      final where = '$name, drums';
      if (drumMap is! YamlMap) {
        errors.add('$where: "drums" must be a map');
      } else {
        final before = errors.length;
        final id = readId(drumMap, where, errors);
        checkUnique(id, where);
        final drumName = readText(drumMap, 'name', where, errors);
        final color = readColor(drumMap, where, errors);
        final drumImage = _readImage(drumMap, where, errors, required: true);
        final kits = <DrumKit>[];
        final items = drumMap['kits'];
        if (items is! YamlList || items.isEmpty) {
          errors.add('$where: the drums must have a "kits" list');
        } else {
          for (var i = 0; i < items.length; i++) {
            final kitWhere = '$where, kit ${i + 1}';
            final kit = items[i];
            if (kit is! YamlMap) {
              errors.add('$kitWhere: a kit must be a map');
              continue;
            }
            final kitBefore = errors.length;
            final kitId = readId(kit, kitWhere, errors);
            checkUnique(kitId, kitWhere);
            final kitName = readText(kit, 'name', kitWhere, errors);
            final program = readInt(
              kit,
              'program',
              kitWhere,
              errors,
              min: 1,
              max: 128,
            );
            if (errors.length != kitBefore) continue;
            kits.add(DrumKit(id: kitId!, name: kitName!, program: program!));
          }
        }
        if (errors.length == before) {
          drums = DrumFamily(
            id: id!,
            name: drumName!,
            color: color!,
            kits: List.unmodifiable(kits),
            image: '$instrumentPicturesDir$drumImage',
          );
        }
      }
    }

    if (errors.isNotEmpty) throw MusicDataException(errors);
    return InstrumentLibrary(families: families, drums: drums);
  }

  static Instrument? _instrument(
    Object? entry,
    String where,
    String familyId,
    int? gmFamily,
    String familyImage,
    List<String> errors,
    void Function(String? id, String where) checkUnique,
  ) {
    if (entry is! YamlMap) {
      errors.add('$where: an instrument must be a map');
      return null;
    }
    final before = errors.length;
    final id = readId(entry, where, errors);
    checkUnique(id, where);
    final name = readText(entry, 'name', where, errors);
    final image = _readImage(entry, where, errors, required: false);
    final program = readInt(entry, 'program', where, errors, min: 1, max: 128);
    if (program != null) {
      if (program == gunshotProgram) {
        errors.add('$where: the program $program (Gunshot) is not permitted');
      }
      if (gmFamily != null && (program - 1) ~/ 8 + 1 != gmFamily) {
        errors.add(
          '$where: the program $program is not in the GM family $gmFamily',
        );
      }
    }
    int? low;
    int? high;
    final range = entry['range'];
    if (range is! YamlList ||
        range.length != 2 ||
        range.any((v) => v is! int || v < 0 || v > 127)) {
      errors.add('$where: "range" must be [low, high], MIDI notes 0 to 127');
    } else {
      low = range[0] as int;
      high = range[1] as int;
      if (high - low < minInstrumentSpan) {
        errors.add(
          '$where: the range must be $minInstrumentSpan semitones or more',
        );
      }
    }
    if (errors.length != before) return null;
    return Instrument(
      id: id!,
      name: name!,
      familyId: familyId,
      program: program!,
      low: low!,
      high: high!,
      image: image == null ? familyImage : '$instrumentPicturesDir$image',
    );
  }
}
