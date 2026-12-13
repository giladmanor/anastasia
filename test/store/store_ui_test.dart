import 'dart:convert';

import 'package:anastasia/app/app.dart';
import 'package:anastasia/core/debug/debug_labels_store.dart';
import 'package:anastasia/core/events/game_events.dart';
import 'package:anastasia/core/progress/profile_progress.dart';
import 'package:anastasia/core/progress/progress_repository.dart';
import 'package:anastasia/core/store/store_scope.dart';
import 'package:anastasia/core/store/store_screen.dart';
import 'package:anastasia/core/tts/voice_check_store.dart';
import 'package:anastasia/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_tts.dart';
import '../support/store_files.dart';
import '../support/test_game.dart';
import '../support/test_profiles.dart';

/// The app with [noa] (a girl) and a stored progress.
class StoreTestApp {
  StoreTestApp(ProfileProgress progress)
    : progress = MemoryProgressRepository({
        progress.profileId: jsonEncode(progress.toJson()),
      });

  final MemoryProgressRepository progress;
  final FakeTtsService tts = FakeTtsService();
  final GameEventBus bus = GameEventBus();
  final List<GameEvent> events = [];

  ProfileProgress get stored => ProfileProgress.fromJson(
    jsonDecode(progress.data[noa.id]!) as Map<String, Object?>,
  );

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    bus.events.listen(events.add);
    await tester.pumpWidget(
      AnastasiaApp(
        debugLabelsStore: MemoryDebugLabelsStore(),
        tts: tts,
        voiceCheckStore: MemoryVoiceCheckStore(),
        progressRepository: progress,
        profileRepository: profilesOf(),
        eventBus: bus,
        storeData: StoreData.of(loadStoreCatalogFiles()),
      ),
    );
    await tester.pumpAndSettle();
  }
}

String textOf(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(Key(key))).data!;

Future<void> openStoreFromHome(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('homeStarChip')));
  await tester.pumpAndSettle();
  expect(find.byType(StoreScreen), findsOneWidget);
}

void main() {
  testWidgets('The home star chip shows the balance and opens the store', (
    tester,
  ) async {
    final app = StoreTestApp(
      ProfileProgress(
        profileId: noa.id,
        stars: 50,
        starsSpent: 17,
        owned: ['pinky'],
      ),
    );
    await app.pump(tester);
    expect(textOf(tester, 'homeStarCount'), '33');

    await openStoreFromHome(tester);

    expect(find.text('חנות הכוכבים'), findsOneWidget);
    expect(textOf(tester, 'storeBalance'), '33');
    expect(find.byKey(const Key('storeOwned_pinky')), findsOneWidget);
    expect(find.byKey(const Key('storePrice_blinky')), findsOneWidget);
    expect(find.byKey(const Key('storePrice_roary')), findsOneWidget);
    expect(app.tts.spoken.last, 'בחרי דמות וקני אותה בכוכבים שלך!');
    final open = app.events.singleWhere((e) => e.type == 'store_open');
    expect(open.data, {'source': 'home', 'balance': 33, 'owned': 1});
  });

  testWidgets('An item that costs more shows how many more stars', (
    tester,
  ) async {
    final app = StoreTestApp(ProfileProgress(profileId: noa.id, stars: 18));
    await app.pump(tester);
    await openStoreFromHome(tester);

    expect(find.byKey(const Key('storePrice_pinky')), findsOneWidget);
    expect(find.byKey(const Key('storeNeedMore_hornlet')), findsOneWidget);
    expect(find.text('עוד 2 ותוכלי לקנות!'), findsNWidgets(3));
    expect(find.text('עוד 5 ותוכלי לקנות!'), findsOneWidget);

    // A tap gives an encouraging line and no dialog.
    await tester.tap(find.byKey(const Key('storeItem_roary')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('storeBuyDialog')), findsNothing);
    expect(app.tts.spoken.last, contains('עוד 5 כוכבים ושאגון יהיה שלך'));
    expect(app.stored.starsSpent, 0);
  });

  testWidgets('Buy flow: confirm, the stars fly, the item is owned', (
    tester,
  ) async {
    final app = StoreTestApp(ProfileProgress(profileId: noa.id, stars: 40));
    await app.pump(tester);
    await openStoreFromHome(tester);

    // "Not now" closes the dialog with no purchase.
    await tester.tap(find.byKey(const Key('storeItem_blinky')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('storeBuyDialog')), findsOneWidget);
    expect(find.text('לקנות את עינון ב־17 כוכבים?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('storeBuyNo')));
    await tester.pumpAndSettle();
    expect(app.stored.owned, isEmpty);

    await tester.tap(find.byKey(const Key('storeItem_blinky')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('storeBuyYes')));
    await tester.pump();
    // The balance goes down at once. The stars fly into the item.
    expect(textOf(tester, 'storeBalance'), '23');
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('flyingStar')), findsWidgets);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('flyingStar')), findsNothing);

    expect(find.byKey(const Key('storeOwned_blinky')), findsOneWidget);
    expect(app.tts.spoken.last, 'יש! עינון הצטרף אלייך!');
    final stored = app.stored;
    expect(stored.stars, 40);
    expect(stored.starsSpent, 17);
    expect(stored.owned, ['blinky']);
    final bought = app.events.singleWhere((e) => e.type == 'item_bought');
    expect(bought.data, {
      'item': 'blinky',
      'type': 'character',
      'price': 17,
      'balance': 23,
    });
    // Now roary (23) is affordable, and spiky (20) too.
    expect(find.byKey(const Key('storePrice_roary')), findsOneWidget);

    // Back on the home screen, the chip shows the new balance.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(textOf(tester, 'homeStarCount'), '23');
  });

  testWidgets('The star counter of the game opens the store, and a purchase '
      'stays after the next save of the game', (tester) async {
    final game = TestGame('level_00', 3);
    await game.repository.save(ProfileProgress(profileId: 'p1', stars: 20));
    await game.start(tester);
    expect(textOf(tester, 'starCount'), '20');

    await tester.tap(find.byKey(const Key('starCounter')));
    await tester.pumpAndSettle();
    expect(find.byType(StoreScreen), findsOneWidget);
    expect(game.eventsOf('store_open').single.data['source'], 'cross_math');

    await tester.tap(find.byKey(const Key('storeItem_pinky')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('storeBuyYes')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(textOf(tester, 'starCount'), '3');

    // A correct answer saves the progress of the game: the purchase stays.
    final cell = game.solveOrder.first;
    await game.enter(tester, cell, game.puzzle.solution[cell]!);
    expect(textOf(tester, 'starCount'), '4');
    final stored = await game.repository.load('p1');
    expect(stored.stars, 21);
    expect(stored.starsSpent, 17);
    expect(stored.owned, ['pinky']);
  });

  testWidgets('The reset text says that the purchases go too', (tester) async {
    final app = StoreTestApp(ProfileProgress(profileId: noa.id, stars: 1));
    await app.pump(tester);
    final context = tester.element(find.byKey(const Key('homeStarChip')));
    expect(
      AppLocalizations.of(context).resetProgressBody,
      contains('הדמויות שנקנו בחנות'),
    );
  });
}
