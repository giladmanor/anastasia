import 'package:anastasia/app/app.dart';
import 'package:anastasia/core/profiles/profile.dart';
import 'package:anastasia/core/progress/profile_progress.dart';
import 'package:anastasia/core/store/peek_config.dart';
import 'package:anastasia/core/store/peek_layer.dart';
import 'package:anastasia/core/store/store_catalog.dart';
import 'package:anastasia/core/store/store_scope.dart';
import 'package:anastasia/core/tts/tts_scope.dart';
import 'package:anastasia/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_tts.dart';
import '../support/store_files.dart';
import '../support/test_game.dart';
import '../support/test_profiles.dart';

/// Short times, so a test can wait for a peek.
const PeekConfig fastPeek = PeekConfig(
  firstDelay: SecondsRange(3, 3),
  interval: SecondsRange(40, 40),
  stay: SecondsRange(2, 2),
  slideSeconds: 0.4,
  retrySeconds: 2,
);

/// A clock that the test moves with each pump.
class FakeClock {
  DateTime now = DateTime(2026, 12, 12, 10);

  DateTime call() => now;

  Future<void> pump(WidgetTester tester, Duration duration) async {
    // Small steps, so the periodic timer and the animation both run.
    const step = Duration(milliseconds: 250);
    var left = duration;
    while (left > Duration.zero) {
      final d = left < step ? left : step;
      now = now.add(d);
      await tester.pump(d);
      left -= d;
    }
  }
}

final Finder peek = find.byKey(const Key('peekCharacter'));

void main() {
  final catalog = loadStoreCatalogFiles();
  final characters = catalog.ofType(StoreItemType.character).take(3).toList();

  Future<void> pumpLayer(
    WidgetTester tester,
    FakeClock clock, {
    required bool Function() busy,
    FakeTtsService? tts,
    bool reduceMotion = false,
    List<Rect> Function()? avoid,
  }) async {
    tester.view.physicalSize = const Size(1920, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      TtsScope(
        tts: tts ?? FakeTtsService(),
        child: ProfileScope(
          profile: noa,
          child: MaterialApp(
            locale: const Locale('he'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: appLocalizationsDelegates,
            home: MediaQuery(
              data: MediaQueryData(
                size: const Size(1920, 1200),
                disableAnimations: reduceMotion,
              ),
              child: Scaffold(
                body: Stack(
                  children: [
                    Positioned.fill(
                      child: PeekLayer(
                        characters: characters,
                        config: fastPeek,
                        busy: busy,
                        avoid: avoid,
                        clock: clock.call,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('A peek waits while the host is busy, then slides in and out', (
    tester,
  ) async {
    final clock = FakeClock();
    var busy = true;
    await pumpLayer(tester, clock, busy: () => busy);

    await clock.pump(tester, const Duration(seconds: 6));
    expect(peek, findsNothing);

    busy = false;
    await clock.pump(tester, const Duration(seconds: 3));
    expect(peek, findsOneWidget);
    // The character is partly in the screen.
    final rect = tester.getRect(peek);
    final screen = Offset.zero & const Size(1920, 1200);
    expect(screen.overlaps(rect), isTrue);
    expect(screen.intersect(rect).width, lessThan(rect.width + 1));

    // 0.4 + 2 + 0.4 seconds on the screen, then the character goes.
    await clock.pump(tester, const Duration(seconds: 3));
    expect(peek, findsNothing);
  });

  testWidgets('A tap makes the character giggle, and the voice waits', (
    tester,
  ) async {
    final clock = FakeClock();
    final tts = FakeTtsService();
    await tts.checkVoice();
    await pumpLayer(tester, clock, busy: () => false, tts: tts);
    await clock.pump(tester, const Duration(seconds: 4));
    expect(peek, findsOneWidget);
    await tester.tap(peek, warnIfMissed: false);
    await tester.pump();
    expect(tts.spoken.last, 'הִי הִי! מצאת אותי!');
    final count = tts.spoken.length;
    await tester.tap(peek, warnIfMissed: false);
    await tester.pump();
    // The voice gap is 30 seconds: no second line.
    expect(tts.spoken.length, count);
    await clock.pump(tester, const Duration(seconds: 3));
  });

  testWidgets('No peek when every place covers an avoided part', (
    tester,
  ) async {
    final clock = FakeClock();
    await pumpLayer(
      tester,
      clock,
      busy: () => false,
      avoid: () => [const Rect.fromLTWH(0, 0, 1920, 1200)],
    );
    await clock.pump(tester, const Duration(seconds: 10));
    expect(peek, findsNothing);
  });

  testWidgets('With reduce motion, the character fades in place', (
    tester,
  ) async {
    final clock = FakeClock();
    await pumpLayer(tester, clock, busy: () => false, reduceMotion: true);
    await clock.pump(tester, const Duration(seconds: 3));
    await clock.pump(tester, const Duration(milliseconds: 250));
    expect(peek, findsOneWidget);
    final first = tester.getRect(peek);
    await clock.pump(tester, const Duration(milliseconds: 750));
    // The place does not change: only the opacity.
    expect(tester.getRect(peek), first);
    final opacity = tester.widget<Opacity>(
      find.ancestor(of: peek, matching: find.byType(Opacity)).first,
    );
    expect(opacity.opacity, greaterThan(0));
    await clock.pump(tester, const Duration(seconds: 3));
  });

  testWidgets('In the game, the peek does not show during a hint', (
    tester,
  ) async {
    final clock = FakeClock();
    final game = TestGame(
      'level_00',
      3,
      clock: clock.call,
      storeData: StoreData.of(catalog, fastPeek),
    );
    await game.repository.save(
      ProfileProgress(profileId: 'p1', stars: 40, owned: ['pinky']),
    );
    await game.start(tester);

    final cell = game.solveOrder.first;
    await tester.tap(find.byKey(Key('cell_${cell.id}')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('hintButton')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('hintPanel')), findsOneWidget);

    await clock.pump(tester, const Duration(seconds: 8));
    expect(find.byKey(const Key('hintPanel')), findsOneWidget);
    expect(peek, findsNothing);

    await tester.tap(find.byKey(const Key('hintCloseButton')));
    await clock.pump(tester, const Duration(seconds: 3));
    expect(find.byKey(const Key('hintPanel')), findsNothing);
    expect(peek, findsOneWidget);
    expect(find.byKey(const Key('peek_pinky')), findsOneWidget);

    // The character covers no part of the pad and of the active equation.
    final rect = tester.getRect(peek);
    expect(
      rect.overlaps(tester.getRect(find.byKey(const Key('pad_5')))),
      isFalse,
    );
    expect(
      rect.overlaps(tester.getRect(find.byKey(Key('cell_${cell.id}')))),
      isFalse,
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });
}
