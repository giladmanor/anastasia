// Makes screenshots of the star store and of a peeking character at the
// size of the Tab A9+ (1920 × 1200, pixel ratio 1.5), with a real font and
// no debug banner.
//
// Run: flutter test tools/screenshots/store_screenshots_test.dart
//   --dart-define=SHOTS=/path/to/folder
//
// The test loads the Hebrew system font of macOS (see
// hint_screenshots_test.dart). It is not part of `flutter test`.
import 'dart:convert';

import 'package:anastasia/app/app.dart';
import 'package:anastasia/core/audio/audio_scope.dart';
import 'package:anastasia/core/audio/sound_effects.dart';
import 'package:anastasia/core/events/game_event_scope.dart';
import 'package:anastasia/core/events/game_events.dart';
import 'package:anastasia/core/profiles/profile.dart';
import 'package:anastasia/core/progress/profile_progress.dart';
import 'package:anastasia/core/progress/progress_repository.dart';
import 'package:anastasia/core/progress/progress_scope.dart';
import 'package:anastasia/core/store/peek_config.dart';
import 'package:anastasia/core/store/store_scope.dart';
import 'package:anastasia/core/store/store_screen.dart';
import 'package:anastasia/core/tts/tts_scope.dart';
import 'package:anastasia/games/cross_math/cross_math_screen.dart';
import 'package:anastasia/games/cross_math/logic/hint_progress.dart';
import 'package:anastasia/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../test/support/curriculum_files.dart';
import '../../test/support/fake_tts.dart';
import '../../test/support/store_files.dart';
import 'hint_screenshots_test.dart' show Shooter, loadFonts, shotTheme;

const ChildProfile girl = ChildProfile(
  id: 'shot',
  name: 'נועה',
  gender: Gender.female,
);

DateTime fakeNow = DateTime(2026, 12, 12, 10);

Future<void> pumpApp(
  WidgetTester tester,
  ProfileProgress progress,
  Widget home, {
  PeekConfig peek = const PeekConfig(),
}) async {
  tester.view.physicalSize = const Size(1920, 1200);
  tester.view.devicePixelRatio = 1.5;
  final tts = FakeTtsService();
  await tts.checkVoice();
  final catalog = loadStoreCatalogFiles();
  await tester.pumpWidget(
    RepaintBoundary(
      key: Shooter.frame,
      child: TtsScope(
        tts: tts,
        child: GameEventScope(
          bus: GameEventBus(),
          child: AudioScope(
            effects: const SilentSoundEffects(),
            child: ProgressScope(
              repository: MemoryProgressRepository({
                girl.id: jsonEncode(progress.toJson()),
              }),
              child: StoreScope(
                data: StoreData.of(catalog, peek),
                child: ProfileScope(
                  profile: girl,
                  child: MaterialApp(
                    debugShowCheckedModeBanner: false,
                    locale: const Locale('he'),
                    supportedLocales: AppLocalizations.supportedLocales,
                    localizationsDelegates: appLocalizationsDelegates,
                    theme: shotTheme(),
                    home: home,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  // The felt texture is made in the background. The images decode in the
  // background too.
  final context = tester.element(find.byType(MaterialApp));
  await tester.runAsync(() async {
    for (final item in catalog.items) {
      // ignore: use_build_context_synchronously
      await precacheImage(AssetImage(item.image), context);
    }
    await Future.delayed(const Duration(seconds: 1));
  });
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  setUpAll(loadFonts);

  // Two owned characters, a balance of 19: some items cost more.
  ProfileProgress storeProgress() => ProfileProgress(
    profileId: girl.id,
    stars: 53,
    starsSpent: 34,
    owned: ['pinky', 'sprout'],
  );

  testWidgets('store', (tester) async {
    await pumpApp(tester, storeProgress(), const StoreScreen(source: 'home'));
    await tester.pumpAndSettle();
    await Shooter(tester).shot('store');

    await tester.tap(find.byKey(const Key('storeItem_blinky')));
    await tester.pumpAndSettle();
    await Shooter(tester).shot('store_buy_confirm');

    await tester.tap(find.byKey(const Key('storeBuyYes')));
    await tester.pumpAndSettle();
    await Shooter(tester).shot('store_after_buy');
  });

  testWidgets('peek', (tester) async {
    const peek = PeekConfig(
      firstDelay: SecondsRange(2, 2),
      stay: SecondsRange(3, 3),
      retrySeconds: 0.5,
    );
    await pumpApp(
      tester,
      storeProgress(),
      CrossMathScreen(
        curriculum: loadCurriculumFiles(),
        adaptation: loadAdaptationFile(),
        seed: 1,
        startLevelId: 'level_00',
        hintStore: InMemoryHintProgressStore()..markIntroSeen(girl.id),
        clock: () => fakeNow,
      ),
      peek: peek,
    );
    // Select a cell, so the peek must avoid its equations and the pad.
    final cells = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('cell_'),
    );
    if (cells.evaluate().isNotEmpty) {
      await tester.tap(cells.first, warnIfMissed: false);
    }
    // Wait for the peek, then for the middle of its stay.
    final peekFinder = find.byKey(const Key('peekCharacter'));
    for (var i = 0; i < 200 && peekFinder.evaluate().isEmpty; i++) {
      fakeNow = fakeNow.add(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));
    }
    for (var i = 0; i < 6; i++) {
      fakeNow = fakeNow.add(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(peekFinder, findsOneWidget);
    await Shooter(tester).shot('peek');
    // Let the peek end.
    for (var i = 0; i < 40; i++) {
      fakeNow = fakeNow.add(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));
    }
  });
}
