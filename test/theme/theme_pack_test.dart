import 'dart:convert';
import 'dart:io';

import 'package:anastasia/core/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Theme pack data', () {
    test('theme.json of felt_unicorn agrees with the Dart pack', () {
      final json = jsonDecode(
        File('themes/felt_unicorn/theme.json').readAsStringSync(),
      ) as Map<String, Object?>;
      final pack = ThemePack.fromJson(json);
      expect(pack.id, 'felt_unicorn');
      expect(pack.palette, feltUnicornPack.palette);
      expect(pack.texture, feltUnicornPack.texture);
      expect(pack.stitches, feltUnicornPack.stitches);
      expect(pack.keyShadow, feltUnicornPack.keyShadow);
      expect(pack, feltUnicornPack);
    });

    test('A pack survives a JSON round trip', () {
      final text = jsonEncode(feltUnicornPack.toJson());
      final copy = ThemePack.fromJson(jsonDecode(text) as Map<String, Object?>);
      expect(copy, feltUnicornPack);
      expect(copy.hashCode, feltUnicornPack.hashCode);
    });

    test('Hex colors read and write', () {
      expect(colorFromHex('#C2336B'), const Color(0xFFC2336B));
      expect(colorFromHex('#66801F4A'), const Color(0x66801F4A));
      expect(colorFromHex(null), isNull);
      expect(() => colorFromHex('#123'), throwsFormatException);
      expect(colorToHex(const Color(0xFFC2336B)), '#C2336B');
      expect(colorToHex(const Color(0x66801F4A)), '#66801F4A');
    });

    test('A pack with no key shadow gets the default key shadow', () {
      final json = feltUnicornPack.toJson()..remove('keyShadow');
      final pack = ThemePack.fromJson(json);
      expect(pack.keyShadow, const KeyShadowSpec());
      final partial = KeyShadowSpec.fromJson({'opacity': 0.1});
      expect(partial.opacity, 0.1);
      expect(partial.blurRadius, const KeyShadowSpec().blurRadius);
    });

    test('A missing stitch value gives the default value', () {
      final stitch = StitchStyle.fromJson({'color': '#FFFFFF'});
      expect(stitch.color, const Color(0xFFFFFFFF));
      expect(stitch.dashLength, const StitchStyle().dashLength);
      expect(stitch.holeColor, isNull);
    });
  });
}
