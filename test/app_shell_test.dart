import 'package:anastasia/app/app.dart';
import 'package:anastasia/core/debug/debug_labels_store.dart';
import 'package:anastasia/core/profiles/profile_repository.dart';
import 'package:anastasia/core/progress/progress_repository.dart';
import 'package:anastasia/core/settings/settings_screen.dart';
import 'package:anastasia/core/tts/voice_check_store.dart';
import 'package:anastasia/games/cross_math/cross_math_screen.dart';
import 'package:anastasia/games/cross_math/ui/grid_board.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_tts.dart';
import 'support/test_profiles.dart';

/// The app with a fake voice, so that the tests need no platform code.
AnastasiaApp testApp({MemoryProfileRepository? profiles}) => AnastasiaApp(
  debugLabelsStore: MemoryDebugLabelsStore(),
  tts: FakeTtsService(),
  voiceCheckStore: MemoryVoiceCheckStore(),
  progressRepository: MemoryProgressRepository(),
  profileRepository: profiles ?? profilesOf(),
);

void main() {
  testWidgets('The default layout is Hebrew and RTL', (tester) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(Scaffold));
    expect(Localizations.localeOf(context).languageCode, 'he');
    expect(Directionality.of(context), TextDirection.rtl);
    expect(find.text('Home School'), findsOneWidget);
    expect(find.text('תשבץ מספרים'), findsOneWidget);
  });

  testWidgets('The game list opens the cross math game', (tester) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('game_cross_math')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(CrossMathScreen), findsOneWidget);

    // The screen loads the curriculum from the real assets. The load is real
    // I/O, so it must run outside the fake time of the test.
    for (var i = 0; i < 50 && find.byType(GridBoard).evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.byType(GridBoard), findsOneWidget);
    expect(find.byKey(const Key('pad_ok')), findsOneWidget);
  });

  testWidgets('The settings button opens the settings directly (no gate)', (
    tester,
  ) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('settingsButton')));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.byKey(const Key('profilesButton')), findsOneWidget);
    expect(find.text('הפרופיל הפעיל: נועה'), findsOneWidget);
  });

  testWidgets('The home screen greets the child by name and gender', (
    tester,
  ) async {
    await tester.pumpWidget(testApp(profiles: profilesOf([dan])));
    await tester.pumpAndSettle();
    expect(find.text('שלום דן! בוא נפתור תשבץ מספרים.'), findsOneWidget);

    // A new app, not an update of the old app state.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(testApp(profiles: profilesOf([noa])));
    await tester.pumpAndSettle();
    expect(find.text('שלום נועה! בואי נפתור תשבץ מספרים.'), findsOneWidget);
  });
}
