import 'package:material_ui/material_ui.dart';

import 'peek_config.dart';
import 'store_assets.dart';
import 'store_catalog.dart';

/// The data of the star store: the catalog and the peek settings.
///
/// Each part loads at the first use, one time.
class StoreData {
  StoreData({
    required Future<StoreCatalog> Function() catalog,
    required Future<PeekConfig> Function() peek,
  }) : _loadCatalog = catalog,
       _loadPeek = peek;

  /// Loads the data from the app assets.
  factory StoreData.fromAssets() => StoreData(
    catalog: loadStoreCatalogFromAssets,
    peek: () => loadPeekConfigFromAssets().catchError((Object error) {
      // ignore: avoid_print
      print('[store] cannot read the peek settings: $error');
      return const PeekConfig();
    }),
  );

  /// Data that is ready at once, for tests.
  factory StoreData.of(StoreCatalog catalog, [PeekConfig? peek]) => StoreData(
    catalog: () => Future.value(catalog),
    peek: () => Future.value(peek ?? const PeekConfig()),
  );

  final Future<StoreCatalog> Function() _loadCatalog;
  final Future<PeekConfig> Function() _loadPeek;
  Future<StoreCatalog>? _catalog;
  Future<PeekConfig>? _peek;

  Future<StoreCatalog> get catalog => _catalog ??= _loadCatalog();
  Future<PeekConfig> get peek => _peek ??= _loadPeek();
}

/// Gives the [StoreData] of the app to the widgets below it.
class StoreScope extends InheritedWidget {
  const StoreScope({super.key, required this.data, required super.child});

  final StoreData data;

  /// Returns the store data. If there is no scope, the data loads from the
  /// assets (one time).
  static StoreData of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>()?.data ??
      (_fallback ??= StoreData.fromAssets());

  static StoreData? _fallback;

  @override
  bool updateShouldNotify(StoreScope oldWidget) => oldWidget.data != data;
}
