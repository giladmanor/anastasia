import 'package:flutter/services.dart';

import 'adaptation_config.dart';

/// The asset path of the adaptation thresholds (see `pubspec.yaml`).
const String adaptationAsset = 'curriculum/adaptation.yaml';

/// Loads the adaptation thresholds from the app assets.
///
/// Throws a [FormatException] if the data is not valid.
Future<AdaptationConfig> loadAdaptationFromAssets([AssetBundle? bundle]) async {
  final text = await (bundle ?? rootBundle).loadString(adaptationAsset);
  return AdaptationConfig.parse(text, name: adaptationAsset);
}
