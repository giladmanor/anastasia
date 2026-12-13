import 'dart:io';

import 'package:anastasia/core/debug/repo_widget_names.dart';
import 'package:flutter_test/flutter_test.dart';

const bool update = bool.fromEnvironment('UPDATE_REPO_WIDGETS');
const String listFile = 'lib/core/debug/repo_widget_names.dart';

/// The base classes of a widget in the framework.
const Set<String> widgetBases = {
  'StatelessWidget',
  'StatefulWidget',
  'InheritedWidget',
  'InheritedNotifier',
  'InheritedModel',
  'ProxyWidget',
  'LeafRenderObjectWidget',
  'SingleChildRenderObjectWidget',
  'MultiChildRenderObjectWidget',
  'RenderObjectWidget',
};

/// Finds the widget classes in lib/ (not the generated lib/l10n/).
Set<String> scanWidgetNames() {
  final declaration = RegExp(
    r'^(?:abstract |final |base |sealed |interface )*class (\w+)'
    r'(?:<[^{]*?>)?\s+extends\s+(\w+)',
    multiLine: true,
  );
  final supers = <String, String>{};
  for (final entity in Directory('lib').listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    if (entity.path.startsWith('lib/l10n/')) continue;
    for (final match in declaration.allMatches(entity.readAsStringSync())) {
      supers[match.group(1)!] = match.group(2)!;
    }
  }
  final names = <String>{};
  var changed = true;
  while (changed) {
    changed = false;
    supers.forEach((name, parent) {
      if (names.contains(name)) return;
      if (widgetBases.contains(parent) || names.contains(parent)) {
        names.add(name);
        changed = true;
      }
    });
  }
  return names;
}

String render(Set<String> names) {
  final sorted = names.toList()..sort();
  final buffer = StringBuffer()
    ..writeln(
      '// The names of the widget classes of this repository (lib/). The UI '
      'debug',
    )
    ..writeln('// labels use a name from this list as the anchor of a tag ID.')
    ..writeln('//')
    ..writeln(
      '// This file is generated. Do not edit it. To make it again, run:',
    )
    ..writeln('//   flutter test test/debug/repo_widget_names_test.dart \\')
    ..writeln('//     --dart-define=UPDATE_REPO_WIDGETS=true')
    ..writeln()
    ..writeln('/// The names of the widget classes in lib/.')
    ..writeln('const Set<String> repoWidgetNames = {');
  for (final name in sorted) {
    buffer.writeln("  '$name',");
  }
  buffer.writeln('};');
  return buffer.toString();
}

void main() {
  test('The list of the widget classes of lib/ is current', () {
    final names = scanWidgetNames();
    if (update) {
      File(listFile).writeAsStringSync(render(names));
      return;
    }
    expect(
      repoWidgetNames,
      names,
      reason:
          'A widget class was added or removed. Run: flutter test '
          'test/debug/repo_widget_names_test.dart '
          '--dart-define=UPDATE_REPO_WIDGETS=true',
    );
  });
}
