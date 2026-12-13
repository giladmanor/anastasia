import 'package:anastasia/core/events/game_events.dart';
import 'package:anastasia/core/progress/profile_progress.dart';
import 'package:anastasia/core/profiles/profile_list_screen.dart';
import 'package:anastasia/core/settings/settings_screen.dart';
import 'package:anastasia/core/settings/voice_check_screen.dart';
import 'package:anastasia/core/store/store_screen.dart';
import 'package:anastasia/games/cross_math/cross_math_screen.dart';
import 'package:anastasia/games/cross_math/ui/grid_board.dart';
import 'package:anastasia/games/music_lab/music_lab_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/music_test_app.dart';
import 'support/test_game.dart';
import 'support/test_profiles.dart';

/// Each button of the app shell, the settings, the profiles, the store, and
/// the cross math game does its action. The tests of the full app run with
/// the UI debug labels off and on: a tag must never block a control.
///
/// Caution: a loop of microtasks also stops the timer of the test timeout.
/// Run the tests with a timeout of the process to find a hang.
void main() {
  const timeout = Timeout(Duration(seconds: 60));

  // The asset bundle keeps the futures of the loads. A load that started in
  // the fake time of an earlier test never completes in a new test.
  setUp(rootBundle.clear);

  /// Defines [body] two times: with the debug labels off and on.
  void both(
    String name,
    Future<void> Function(WidgetTester tester, bool labels) body,
  ) {
    for (final labels in [false, true]) {
      testWidgets(
        '$name (debug labels ${labels ? 'on' : 'off'})',
        (tester) => body(tester, labels),
        timeout: timeout,
      );
    }
  }

  /// Waits for [finder]. The assets load with real I/O, so the wait runs
  /// outside the fake time of the test.
  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 250 && finder.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(finder, findsWidgets);
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  both('the home screen: the speakers, the games, the chip, and settings', (
    tester,
    labels,
  ) async {
    final app = MusicTestApp(
      ProfileProgress(profileId: noa.id, stars: 40),
      0,
      labels,
    );
    await app.pump(tester);
    for (final key in [
      'speakGreetingButton',
      'speakGame_cross_math',
      'speakGame_music_lab',
    ]) {
      final before = app.tts.spoken.length;
      await tapKey(tester, key);
      expect(app.tts.spoken.length, before + 1, reason: key);
    }
    await tapKey(tester, 'game_music_lab');
    expect(find.byType(MusicLabScreen), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // The star chip opens the store. "Not now" and "yes" in the dialog.
    await tapKey(tester, 'homeStarChip');
    expect(find.byType(StoreScreen), findsOneWidget);
    await tapKey(tester, 'storeItem_blinky');
    expect(find.byKey(const Key('storeBuyDialog')), findsOneWidget);
    await tapKey(tester, 'storeBuyNo');
    expect(find.byKey(const Key('storeBuyDialog')), findsNothing);
    expect(app.stored.owned, isEmpty);
    await tapKey(tester, 'storeItem_blinky');
    await tapKey(tester, 'storeBuyYes');
    expect(app.stored.owned, ['blinky']);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(StoreScreen), findsNothing);

    await tapKey(tester, 'settingsButton');
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  both('the settings: the voice, the switch, and the reset dialog', (
    tester,
    labels,
  ) async {
    final app = MusicTestApp(
      ProfileProgress(profileId: noa.id, stars: 5),
      0,
      labels,
    );
    await app.pump(tester);
    await tapKey(tester, 'settingsButton');
    var before = app.tts.spoken.length;
    await tapKey(tester, 'testVoiceButton');
    expect(app.tts.spoken.length, before + 1);

    // The voice check: test, yes, no, check again, close.
    await tapKey(tester, 'voiceCheckButton');
    expect(find.byType(VoiceCheckScreen), findsOneWidget);
    before = app.tts.spoken.length;
    await tapKey(tester, 'voiceTestButton');
    expect(app.tts.spoken.length, before + 1);
    await tapKey(tester, 'voiceHeardYes');
    expect(find.byKey(const Key('voiceHeardNo')), findsOneWidget);
    await tapKey(tester, 'voiceHeardNo');
    final checks = app.tts.checks;
    await tapKey(tester, 'voiceRecheckButton');
    expect(app.tts.checks, checks + 1);
    await tapKey(tester, 'voiceCloseButton');
    expect(find.byType(VoiceCheckScreen), findsNothing);

    // The debug labels switch changes the mode.
    final tile = find.byKey(const Key('debugLabelsSwitch'));
    await tester.ensureVisible(tile);
    bool value() => tester.widget<SwitchListTile>(tile).value;
    expect(value(), labels);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(value(), !labels);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(value(), labels);

    // The reset needs a confirmation.
    final reset = find.byKey(const Key('resetProgressButton'));
    await waitFor(tester, reset);
    await tester.ensureVisible(reset);
    await tester.pumpAndSettle();
    await tester.tap(reset);
    await tester.pumpAndSettle();
    await tapKey(tester, 'resetCancelButton');
    expect(app.stored.stars, 5);
    await tester.tap(reset);
    await tester.pumpAndSettle();
    await tapKey(tester, 'resetConfirmButton');
    // The reset removes the stored progress, or stores an empty record.
    final record = app.repository.data[noa.id];
    expect(record == null || app.stored.stars == 0, isTrue);
  });

  both('the profiles: add, choose, edit, and delete', (tester, labels) async {
    final app = MusicTestApp(null, 0, labels);
    await app.pump(tester);
    await tapKey(tester, 'settingsButton');
    await tapKey(tester, 'profilesButton');
    expect(find.byType(ProfileListScreen), findsOneWidget);
    await tapKey(tester, 'addProfileButton');
    await tester.enterText(find.byKey(const Key('profileNameField')), 'דן');
    await tapKey(tester, 'gender_male');
    await tapKey(tester, 'profileSaveButton');
    final rows = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('profileRow_'),
    );
    expect(rows, findsNWidgets(2));
    final added = (tester.widget(rows.last).key! as ValueKey<String>).value
        .substring('profileRow_'.length);
    expect(find.byKey(Key('activeMark_$added')), findsOneWidget);
    await tapKey(tester, 'chooseProfile_${noa.id}');
    expect(find.byKey(Key('activeMark_${noa.id}')), findsOneWidget);
    await tapKey(tester, 'editProfile_$added');
    await tester.enterText(find.byKey(const Key('profileNameField')), 'דני');
    await tapKey(tester, 'profileSaveButton');
    expect(find.text('דני'), findsOneWidget);
    await tapKey(tester, 'deleteProfile_$added');
    await tapKey(tester, 'deleteCancelButton');
    expect(rows, findsNWidgets(2));
    await tapKey(tester, 'deleteProfile_$added');
    await tapKey(tester, 'deleteConfirmButton');
    expect(rows, findsOneWidget);
  });

  both('cross math opens from home, takes a pad key, and goes back', (
    tester,
    labels,
  ) async {
    final app = MusicTestApp(null, 0, labels);
    await app.pump(tester);
    await tester.tap(find.byKey(const Key('game_cross_math')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await waitFor(tester, find.byType(GridBoard));
    await tester.pumpAndSettle();
    expect(find.byType(CrossMathScreen), findsOneWidget);
    await tapKey(tester, 'pad_1');
    await tapKey(tester, 'pad_ok');
    expect(
      app.events.where((e) => e.type == GameEventType.gridAnswer),
      isNotEmpty,
    );
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(CrossMathScreen), findsNothing);
    expect(find.byKey(const Key('game_cross_math')), findsOneWidget);
  });

  testWidgets('cross math: "delete" removes a digit, and the speaker of the '
      'message speaks', (tester) async {
    final game = TestGame('level_03', 1);
    await game.start(tester);
    final cell = game.solveOrder.firstWhere(
      (c) => game.puzzle.solution[c]! >= 10,
    );
    final digits = '${game.puzzle.solution[cell]!}';
    final wrong = digits[0] == '9' ? '8' : '9';
    await tester.tap(find.byKey(Key('cell_${cell.id}')));
    await tester.pump();
    await tester.tap(find.byKey(Key('pad_$wrong')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('pad_delete')));
    await tester.pump();
    for (final digit in digits.split('')) {
      await tester.tap(find.byKey(Key('pad_$digit')));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    final answer = game.eventsOf(GameEventType.gridAnswer).single;
    expect(answer.data['correct'], isTrue);
    final before = game.tts.spoken.length;
    await tester.tap(find.byKey(const Key('speakMessageButton')));
    await tester.pumpAndSettle();
    expect(game.tts.spoken.length, before + 1);
  }, timeout: timeout);
}
