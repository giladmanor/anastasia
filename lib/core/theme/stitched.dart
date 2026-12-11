import 'package:material_ui/material_ui.dart';

import 'stitched_border.dart';
import 'theme_pack_theme.dart';

/// The kind of felt under the stitches. It selects the stitch style of the
/// theme pack.
enum StitchSurface { dark, light, small }

/// Sews a running stitch around a custom widget that is not a Material
/// button, for example a number-pad key or a grid cell.
///
/// The widget paints an optional felt [color] and shadow behind [child], and
/// the stitches in front of [child]. So the stitches stay visible when
/// [child] has its own fill.
class Stitched extends StatelessWidget {
  const Stitched({
    super.key,
    required this.child,
    this.color,
    this.borderRadius,
    this.surface = StitchSurface.light,
    this.stitch,
    this.elevation = 0,
    this.padding,
  });

  final Widget child;

  /// The felt color behind [child]. If null, there is no fill.
  final Color? color;

  /// The corners. If null, the widget uses the corner radius of the pack.
  final BorderRadiusGeometry? borderRadius;

  /// Selects the stitch style of the pack. [stitch] has priority.
  final StitchSurface surface;

  /// A stitch style for this widget only.
  final StitchStyle? stitch;

  /// The depth of the soft shadow under the felt. 0 gives no shadow.
  final double elevation;

  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final pack = ThemePackTheme.of(context);
    final style =
        stitch ??
        switch (surface) {
          StitchSurface.dark => pack.stitches.onDark,
          StitchSurface.light => pack.stitches.onLight,
          StitchSurface.small => pack.stitches.small,
        };
    final radius = borderRadius ?? BorderRadius.circular(pack.cornerRadius);
    final plain = RoundedRectangleBorder(borderRadius: radius);
    Widget content = child;
    if (padding != null) content = Padding(padding: padding!, child: content);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: color,
        shape: plain,
        shadows: elevation > 0
            ? [
                BoxShadow(
                  color: pack.palette.shadow.withValues(alpha: 0.3),
                  blurRadius: elevation * 2,
                  offset: Offset(0, elevation * 0.75),
                ),
              ]
            : null,
      ),
      position: DecorationPosition.background,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: ShapeDecoration(
          shape: StitchedBorder(borderRadius: radius, stitch: style),
        ),
        child: content,
      ),
    );
  }
}
