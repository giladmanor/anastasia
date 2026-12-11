import 'dart:ui' as ui;

import 'package:anastasia/core/theme/felt_texture.dart';
import 'package:anastasia/core/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A small tile, so that the tests run fast.
final FeltTextureSpec smallSpec = FeltTextureSpec.fromJson({
  ...feltUnicornPack.texture.toJson(),
  'tileSize': 64,
});

void main() {
  tearDown(FeltTextureCache.clear);

  group('Felt base pixels', () {
    test('A fixed seed gives the same tile each time', () {
      final a = feltBasePixels(smallSpec, 64);
      final b = feltBasePixels(smallSpec, 64);
      expect(a, b);
      expect(a.length, 64 * 64 * 4);
    });

    test('A different seed gives a different tile', () {
      final other = FeltTextureSpec.fromJson({
        ...smallSpec.toJson(),
        'seed': smallSpec.seed + 1,
      });
      expect(feltBasePixels(other, 64), isNot(feltBasePixels(smallSpec, 64)));
    });

    test('The pixels are opaque and near the base color', () {
      final pixels = feltBasePixels(smallSpec, 64);
      final base = smallSpec.baseColor;
      var red = 0.0;
      for (var i = 0; i < pixels.length; i += 4) {
        expect(pixels[i + 3], 255);
        red += pixels[i];
      }
      final meanRed = red / (64 * 64);
      expect((meanRed - base.r * 255).abs(), lessThan(20));
    });

    test('The tile is seamless: the opposite edges are close', () {
      const size = 64;
      final pixels = feltBasePixels(smallSpec, size);
      int at(int x, int y) => pixels[(y * size + x) * 4];
      var edge = 0.0;
      var inner = 0.0;
      for (var y = 0; y < size; y++) {
        // The step across the wrap is like a step inside the tile.
        edge += (at(size - 1, y) - at(0, y)).abs();
        inner += (at(31, y) - at(32, y)).abs();
      }
      expect(edge, lessThan(inner * 2 + size * 8));
    });
  });

  test('The background painter paints without errors', () async {
    final painter = FeltBackgroundPainter(spec: feltUnicornPack.texture);
    final recorder = ui.PictureRecorder();
    painter.paint(Canvas(recorder), const Size(1280, 800));
    recorder.endRecording().dispose();
    expect(
      painter.shouldRepaint(
        FeltBackgroundPainter(spec: feltUnicornPack.texture),
      ),
      isFalse,
    );
  });

  testWidgets('The cache makes the tile one time and shares it', (
    tester,
  ) async {
    await tester.runAsync(() async {
      expect(FeltTextureCache.peek(smallSpec, 2), isNull);
      final first = FeltTextureCache.obtain(smallSpec, 2);
      final second = FeltTextureCache.obtain(smallSpec, 2);
      final images = await Future.wait([first, second]);
      expect(identical(images[0], images[1]), isTrue);
      expect(images[0].width, 128);
      expect(FeltTextureCache.generatedCount, 1);
      expect(identical(FeltTextureCache.peek(smallSpec, 2), images[0]), isTrue);

      final again = await FeltTextureCache.obtain(smallSpec, 2);
      expect(identical(again, images[0]), isTrue);
      expect(FeltTextureCache.generatedCount, 1);

      // A different resolution is a different tile.
      await FeltTextureCache.obtain(smallSpec, 1);
      expect(FeltTextureCache.generatedCount, 2);

      // The painter paints the tile without errors.
      final recorder = ui.PictureRecorder();
      FeltBackgroundPainter(
        spec: smallSpec,
        tile: images[0],
        tilePixelRatio: 2,
      ).paint(Canvas(recorder), const Size(300, 200));
      recorder.endRecording().dispose();
    });
  });

  testWidgets('FeltBackground shows the tile when it is ready', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(feltUnicornPack),
        home: FeltBackground(spec: smallSpec, child: const Text('x')),
      ),
    );
    FeltBackgroundPainter painter() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<FeltBackgroundPainter>()
        // The page route also has a background, with the texture of the pack.
        .singleWhere((painter) => painter.spec == smallSpec);
    // At first the tile is not ready. The base color shows.
    expect(painter().tile, isNull);

    // The tile is made in a real isolate. Let real time pass, and pump the
    // fake clock, until the tile is ready.
    for (var i = 0; i < 40 && painter().tile == null; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    expect(painter().tile, isNotNull);
    expect(find.text('x'), findsOneWidget);
  });
}
