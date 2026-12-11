import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Reads an ARB file from the l10n/ folder.
Map<String, dynamic> readArb(String name) =>
    jsonDecode(File('l10n/$name').readAsStringSync()) as Map<String, dynamic>;

/// Returns true if the description marks the string as a text for the child.
bool isChildText(Map<String, dynamic> arb, String key) {
  final meta = arb['@$key'];
  if (meta is! Map<String, dynamic>) return false;
  final description = meta['description'];
  return description is String && description.startsWith('Child text');
}

void main() {
  final template = readArb('app_he.arb');
  final keys = template.keys.where((k) => !k.startsWith('@')).toList();
  final childKeys = keys.where((k) => isChildText(template, k)).toList();

  test('The Hebrew ARB file has text for the child', () {
    expect(childKeys, isNotEmpty);
  });

  // Each string for the child needs a male form and a female form (brief 5.9).
  // ICU needs the `other` case. It holds the plural form as a fallback.
  for (final file in ['app_he.arb', 'app_en.arb']) {
    final arb = readArb(file);
    for (final key in childKeys) {
      test('$file: $key has the male, female, and other forms', () {
        final value = arb[key] as String?;
        expect(value, isNotNull, reason: '$key is missing in $file');
        expect(value, startsWith('{gender, select,'));
        expect(value, contains(' male{'));
        expect(value, contains(' female{'));
        expect(value, contains(' other{'));
      });
    }
  }

  test('The English ARB file has each key of the Hebrew ARB file', () {
    final english = readArb('app_en.arb');
    for (final key in keys) {
      expect(english.containsKey(key), isTrue, reason: '$key is missing');
    }
  });
}
