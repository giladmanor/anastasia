import 'package:anastasia/core/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

ShapeBorder? _shape(ButtonStyle? style) => style?.shape?.resolve({});

/// Finds the [Material] that a button paints, and gives its shape.
ShapeBorder? _renderedShape(WidgetTester tester, Finder button) {
  final material = tester.widget<Material>(
    find.descendant(of: button, matching: find.byType(Material)).first,
  );
  return material.shape;
}

void main() {
  final theme = buildAppTheme(feltUnicornPack);
  final stitches = feltUnicornPack.stitches;

  group('buildAppTheme', () {
    test('The theme loads with the colors and the pack', () {
      final scheme = theme.colorScheme;
      expect(scheme.primary, feltUnicornPack.palette.primary);
      expect(scheme.onSurface, feltUnicornPack.palette.text);
      expect(scheme.surface, feltUnicornPack.palette.surface);
      expect(theme.scaffoldBackgroundColor, Colors.transparent);
      expect(theme.extension<ThemePackTheme>()?.pack, feltUnicornPack);
    });

    test('All button themes use StitchedBorder', () {
      final styles = {
        'elevated': theme.elevatedButtonTheme.style,
        'filled': theme.filledButtonTheme.style,
        'outlined': theme.outlinedButtonTheme.style,
        'text': theme.textButtonTheme.style,
        'icon': theme.iconButtonTheme.style,
      };
      for (final entry in styles.entries) {
        expect(
          _shape(entry.value),
          isA<StitchedBorder>(),
          reason: '${entry.key} button',
        );
      }
      expect(
        (_shape(theme.filledButtonTheme.style)! as StitchedBorder).stitch,
        stitches.onDark,
      );
      expect(
        (_shape(theme.outlinedButtonTheme.style)! as StitchedBorder).stitch,
        stitches.onLight,
      );
    });

    test('Cards, dialogs, chips, bars, and fields are stitched', () {
      expect(theme.cardTheme.shape, isA<StitchedBorder>());
      expect(theme.dialogTheme.shape, isA<StitchedBorder>());
      expect(theme.chipTheme.shape, isA<StitchedBorder>());
      expect(theme.popupMenuTheme.shape, isA<StitchedBorder>());
      expect(theme.floatingActionButtonTheme.shape, isA<StitchedBorder>());
      final bar = theme.appBarTheme.shape! as StitchedBorder;
      expect(bar.sides, StitchSides.horizontal);
      expect(theme.inputDecorationTheme.border, isA<StitchedInputBorder>());
      expect(
        theme.inputDecorationTheme.focusedBorder,
        isA<StitchedInputBorder>(),
      );
    });

    test('Each platform puts pages on the felt background', () {
      for (final platform in TargetPlatform.values) {
        expect(
          theme.pageTransitionsTheme.builders[platform],
          isA<FeltPageTransitionsBuilder>(),
          reason: platform.name,
        );
      }
    });
  });

  testWidgets('Material buttons paint the stitched shape with no change', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: Wrap(
            children: [
              ElevatedButton(onPressed: () {}, child: const Text('e')),
              FilledButton(onPressed: () {}, child: const Text('f')),
              OutlinedButton(onPressed: () {}, child: const Text('o')),
              TextButton(onPressed: () {}, child: const Text('t')),
              IconButton(onPressed: () {}, icon: const Icon(Icons.star)),
              const Card(child: Text('c')),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    for (final type in [
      ElevatedButton,
      FilledButton,
      OutlinedButton,
      TextButton,
      IconButton,
    ]) {
      expect(
        _renderedShape(tester, find.byType(type)),
        isA<StitchedBorder>(),
        reason: '$type',
      );
    }
    // OutlinedButton adds its side to the shape. The stitches stay.
    final outlined =
        _renderedShape(tester, find.byType(OutlinedButton))! as StitchedBorder;
    expect(outlined.side.width, greaterThan(0));
    expect(outlined.stitch, stitches.onLight);
    expect(_renderedShape(tester, find.byType(Card)), isA<StitchedBorder>());

    // Press a button: the ink repaints the stitched shape without errors.
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('A text field uses the stitched input border', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: const Scaffold(
          body: TextField(decoration: InputDecoration(labelText: 'x')),
        ),
      ),
    );
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    final decorator = tester.widget<InputDecorator>(
      find.byType(InputDecorator),
    );
    final themed = decorator.decoration.applyDefaults(
      theme.inputDecorationTheme,
    );
    expect(themed.focusedBorder, isA<StitchedInputBorder>());
    expect(tester.takeException(), isNull);
  });
}
