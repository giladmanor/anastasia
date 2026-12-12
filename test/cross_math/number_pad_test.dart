import 'package:anastasia/app/app.dart';
import 'package:anastasia/core/theme/theme.dart';
import 'package:anastasia/games/cross_math/ui/number_pad.dart';
import 'package:anastasia/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final KeyShadowSpec spec = feltUnicornPack.keyShadow;

Future<List<int>> _pumpPad(
  WidgetTester tester, {
  bool reduceMotion = false,
}) async {
  final digits = <int>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(feltUnicornPack),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: Scaffold(
          body: Center(
            child: NumberPad(
              keySize: 80,
              enabled: true,
              onDigit: digits.add,
              onDelete: () {},
              onOk: () {},
            ),
          ),
        ),
      ),
    ),
  );
  return digits;
}

/// The shadow of the key that holds the button [id].
BoxShadow _shadow(WidgetTester tester, String id) {
  final box = tester.widget<DecoratedBox>(
    find.ancestor(
      of: find.byKey(Key(id)),
      matching: find.byKey(const ValueKey('pad_key_shadow')),
    ),
  );
  return (box.decoration as BoxDecoration).boxShadow!.single;
}

/// The downward move of the button [id].
double _drop(WidgetTester tester, String id) {
  final transform = tester.widget<Transform>(
    find
        .ancestor(of: find.byKey(Key(id)), matching: find.byType(Transform))
        .first,
  );
  return transform.transform.getTranslation().y;
}

void main() {
  testWidgets('A key shadow fades on press and comes back on release', (
    tester,
  ) async {
    final digits = await _pumpPad(tester);
    final rest = _shadow(tester, 'pad_5');
    expect(rest.color.a, closeTo(spec.boxShadow.color.a, 0.001));
    expect(rest.color.a, lessThanOrEqualTo(0.35), reason: 'a gentle shadow');
    expect(rest.blurRadius, spec.blurRadius);
    expect(rest.offset, spec.offset);
    expect(_drop(tester, 'pad_5'), 0);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('pad_5'))),
    );
    await tester.pump();
    await tester.pump(spec.pressDuration + const Duration(milliseconds: 10));
    final pressed = _shadow(tester, 'pad_5');
    expect(pressed.color.a, closeTo(0, 0.001));
    expect(pressed.offset.distance, closeTo(0, 0.001));
    expect(_drop(tester, 'pad_5'), closeTo(spec.pressDepth, 0.001));
    // Only the pressed key changes.
    expect(_shadow(tester, 'pad_6').color.a, rest.color.a);

    await gesture.up();
    // The input does not wait for the animation.
    expect(digits, [5]);
    await tester.pump();
    await tester.pump(spec.releaseDuration + const Duration(milliseconds: 10));
    final released = _shadow(tester, 'pad_5');
    expect(released.color.a, closeTo(rest.color.a, 0.001));
    expect(released.offset, rest.offset);
    expect(_drop(tester, 'pad_5'), closeTo(0, 0.001));
    await tester.pumpAndSettle();
  });

  testWidgets('With reduce motion, the shadow switches and the key stays', (
    tester,
  ) async {
    await _pumpPad(tester, reduceMotion: true);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('pad_ok'))),
    );
    await tester.pump();
    expect(_shadow(tester, 'pad_ok').color.a, 0);
    expect(_drop(tester, 'pad_ok'), 0);
    await gesture.up();
    await tester.pump();
    expect(_shadow(tester, 'pad_ok').color.a, spec.boxShadow.color.a);
    await tester.pumpAndSettle();
  });
}
