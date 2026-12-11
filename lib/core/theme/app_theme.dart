import 'package:material_ui/material_ui.dart';

import 'felt_background.dart';
import 'stitched_border.dart';
import 'theme_pack.dart';
import 'theme_pack_theme.dart';

/// Makes the [ThemeData] of the app from a theme pack.
///
/// - The colors come from [ThemePack.palette].
/// - All Material buttons, cards, dialogs, chips, menus, and text fields get a
///   [StitchedBorder] (or a [StitchedInputBorder]) with the stitches of the
///   pack. Game code needs no change to get the stitches.
/// - The scaffold is transparent. A [FeltPageTransitionsBuilder] puts each
///   page on the felt background of the pack.
/// - The pack is in [ThemeData.extensions] ([ThemePackTheme]).
ThemeData buildAppTheme(ThemePack pack) {
  final p = pack.palette;
  final s = pack.stitches;
  final radius = BorderRadius.circular(pack.cornerRadius);
  final scheme = ColorScheme.light(
    primary: p.primary,
    onPrimary: p.onPrimary,
    primaryContainer: p.primaryContainer,
    onPrimaryContainer: p.onPrimaryContainer,
    secondary: p.secondary,
    onSecondary: p.onSecondary,
    secondaryContainer: p.secondaryContainer,
    onSecondaryContainer: p.onSecondaryContainer,
    tertiary: p.accent,
    onTertiary: p.onAccent,
    surface: p.surface,
    onSurface: p.text,
    onSurfaceVariant: p.text,
    surfaceContainerLowest: p.surface,
    surfaceContainerLow: p.surface,
    surfaceContainer: p.surface,
    surfaceContainerHigh: p.surface,
    surfaceContainerHighest: p.primaryContainer,
    outline: p.feltEdge,
    outlineVariant: p.feltEdge,
    shadow: p.shadow,
  );

  StitchedBorder sewn(StitchStyle stitch, {BorderRadius? corners}) =>
      StitchedBorder(borderRadius: corners ?? radius, stitch: stitch);
  final circle = BorderRadius.circular(1000);
  final shadow = p.shadow.withValues(alpha: 0.35);
  const buttonPadding = EdgeInsets.symmetric(horizontal: 28, vertical: 18);
  const buttonSize = Size(64, 56);

  final defaults = const PageTransitionsTheme().builders;
  final transitions = PageTransitionsTheme(
    builders: {
      for (final platform in TargetPlatform.values)
        platform: FeltPageTransitionsBuilder(
          defaults[platform] ?? const ZoomPageTransitionsBuilder(),
        ),
    },
  );

  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent,
    shadowColor: p.shadow,
    pageTransitionsTheme: transitions,
    extensions: [ThemePackTheme(pack)],
    appBarTheme: AppBarTheme(
      backgroundColor: p.primary,
      foregroundColor: p.onPrimary,
      surfaceTintColor: Colors.transparent,
      elevation: 3,
      scrolledUnderElevation: 3,
      shadowColor: shadow,
      toolbarHeight: 72,
      // Icon buttons in the bar are light felt discs with dark icons.
      iconTheme: IconThemeData(color: p.text),
      actionsIconTheme: IconThemeData(color: p.text),
      actionsPadding: const EdgeInsets.symmetric(horizontal: 14),
      // The bar goes across the full screen, so only its long edges get
      // stitches. The icon buttons at the ends do not cover a stitch line.
      shape: StitchedBorder(
        stitch: s.onDark,
        sides: StitchSides.horizontal,
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(pack.cornerRadius + 8),
        ),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: p.secondaryContainer,
        foregroundColor: p.onSecondaryContainer,
        shadowColor: shadow,
        elevation: 2,
        padding: buttonPadding,
        minimumSize: buttonSize,
        shape: sewn(s.onLight),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      // No colors here: FilledButton takes the primary colors and
      // FilledButton.tonal takes the secondary container colors.
      style: FilledButton.styleFrom(
        shadowColor: shadow,
        elevation: 2,
        padding: buttonPadding,
        minimumSize: buttonSize,
        shape: sewn(s.onDark),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: p.surface,
        foregroundColor: p.text,
        side: BorderSide(color: p.feltEdge, width: 1.5),
        padding: buttonPadding,
        minimumSize: buttonSize,
        shape: sewn(s.onLight),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.primary,
        padding: buttonPadding,
        minimumSize: buttonSize,
        shape: sewn(s.onLight),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        backgroundColor: p.surface,
        foregroundColor: p.text,
        minimumSize: const Size(56, 56),
        shape: sewn(s.small, corners: circle),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: p.primary,
      foregroundColor: p.onPrimary,
      shape: sewn(s.onDark),
    ),
    cardTheme: CardThemeData(
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      shadowColor: shadow,
      elevation: 2,
      margin: const EdgeInsets.symmetric(vertical: 8),
      shape: sewn(s.onLight),
    ),
    listTileTheme: ListTileThemeData(
      shape: RoundedRectangleBorder(borderRadius: radius),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: sewn(s.onLight, corners: BorderRadius.circular(28)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: p.surface,
      selectedColor: p.primaryContainer,
      side: BorderSide.none,
      shape: sewn(s.small, corners: BorderRadius.circular(14)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: sewn(s.small, corners: BorderRadius.circular(16)),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: p.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      border: StitchedInputBorder(borderRadius: radius, stitch: s.onLight),
      enabledBorder: StitchedInputBorder(
        borderRadius: radius,
        stitch: s.onLight,
      ),
      focusedBorder: StitchedInputBorder(
        borderRadius: radius,
        stitch: s.onLight,
        borderSide: BorderSide(color: p.primary, width: 2),
      ),
    ),
  );
}
