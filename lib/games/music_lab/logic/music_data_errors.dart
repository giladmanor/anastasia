/// Shared parts of the parsers of the music lab data. Pure Dart.
library;

import 'package:yaml/yaml.dart';

/// One or more errors in the data of the music lab.
class MusicDataException implements Exception {
  MusicDataException(this.errors);

  final List<String> errors;

  @override
  String toString() => 'MusicDataException:\n  ${errors.join('\n  ')}';
}

/// The pattern of an ID: lower-case letters, digits, and `_`.
final RegExp musicIdPattern = RegExp(r'^[a-z][a-z0-9_]*$');

final RegExp _colorPattern = RegExp(r'^#[0-9a-fA-F]{6}$');

/// Loads a YAML document. Adds an error and returns null if the text is not
/// valid YAML or the document is not a map.
YamlMap? loadMusicYaml(String text, String name, List<String> errors) {
  Object? doc;
  try {
    doc = loadYaml(text);
  } on YamlException catch (error) {
    errors.add('$name: not valid YAML: ${error.message}');
    return null;
  }
  if (doc is! YamlMap) {
    errors.add('$name: the file must be a map');
    return null;
  }
  return doc;
}

/// Reads a non-empty text. Adds an error if the value is not valid.
String? readText(YamlMap map, String key, String where, List<String> errors) {
  final value = map[key];
  if (value is! String || value.trim().isEmpty) {
    errors.add('$where: "$key" must be a text');
    return null;
  }
  return value.trim();
}

/// Reads an ID. Adds an error if the value is not valid.
String? readId(YamlMap map, String where, List<String> errors) {
  final value = map['id'];
  if (value is! String || !musicIdPattern.hasMatch(value)) {
    errors.add('$where: "id" must be a lower-case ID (a-z, 0-9, _)');
    return null;
  }
  return value;
}

/// Reads a whole number from [min] to [max]. Adds an error if the value is
/// not valid.
int? readInt(
  YamlMap map,
  String key,
  String where,
  List<String> errors, {
  int min = 0,
  int max = 1 << 30,
}) {
  final value = map[key];
  if (value is! int || value < min || value > max) {
    errors.add('$where: "$key" must be a whole number from $min to $max');
    return null;
  }
  return value;
}

/// Reads a color `#RRGGBB` as an ARGB value with full opacity. Adds an error
/// if the value is not valid.
int? readColor(YamlMap map, String where, List<String> errors) {
  final value = map['color'];
  if (value is! String || !_colorPattern.hasMatch(value)) {
    errors.add('$where: "color" must be a color "#RRGGBB"');
    return null;
  }
  return 0xFF000000 | int.parse(value.substring(1), radix: 16);
}

/// Reads an optional list of IDs. Adds an error if the value is not valid.
List<String>? readIdList(
  YamlMap map,
  String key,
  String where,
  List<String> errors,
) {
  final value = map[key];
  if (value == null) return const [];
  if (value is! YamlList ||
      value.any((v) => v is! String || !musicIdPattern.hasMatch(v))) {
    errors.add('$where: "$key" must be a list of IDs');
    return null;
  }
  return [for (final v in value) v as String];
}
