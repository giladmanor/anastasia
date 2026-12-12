import 'package:material_ui/material_ui.dart';

import '../stitched_border.dart';
import '../theme_pack.dart';

/// The first theme: felt unicorns (pink felt, cream and rose stitches).
///
/// The same values are in `themes/felt_unicorn/theme.json`. A test checks that
/// the two agree. The style guide is `themes/felt_unicorn/style.md`.
const ThemePack feltUnicornPack = ThemePack(
  id: 'felt_unicorn',
  cornerRadius: 22,
  palette: ThemePalette(
    primary: Color(0xFFC2336B),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFF6B3CC),
    onPrimaryContainer: Color(0xFF4A1E3F),
    secondary: Color(0xFFB8A1E6),
    onSecondary: Color(0xFF4A1E3F),
    secondaryContainer: Color(0xFFE3D6F7),
    onSecondaryContainer: Color(0xFF4A1E3F),
    accent: Color(0xFFF6C453),
    onAccent: Color(0xFF4A1E3F),
    surface: Color(0xFFFFF1F6),
    feltEdge: Color(0xFFE7A4BF),
    text: Color(0xFF4A1E3F),
    shadow: Color(0xFF6B2350),
  ),
  texture: FeltTextureSpec(
    baseColor: Color(0xFFF6C6D8),
    lightColor: Color(0xFFFBDDE8),
    darkColor: Color(0xFFEDB0C8),
    fiberLightColor: Color(0xA6FFF6FA),
    fiberDarkColor: Color(0x55C2779E),
    seed: 2024,
    tileSize: 384,
    mottle: 0.6,
    grain: 0.05,
    fiberDensity: 420,
    fiberLength: 6,
    softness: 1.0,
    fluff: 0.7,
    vignetteColor: Color(0x33B85C86),
  ),
  stitches: StitchSet(
    onDark: StitchStyle(
      color: Color(0xFFFFF4E6),
      width: 2.2,
      dashLength: 8,
      gapLength: 5,
      inset: 5,
      holeColor: Color(0x66801F4A),
      holeRadius: 1.4,
      shadowColor: Color(0x59501030),
      shadowOffset: Offset(0.7, 1),
    ),
    onLight: StitchStyle(
      color: Color(0xFFD2487F),
      width: 2,
      dashLength: 7,
      gapLength: 5,
      inset: 5,
      holeColor: Color(0x40801F4A),
      holeRadius: 1.3,
      shadowColor: Color(0x33501030),
      shadowOffset: Offset(0.6, 0.9),
    ),
    small: StitchStyle(
      color: Color(0xFFD2487F),
      width: 1.6,
      dashLength: 4.5,
      gapLength: 3.5,
      inset: 3.5,
      holeColor: Color(0x40801F4A),
      holeRadius: 1,
      shadowColor: Color(0x33501030),
      shadowOffset: Offset(0.5, 0.7),
    ),
  ),
  keyShadow: KeyShadowSpec(
    color: Color(0xFF6B2350),
    opacity: 0.3,
    blurRadius: 12,
    offset: Offset(0, 3),
    pressDepth: 3,
    pressDuration: Duration(milliseconds: 100),
    releaseDuration: Duration(milliseconds: 180),
  ),
);
