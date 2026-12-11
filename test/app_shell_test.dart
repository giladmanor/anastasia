import 'package:anastasia/app/app.dart';
import 'package:anastasia/core/profiles/profile.dart';
import 'package:anastasia/games/cross_math/cross_math_screen.dart';
import 'package:anastasia/core/settings/parent_gate_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('The default layout is Hebrew and RTL', (tester) async {
    await tester.pumpWidget(const AnastasiaApp());
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(Scaffold));
    expect(Localizations.localeOf(context).languageCode, 'he');
    expect(Directionality.of(context), TextDirection.rtl);
    expect(find.text('אנסטסיה'), findsOneWidget);
    expect(find.text('תשבץ מספרים'), findsOneWidget);
  });

  testWidgets('The game list opens the cross math placeholder', (tester) async {
    await tester.pumpWidget(const AnastasiaApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('game_cross_math')));
    await tester.pumpAndSettle();

    expect(find.byType(CrossMathScreen), findsOneWidget);
  });

  testWidgets('The settings button opens the parent gate', (tester) async {
    await tester.pumpWidget(const AnastasiaApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('settingsButton')));
    await tester.pumpAndSettle();

    expect(find.byType(ParentGateScreen), findsOneWidget);
  });

  testWidgets('The home screen shows the greeting for the profile gender', (
    tester,
  ) async {
    const boy = ChildProfile(id: 'b', gender: Gender.male);
    await tester.pumpWidget(const AnastasiaApp(profile: boy));
    await tester.pumpAndSettle();
    expect(find.text('שלום! בוא נפתור תשבץ מספרים.'), findsOneWidget);

    const girl = ChildProfile(id: 'g', gender: Gender.female);
    await tester.pumpWidget(const AnastasiaApp(profile: girl));
    await tester.pumpAndSettle();
    expect(find.text('שלום! בואי נפתור תשבץ מספרים.'), findsOneWidget);
  });
}
