import 'dart:io';

import 'package:anastasia/core/curriculum/curriculum.dart';

/// Reads the YAML files of a folder as curriculum sources.
List<CurriculumSource> readSources(String dir) {
  final files =
      Directory(dir)
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.yaml'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  return [
    for (final f in files) CurriculumSource(f.path, f.readAsStringSync()),
  ];
}

/// Loads the curriculum of the repository from the files (not the assets).
Curriculum loadCurriculumFiles() => Curriculum.parse(
  skillSources: readSources('curriculum/skills'),
  levelSources: readSources('curriculum/levels'),
);
