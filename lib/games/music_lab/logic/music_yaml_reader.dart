/// A small helper that reads the YAML data of a module of the music lab.
/// Pure Dart.
///
/// Each read adds an error to [MusicYamlReader.errors] if the value is not
/// valid, and returns a safe default. Thus a parser finds all the errors in
/// one pass and throws them in one `MusicDataException`.
library;

import 'package:yaml/yaml.dart';

import 'music_data_errors.dart';
import 'tune.dart';

/// Reads the values of one YAML document and collects the errors.
class MusicYamlReader {
  MusicYamlReader(this.name);

  /// The file name for the error messages.
  final String name;
  final List<String> errors = [];

  static final YamlMap _empty = YamlMap();

  /// Loads the document. Returns an empty map if it is not valid.
  YamlMap load(String text) => loadMusicYaml(text, name, errors) ?? _empty;

  /// Throws a [MusicDataException] if there are errors.
  void check() {
    if (errors.isNotEmpty) throw MusicDataException(errors);
  }

  void error(String where, String message) =>
      errors.add('$name, $where: $message');

  /// Reads a map. Adds an error and returns an empty map if it is missing.
  YamlMap map(YamlMap m, String key, String where) {
    final value = m[key];
    if (value is YamlMap) return value;
    error(where, '"$key" must be a map');
    return _empty;
  }

  /// Reads a whole number from [min] to [max].
  int integer(
    YamlMap m,
    String key,
    String where, {
    int min = 0,
    int max = 1000,
  }) {
    final value = m[key];
    if (value is int && value >= min && value <= max) return value;
    error(where, '"$key" must be a whole number from $min to $max');
    return min;
  }

  /// Reads a number from [min] to [max].
  double number(
    YamlMap m,
    String key,
    String where, {
    double min = 0,
    double max = 1000,
  }) {
    final value = m[key];
    if (value is num && value >= min && value <= max) return value.toDouble();
    error(where, '"$key" must be a number from $min to $max');
    return min;
  }

  /// Reads a MIDI key or a velocity (0 to 127).
  int midi(YamlMap m, String key, String where) =>
      integer(m, key, where, max: 127);

  /// Reads a non-empty text.
  String text(YamlMap m, String key, String where) {
    final value = m[key];
    if (value is String && value.trim().isNotEmpty) return value.trim();
    error(where, '"$key" must be a text');
    return '';
  }

  /// Reads a list of whole numbers from [min] to [max], with at least
  /// [minLength] items.
  List<int> ints(
    YamlMap m,
    String key,
    String where, {
    int min = 0,
    int max = 1000,
    int minLength = 1,
  }) => intsOf(
    m[key],
    '$where, "$key"',
    min: min,
    max: max,
    minLength: minLength,
  );

  /// Reads [value] as a list of whole numbers.
  List<int> intsOf(
    Object? value,
    String where, {
    int min = 0,
    int max = 1000,
    int minLength = 1,
  }) {
    if (value is YamlList &&
        value.length >= minLength &&
        value.every((v) => v is int && v >= min && v <= max)) {
      return [for (final v in value) v as int];
    }
    errors.add(
      '$name, $where: must be a list of at least $minLength whole numbers '
      'from $min to $max',
    );
    return const [];
  }

  /// Reads a list of MIDI keys.
  List<int> keys(YamlMap m, String key, String where, {int minLength = 1}) =>
      ints(m, key, where, max: 127, minLength: minLength);

  /// Reads a list of IDs.
  List<String> ids(YamlMap m, String key, String where, {int minLength = 1}) {
    final value = m[key];
    if (value is YamlList &&
        value.length >= minLength &&
        value.every((v) => v is String && musicIdPattern.hasMatch(v))) {
      return [for (final v in value) v as String];
    }
    error(where, '"$key" must be a list of at least $minLength IDs');
    return const [];
  }

  /// Reads a list of maps.
  List<YamlMap> maps(YamlMap m, String key, String where, {int minLength = 1}) {
    final value = m[key];
    if (value is YamlList &&
        value.length >= minLength &&
        value.every((v) => v is YamlMap)) {
      return [for (final v in value) v as YamlMap];
    }
    error(where, '"$key" must be a list of at least $minLength maps');
    return const [];
  }

  /// Reads a tune: a list of `[key, eighths]` pairs.
  Tune tune(YamlMap m, String key, String where, {int minLength = 1}) =>
      tuneOf(m[key], '$where, "$key"', minLength: minLength);

  /// Reads [value] as a tune.
  Tune tuneOf(Object? value, String where, {int minLength = 1}) {
    if (value is YamlList && value.length >= minLength) {
      final notes = <MusicNote>[];
      for (final item in value) {
        if (item is YamlList &&
            item.length == 2 &&
            item[0] is int &&
            item[1] is int &&
            (item[0] as int) >= 0 &&
            (item[0] as int) <= 127 &&
            (item[1] as int) >= 1 &&
            (item[1] as int) <= 16) {
          notes.add(MusicNote(item[0] as int, item[1] as int));
        } else {
          notes.clear();
          break;
        }
      }
      if (notes.isNotEmpty) return notes;
    }
    errors.add(
      '$name, $where: must be a list of at least $minLength notes '
      '[key 0-127, eighths 1-16]',
    );
    return const [];
  }

  /// Reads a list of tunes.
  List<Tune> tunes(YamlMap m, String key, String where, {int minLength = 1}) {
    final value = m[key];
    if (value is! YamlList || value.length < minLength) {
      error(where, '"$key" must be a list of at least $minLength tunes');
      return const [];
    }
    return [
      for (var i = 0; i < value.length; i++)
        tuneOf(value[i], '$where, "$key" ${i + 1}'),
    ];
  }

  /// Reads the ID of a map item.
  String id(YamlMap m, String where) {
    final value = m['id'];
    if (value is String && musicIdPattern.hasMatch(value)) return value;
    error(where, '"id" must be a lower-case ID (a-z, 0-9, _)');
    return '';
  }

  /// Reads a color `#RRGGBB` as ARGB.
  int color(YamlMap m, String where) =>
      readColor(m, '$name, $where', errors) ?? 0xFFFFFFFF;
}
