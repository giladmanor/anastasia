/// The modules of the music lab and the learning graph (brief, section
/// 13.2.3). Pure Dart.
///
/// The data is in `curriculum/music/modules.yaml`. [MusicGraph.parse]
/// validates the data and gives all the errors in one [MusicDataException].
/// The graph gives the state of each module and the next suggestion.
library;

import 'package:yaml/yaml.dart';

import 'music_data_errors.dart';

/// One module of the music lab.
class MusicModule {
  const MusicModule({
    required this.id,
    required this.name,
    required this.order,
    required this.color,
    this.requires = const [],
    this.recommended = const [],
    this.suggestedFirst = false,
    this.built = false,
  });

  final String id;

  /// The Hebrew name. The voice speaks it.
  final String name;

  /// The place of the tile in the menu, the smallest first.
  final int order;

  /// The color of the felt tile (ARGB).
  final int color;

  /// The solid parents. The module unlocks when all of them are mastered.
  final List<String> requires;

  /// The dashed parents. They do not lock the module.
  final List<String> recommended;

  /// True if the module is a good first module for a new child.
  final bool suggestedFirst;

  /// True if the module has activities. Other modules show "coming soon".
  final bool built;
}

/// The state of a module for one child.
enum ModuleState {
  /// The child mastered the module.
  mastered,

  /// All the solid parents are mastered. The child can play.
  available,

  /// One or more solid parents are not mastered.
  locked,
}

/// The modules and their links.
class MusicGraph {
  MusicGraph(List<MusicModule> modules)
    : modules = List.unmodifiable(
        [...modules]..sort((a, b) {
          final byOrder = a.order.compareTo(b.order);
          return byOrder != 0 ? byOrder : a.id.compareTo(b.id);
        }),
      );

  /// The modules in the menu order.
  final List<MusicModule> modules;

  /// Returns the module with [id]. Throws an [ArgumentError] if there is no
  /// such module.
  MusicModule module(String id) => modules.firstWhere(
    (m) => m.id == id,
    orElse: () => throw ArgumentError.value(id, 'id', 'no such module'),
  );

  /// The state of the module [id], for the set of [mastered] module IDs.
  ModuleState stateOf(String id, Set<String> mastered) {
    if (mastered.contains(id)) return ModuleState.mastered;
    return missingParents(id, mastered).isEmpty
        ? ModuleState.available
        : ModuleState.locked;
  }

  /// The solid parents of the module [id] that are not mastered, in the
  /// menu order.
  List<MusicModule> missingParents(String id, Set<String> mastered) {
    final requires = module(id).requires;
    return [
      for (final m in modules)
        if (requires.contains(m.id) && !mastered.contains(m.id)) m,
    ];
  }

  /// The modules to suggest next, in the menu order. Empty if the child
  /// mastered all the modules.
  ///
  /// Only available modules that are not mastered are candidates. The
  /// best rank wins:
  ///
  /// 0. A module with solid parents (a new branch) whose recommended
  ///    parents are all mastered.
  /// 1. A good first module (`suggested_first`).
  /// 2. A module with solid parents and a recommended parent that is not
  ///    mastered.
  /// 3. All other modules.
  List<MusicModule> suggestions(Set<String> mastered) {
    int rank(MusicModule m) {
      final recommendedDone = m.recommended.every(mastered.contains);
      if (m.requires.isNotEmpty && recommendedDone) return 0;
      if (m.suggestedFirst) return 1;
      if (m.requires.isNotEmpty) return 2;
      return 3;
    }

    final candidates = [
      for (final m in modules)
        if (stateOf(m.id, mastered) == ModuleState.available) m,
    ];
    if (candidates.isEmpty) return const [];
    final best = candidates.map(rank).reduce((a, b) => a < b ? a : b);
    return [
      for (final m in candidates)
        if (rank(m) == best) m,
    ];
  }

  /// Parses and validates the module data. Throws a [MusicDataException]
  /// with all the errors that it finds.
  static MusicGraph parse(String text, {String name = 'modules.yaml'}) {
    final errors = <String>[];
    final doc = loadMusicYaml(text, name, errors);
    if (doc == null) throw MusicDataException(errors);
    final list = doc['modules'];
    if (list is! YamlList || list.isEmpty) {
      throw MusicDataException(['$name: the file must have a "modules" list']);
    }
    final modules = <MusicModule>[];
    final ids = <String, String>{};
    for (var i = 0; i < list.length; i++) {
      final where = '$name, module ${i + 1}';
      final entry = list[i];
      if (entry is! YamlMap) {
        errors.add('$where: a module must be a map');
        continue;
      }
      final before = errors.length;
      final id = readId(entry, where, errors);
      if (id != null && ids.containsKey(id)) {
        errors.add('$where: the ID "$id" is also in ${ids[id]}');
      }
      final moduleName = readText(entry, 'name', where, errors);
      final order = readInt(entry, 'order', where, errors);
      final color = readColor(entry, where, errors);
      final requires = readIdList(entry, 'requires', where, errors);
      final recommended = readIdList(entry, 'recommended', where, errors);
      final first = entry['suggested_first'] ?? false;
      final built = entry['built'] ?? false;
      if (first is! bool) {
        errors.add('$where: "suggested_first" must be true or false');
      }
      if (built is! bool) {
        errors.add('$where: "built" must be true or false');
      }
      if (errors.length != before) continue;
      ids[id!] = where;
      modules.add(
        MusicModule(
          id: id,
          name: moduleName!,
          order: order!,
          color: color!,
          requires: List.unmodifiable(requires!),
          recommended: List.unmodifiable(recommended!),
          suggestedFirst: first as bool,
          built: built as bool,
        ),
      );
    }

    // The links must name known modules, not the module itself.
    for (final m in modules) {
      for (final (key, parents) in [
        ('requires', m.requires),
        ('recommended', m.recommended),
      ]) {
        for (final parent in parents) {
          if (parent == m.id) {
            errors.add('$name, ${m.id}: "$key" names the module itself');
          } else if (!ids.containsKey(parent)) {
            errors.add('$name, ${m.id}: "$key" names an unknown "$parent"');
          }
        }
      }
    }
    if (modules.isNotEmpty && modules.every((m) => m.requires.isNotEmpty)) {
      errors.add('$name: at least one module must have no "requires"');
    }
    final cycle = _findCycle(modules);
    if (cycle != null) {
      errors.add('$name: the "requires" links make a loop: $cycle');
    }
    if (errors.isNotEmpty) throw MusicDataException(errors);
    return MusicGraph(modules);
  }

  /// Returns a text that shows a loop in the solid links, or null.
  static String? _findCycle(List<MusicModule> modules) {
    final byId = {for (final m in modules) m.id: m};
    final done = <String>{};
    final path = <String>[];
    String? visit(String id) {
      if (path.contains(id)) {
        return [...path.sublist(path.indexOf(id)), id].join(' -> ');
      }
      if (done.contains(id) || !byId.containsKey(id)) return null;
      path.add(id);
      for (final parent in byId[id]!.requires) {
        final found = visit(parent);
        if (found != null) return found;
      }
      path.removeLast();
      done.add(id);
      return null;
    }

    for (final m in modules) {
      final found = visit(m.id);
      if (found != null) return found;
    }
    return null;
  }
}
