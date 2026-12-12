/// The catalog of the star store: the items that the child can buy with
/// stars (brief, section 5.12). Pure Dart.
///
/// The data is in `store/items/` (YAML). To add or change an item, edit the
/// data. [StoreCatalog.parse] validates the data and gives all the errors in
/// one [StoreCatalogException].
library;

import 'package:yaml/yaml.dart';

/// The types of the store items. The store shows the characters now. The
/// other types are for later.
enum StoreItemType {
  character,
  background,
  sticker;

  static StoreItemType? tryParse(Object? value) {
    for (final type in values) {
      if (type.name == value) return type;
    }
    return null;
  }
}

/// One item of the store.
class StoreItem {
  const StoreItem({
    required this.id,
    required this.type,
    required this.name,
    required this.image,
    required this.price,
    required this.order,
  });

  /// The ID. The progress keeps the IDs of the items that the child owns.
  final String id;
  final StoreItemType type;

  /// The Hebrew name. The voice also speaks it.
  final String name;

  /// The asset path of the image (the 1x file).
  final String image;

  /// The price in stars (1 or more).
  final int price;

  /// The place in the store: the smallest first.
  final int order;
}

/// One or more errors in the store data.
class StoreCatalogException implements Exception {
  StoreCatalogException(this.errors);

  final List<String> errors;

  @override
  String toString() => 'StoreCatalogException:\n  ${errors.join('\n  ')}';
}

/// One source file of the store data: its name and its YAML text.
class StoreSource {
  const StoreSource(this.name, this.text);

  final String name;
  final String text;
}

/// The items of the store, sorted by [StoreItem.order].
class StoreCatalog {
  StoreCatalog(List<StoreItem> items)
    : items = List.unmodifiable(
        [...items]..sort((a, b) {
          final byOrder = a.order.compareTo(b.order);
          return byOrder != 0 ? byOrder : a.id.compareTo(b.id);
        }),
      );

  final List<StoreItem> items;

  /// The items of one type, in the store order.
  List<StoreItem> ofType(StoreItemType type) =>
      items.where((item) => item.type == type).toList();

  /// Returns the item with [id], or null.
  StoreItem? item(String id) {
    for (final item in items) {
      if (item.id == id) return item;
    }
    return null;
  }

  static final RegExp _idPattern = RegExp(r'^[a-z][a-z0-9_]*$');

  /// Parses and validates the store files.
  ///
  /// If [assetExists] is given, each image must be an asset. Throws a
  /// [StoreCatalogException] with all the errors that it finds.
  static StoreCatalog parse(
    List<StoreSource> sources, {
    bool Function(String path)? assetExists,
  }) {
    final errors = <String>[];
    final items = <StoreItem>[];
    final ids = <String, String>{};
    for (final source in sources) {
      Object? doc;
      try {
        doc = loadYaml(source.text);
      } on YamlException catch (error) {
        errors.add('${source.name}: not valid YAML: ${error.message}');
        continue;
      }
      final list = doc is YamlMap ? doc['items'] : null;
      if (list is! YamlList) {
        errors.add('${source.name}: the file must have an "items" list');
        continue;
      }
      for (var i = 0; i < list.length; i++) {
        final where = '${source.name}, item ${i + 1}';
        final entry = list[i];
        if (entry is! YamlMap) {
          errors.add('$where: an item must be a map');
          continue;
        }
        final before = errors.length;
        final id = entry['id'];
        if (id is! String || !_idPattern.hasMatch(id)) {
          errors.add('$where: "id" must be a lower-case ID (a-z, 0-9, _)');
        } else if (ids.containsKey(id)) {
          errors.add('$where: the ID "$id" is also in ${ids[id]}');
        }
        final type = StoreItemType.tryParse(entry['type']);
        if (type == null) {
          errors.add(
            '$where: "type" must be one of '
            '${StoreItemType.values.map((t) => t.name).join(', ')}',
          );
        }
        final name = entry['name'];
        if (name is! String || name.trim().isEmpty) {
          errors.add('$where: "name" must be a text');
        }
        final image = entry['image'];
        if (image is! String || image.isEmpty) {
          errors.add('$where: "image" must be an asset path');
        } else if (assetExists != null && !assetExists(image)) {
          errors.add('$where: the image "$image" is not an asset');
        }
        final price = entry['price'];
        if (price is! int || price < 1) {
          errors.add('$where: "price" must be a whole number, 1 or more');
        }
        final order = entry['order'];
        if (order is! int) {
          errors.add('$where: "order" must be a whole number');
        }
        if (errors.length != before) continue;
        ids[id as String] = where;
        items.add(
          StoreItem(
            id: id,
            type: type!,
            name: (name as String).trim(),
            image: image as String,
            price: price as int,
            order: order as int,
          ),
        );
      }
    }
    if (errors.isNotEmpty) throw StoreCatalogException(errors);
    return StoreCatalog(items);
  }
}
