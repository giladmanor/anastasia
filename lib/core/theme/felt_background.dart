import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'felt_texture.dart';
import 'theme_pack.dart';
import 'theme_pack_theme.dart';

/// Paints the felt background: the base color, the repeated felt tile, and a
/// soft vignette.
///
/// If [tile] is null (the tile is not ready yet), the painter paints the base
/// color and the vignette only.
class FeltBackgroundPainter extends CustomPainter {
  const FeltBackgroundPainter({
    required this.spec,
    this.tile,
    this.tilePixelRatio = 1,
  });

  final FeltTextureSpec spec;
  final ui.Image? tile;

  /// The number of tile pixels in one logical pixel.
  final double tilePixelRatio;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = spec.baseColor);
    final image = tile;
    if (image != null) {
      final s = 1 / tilePixelRatio;
      canvas.drawRect(
        rect,
        Paint()
          ..shader = ImageShader(
            image,
            TileMode.repeated,
            TileMode.repeated,
            Matrix4.diagonal3Values(s, s, 1).storage,
            filterQuality: FilterQuality.medium,
          ),
      );
    }
    final vignette = spec.vignetteColor;
    if (vignette.a > 0) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0, -0.3),
            radius: 1.15,
            colors: [vignette.withValues(alpha: 0), vignette],
            stops: const [0.5, 1],
          ).createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(FeltBackgroundPainter oldDelegate) =>
      oldDelegate.spec != spec ||
      oldDelegate.tile != tile ||
      oldDelegate.tilePixelRatio != tilePixelRatio;
}

/// Shows [child] on the felt background of the current theme pack.
///
/// The widget gets the tile from [FeltTextureCache], so the tile is made one
/// time. A [RepaintBoundary] keeps the background in its own layer, so an
/// animation in [child] does not repaint the background.
class FeltBackground extends StatefulWidget {
  const FeltBackground({super.key, this.spec, required this.child});

  /// The texture. If null, the widget uses the texture of the theme pack of
  /// the current [Theme].
  final FeltTextureSpec? spec;

  final Widget child;

  /// The tile resolution is the device pixel ratio, from 1 to this value.
  static const double maxTilePixelRatio = 2;

  @override
  State<FeltBackground> createState() => _FeltBackgroundState();
}

class _FeltBackgroundState extends State<FeltBackground> {
  FeltTextureSpec? _spec;
  double _ratio = 1;
  ui.Image? _tile;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _update();
  }

  @override
  void didUpdateWidget(FeltBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    _update();
  }

  void _update() {
    final spec = widget.spec ?? ThemePackTheme.of(context).texture;
    final ratio = (MediaQuery.maybeDevicePixelRatioOf(context) ?? 1).clamp(
      1.0,
      FeltBackground.maxTilePixelRatio,
    );
    if (spec == _spec && ratio == _ratio) return;
    _spec = spec;
    _ratio = ratio;
    _tile = FeltTextureCache.peek(spec, ratio);
    if (_tile != null) return;
    FeltTextureCache.obtain(spec, ratio).then((image) {
      if (!mounted || _spec != spec || _ratio != ratio) return;
      setState(() => _tile = image);
    }, onError: (Object error) => debugPrint('felt texture: $error'));
  }

  @override
  Widget build(BuildContext context) {
    final tile = _tile;
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            painter: FeltBackgroundPainter(
              spec: _spec!,
              tile: tile,
              tilePixelRatio: tile == null ? 1 : tile.width / _spec!.tileSize,
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

/// A page transition that puts each page on the felt background.
///
/// The page itself is transparent (the theme sets a transparent scaffold).
/// Each route has its own background, so the pages do not show through each
/// other during a transition. The [inner] builder gives the motion.
class FeltPageTransitionsBuilder extends PageTransitionsBuilder {
  const FeltPageTransitionsBuilder(this.inner);

  final PageTransitionsBuilder inner;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      inner.delegatedTransition;

  @override
  Duration get transitionDuration => inner.transitionDuration;

  @override
  Duration get reverseTransitionDuration => inner.reverseTransitionDuration;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return inner.buildTransitions<T>(
      route,
      context,
      animation,
      secondaryAnimation,
      FeltBackground(child: child),
    );
  }
}
