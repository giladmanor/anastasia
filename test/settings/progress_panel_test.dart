import 'dart:convert';

import 'package:anastasia/app/app.dart';
import 'package:anastasia/core/profiles/profile.dart';
import 'package:anastasia/core/progress/profile_progress.dart';
import 'package:anastasia/core/progress/progress_repository.dart';
import 'package:anastasia/core/progress/progress_scope.dart';
import 'package:anastasia/core/settings/progress_panel.dart';
import 'package:anastasia/core/settings/settings_screen.dart';
import 'package:anastasia/core/tts/tts_scope.dart';
import 'package:anastasia/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/curriculum_files.dart';
import '../support/fake_tts.dart';

void main() {
  final curriculum = loadCurriculumFiles();

  Future<MemoryProgressRepository> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920, 1200);
    tester.view.devicePixelRatio = 1.5;
    addTearDown(tester.view.reset);
    final progress = ProfileProgress(profileId: 'p1', levelId: 'level_02')
      ..stars = 12;
    for (var i = 0; i < 4; i++) {
      progress.recordAnswer('add_2d_no_carry', AnswerResult.firstTry);
    }
    progress
      ..recordAnswer('sub_2d_no_borrow', AnswerResult.afterWrong)
      ..recordWrong('sub_2d_no_borrow')
      // The hint levels of the game (saved with the progress).
      ..hintFamilies['add_carry'] = {'level': 1, 'streak': 2}
      ..hintIntroSeen = true;
    final repository = MemoryProgressRepository({
      'p1': jsonEncode(progress.toJson()),
    });
    await tester.pumpWidget(
      TtsScope(
        tts: FakeTtsService(),
        child: ProgressScope(
          repository: repository,
          child: ProfileScope(
            profile: const ChildProfile(id: 'p1', gender: Gender.female),
            child: MaterialApp(
              locale: const Locale('he'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: appLocalizationsDelegates,
              home: SettingsScreen(curriculum: curriculum),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return repository;
  }

  String textOf(WidgetTester tester, String key) =>
      tester.widget<Text>(find.byKey(Key(key))).data!;

  testWidgets('The parent view shows the level, the stars, and the skills', (
    tester,
  ) async {
    await open(tester);
    final level = curriculum.level('level_02');
    expect(textOf(tester, 'progressLevel'), 'שלב 2: ${level.nameHe}');
    expect(textOf(tester, 'progressStars'), 'כוכבים: 12');
    expect(
      find.descendant(
        of: find.byKey(const Key('progressSkill_add_2d_no_carry')),
        matching: find.textContaining('100%'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('progressSkill_sub_2d_no_borrow')),
        matching: find.textContaining('0%'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('The reset needs a confirmation in the app', (tester) async {
    final repository = await open(tester);
    await tester.ensureVisible(find.byKey(const Key('resetProgressButton')));
    await tester.tap(find.byKey(const Key('resetProgressButton')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);

    // "Cancel" keeps the progress.
    await tester.tap(find.byKey(const Key('resetCancelButton')));
    await tester.pumpAndSettle();
    expect(repository.data, contains('p1'));
    expect(textOf(tester, 'progressStars'), 'כוכבים: 12');

    await tester.tap(find.byKey(const Key('resetProgressButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('resetConfirmButton')));
    await tester.pumpAndSettle();
    expect(repository.data, isNot(contains('p1')));
    // The reset also removes the hint levels and the intro flag.
    final after = await repository.load('p1');
    expect(after.hintFamilies, isEmpty);
    expect(after.hintIntroSeen, isFalse);
    expect(textOf(tester, 'progressStars'), 'כוכבים: 0');
    expect(textOf(tester, 'progressLevel'), startsWith('שלב 0:'));
  });

  testWidgets('The parent view shows the position and the mix', (tester) async {
    tester.view.physicalSize = const Size(1920, 1200);
    tester.view.devicePixelRatio = 1.5;
    addTearDown(tester.view.reset);
    final progress = ProfileProgress(profileId: 'p1')
      ..setPosition(3.4, 'level_03')
      ..recordAnswer('add_tens', AnswerResult.firstTry, levelId: 'level_03');
    await tester.pumpWidget(
      ProgressScope(
        repository: MemoryProgressRepository({
          'p1': jsonEncode(progress.toJson()),
        }),
        child: ProfileScope(
          profile: const ChildProfile(id: 'p1', gender: Gender.female),
          child: MaterialApp(
            locale: const Locale('he'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: appLocalizationsDelegates,
            home: Scaffold(
              body: SingleChildScrollView(
                child: ProgressPanel(
                  curriculum: curriculum,
                  adaptation: loadAdaptationFile(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(textOf(tester, 'progressLevel'), startsWith('שלב 3:'));
    expect(textOf(tester, 'progressPosition'), startsWith('מיקום: 3.4'));
    final mix = textOf(tester, 'progressMix');
    expect(mix, contains('שלב 3: 63%'));
    expect(mix, contains('שלב 4: 37%'));
    expect(
      find.byKey(const Key('progressLevelStats_level_03')),
      findsOneWidget,
    );
  });
}
