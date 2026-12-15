import 'package:anastasia/core/debug/debug_labels_overlay.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The colors of the dots of the UI debug labels.
const Color magentaDot = Color(0xFFFF00FF);
const Color greenDot = Color(0xFF00C853);
const Color whiteRing = Color(0xFFFFFFFF);
const Color blackRing = Color(0xFF000000);

/// The four corners of [r].
List<Offset> cornersOf(Rect r) => [
  r.topLeft,
  r.topRight,
  r.bottomLeft,
  r.bottomRight,
];

/// Checks that the center of the dot of each visible text is exactly on a
/// corner of the rect of its hover outline.
void expectDotsOnOutlineCorners(DebugLabelsOverlayState state) {
  expect(state.snapshot.tags, isNotEmpty);
  for (final tag in state.snapshot.tags) {
    final outline = state.outlineRect(tag.id)!;
    // The outline is in the area of the text.
    expect(tag.rect.inflate(0.001).contains(outline.topLeft), isTrue);
    expect(
      cornersOf(outline),
      contains(state.dotCenter(tag.id)),
      reason: '${tag.id}: outline $outline, dot ${state.dotCenter(tag.id)}',
    );
  }
}

/// One circle that the overlay paints.
typedef PaintedCircle = ({
  Offset center,
  double radius,
  Color color,
  PaintingStyle style,
  double strokeWidth,
});

/// The circles that the dots layer of the overlay paints, in order.
List<PaintedCircle> paintedCircles() {
  final circles = <PaintedCircle>[];
  expect(
    debugLabelsPaint,
    paints..everything((method, args) {
      if (method == #drawCircle) {
        final paint = args[2] as Paint;
        circles.add((
          center: args[0] as Offset,
          radius: args[1] as double,
          color: paint.color,
          style: paint.style,
          strokeWidth: paint.strokeWidth,
        ));
      }
      return true;
    }),
  );
  return circles;
}

/// Checks that the overlay paints a dot at [center] with a fill of [radius]
/// and [color], then a white ring (1 px) and a black ring (1 px) outside the
/// white ring.
void expectDotWithRings(Offset center, double radius, Color color) {
  final circles = paintedCircles();
  final i = circles.indexWhere(
    (c) =>
        c.center == center &&
        c.radius == radius &&
        c.style == PaintingStyle.fill,
  );
  expect(i, isNot(-1), reason: 'no fill of radius $radius at $center');
  expect(circles.length, greaterThan(i + 2));
  final fill = circles[i];
  final white = circles[i + 1];
  final black = circles[i + 2];
  expect(fill.color, isSameColorAs(color));
  expect(white.center, center);
  expect(white.color, isSameColorAs(whiteRing));
  expect(white.style, PaintingStyle.stroke);
  expect(white.strokeWidth, 1);
  expect(white.radius, radius + 0.5);
  expect(black.center, center);
  expect(black.color, isSameColorAs(blackRing));
  expect(black.style, PaintingStyle.stroke);
  // The black ring has the same width as the white ring, just outside it.
  expect(black.strokeWidth, white.strokeWidth);
  expect(black.radius, radius + 1.5);
}

/// The paint of the dots layer of the overlay.
Finder get debugLabelsPaint => find.descendant(
  of: find.byKey(const Key('debugLabelsLayer')),
  matching: find.byType(CustomPaint),
);
