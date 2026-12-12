import 'dart:io';

import 'package:anastasia/core/store/peek_config.dart';
import 'package:anastasia/core/store/store_catalog.dart';

/// Loads the store catalog of the repository from the files (not the
/// assets). Each image must be a file.
StoreCatalog loadStoreCatalogFiles() {
  final files =
      Directory('store/items')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.yaml'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  return StoreCatalog.parse([
    for (final f in files) StoreSource(f.path, f.readAsStringSync()),
  ], assetExists: (path) => File(path).existsSync());
}

/// Loads the peek settings of the repository from the file.
PeekConfig loadPeekConfigFile() =>
    PeekConfig.parse(File('store/peek.yaml').readAsStringSync());
