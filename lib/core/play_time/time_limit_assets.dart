import 'package:flutter/services.dart';

import 'time_limit_config.dart';

/// The asset path of the soft time limit data (see `pubspec.yaml`).
const String timeLimitAsset = 'curriculum/time_limit.yaml';

/// Loads the data of the soft time limit from the app assets.
///
/// Throws a [FormatException] if the data is not valid.
Future<TimeLimitConfig> loadTimeLimitFromAssets([AssetBundle? bundle]) async {
  final text = await (bundle ?? rootBundle).loadString(timeLimitAsset);
  return TimeLimitConfig.parse(text, name: timeLimitAsset);
}
