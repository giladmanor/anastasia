import 'dart:io';

import 'package:anastasia/core/adapt/adaptation_config.dart';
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

/// Loads the adaptation thresholds of the repository from the file.
AdaptationConfig loadAdaptationFile() => AdaptationConfig.parse(
  File('curriculum/adaptation.yaml').readAsStringSync(),
  name: 'curriculum/adaptation.yaml',
);
