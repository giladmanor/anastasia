import 'package:material_ui/material_ui.dart';

import 'packs/felt_unicorn.dart';
import 'theme_pack.dart';

/// Puts a [ThemePack] in [ThemeData.extensions], so that widgets can read the
/// texture and the stitches of the current theme.
class ThemePackTheme extends ThemeExtension<ThemePackTheme> {
  const ThemePackTheme(this.pack);

  final ThemePack pack;

  /// The pack of the current theme. If the theme has no pack, this gives the
  /// first theme ([feltUnicornPack]).
  static ThemePack of(BuildContext context) =>
      Theme.of(context).extension<ThemePackTheme>()?.pack ?? feltUnicornPack;

  @override
  ThemePackTheme copyWith({ThemePack? pack}) =>
      ThemePackTheme(pack ?? this.pack);

  @override
  ThemePackTheme lerp(ThemePackTheme? other, double t) =>
      other == null || t < 0.5 ? this : other;
}
