import 'package:flutter/services.dart';

import 'peek_config.dart';
import 'store_catalog.dart';

/// The asset folder of the store items (see `pubspec.yaml`).
const String storeItemsAssetDir = 'store/items/';

/// The asset of the peek settings.
const String peekConfigAsset = 'store/peek.yaml';

/// Loads the store catalog from the app assets.
///
/// The function finds each YAML file in [storeItemsAssetDir], so a new data
/// file needs no code change. Each image must be an asset. Throws a
/// [StoreCatalogException] if the data is not valid.
Future<StoreCatalog> loadStoreCatalogFromAssets([AssetBundle? bundle]) async {
  final assets = bundle ?? rootBundle;
  final manifest = await AssetManifest.loadFromAssetBundle(assets);
  final all = manifest.listAssets().toSet();
  final files =
      all
          .where((p) => p.startsWith(storeItemsAssetDir) && p.endsWith('.yaml'))
          .toList()
        ..sort();
  return StoreCatalog.parse([
    for (final path in files) StoreSource(path, await assets.loadString(path)),
  ], assetExists: all.contains);
}

/// Loads the peek settings from the app assets.
Future<PeekConfig> loadPeekConfigFromAssets([AssetBundle? bundle]) async =>
    PeekConfig.parse(await (bundle ?? rootBundle).loadString(peekConfigAsset));
