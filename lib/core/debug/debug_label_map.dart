import 'dart:convert';

import 'package:yaml/yaml.dart';

/// The source of a text on screen, for the UI debug labels.
class DebugLabel {
  const DebugLabel(this.source, {this.english});

  /// The ARB key (for example `musicLabTitle`), or the YAML file and path of
  /// a data text (for example `modules.yaml:pitch.name`).
  final String source;

  /// A short English form of the text (from `app_en.arb`), or null.
  ///
  /// A `select` gives its `other` case. A placeholder stays as `{name}`.
  final String? english;

  @override
  String toString() => english == null ? source : '$source · $english';
}

/// Finds the source of a text on screen (the UI debug labels): an ARB key or
/// a YAML data path.
///
/// The map changes each ARB value to a pattern. A placeholder (`{name}`)
/// matches any text. A `select` or a `plural` matches each of its cases. Thus
/// a [ChildText] string matches in the male form and in the female form.
///
/// A data text (for example a module name in a YAML file) must match the
/// whole text. An ARB value has priority over a data text.
///
/// The map is pure Dart. It keeps the result of each text, so a second lookup
/// of the same text is cheap.
class DebugLabelMap {
  DebugLabelMap._(this._entries, this._english, this._data);

  /// Makes the map from the contents of ARB files (JSON).
  ///
  /// [arbSources] are the ARB files to match, for example `app_he.arb` and
  /// `app_en.arb`. [englishSource] gives the short English text of each key.
  ///
  /// [dataSources] are YAML files: the file name (for example
  /// `modules.yaml`) and the contents. See [yamlTexts] for the paths.
  factory DebugLabelMap.fromArb(
    Iterable<String> arbSources, {
    String? englishSource,
    Map<String, String> dataSources = const {},
  }) {
    final entries = <_Entry>[];
    for (final source in arbSources) {
      final arb = jsonDecode(source) as Map<String, dynamic>;
      arb.forEach((key, value) {
        if (key.startsWith('@') || value is! String) return;
        final entry = _Entry.of(key, value);
        if (entry != null) entries.add(entry);
      });
    }
    // The most specific pattern (the most literal text) comes first.
    entries.sort((a, b) => b.literalLength.compareTo(a.literalLength));

    final english = <String, String>{};
    if (englishSource != null) {
      final arb = jsonDecode(englishSource) as Map<String, dynamic>;
      arb.forEach((key, value) {
        if (key.startsWith('@') || value is! String) return;
        english[key] = _IcuParser(value).parse().map(_display).join().trim();
      });
    }
    final data = <String, String>{};
    dataSources.forEach((file, source) {
      yamlTexts(source).forEach((path, text) {
        data.putIfAbsent(_normal(text), () => '$file:$path');
      });
    });
    return DebugLabelMap._(entries, english, data);
  }

  /// Finds the texts in a YAML file that can show on screen.
  ///
  /// The result maps the path of each text to the text. A map key is a part
  /// of the path. An item of a list with an `id` gives its `id`, and the key
  /// of the list is not in the path. Thus the name of the module `pitch` in
  /// `modules: [{id: pitch, name: ...}]` has the path `pitch.name`. Other
  /// list items give their index, for example `tasks[2]`.
  ///
  /// A text must have a space or a character that is not ASCII. Thus IDs,
  /// colors, and asset paths are not in the result.
  static Map<String, String> yamlTexts(String source) {
    final result = <String, String>{};
    final Object? root;
    try {
      root = loadYaml(source);
    } on Exception {
      return result;
    }
    final textLike = RegExp(r'[^\x00-\x7F]| ');
    void visit(Object? node, String path) {
      if (node is YamlMap) {
        node.nodes.forEach((key, value) {
          final name = (key as YamlNode).value.toString();
          final child = value.value;
          final listOfIds =
              child is YamlList && child.isNotEmpty && child.every(_hasId);
          visit(child, listOfIds ? path : _join(path, name));
        });
      } else if (node is YamlList) {
        for (var i = 0; i < node.length; i++) {
          final item = node[i];
          visit(
            item,
            _hasId(item)
                ? _join(path, '${(item as YamlMap)['id']}')
                : '$path[$i]',
          );
        }
      } else if (node is String) {
        final text = node.trim();
        if (text.length >= 2 && textLike.hasMatch(text)) result[path] = text;
      }
    }

    visit(root, '');
    return result;
  }

  static bool _hasId(Object? node) => node is YamlMap && node['id'] != null;

  static String _join(String path, String name) =>
      path.isEmpty ? name : '$path.$name';

  static String _normal(String text) =>
      text.replaceAll(_bidiMarks, '').replaceAll(RegExp(r'\s+'), ' ').trim();

  final List<_Entry> _entries;
  final Map<String, String> _english;
  final Map<String, String> _data;
  final Map<String, DebugLabel?> _cache = {};

  /// The bidirectional control characters. The map ignores them.
  static final RegExp _bidiMarks = RegExp(
    '[\\u200e\\u200f\\u202a-\\u202e\\u2066-\\u2069]',
  );

  /// The end of a sentence before the next sentence, or a ` · ` separator.
  static final RegExp _sentenceEnd = RegExp(r'(?<=[.!?])\s+|\s+·\s+');

  /// The source of one part of a joined text, or null.
  DebugLabel? _single(String text) {
    for (final entry in _entries) {
      if (entry.pattern.hasMatch(text)) return DebugLabel(entry.key);
    }
    final data = _data[_normal(text)];
    return data == null ? null : DebugLabel(data);
  }

  /// Returns the source of [text], or null if no ARB value and no data text
  /// gives [text].
  DebugLabel? lookup(String text) {
    if (_cache.containsKey(text)) return _cache[text];
    final clean = text.replaceAll(_bidiMarks, '').trim();
    DebugLabel? result;
    if (clean.isNotEmpty) {
      for (final entry in _entries) {
        if (entry.pattern.hasMatch(clean)) {
          result = DebugLabel(entry.key, english: _english[entry.key]);
          break;
        }
      }
      if (result == null) {
        final data = _data[_normal(clean)];
        if (data != null) result = DebugLabel(data);
      }
      // A text can join two or more sentences from the ARB files, for
      // example "<message> <hint>", or two texts with ` · ` between them.
      // Then the source is `keyA+keyB`.
      if (result == null) {
        final parts = clean.split(_sentenceEnd);
        if (parts.length > 1) {
          final sources = <String>[];
          for (final part in parts) {
            final label = _single(part);
            if (label == null) break;
            sources.add(label.source);
          }
          if (sources.length == parts.length) {
            result = DebugLabel(sources.join('+'));
          }
        }
      }
    }
    if (_cache.length > 2000) _cache.clear();
    return _cache[text] = result;
  }

  /// The English form of a node: the `other` case and `{name}` placeholders.
  static String _display(_Node node) => switch (node) {
    _Literal(:final text) => text,
    _Placeholder(:final name) => '{$name}',
    _Choice(:final cases) =>
      (cases['other'] ?? cases.values.first).map(_display).join(),
  };
}

class _Entry {
  _Entry(this.key, this.pattern, this.literalLength);

  final String key;
  final RegExp pattern;

  /// The number of literal characters (not spaces) in the shortest case.
  final int literalLength;

  /// Makes the entry of an ARB value, or null if the value has too little
  /// literal text to identify it (for example `{name}`).
  static _Entry? of(String key, String value) {
    final nodes = _IcuParser(value).parse();
    final literal = _literalLength(nodes);
    if (literal < 2) return null;
    final body = nodes.map(_regex).join();
    return _Entry(key, RegExp('^$body\$'), literal);
  }

  static int _literalLength(List<_Node> nodes) {
    var length = 0;
    for (final node in nodes) {
      length += switch (node) {
        _Literal(:final text) => text.replaceAll(RegExp(r'\s'), '').length,
        _Placeholder() => 0,
        _Choice(:final cases) =>
          cases.values
              .map(_literalLength)
              .fold<int>(1 << 30, (a, b) => a < b ? a : b),
      };
    }
    return length;
  }

  static String _regex(_Node node) => switch (node) {
    // A space in the ARB value can be a line break on screen.
    _Literal(:final text) =>
      text.trim().isEmpty
          ? r'\s*'
          : text.split(RegExp(r'\s+')).map(RegExp.escape).join(r'\s+'),
    _Placeholder() => r'[\s\S]+?',
    _Choice(:final cases, :final plural) =>
      '(?:${cases.values.map((nodes) {
        final body = nodes.map(_regex).join();
        return plural ? body.replaceAll('#', r'[\d.,]+') : body;
      }).join('|')})',
  };
}

sealed class _Node {}

class _Literal extends _Node {
  _Literal(this.text);
  final String text;
}

class _Placeholder extends _Node {
  _Placeholder(this.name);
  final String name;
}

class _Choice extends _Node {
  _Choice(this.cases, {required this.plural});
  final Map<String, List<_Node>> cases;
  final bool plural;
}

/// A small parser for the ICU message format of the ARB files.
///
/// It reads literal text, placeholders (`{name}`), and `select` and `plural`
/// with cases. An apostrophe is a literal character (gen-l10n with no
/// escaping). If the value is not valid, the rest of it is literal text.
class _IcuParser {
  _IcuParser(this.source);

  final String source;
  int _pos = 0;

  List<_Node> parse() {
    try {
      final nodes = _nodes();
      if (_pos < source.length) nodes.add(_Literal(source.substring(_pos)));
      return nodes;
    } on FormatException {
      return [_Literal(source)];
    }
  }

  /// Reads nodes until a `}` that closes a case, or the end.
  List<_Node> _nodes() {
    final nodes = <_Node>[];
    final literal = StringBuffer();
    void flush() {
      if (literal.isNotEmpty) nodes.add(_Literal(literal.toString()));
      literal.clear();
    }

    while (_pos < source.length) {
      final char = source[_pos];
      if (char == '}') break;
      if (char == '{') {
        flush();
        nodes.add(_argument());
      } else {
        literal.write(char);
        _pos++;
      }
    }
    flush();
    return nodes;
  }

  _Node _argument() {
    _pos++; // {
    final name = _until(const {',', '}'}).trim();
    if (_take() == '}') return _Placeholder(name);
    final type = _until(const {',', '}'}).trim();
    if (_take() == '}') return _Placeholder(name);
    final cases = <String, List<_Node>>{};
    while (true) {
      _skipSpaces();
      if (_pos >= source.length) throw const FormatException('end');
      if (source[_pos] == '}') {
        _pos++;
        break;
      }
      final caseKey = _until(const {'{'}).trim();
      _pos++; // {
      cases[caseKey] = _nodes();
      if (_take() != '}') throw const FormatException('case');
    }
    if (cases.isEmpty) return _Placeholder(name);
    return _Choice(cases, plural: type == 'plural');
  }

  String _until(Set<String> stops) {
    final start = _pos;
    while (_pos < source.length && !stops.contains(source[_pos])) {
      _pos++;
    }
    if (_pos >= source.length) throw const FormatException('end');
    return source.substring(start, _pos);
  }

  String _take() {
    if (_pos >= source.length) throw const FormatException('end');
    return source[_pos++];
  }

  void _skipSpaces() {
    while (_pos < source.length && source[_pos].trim().isEmpty) {
      _pos++;
    }
  }
}
