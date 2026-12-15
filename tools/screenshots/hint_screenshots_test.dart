// Makes screenshots of the learning hints at the size of the Tab A9+
// (1920 × 1200, pixel ratio 1.5), with a real font and no debug banner.
//
// Run: flutter test tools/screenshots/hint_screenshots_test.dart
//   --dart-define=SHOTS=/path/to/folder
//
// The test loads the Hebrew system font of macOS and the Material icons of
// the Flutter SDK. It is not part of `flutter test` (it is not in test/).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:anastasia/app/app.dart';
import 'package:anastasia/core/audio/audio_scope.dart';
import 'package:anastasia/core/audio/sound_effects.dart';
import 'package:anastasia/core/events/game_event_scope.dart';
import 'package:anastasia/core/events/game_events.dart';
import 'package:anastasia/core/profiles/profile.dart';
import 'package:anastasia/core/progress/progress_repository.dart';
import 'package:anastasia/core/progress/progress_scope.dart';
import 'package:anastasia/core/theme/theme.dart';
import 'package:anastasia/core/tts/tts_scope.dart';
import 'package:anastasia/games/cross_math/cross_math_screen.dart';
import 'package:anastasia/games/cross_math/logic/hint_models.dart';
import 'package:anastasia/games/cross_math/logic/hint_progress.dart';
import 'package:anastasia/games/cross_math/logic/puzzle.dart';
import 'package:anastasia/l10n/app_localizations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../test/support/curriculum_files.dart';
import '../../test/support/fake_tts.dart';

const String outDir = String.fromEnvironment(
  'SHOTS',
  defaultValue: '/tmp/anastasia_hint_shots',
);

const String hebrewFont = '/System/Library/Fonts/SFHebrewRounded.ttf';

Future<void> loadFonts() async {
  final flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ?? '/opt/homebrew/share/flutter';
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final file in files) {
      final bytes = File(file).readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }

  final roboto = '$flutterRoot/bin/cache/artifacts/material_fonts';
  await load('Hebrew', [hebrewFont]);
  await load('Roboto', [
    for (final w in ['Regular', 'Medium', 'Bold', 'Black'])
      '$roboto/Roboto-$w.ttf',
  ]);
  await load('MaterialIcons', [
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ]);
}

// A block of four equations around the equation of the hint (row 0):
//   a ± b = c
//   ±     ±
//   d  +  e = f
//   =     =
//   g     h
const ca = Cell(0, 0), cb = Cell(0, 1), cc = Cell(0, 2);
const cd = Cell(1, 0), ce = Cell(1, 1), cf = Cell(1, 2);
const cg = Cell(2, 0), ch = Cell(2, 1);

Puzzle demoPuzzle({
  required Operation op,
  required int a,
  required int b,
  required int d,
  required int e,
  required Cell blank,
}) {
  final c = op.apply(a, b)!;
  return Puzzle(
    layout: Layout(const [
      Line(LineAxis.across, 0, 0),
      Line(LineAxis.across, 1, 0),
      Line(LineAxis.down, 0, 0),
      Line(LineAxis.down, 0, 1),
    ]),
    equations: [
      Equation(const Line(LineAxis.across, 0, 0), op, 'demo'),
      const Equation(Line(LineAxis.across, 1, 0), Operation.add, 'demo'),
      const Equation(Line(LineAxis.down, 0, 0), Operation.add, 'demo'),
      const Equation(Line(LineAxis.down, 0, 1), Operation.sub, 'demo'),
    ],
    solution: {
      ca: a,
      cb: b,
      cc: c,
      cd: d,
      ce: e,
      cf: d + e,
      cg: a + d,
      ch: b - e,
    },
    blanks: {blank, if (blank != ch) ch},
    levelId: 'level_03',
    seed: 0,
  );
}

/// The theme of the app with the loaded fonts: the Hebrew system font,
/// and Roboto for the digits.
ThemeData shotTheme() {
  final theme = buildAppTheme(feltUnicornPack);
  return theme.copyWith(
    textTheme: theme.textTheme.apply(
      fontFamily: 'Hebrew',
      fontFamilyFallback: const ['Roboto'],
    ),
  );
}

class Shooter {
  Shooter(this.tester);

  final WidgetTester tester;
  static const Key frame = Key('shotFrame');

  Future<void> shot(String name) async {
    await tester.pump();
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(frame),
    );
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.5);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return data!.buffer.asUint8List();
    });
    final file = File('$outDir/$name.png');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(bytes!);
  }
}

Future<void> startGame(
  WidgetTester tester,
  Puzzle puzzle,
  HintProgressStore store, {
  Gender gender = Gender.female,
}) async {
  tester.view.physicalSize = const Size(1920, 1200);
  tester.view.devicePixelRatio = 1.5;
  final tts = FakeTtsService();
  await tts.checkVoice();
  final curriculum = loadCurriculumFiles();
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
              repository: MemoryProgressRepository(),
              child: ProfileScope(
                profile: ChildProfile(id: 'shot', gender: gender),
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  locale: const Locale('he'),
                  supportedLocales: AppLocalizations.supportedLocales,
                  localizationsDelegates: appLocalizationsDelegates,
                  theme: shotTheme(),
                  home: CrossMathScreen(
                    key: UniqueKey(),
                    curriculum: curriculum,
                    adaptation: loadAdaptationFile(),
                    seed: 1,
                    startLevelId: 'level_03',
                    hintStore: store,
                    firstPuzzle: puzzle,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  // The felt texture is made in the background.
  await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> askHint(WidgetTester tester, Cell cell) async {
  await tester.tap(find.byKey(Key('cell_${cell.id}')));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.byKey(const Key('hintButton')));
  await tester.pump();
}

/// Pumps until the hint panel shows the beat [index].
Future<void> waitForBeat(WidgetTester tester, int index) async {
  final finder = find.byKey(ValueKey('hintBeat_$index'));
  for (var i = 0; i < 400 && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
  expect(finder, findsOneWidget, reason: 'beat $index');
}

/// Plays a full script and makes a screenshot at the end of the movement of
/// each beat in [names] (by beat index). [mid] adds a frame in the middle of
/// the movement of a beat.
Future<void> playScript(
  WidgetTester tester,
  Shooter s,
  String prefix,
  int beats, {
  Map<int, String> names = const {},
  Map<int, String> mid = const {},
}) async {
  for (var i = 0; i < beats; i++) {
    await waitForBeat(tester, i);
    if (mid.containsKey(i)) {
      await tester.pump(const Duration(milliseconds: 500));
      await s.shot('${prefix}_${mid[i]}');
      await tester.pump(const Duration(milliseconds: 700));
    } else {
      await tester.pump(const Duration(milliseconds: 1200));
    }
    if (names.containsKey(i)) await s.shot('${prefix}_${names[i]}');
  }
}

InMemoryHintProgressStore seenStore() =>
    InMemoryHintProgressStore()..markIntroSeen('shot');

void main() {
  setUpAll(loadFonts);

  testWidgets('47 + 38: blocks with המרה', (tester) async {
    final s = Shooter(tester);
    final puzzle = demoPuzzle(
      op: Operation.add,
      a: 47,
      b: 38,
      d: 12,
      e: 21,
      blank: cc,
    );
    await startGame(tester, puzzle, seenStore());
    await s.shot('00_game_before_hint');
    await askHint(tester, cc);
    await playScript(
      tester,
      s,
      '01_add_blocks',
      5,
      names: {
        0: '1_build',
        1: '2_units',
        2: '3_join',
        3: '4_tens',
        4: '5_stop',
      },
      mid: {2: '3_join_middle'},
    );
    // Two more wrong tries give the answer (stage 4).
    for (final wrong in [84, 86]) {
      for (final digit in '$wrong'.split('')) {
        await tester.tap(find.byKey(Key('pad_$digit')));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 800));
    }
    await tester.pump(const Duration(milliseconds: 1200));
    await s.shot('01_add_blocks_6_answer');
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('85 − 38: blocks with פריטה', (tester) async {
    final s = Shooter(tester);
    final puzzle = demoPuzzle(
      op: Operation.sub,
      a: 85,
      b: 38,
      d: 13,
      e: 15,
      blank: cc,
    );
    await startGame(tester, puzzle, seenStore());
    await askHint(tester, cc);
    await playScript(
      tester,
      s,
      '02_sub_blocks',
      5,
      names: {
        0: '1_build',
        1: '2_check',
        2: '3_break',
        3: '4_take',
        4: '5_stop',
      },
      mid: {2: '3_break_middle'},
    );
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('47 + ? = 85: bar and number line', (tester) async {
    final s = Shooter(tester);
    final puzzle = demoPuzzle(
      op: Operation.add,
      a: 47,
      b: 38,
      d: 12,
      e: 21,
      blank: cb,
    );
    await startGame(tester, puzzle, seenStore());
    await askHint(tester, cb);
    await playScript(
      tester,
      s,
      '03_missing_addend',
      6,
      names: {
        0: '1_bar',
        1: '2_line',
        2: '3_jump_ten',
        4: '4_jumps',
        5: '5_stop',
      },
      mid: {3: '3_jump_middle'},
    );
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('? − 38 = 47: bar model, then addition', (tester) async {
    final s = Shooter(tester);
    final puzzle = demoPuzzle(
      op: Operation.sub,
      a: 85,
      b: 38,
      d: 13,
      e: 15,
      blank: ca,
    );
    await startGame(tester, puzzle, seenStore());
    await askHint(tester, ca);
    await playScript(
      tester,
      s,
      '04_missing_start',
      5,
      names: {0: '1_bar', 1: '2_join', 2: '3_jump', 4: '4_stop'},
      mid: {1: '2_join_middle'},
    );
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('456 + 167: three columns', (tester) async {
    final s = Shooter(tester);
    final puzzle = demoPuzzle(
      op: Operation.add,
      a: 456,
      b: 167,
      d: 120,
      e: 105,
      blank: cc,
    );
    await startGame(tester, puzzle, seenStore());
    await askHint(tester, cc);
    await playScript(
      tester,
      s,
      '05_add_3digit',
      7,
      names: {0: '1_build', 2: '2_join_ten', 4: '3_join_hundred', 6: '4_stop'},
    );
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('302 − 184: counting up', (tester) async {
    final s = Shooter(tester);
    final puzzle = demoPuzzle(
      op: Operation.sub,
      a: 302,
      b: 184,
      d: 13,
      e: 15,
      blank: cc,
    );
    await startGame(tester, puzzle, seenStore());
    await askHint(tester, cc);
    await playScript(
      tester,
      s,
      '06_sub_3digit_count_up',
      6,
      names: {5: '1_stop'},
    );
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('85 − 38 at L1: the column form', (tester) async {
    final s = Shooter(tester);
    final puzzle = demoPuzzle(
      op: Operation.sub,
      a: 85,
      b: 38,
      d: 13,
      e: 15,
      blank: cc,
    );
    final store = seenStore()
      ..write(
        'shot',
        'blocks.B.regroup.2d',
        const HintFamilyRecord(level: HintLevel.l1),
      );
    await startGame(tester, puzzle, store);
    await askHint(tester, cc);
    await tester.pump(const Duration(milliseconds: 300));
    await s.shot('07_column_1_nudge');
    // After one more try, the hint button gives the model.
    for (final digit in ['4', '6']) {
      await tester.tap(find.byKey(Key('pad_$digit')));
      await tester.pump();
    }
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const Key('hintButton')));
    await tester.pump();
    await playScript(tester, s, '07_column', 4, names: {3: '2_stop'});
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('The one-time intro', (tester) async {
    final s = Shooter(tester);
    final puzzle = demoPuzzle(
      op: Operation.add,
      a: 47,
      b: 38,
      d: 12,
      e: 21,
      blank: cc,
    );
    await startGame(
      tester,
      puzzle,
      InMemoryHintProgressStore(),
      gender: Gender.male,
    );
    await askHint(tester, cc);
    await tester.pump(const Duration(milliseconds: 2500));
    await s.shot('08_intro_1_ten');
    await tester.pump(const Duration(seconds: 8));
    await s.shot('08_intro_2_end');
    await tester.tap(find.byKey(const Key('hintIntroGo')));
    await tester.pump(const Duration(seconds: 12));
  });

  testWidgets('A frame sequence of 47 + 38', (tester) async {
    final s = Shooter(tester);
    final puzzle = demoPuzzle(
      op: Operation.add,
      a: 47,
      b: 38,
      d: 12,
      e: 21,
      blank: cc,
    );
    await startGame(tester, puzzle, seenStore());
    await askHint(tester, cc);
    const step = Duration(milliseconds: 125);
    for (var i = 0; i < 64; i++) {
      await s.shot('frames/add_blocks_${i.toString().padLeft(3, '0')}');
      await tester.pump(step);
    }
    await tester.pump(const Duration(seconds: 3));
  });
}
