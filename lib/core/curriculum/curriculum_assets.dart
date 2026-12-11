import 'package:flutter/services.dart';

import 'curriculum.dart';

/// The asset folders of the curriculum data (see `pubspec.yaml`).
const String skillsAssetDir = 'curriculum/skills/';
const String levelsAssetDir = 'curriculum/levels/';

/// Loads the curriculum from the app assets.
///
/// The function finds each YAML file in the asset folders, so a new data file
/// needs no code change. Throws a [CurriculumException] if the data is not
/// valid.
Future<Curriculum> loadCurriculumFromAssets([AssetBundle? bundle]) async {
  final assets = bundle ?? rootBundle;
  final manifest = await AssetManifest.loadFromAssetBundle(assets);
  final files = manifest.listAssets().where((p) => p.endsWith('.yaml'));

  Future<List<CurriculumSource>> read(String dir) async => [
    for (final path in files.where((p) => p.startsWith(dir)))
      CurriculumSource(path, await assets.loadString(path)),
  ];

  return Curriculum.parse(
    skillSources: await read(skillsAssetDir),
    levelSources: await read(levelsAssetDir),
  );
}
