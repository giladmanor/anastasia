import 'dart:ui' as ui;

import 'package:anastasia/core/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Paints [border] in [rect] on a recording canvas.
void _paint(ShapeBorder border, Rect rect) {
  final recorder = ui.PictureRecorder();
  border.paint(Canvas(recorder), rect, textDirection: TextDirection.rtl);
  recorder.endRecording().dispose();
}

void main() {
  const stitch = StitchStyle(
    color: Color(0xFFFFFFFF),
    holeColor: Color(0x66000000),
    shadowColor: Color(0x33000000),
  );

  group('StitchedBorder', () {
    test('It paints shapes of many sizes without errors', () {
      for (final sides in StitchSides.values) {
        for (final radius in [0.0, 8.0, 22.0, 1000.0]) {
          final border = StitchedBorder(
            borderRadius: BorderRadius.circular(radius),
            stitch: stitch,
            sides: sides,
            side: const BorderSide(width: 1.5),
          );
          for (final rect in const [
            Rect.zero,
            Rect.fromLTWH(0, 0, 4, 4),
            Rect.fromLTWH(10, 10, 56, 56),
            Rect.fromLTWH(0, 0, 320, 72),
            Rect.fromLTWH(0, 0, 1920, 1200),
          ]) {
            _paint(border, rect);
          }
        }
      }
    });

    test('copyWith keeps the stitches when a button sets the side', () {
      final border = StitchedBorder(
        borderRadius: BorderRadius.circular(12),
        stitch: stitch,
      );
      final copy = border.copyWith(side: const BorderSide(width: 2));
      expect(copy.stitch, stitch);
      expect(copy.borderRadius, BorderRadius.circular(12));
      expect(copy.side.width, 2);
    });

    test('scale and lerp give a StitchedBorder', () {
      final a = StitchedBorder(
        borderRadius: BorderRadius.circular(10),
        stitch: stitch,
      );
      final b = StitchedBorder(
        borderRadius: BorderRadius.circular(30),
        stitch: stitch.copyWith(dashLength: 11),
      );
      final scaled = a.scale(2);
      expect(scaled.stitch.dashLength, stitch.dashLength * 2);
      final mid = ShapeBorder.lerp(a, b, 0.5)! as StitchedBorder;
      expect(mid.borderRadius, BorderRadius.circular(20));
      expect(mid.stitch.dashLength, (stitch.dashLength + 11) / 2);
    });

    test('The paths are the paths of the rounded rectangle', () {
      final border = StitchedBorder(borderRadius: BorderRadius.circular(8));
      const rect = Rect.fromLTWH(0, 0, 100, 40);
      final outer = border.getOuterPath(rect);
      expect(outer.contains(const Offset(50, 20)), isTrue);
      expect(outer.contains(const Offset(0.5, 0.5)), isFalse);
    });
  });

  test('StitchedInputBorder paints with and without a side', () {
    const plain = StitchedInputBorder(stitch: stitch);
    final focused = plain.copyWith(borderSide: const BorderSide(width: 2));
    expect(plain.isOutline, isFalse);
    expect(focused.stitch, stitch);
    for (final border in [plain, focused]) {
      final recorder = ui.PictureRecorder();
      border.paint(Canvas(recorder), const Rect.fromLTWH(0, 0, 300, 56));
      recorder.endRecording().dispose();
    }
  });

  testWidgets('Stitched sews a custom widget with the stitches of the pack', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(feltUnicornPack),
        home: const Center(
          child: Stitched(
            color: Color(0xFFFFFFFF),
            surface: StitchSurface.small,
            elevation: 2,
            padding: EdgeInsets.all(12),
            child: Text('7'),
          ),
        ),
      ),
    );
    final boxes = tester.widgetList<DecoratedBox>(
      find.descendant(
        of: find.byType(Stitched),
        matching: find.byType(DecoratedBox),
      ),
    );
    final foreground = boxes.singleWhere(
      (box) => box.position == DecorationPosition.foreground,
    );
    final shape =
        (foreground.decoration as ShapeDecoration).shape as StitchedBorder;
    expect(shape.stitch, feltUnicornPack.stitches.small);
    expect(find.text('7'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
