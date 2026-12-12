import 'package:material_ui/material_ui.dart';

import '../../../core/theme/theme.dart';
import '../../../l10n/app_localizations.dart';

/// The large number pad: 0–9, delete, and "OK" (brief, section 5.4).
///
/// The pad has the layout of a phone pad, from left to right, also in the
/// RTL app.
class NumberPad extends StatelessWidget {
  const NumberPad({
    super.key,
    required this.keySize,
    required this.enabled,
    required this.onDigit,
    required this.onDelete,
    required this.onOk,
  });

  /// The size of one key. The child UI needs at least 64 dp.
  final double keySize;
  final bool enabled;
  final ValueChanged<int> onDigit;
  final VoidCallback onDelete;
  final VoidCallback onOk;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    Widget key({
      required Key id,
      required Widget child,
      required VoidCallback onPressed,
      Color? color,
      String? tooltip,
    }) {
      final radius = BorderRadius.circular(keySize * 0.25);
      final button = Padding(
        padding: EdgeInsets.all(keySize * 0.06),
        child: PadKey(
          size: keySize,
          borderRadius: radius,
          enabled: enabled,
          child: FilledButton.tonal(
            key: id,
            style: FilledButton.styleFrom(
              padding: EdgeInsets.zero,
              backgroundColor: color,
              // A light felt key: rose thread, not the cream thread of the
              // filled buttons.
              shape: StitchedBorder(
                borderRadius: radius,
                stitch: ThemePackTheme.of(context).stitches.onLight,
              ),
            ),
            onPressed: enabled ? onPressed : null,
            child: child,
          ),
        ),
      );
      return tooltip == null
          ? button
          : Tooltip(message: tooltip, child: button);
    }

    Widget digit(int d) => key(
      id: Key('pad_$d'),
      onPressed: () => onDigit(d),
      child: Text(
        '$d',
        style: TextStyle(fontSize: keySize * 0.45, fontWeight: FontWeight.w600),
      ),
    );

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final row in const [
            [1, 2, 3],
            [4, 5, 6],
            [7, 8, 9],
          ])
            Row(
              mainAxisSize: MainAxisSize.min,
              children: row.map(digit).toList(),
            ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              key(
                id: const Key('pad_delete'),
                tooltip: l10n.deleteTooltip,
                onPressed: onDelete,
                child: Icon(Icons.backspace_outlined, size: keySize * 0.4),
              ),
              digit(0),
              key(
                id: const Key('pad_ok'),
                tooltip: l10n.okTooltip,
                color: scheme.primaryContainer,
                onPressed: onOk,
                child: Icon(Icons.check_rounded, size: keySize * 0.5),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One raised key of the pad: a soft shadow below it, and a press effect.
///
/// When a pointer touches the key, the shadow fades out and the key moves
/// down, so that the key looks pushed into the felt. On release, the two come
/// back. The parameters come from [ThemePack.keyShadow].
///
/// A [Listener] sees the pointer. It does not enter the gesture arena, so the
/// button gets the tap with no delay. Only this key repaints during the
/// animation: the key is in its own [RepaintBoundary], and the button in it
/// has a second boundary, so that a move does not repaint the button.
class PadKey extends StatefulWidget {
  const PadKey({
    super.key,
    required this.size,
    required this.borderRadius,
    required this.enabled,
    required this.child,
  });

  /// The edge of the square key.
  final double size;

  /// The shape of the key. The shadow follows it.
  final BorderRadius borderRadius;

  /// A disabled key has the shadow but no press effect.
  final bool enabled;

  final Widget child;

  @override
  State<PadKey> createState() => _PadKeyState();
}

class _PadKeyState extends State<PadKey> with SingleTickerProviderStateMixin {
  /// 0 is at rest, 1 is fully pressed.
  late final AnimationController _press = AnimationController(vsync: this);

  /// The number of pointers on the key.
  int _pointers = 0;

  @override
  void didUpdateWidget(PadKey oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && oldWidget.enabled) {
      _pointers = 0;
      _press.value = 0;
    }
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  bool get _reduceMotion =>
      MediaQuery.maybeDisableAnimationsOf(context) == true;

  void _down(PointerDownEvent event) {
    if (!widget.enabled) return;
    _pointers++;
    final spec = ThemePackTheme.of(context).keyShadow;
    if (_reduceMotion) {
      _press.value = 1;
    } else {
      _press.animateTo(1, duration: spec.pressDuration, curve: Curves.easeOut);
    }
  }

  void _up(PointerEvent event) {
    if (_pointers == 0) return;
    _pointers--;
    if (_pointers > 0) return;
    final spec = ThemePackTheme.of(context).keyShadow;
    if (_reduceMotion) {
      _press.value = 0;
    } else {
      _press.animateTo(
        0,
        duration: spec.releaseDuration,
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final spec = ThemePackTheme.of(context).keyShadow;
    final rest = spec.boxShadow;
    final depth = _reduceMotion ? 0.0 : spec.pressDepth;
    final button = RepaintBoundary(
      child: SizedBox.square(dimension: widget.size, child: widget.child),
    );
    return RepaintBoundary(
      child: Listener(
        onPointerDown: _down,
        onPointerUp: _up,
        onPointerCancel: _up,
        child: AnimatedBuilder(
          animation: _press,
          child: button,
          builder: (context, child) {
            final t = _press.value;
            return DecoratedBox(
              key: const ValueKey('pad_key_shadow'),
              decoration: BoxDecoration(
                borderRadius: widget.borderRadius,
                boxShadow: [
                  BoxShadow(
                    color: rest.color.withValues(alpha: rest.color.a * (1 - t)),
                    blurRadius: rest.blurRadius,
                    offset: rest.offset * (1 - t),
                  ),
                ],
              ),
              child: Transform.translate(
                offset: Offset(0, depth * t),
                child: child,
              ),
            );
          },
        ),
      ),
    );
  }
}
