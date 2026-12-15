import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'debug_label_map.dart';
import 'debug_labels_store.dart';

/// Loads the [DebugLabelMap].
typedef DebugLabelMapLoader = Future<DebugLabelMap> Function();

/// The ARB files in the assets. The UI debug labels use them.
const String hebrewArbAsset = 'l10n/app_he.arb';
const String englishArbAsset = 'l10n/app_en.arb';

/// Loads the [DebugLabelMap] from the ARB files and the YAML data files in
/// the assets.
Future<DebugLabelMap> loadDebugLabelMapFromAssets() async {
  final hebrew = await rootBundle.loadString(hebrewArbAsset);
  final english = await rootBundle.loadString(englishArbAsset);
  final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
  final data = <String, String>{};
  for (final asset in manifest.listAssets()) {
    if (!asset.endsWith('.yaml')) continue;
    data[asset.split('/').last] = await rootBundle.loadString(asset);
  }
  return DebugLabelMap.fromArb(
    [hebrew, english],
    englishSource: english,
    dataSources: data,
  );
}

/// The state of the UI debug labels mode.
///
/// When the mode is on, each text on screen gets a small magenta dot. A tap
/// on the dot copies the ID of the text (see `DebugLabelsOverlay`). The parent
/// turns the mode on in the settings, or with Cmd+Shift+D (Ctrl+Shift+D) on a
/// keyboard.
///
/// The controller loads the [DebugLabelMap] only when the mode is on.
class DebugLabelsController extends ChangeNotifier {
  DebugLabelsController({DebugLabelsStore? store, DebugLabelMapLoader? loadMap})
    : _store = store ?? const SharedPreferencesDebugLabelsStore(),
      _loadMap = loadMap ?? loadDebugLabelMapFromAssets;

  final DebugLabelsStore _store;
  final DebugLabelMapLoader _loadMap;
  Future<DebugLabelMap>? _mapLoad;
  bool _disposed = false;

  /// True if the mode is on.
  bool get enabled => _enabled;
  bool _enabled = false;

  /// The map of the ARB keys. It is null until the mode is on and the map
  /// is loaded.
  DebugLabelMap? get map => _map;
  DebugLabelMap? _map;

  /// Reads the saved value.
  Future<void> load() async {
    bool value;
    try {
      value = await _store.load();
    } catch (error) {
      debugPrint('[debug_labels] cannot read the switch: $error');
      value = false;
    }
    if (_disposed) return;
    if (value) await _setEnabled(true, save: false);
  }

  /// Turns the mode on or off, and saves the value.
  Future<void> setEnabled(bool value) => _setEnabled(value, save: true);

  /// Turns the mode on if it is off, and off if it is on.
  Future<void> toggle() => setEnabled(!_enabled);

  Future<void> _setEnabled(bool value, {required bool save}) async {
    if (_enabled != value) {
      _enabled = value;
      notifyListeners();
    }
    if (save) {
      try {
        await _store.save(value);
      } catch (error) {
        debugPrint('[debug_labels] cannot save the switch: $error');
      }
    }
    if (value && _map == null) {
      try {
        final map = await (_mapLoad ??= _loadMap());
        if (_disposed) return;
        _map = map;
        notifyListeners();
      } catch (error) {
        debugPrint('[debug_labels] cannot load the ARB files: $error');
        _mapLoad = null;
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Gives the [DebugLabelsController] to the widgets below it.
class DebugLabelsScope extends InheritedNotifier<DebugLabelsController> {
  const DebugLabelsScope({
    super.key,
    required DebugLabelsController controller,
    required super.child,
  }) : super(notifier: controller);

  /// The controller, or null if there is no scope (for example in a test).
  static DebugLabelsController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DebugLabelsScope>()?.notifier;
}
