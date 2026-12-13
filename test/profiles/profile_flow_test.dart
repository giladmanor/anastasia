import 'dart:convert';

import 'package:flutter/services.dart';

import 'package:anastasia/core/debug/debug_labels_store.dart';
import 'package:anastasia/app/app.dart';
import 'package:anastasia/core/profiles/first_run_profile_screen.dart';
import 'package:anastasia/core/profiles/profile.dart';
import 'package:anastasia/core/profiles/profile_controller.dart';
import 'package:anastasia/core/profiles/profile_repository.dart';
import 'package:anastasia/core/progress/profile_progress.dart';
import 'package:anastasia/core/progress/progress_repository.dart';
import 'package:anastasia/core/tts/voice_check_store.dart';
import 'package:anastasia/games/cross_math/ui/grid_board.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_tts.dart';
import '../support/test_profiles.dart';

/// The app on a tablet screen (1920 x 1200), with fakes.
class TestApp {
  TestApp({MemoryProfileRepository? profiles, Map<String, int>? stars})
    : profiles = profiles ?? profilesOf(),
      progress = MemoryProgressRepository({
        for (final entry in (stars ?? {}).entries)
          entry.key: jsonEncode(
            ProfileProgress(profileId: entry.key, stars: entry.value).toJson(),
          ),
      });

  final MemoryProfileRepository profiles;
  final MemoryProgressRepository progress;
  final FakeTtsService tts = FakeTtsService();

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AnastasiaApp(
        debugLabelsStore: MemoryDebugLabelsStore(),
        tts: tts,
        voiceCheckStore: MemoryVoiceCheckStore(),
        progressRepository: progress,
        profileRepository: profiles,
      ),
    );
    await tester.pumpAndSettle();
  }
}

String greetingOf(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('homeGreeting'))).data!;

String starsOf(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('homeStarCount'))).data!;

/// Goes back one screen, as the back button of the app bar does.
Future<void> back(WidgetTester tester) async {
  tester.state<NavigatorState>(find.byType(Navigator).first).pop();
  await tester.pumpAndSettle();
}

Future<void> tapKey(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

void main() {
  group('First run', () {
    testWidgets('With no profile, the first-run screen creates one', (
      tester,
    ) async {
      final app = TestApp(
        profiles: MemoryProfileRepository(),
        stars: {ProfileController.legacyStubId: 23},
      );
      await app.pump(tester);

      expect(find.byType(FirstRunProfileScreen), findsOneWidget);
      expect(find.byKey(const Key('settingsButton')), findsNothing);
      expect(find.byKey(const Key('grade_2')), findsNothing);

      // The button stays off until the name and the gender are given.
      FilledButton save() =>
          tester.widget(find.byKey(const Key('profileSaveButton')));
      expect(save().onPressed, isNull);
      await tester.enterText(find.byKey(const Key('profileNameField')), 'נועה');
      await tester.pump();
      expect(save().onPressed, isNull);
      await tapKey(tester, 'gender_female');
      expect(save().onPressed, isNotNull);

      await tapKey(tester, 'profileSaveButton');

      expect(find.byType(FirstRunProfileScreen), findsNothing);
      expect(greetingOf(tester), 'שלום נועה! בואי נפתור תשבץ מספרים.');
      expect(app.tts.spoken.last, 'שלום נועה! בואי נפתור תשבץ מספרים.');

      // The profile is stored with a random ID and the default grade.
      final book = decodeProfiles(app.profiles.text);
      final profile = book.profiles.single;
      expect(profile.name, 'נועה');
      expect(profile.gender, Gender.female);
      expect(profile.grade, 2);
      expect(profile.id, startsWith('p_'));

      // The stars of the old stub profile moved to the new profile.
      expect(starsOf(tester), '23');
      expect(
        app.progress.data.containsKey(ProfileController.legacyStubId),
        isFalse,
      );
      expect(app.progress.data.containsKey(profile.id), isTrue);
    });
  });

  group('Home screen', () {
    testWidgets('The star chip shows the stored stars of the profile', (
      tester,
    ) async {
      final app = TestApp(stars: {noa.id: 12});
      await app.pump(tester);
      expect(find.byKey(const Key('homeStarChip')), findsOneWidget);
      expect(starsOf(tester), '12');

      // The parent resets the progress in the settings. The count is new
      // when the child comes back to the home screen.
      await tapKey(tester, 'settingsButton');
      await tapKey(tester, 'resetProgressButton');
      await tapKey(tester, 'resetConfirmButton');
      await back(tester);
      expect(starsOf(tester), '0');
    });

    testWidgets('The star count loads again after a game', (tester) async {
      final app = TestApp(stars: {noa.id: 4});
      await app.pump(tester);
      expect(starsOf(tester), '4');

      // The game saves new stars while it is open. The count is new when
      // the child comes back to the home screen.
      // An earlier test can leave an asset load in the cache that never
      // completes (it started in the fake time of that test).
      rootBundle.clear();
      await tester.tap(find.byKey(const Key('game_cross_math')));
      await tester.pump();
      // The game loads the curriculum with real I/O, outside the fake time.
      for (
        var i = 0;
        i < 100 && find.byType(GridBoard).evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(GridBoard), findsOneWidget);
      await app.progress.save(ProfileProgress(profileId: noa.id, stars: 9));
      // The game screen has an animation that repeats, so the test pumps
      // frames for a fixed time and does not wait to settle.
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(starsOf(tester), '9');
    });

    testWidgets('One profile shows no switcher', (tester) async {
      await TestApp().pump(tester);
      expect(find.byKey(const Key('profileSwitcher')), findsNothing);
    });

    testWidgets('The switcher changes the child, the greeting, and the stars', (
      tester,
    ) async {
      final app = TestApp(
        profiles: profilesOf([noa, dan]),
        stars: {noa.id: 12, dan.id: 30},
      );
      await app.pump(tester);
      expect(find.byKey(const Key('profileSwitcher')), findsOneWidget);
      expect(find.byKey(Key('profileChip_${noa.id}')), findsOneWidget);
      expect(find.byKey(Key('profileChip_${dan.id}')), findsOneWidget);
      expect(starsOf(tester), '12');

      await tapKey(tester, 'profileChip_${dan.id}');
      expect(greetingOf(tester), 'שלום דן! בוא נפתור תשבץ מספרים.');
      expect(starsOf(tester), '30');
      expect(app.tts.spoken.last, 'שלום דן! בוא נפתור תשבץ מספרים.');
      expect(decodeProfiles(app.profiles.text).activeId, dan.id);
    });
  });

  group('Profile screens', () {
    testWidgets('A new name and gender change the greeting form', (
      tester,
    ) async {
      final app = TestApp();
      await app.pump(tester);
      expect(greetingOf(tester), 'שלום נועה! בואי נפתור תשבץ מספרים.');

      await tapKey(tester, 'settingsButton');
      await tapKey(tester, 'profilesButton');
      await tapKey(tester, 'editProfile_${noa.id}');
      await tester.enterText(find.byKey(const Key('profileNameField')), 'נועם');
      await tapKey(tester, 'gender_male');
      await tapKey(tester, 'grade_4');
      await tapKey(tester, 'profileSaveButton');

      // Back to the home screen.
      await back(tester);
      await back(tester);
      expect(greetingOf(tester), 'שלום נועם! בוא נפתור תשבץ מספרים.');

      final stored = decodeProfiles(app.profiles.text).profiles.single;
      expect(stored.id, noa.id);
      expect(stored.gender, Gender.male);
      expect(stored.grade, 4);
    });

    testWidgets('The parent adds a profile and chooses the active profile', (
      tester,
    ) async {
      final app = TestApp();
      await app.pump(tester);
      await tapKey(tester, 'settingsButton');
      await tapKey(tester, 'profilesButton');
      await tapKey(tester, 'addProfileButton');
      await tester.enterText(find.byKey(const Key('profileNameField')), 'דן');
      await tapKey(tester, 'gender_male');
      await tapKey(tester, 'profileSaveButton');

      final book = decodeProfiles(app.profiles.text);
      expect(book.profiles, hasLength(2));
      final added = book.profiles.last;
      expect(book.activeId, added.id);
      expect(find.byKey(Key('activeMark_${added.id}')), findsOneWidget);

      await tapKey(tester, 'chooseProfile_${noa.id}');
      expect(find.byKey(Key('activeMark_${noa.id}')), findsOneWidget);
      expect(decodeProfiles(app.profiles.text).activeId, noa.id);
    });

    testWidgets('A delete needs the confirmation of the in-app dialog', (
      tester,
    ) async {
      final app = TestApp(profiles: profilesOf([noa, dan]), stars: {dan.id: 7});
      await app.pump(tester);
      await tapKey(tester, 'settingsButton');
      await tapKey(tester, 'profilesButton');

      await tapKey(tester, 'deleteProfile_${dan.id}');
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('למחוק את הפרופיל של דן?'), findsOneWidget);
      await tapKey(tester, 'deleteCancelButton');
      expect(find.byKey(Key('profileRow_${dan.id}')), findsOneWidget);

      await tapKey(tester, 'deleteProfile_${dan.id}');
      await tapKey(tester, 'deleteConfirmButton');
      expect(find.byKey(Key('profileRow_${dan.id}')), findsNothing);
      expect(decodeProfiles(app.profiles.text).profiles, [noa]);
      expect(app.progress.data.containsKey(dan.id), isFalse);
    });

    testWidgets('A delete of the last profile opens the first-run screen', (
      tester,
    ) async {
      await TestApp().pump(tester);
      await tapKey(tester, 'settingsButton');
      await tapKey(tester, 'profilesButton');
      await tapKey(tester, 'deleteProfile_${noa.id}');
      await tapKey(tester, 'deleteConfirmButton');
      expect(find.byType(FirstRunProfileScreen), findsOneWidget);
    });
  });
}
