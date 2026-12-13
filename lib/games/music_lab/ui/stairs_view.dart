import 'package:material_ui/material_ui.dart';

import '../../../core/theme/theme.dart';
import '../../../core/ui/chubby_star.dart';

/// The colors of the steps, the lowest first.
const List<Color> stairColors = [
  Color(0xFFE57373),
  Color(0xFFF2A65A),
  Color(0xFFF6C453),
  Color(0xFFA5D6A7),
  Color(0xFF80CBC4),
  Color(0xFF90CAF9),
  Color(0xFFB39DDB),
  Color(0xFFF48FB1),
];

/// The steps of a pitch staircase and the character on one step.
///
/// The steps go from left (low) to right (high). A step calls [onStep] on
/// the pointer down, so its note starts with no delay. Put the view in an
/// LTR [Directionality].
class StairsView extends StatelessWidget {
  const StairsView({
    super.key,
    required this.stepCount,
    required this.onStep,
    this.position,
    this.enabled,
    this.highlight,
    this.labels = const {},
    this.marks = const {},
  });

  final int stepCount;
  final void Function(int step) onStep;

  /// The step of the character, or null for no character.
  final int? position;

  /// The steps that the child can tap. If null, all steps. The other steps
  /// are pale.
  final Set<int>? enabled;

  /// A step with a ring (for example the target after a wrong answer).
  final int? highlight;

  /// A short text on a step (for example the order of the notes of a tune).
  final Map<int, String> labels;

  /// An icon on a step (for example an arrow that points to the target).
  final Map<int, IconData> marks;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;
    final textStyle = Theme.of(context).textTheme.headlineMedium
        ?.copyWith(fontWeight: FontWeight.w800, color: const Color(0xFF3B2232));
    return LayoutBuilder(
      builder: (context, box) {
        const gap = 8.0;
        final width = (box.maxWidth - gap * (stepCount - 1)) / stepCount;
        final characterSize = width.clamp(40.0, 110.0);
        final usable = box.maxHeight - characterSize - 8;
        double heightOf(int i) => usable * (0.18 + 0.82 * (i + 1) / stepCount);
        final pos = position;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            for (var i = 0; i < stepCount; i++)
              Positioned(
                left: i * (width + gap),
                bottom: 0,
                width: width,
                height: heightOf(i),
                child: Listener(
                  key: Key('stairsStep_$i'),
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (enabled?.contains(i) ?? true)
                      ? (_) => onStep(i)
                      : null,
                  child: Opacity(
                    opacity: (enabled?.contains(i) ?? true) ? 1 : 0.3,
                    child: Container(
                      decoration: highlight == i
                          ? BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: const Color(0xFF3B2232),
                                width: 5,
                              ),
                            )
                          : null,
                      child: Stitched(
                        color: stairColors[i % stairColors.length],
                        elevation: i == pos ? 3 : 1.5,
                        child: Center(
                          child: marks[i] != null
                              ? Icon(
                                  marks[i],
                                  key: Key('stairsMark_$i'),
                                  size: (width * 0.6).clamp(24.0, 72.0),
                                  color: const Color(0xFF3B2232),
                                )
                              : labels[i] == null
                              ? const SizedBox.expand()
                              : Text(labels[i]!, style: textStyle),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (pos != null)
              AnimatedPositioned(
                key: const Key('stairsCharacter'),
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 160),
                curve: Curves.easeOut,
                left: pos * (width + gap) + (width - characterSize) / 2,
                bottom: heightOf(pos) - characterSize * 0.12,
                width: characterSize,
                height: characterSize,
                child: IgnorePointer(child: ChubbyStar(size: characterSize)),
              ),
          ],
        );
      },
    );
  }
}
