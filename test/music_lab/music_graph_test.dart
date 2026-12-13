import 'package:anastasia/games/music_lab/logic/music_data_errors.dart';
import 'package:anastasia/games/music_lab/logic/music_graph.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/music_files.dart';

List<String> errorsOf(String text) {
  try {
    MusicGraph.parse(text);
  } on MusicDataException catch (e) {
    return e.errors;
  }
  fail('the data is valid');
}

String module(String id, {String requires = '[]', String extra = ''}) =>
    '''
  - id: $id
    name: $id
    order: 1
    color: "#AABBCC"
    requires: $requires
$extra''';

void main() {
  final graph = loadMusicLabFiles().graph;
  List<String> ids(Iterable<MusicModule> modules) => [
    for (final m in modules) m.id,
  ];

  group('The learning graph of the repository', () {
    test('has the 7 modules and the capstone in the menu order', () {
      expect(ids(graph.modules), [
        'pitch',
        'rhythm',
        'timbre',
        'dynamics',
        'melody',
        'harmony',
        'form',
        'capstone',
      ]);
      expect(graph.module('pitch').built, isTrue);
      expect(graph.module('form').recommended, ['rhythm']);
    });

    test('a new child can play the four roots, the rest is locked', () {
      final states = {
        for (final m in graph.modules) m.id: graph.stateOf(m.id, {}),
      };
      for (final id in ['pitch', 'rhythm', 'timbre', 'dynamics']) {
        expect(states[id], ModuleState.available, reason: id);
      }
      for (final id in ['melody', 'harmony', 'form', 'capstone']) {
        expect(states[id], ModuleState.locked, reason: id);
      }
      expect(ids(graph.missingParents('melody', {})), ['pitch', 'rhythm']);
      expect(ids(graph.missingParents('melody', {'pitch'})), ['rhythm']);
    });

    test('a module unlocks when all its solid parents are mastered', () {
      expect(graph.stateOf('melody', {'pitch'}), ModuleState.locked);
      expect(
        graph.stateOf('melody', {'pitch', 'rhythm'}),
        ModuleState.available,
      );
      expect(graph.stateOf('pitch', {'pitch'}), ModuleState.mastered);
      // A recommended parent does not lock the module.
      expect(
        graph.stateOf('form', {'pitch', 'rhythm', 'melody'}),
        ModuleState.available,
      );
      final allButCapstone = {
        'pitch',
        'rhythm',
        'melody',
        'harmony',
        'form',
        'timbre',
      };
      expect(ids(graph.missingParents('capstone', allButCapstone)), [
        'dynamics',
      ]);
      expect(
        graph.stateOf('capstone', {...allButCapstone, 'dynamics'}),
        ModuleState.available,
      );
    });

    test('the suggestions follow the graph', () {
      expect(ids(graph.suggestions({})), ['pitch', 'rhythm']);
      expect(ids(graph.suggestions({'pitch'})), ['rhythm']);
      expect(ids(graph.suggestions({'pitch', 'rhythm'})), ['melody']);
      expect(ids(graph.suggestions({'pitch', 'rhythm', 'melody'})), [
        'harmony',
        'form',
      ]);
      // With no new branch, the roots that are left come next.
      expect(
        ids(
          graph.suggestions({'pitch', 'rhythm', 'melody', 'harmony', 'form'}),
        ),
        ['timbre', 'dynamics'],
      );
      final all = {for (final m in graph.modules) m.id};
      expect(graph.suggestions(all), isEmpty);
      expect(ids(graph.suggestions(all..remove('capstone'))), ['capstone']);
    });
  });

  group('MusicGraph.parse', () {
    test(
      'finds unknown parents, a loop, the module itself, and duplicates',
      () {
        final errors = errorsOf('''
modules:
${module('a', requires: '[c]')}
${module('b', requires: '[a]')}
${module('c', requires: '[b]', extra: '    recommended: [zz]\n')}
${module('d', requires: '[d]')}
${module('a')}
''');
        expect(errors, contains(contains('names an unknown "zz"')));
        expect(errors, contains(contains('make a loop')));
        expect(errors, contains(contains('names the module itself')));
        expect(errors, contains(contains('the ID "a" is also in')));
      },
    );

    test('needs one module with no solid parents', () {
      final errors = errorsOf('''
modules:
${module('a', requires: '[b]')}
${module('b', requires: '[a]')}
''');
      expect(errors, contains(contains('at least one module')));
    });

    test('checks the fields of each module', () {
      final errors = errorsOf('''
modules:
  - id: a
    name: ""
    order: x
    color: red
    requires: [1]
    built: yes please
''');
      expect(errors, contains(contains('"name" must be a text')));
      expect(errors, contains(contains('"order" must be a whole number')));
      expect(errors, contains(contains('"color" must be a color')));
      expect(errors, contains(contains('"requires" must be a list of IDs')));
      expect(errors, contains(contains('"built" must be true or false')));
    });

    test('an unknown module ID is an error', () {
      expect(() => graph.module('nothing'), throwsArgumentError);
    });
  });
}
