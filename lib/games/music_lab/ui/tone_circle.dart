import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/theme.dart';
import 'stairs_view.dart';

/// A round felt drum with tone fields, like a hand pan: one field in the
/// center and the other fields on a circle around it.
///
/// Field 0 is the center (the lowest note). The other fields go around the
/// circle from the bottom left, clockwise, from low to high. Each field has
/// the color of the step with the same index on the staircase. A field
/// calls [onField] on the pointer down, so its note starts with no delay.
class ToneCircle extends StatelessWidget {
  const ToneCircle({
    super.key,
    required this.fieldCount,
    required this.onField,
    this.lit,
    this.enabled = true,
  });

  final int fieldCount;
  final void Function(int field) onField;

  /// The field that sounds now, or null.
  final int? lit;
  final bool enabled;

  /// The center of [field] in a square of [size], from the top left.
  static Offset centerOf(int field, int fieldCount, double size) {
    final middle = Offset(size / 2, size / 2);
    if (field == 0) return middle;
    final ring = fieldCount - 1;
    final angle = pi / 2 + (field - 0.5) * 2 * pi / ring;
    return middle + Offset(cos(angle), sin(angle)) * size * 0.335;
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 120);
    return LayoutBuilder(
      builder: (context, box) {
        final size = min(box.maxWidth, box.maxHeight);
        return Center(
          child: SizedBox.square(
            dimension: size,
            child: Stack(
              children: [
                Positioned.fill(
                  child: Stitched(
                    key: const Key('toneCircle'),
                    color: const Color(0xFF9FB8C8),
                    elevation: 3,
                    borderRadius: BorderRadius.circular(size / 2),
                    child: const SizedBox.expand(),
                  ),
                ),
                for (var i = 0; i < fieldCount; i++) _field(i, size, duration),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _field(int i, double size, Duration duration) {
    final d = size * (i == 0 ? 0.3 : 0.2);
    final c = centerOf(i, fieldCount, size);
    final color = stairColors[i % stairColors.length];
    final on = lit == i;
    return Positioned(
      left: c.dx - d / 2,
      top: c.dy - d / 2,
      width: d,
      height: d,
      child: Listener(
        key: Key('memoryField_$i'),
        behavior: HitTestBehavior.opaque,
        onPointerDown: enabled ? (_) => onField(i) : null,
        child: AnimatedScale(
          duration: duration,
          scale: on ? 1.12 : 1,
          child: Stitched(
            color: on ? Color.lerp(color, Colors.white, 0.45)! : color,
            elevation: on ? 5 : 1.5,
            borderRadius: BorderRadius.circular(d / 2),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}
