import 'dart:io';

import 'package:anastasia/core/debug/debug_label_map.dart';

/// The YAML data files of the repository: the file name and the contents.
Map<String, String> repositoryDataFiles() => {
  for (final dir in ['curriculum', 'store'])
    for (final entity in Directory(dir).listSync(recursive: true))
      if (entity is File && entity.path.endsWith('.yaml'))
        entity.uri.pathSegments.last: entity.readAsStringSync(),
};

/// The map of the UI debug labels from the ARB files and the YAML files of
/// the repository (not the assets).
DebugLabelMap repositoryLabelMap() {
  final hebrew = File('l10n/app_he.arb').readAsStringSync();
  final english = File('l10n/app_en.arb').readAsStringSync();
  return DebugLabelMap.fromArb(
    [hebrew, english],
    englishSource: english,
    dataSources: repositoryDataFiles(),
  );
}
