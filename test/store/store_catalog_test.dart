import 'dart:io';

import 'package:anastasia/core/store/peek_config.dart';
import 'package:anastasia/core/store/store_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/store_files.dart';

StoreCatalog parseOne(String yaml, {bool Function(String)? assetExists}) =>
    StoreCatalog.parse([
      StoreSource('test.yaml', yaml),
    ], assetExists: assetExists);

List<String> errorsOf(String yaml, {bool Function(String)? assetExists}) {
  try {
    parseOne(yaml, assetExists: assetExists);
  } on StoreCatalogException catch (error) {
    return error.errors;
  }
  return const [];
}

const String goodItem = '''
items:
  - id: a
    type: character
    name: אבג
    image: assets/characters/a.png
    price: 5
    order: 1
''';

void main() {
  group('The store data of the repository', () {
    final catalog = loadStoreCatalogFiles();

    test('has the 7 characters in the store order', () {
      expect(catalog.items.map((i) => i.id), [
        'pinky',
        'blinky',
        'sprout',
        'hornlet',
        'shaggy',
        'spiky',
        'roary',
      ]);
      expect(
        catalog.items.every((i) => i.type == StoreItemType.character),
        isTrue,
      );
    });

    test('the prices go up by 3 stars for each group of 3 items', () {
      final prices = catalog.items.map((i) => i.price).toList();
      for (var i = 0; i < prices.length; i++) {
        expect(prices[i], 17 + 3 * (i ~/ 3), reason: catalog.items[i].id);
      }
    });

    test('each image has a 1x file and a 2.0x file', () {
      for (final item in catalog.items) {
        final file = File(item.image);
        expect(file.existsSync(), isTrue, reason: item.image);
        final twoX = File('${file.parent.path}/2.0x/${item.id}.png');
        expect(twoX.existsSync(), isTrue, reason: twoX.path);
      }
    });

    test('each name is Hebrew', () {
      for (final item in catalog.items) {
        expect(item.name, matches(RegExp(r'^[֐-׿\s־]+$')));
      }
    });

    test('the peek settings are valid', () {
      final peek = loadPeekConfigFile();
      expect(peek.interval.min, greaterThanOrEqualTo(40));
      expect(peek.interval.max, lessThanOrEqualTo(90));
      expect(peek.stay.min, 1.5);
      expect(peek.stay.max, 3);
      expect(peek.edges, containsAll(PeekEdge.values));
    });
  });

  group('StoreCatalog.parse', () {
    test('reads a good item', () {
      final item = parseOne(goodItem).items.single;
      expect(item.id, 'a');
      expect(item.price, 5);
      expect(item.type, StoreItemType.character);
    });

    test('sorts by order', () {
      final catalog = parseOne('''
items:
  - {id: b, type: sticker, name: ב, image: x.png, price: 3, order: 2}
  - {id: a, type: background, name: א, image: y.png, price: 3, order: 1}
''');
      expect(catalog.items.map((i) => i.id), ['a', 'b']);
      expect(catalog.ofType(StoreItemType.sticker).single.id, 'b');
      expect(catalog.item('a')?.type, StoreItemType.background);
      expect(catalog.item('zzz'), isNull);
    });

    test('gives all the errors in one exception', () {
      final errors = errorsOf('''
items:
  - {id: Bad-Id, type: hat, name: "", image: "", price: 0, order: x}
''');
      expect(errors, hasLength(6));
    });

    test('refuses a duplicate ID in two files', () {
      expect(
        () => StoreCatalog.parse([
          StoreSource('one.yaml', goodItem),
          StoreSource('two.yaml', goodItem),
        ]),
        throwsA(
          isA<StoreCatalogException>().having(
            (e) => e.errors.single,
            'error',
            contains('also in one.yaml'),
          ),
        ),
      );
    });

    test('refuses an image that is not an asset', () {
      final errors = errorsOf(goodItem, assetExists: (_) => false);
      expect(errors.single, contains('is not an asset'));
    });

    test('refuses a file that is not valid YAML or has no items', () {
      expect(errorsOf('items: [').single, contains('not valid YAML'));
      expect(errorsOf('foo: 1').single, contains('"items" list'));
    });
  });

  group('PeekConfig.parse', () {
    test('uses the defaults for the missing values', () {
      final config = PeekConfig.parse('version: 1');
      expect(config.interval.min, 40);
      expect(config.edges, PeekEdge.values);
    });

    test('refuses bad values', () {
      expect(
        () => PeekConfig.parse('interval: {min: 9, max: 3}\nedges: [top]'),
        throwsFormatException,
      );
    });
  });
}
