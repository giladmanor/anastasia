import 'package:material_ui/material_ui.dart';

import 'stitched_border.dart';

/// The colors of a theme pack.
///
/// The names give the role of each color, not the hue, so that each theme can
/// use its own hues.
@immutable
class ThemePalette {
  const ThemePalette({
    required this.primary,
    required this.onPrimary,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.secondary,
    required this.onSecondary,
    required this.secondaryContainer,
    required this.onSecondaryContainer,
    required this.accent,
    required this.onAccent,
    required this.surface,
    required this.feltEdge,
    required this.text,
    required this.shadow,
  });

  factory ThemePalette.fromJson(Map<String, Object?> json) {
    Color c(String key) {
      final color = colorFromHex(json[key] as String?);
      if (color == null) throw FormatException('The palette has no "$key"');
      return color;
    }

    return ThemePalette(
      primary: c('primary'),
      onPrimary: c('onPrimary'),
      primaryContainer: c('primaryContainer'),
      onPrimaryContainer: c('onPrimaryContainer'),
      secondary: c('secondary'),
      onSecondary: c('onSecondary'),
      secondaryContainer: c('secondaryContainer'),
      onSecondaryContainer: c('onSecondaryContainer'),
      accent: c('accent'),
      onAccent: c('onAccent'),
      surface: c('surface'),
      feltEdge: c('feltEdge'),
      text: c('text'),
      shadow: c('shadow'),
    );
  }

  /// The main felt of buttons and bars.
  final Color primary;
  final Color onPrimary;

  /// A light tint of [primary].
  final Color primaryContainer;
  final Color onPrimaryContainer;

  /// The second felt color.
  final Color secondary;
  final Color onSecondary;
  final Color secondaryContainer;
  final Color onSecondaryContainer;

  /// A small highlight color, for example stars.
  final Color accent;
  final Color onAccent;

  /// The light felt of cards, dialogs, and fields.
  final Color surface;

  /// The cut edge of a light felt piece.
  final Color feltEdge;

  /// The text and icon color on light felt.
  final Color text;

  /// The color of the soft shadow under a felt piece.
  final Color shadow;

  Map<String, Object?> toJson() => {
    'primary': colorToHex(primary),
    'onPrimary': colorToHex(onPrimary),
    'primaryContainer': colorToHex(primaryContainer),
    'onPrimaryContainer': colorToHex(onPrimaryContainer),
    'secondary': colorToHex(secondary),
    'onSecondary': colorToHex(onSecondary),
    'secondaryContainer': colorToHex(secondaryContainer),
    'onSecondaryContainer': colorToHex(onSecondaryContainer),
    'accent': colorToHex(accent),
    'onAccent': colorToHex(onAccent),
    'surface': colorToHex(surface),
    'feltEdge': colorToHex(feltEdge),
    'text': colorToHex(text),
    'shadow': colorToHex(shadow),
  };

  @override
  bool operator ==(Object other) =>
      other is ThemePalette &&
      other.primary == primary &&
      other.onPrimary == onPrimary &&
      other.primaryContainer == primaryContainer &&
      other.onPrimaryContainer == onPrimaryContainer &&
      other.secondary == secondary &&
      other.onSecondary == onSecondary &&
      other.secondaryContainer == secondaryContainer &&
      other.onSecondaryContainer == onSecondaryContainer &&
      other.accent == accent &&
      other.onAccent == onAccent &&
      other.surface == surface &&
      other.feltEdge == feltEdge &&
      other.text == text &&
      other.shadow == shadow;

  @override
  int get hashCode => Object.hash(
    primary,
    onPrimary,
    primaryContainer,
    onPrimaryContainer,
    secondary,
    onSecondary,
    secondaryContainer,
    onSecondaryContainer,
    accent,
    onAccent,
    surface,
    feltEdge,
    text,
    shadow,
  );
}

/// The parameters of the procedural felt (fleece) background texture.
///
/// The app makes one seamless tile from these values with a fixed [seed], and
/// repeats the tile behind each screen. The same values always give the same
/// tile.
@immutable
class FeltTextureSpec {
  const FeltTextureSpec({
    required this.baseColor,
    required this.lightColor,
    required this.darkColor,
    required this.fiberLightColor,
    required this.fiberDarkColor,
    this.seed = 1,
    this.tileSize = 384,
    this.mottle = 0.6,
    this.grain = 0.05,
    this.fiberDensity = 200,
    this.fiberLength = 10,
    this.softness = 0.9,
    this.fluff = 0.5,
    this.vignetteColor = const Color(0x00000000),
  });

  factory FeltTextureSpec.fromJson(Map<String, Object?> json) {
    const d = FeltTextureSpec(
      baseColor: Color(0xFF000000),
      lightColor: Color(0xFF000000),
      darkColor: Color(0xFF000000),
      fiberLightColor: Color(0xFF000000),
      fiberDarkColor: Color(0xFF000000),
    );
    Color c(String key) {
      final color = colorFromHex(json[key] as String?);
      if (color == null) throw FormatException('The texture has no "$key"');
      return color;
    }

    double n(String key, double fallback) =>
        (json[key] as num?)?.toDouble() ?? fallback;
    return FeltTextureSpec(
      baseColor: c('baseColor'),
      lightColor: c('lightColor'),
      darkColor: c('darkColor'),
      fiberLightColor: c('fiberLightColor'),
      fiberDarkColor: c('fiberDarkColor'),
      seed: (json['seed'] as num?)?.toInt() ?? d.seed,
      tileSize: n('tileSize', d.tileSize),
      mottle: n('mottle', d.mottle),
      grain: n('grain', d.grain),
      fiberDensity: n('fiberDensity', d.fiberDensity),
      fiberLength: n('fiberLength', d.fiberLength),
      softness: n('softness', d.softness),
      fluff: n('fluff', d.fluff),
      vignetteColor:
          colorFromHex(json['vignetteColor'] as String?) ?? d.vignetteColor,
    );
  }

  /// The main color of the felt.
  final Color baseColor;

  /// The color of the light patches of the felt.
  final Color lightColor;

  /// The color of the dark patches of the felt.
  final Color darkColor;

  /// The color of the light fibers on the surface. Use the alpha to make the
  /// fibers more or less visible.
  final Color fiberLightColor;

  /// The color of the dark fibers on the surface.
  final Color fiberDarkColor;

  /// The seed of the random numbers. A fixed seed gives the same tile each
  /// time.
  final int seed;

  /// The size of one square tile in logical pixels.
  final double tileSize;

  /// How strong the light and dark patches are (0 to 1).
  final double mottle;

  /// How strong the fine grain is (0 to 1).
  final double grain;

  /// The number of fibers in each 100 x 100 logical pixel area.
  final double fiberDensity;

  /// The mean length of a fiber in logical pixels.
  final double fiberLength;

  /// The blur of the fibers in logical pixels. A larger value gives a softer,
  /// more fluffy surface.
  final double softness;

  /// How strong the soft halo around the fibers is (0 to 1).
  final double fluff;

  /// The color at the edges of the screen. Transparent gives no vignette.
  final Color vignetteColor;

  Map<String, Object?> toJson() => {
    'baseColor': colorToHex(baseColor),
    'lightColor': colorToHex(lightColor),
    'darkColor': colorToHex(darkColor),
    'fiberLightColor': colorToHex(fiberLightColor),
    'fiberDarkColor': colorToHex(fiberDarkColor),
    'seed': seed,
    'tileSize': tileSize,
    'mottle': mottle,
    'grain': grain,
    'fiberDensity': fiberDensity,
    'fiberLength': fiberLength,
    'softness': softness,
    'fluff': fluff,
    'vignetteColor': colorToHex(vignetteColor),
  };

  @override
  bool operator ==(Object other) =>
      other is FeltTextureSpec &&
      other.baseColor == baseColor &&
      other.lightColor == lightColor &&
      other.darkColor == darkColor &&
      other.fiberLightColor == fiberLightColor &&
      other.fiberDarkColor == fiberDarkColor &&
      other.seed == seed &&
      other.tileSize == tileSize &&
      other.mottle == mottle &&
      other.grain == grain &&
      other.fiberDensity == fiberDensity &&
      other.fiberLength == fiberLength &&
      other.softness == softness &&
      other.fluff == fluff &&
      other.vignetteColor == vignetteColor;

  @override
  int get hashCode => Object.hash(
    baseColor,
    lightColor,
    darkColor,
    fiberLightColor,
    fiberDarkColor,
    seed,
    tileSize,
    mottle,
    grain,
    fiberDensity,
    fiberLength,
    softness,
    fluff,
    vignetteColor,
  );
}

/// The stitch styles of a theme pack, one for each kind of surface.
@immutable
class StitchSet {
  const StitchSet({
    required this.onDark,
    required this.onLight,
    required this.small,
  });

  factory StitchSet.fromJson(Map<String, Object?> json) => StitchSet(
    onDark: StitchStyle.fromJson(json['onDark']! as Map<String, Object?>),
    onLight: StitchStyle.fromJson(json['onLight']! as Map<String, Object?>),
    small: StitchStyle.fromJson(json['small']! as Map<String, Object?>),
  );

  /// Stitches on dark felt, for example a filled button or the app bar.
  final StitchStyle onDark;

  /// Stitches on light felt, for example a card or an outlined button.
  final StitchStyle onLight;

  /// Short stitches for small shapes, for example icon buttons and chips.
  final StitchStyle small;

  Map<String, Object?> toJson() => {
    'onDark': onDark.toJson(),
    'onLight': onLight.toJson(),
    'small': small.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is StitchSet &&
      other.onDark == onDark &&
      other.onLight == onLight &&
      other.small == small;

  @override
  int get hashCode => Object.hash(onDark, onLight, small);
}

/// A theme pack: the colors, the texture, and the stitches of one theme.
///
/// The app makes its [ThemeData] from a pack (see `buildAppTheme`). Game code
/// reads the pack through `ThemePackTheme.of(context)` and does not depend on
/// one theme. The data of each pack is also in `themes/<id>/theme.json`.
@immutable
class ThemePack {
  const ThemePack({
    required this.id,
    required this.palette,
    required this.texture,
    required this.stitches,
    this.cornerRadius = 20,
  });

  factory ThemePack.fromJson(Map<String, Object?> json) => ThemePack(
    id: json['id']! as String,
    palette: ThemePalette.fromJson(json['palette']! as Map<String, Object?>),
    texture: FeltTextureSpec.fromJson(json['texture']! as Map<String, Object?>),
    stitches: StitchSet.fromJson(json['stitches']! as Map<String, Object?>),
    cornerRadius: (json['cornerRadius'] as num?)?.toDouble() ?? 20,
  );

  /// The folder name of the pack in `themes/`.
  final String id;
  final ThemePalette palette;
  final FeltTextureSpec texture;
  final StitchSet stitches;

  /// The corner radius of buttons and cards in logical pixels.
  final double cornerRadius;

  Map<String, Object?> toJson() => {
    'id': id,
    'palette': palette.toJson(),
    'texture': texture.toJson(),
    'stitches': stitches.toJson(),
    'cornerRadius': cornerRadius,
  };

  @override
  bool operator ==(Object other) =>
      other is ThemePack &&
      other.id == id &&
      other.palette == palette &&
      other.texture == texture &&
      other.stitches == stitches &&
      other.cornerRadius == cornerRadius;

  @override
  int get hashCode => Object.hash(id, palette, texture, stitches, cornerRadius);
}
