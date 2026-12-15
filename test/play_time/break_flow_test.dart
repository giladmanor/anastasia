import 'dart:convert';

import 'package:anastasia/app/app.dart';
import 'package:anastasia/app/home_screen.dart';
import 'package:anastasia/core/audio/sound_effects.dart';
import 'package:anastasia/core/debug/debug_labels_store.dart';
import 'package:anastasia/core/events/game_events.dart';
import 'package:anastasia/core/play_time/break_screen.dart';
import 'package:anastasia/core/play_time/play_time_controller.dart';
import 'package:anastasia/core/play_time/play_time_store.dart';
import 'package:anastasia/core/progress/progress_repository.dart';
import 'package:anastasia/core/settings/voice_settings.dart';
import 'package:anastasia/core/tts/voice_check_store.dart';
import 'package:anastasia/games/cross_math/cross_math_screen.dart';
import 'package:anastasia/games/music_lab/music_lab_screen.dart';
import 'package:anastasia/games/music_lab/pitch/pitch_module_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_tts.dart';
import '../support/music_test_app.dart';
import '../support/test_game.dart';
import '../support/test_profiles.dart';
import 'time_limit_config_test.dart' show loadTimeLimitFile;

final DateTime start = DateTime.utc(2026, 12, 14, 10);

/// The stored play time: [minutes] of play that ended at [start].
String playedText(String profileId, int minutes) => jsonEncode({
  'format': 1,
  'profiles': {
    profileId: {
      'played_seconds': minutes * 60,
      'last_play': start.toIso8601String(),
    },
  },
});

const String breakLine = 'עבדת יפה. בואי ננוח קצת.';

/// The app with [noa], fakes, and a play time clock that a test moves.
class BreakApp {
  BreakApp({int playedMinutes = 0})
    : store = MemoryPlayTimeStore(playedText(noa.id, playedMinutes));

  final MemoryPlayTimeStore store;
  final FakeTtsService tts = FakeTtsService();
  final GameEventBus bus = GameEventBus();
  final List<GameEvent> events = [];
  DateTime now = start;

  List<GameEvent> eventsOf(String type) =>
      events.where((e) => e.type == type).toList();

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    bus.events.listen(events.add);
    await tester.pumpWidget(
      AnastasiaApp(
        debugLabelsStore: MemoryDebugLabelsStore(),
        tts: tts,
        eventBus: bus,
        voiceCheckStore: MemoryVoiceCheckStore(),
        progressRepository: MemoryProgressRepository(),
        profileRepository: profilesOf(),
        playTimeStore: store,
        timeLimitConfig: loadTimeLimitFile(),
        playTimeClock: () => now,
        voiceSettingsStore: MemoryVoiceSettingsStore(),
      ),
    );
    await tester.pumpAndSettle();
  }
}

Future<void> tapKey(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

/// Taps [key] that opens cross math. The game loads the curriculum with
/// real I/O and shows a spinner, so the test does not wait to settle.
Future<void> tapToGame(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(Key(key)));
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  testWidgets('Before the limit, a game opens with no break', (tester) async {
    final app = BreakApp(playedMinutes: 5);
    await app.pump(tester);
    await tapToGame(tester, 'game_cross_math');
    expect(find.byType(BreakScreen), findsNothing);
    expect(find.byType(CrossMathScreen), findsOneWidget);
  });

  testWidgets('At the limit, the home screen suggests a break first', (
    tester,
  ) async {
    final app = BreakApp(playedMinutes: 25);
    await app.pump(tester);

    await tapKey(tester, 'game_cross_math');
    expect(find.byType(BreakScreen), findsOneWidget);
    expect(find.byType(CrossMathScreen), findsNothing);
    expect(find.text(breakLine), findsOneWidget);
    expect(app.tts.spoken.last, breakLine);
    expect(
      app.eventsOf(PlayTimeEventType.breakSuggested).single.data['source'],
      'rules',
    );

    // The child takes the break: back to the home screen, no game.
    await tapKey(tester, 'breakHomeButton');
    expect(find.byType(BreakScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(CrossMathScreen), findsNothing);
    expect(app.eventsOf(PlayTimeEventType.breakTaken), hasLength(1));

    // The system back button also takes the break.
    await tapKey(tester, 'game_music_lab');
    expect(find.byType(BreakScreen), findsOneWidget);
    await tester.state<NavigatorState>(find.byType(Navigator).first).maybePop();
    await tester.pumpAndSettle();
    expect(find.byType(BreakScreen), findsNothing);
    expect(find.byType(MusicLabScreen), findsNothing);
    expect(app.eventsOf(PlayTimeEventType.breakTaken), hasLength(2));

    // A parent allows more play: a new session, and the game opens.
    await tapKey(tester, 'game_cross_math');
    await tapToGame(tester, 'breakParentButton');
    expect(find.byType(BreakScreen), findsNothing);
    expect(find.byType(CrossMathScreen), findsOneWidget);
    expect(app.eventsOf(PlayTimeEventType.sessionRestart), hasLength(1));
    expect(app.store.text, contains('"played_seconds":0'));
  });

  testWidgets('The music lab suggests a break before a new activity', (
    tester,
  ) async {
    final app = MusicTestApp();
    var now = start;
    app.playTimeStore = MemoryPlayTimeStore(playedText(noa.id, 0));
    app.timeLimitConfig = loadTimeLimitFile();
    app.playTimeClock = () => now;
    await app.pump(tester);
    await app.openMusicLab(tester);

    // 20 minutes of play in the menu: the next module opens a break.
    now = now.add(const Duration(minutes: 20));
    await tester.tap(find.byKey(const Key('musicModule_pitch')));
    await tester.pumpAndSettle();
    expect(find.byType(BreakScreen), findsOneWidget);
    await tapKey(tester, 'breakParentButton');
    expect(find.byType(PitchModuleScreen), findsOneWidget);

    // 20 more minutes: "Hear it" opens a break. The child goes home.
    now = now.add(const Duration(minutes: 20));
    await tester.tap(find.byKey(const Key('pitchHearIt')));
    await tester.pumpAndSettle();
    expect(find.byType(BreakScreen), findsOneWidget);
    await tapKey(tester, 'breakHomeButton');
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(MusicLabScreen), findsNothing);
    final types = app.events.map((e) => e.type).toList();
    expect(types, contains(PlayTimeEventType.breakTaken));
  });

  testWidgets('Cross math: the child finishes the grid, then a break', (
    tester,
  ) async {
    var now = start;
    final store = MemoryPlayTimeStore(playedText('p1', 25));
    final playTime = PlayTimeController(
      store: store,
      config: loadTimeLimitFile(),
      clock: () => now,
    );
    addTearDown(playTime.dispose);
    await playTime.load();
    final game = TestGame('level_03', 1, playTime: playTime);
    await game.start(tester);
    // The limit is reached, but the grid continues to its end.
    expect(find.byType(BreakScreen), findsNothing);
    for (final cell in game.solveOrder) {
      await game.enter(tester, cell, game.puzzle.solution[cell]!);
    }
    expect(game.eventsOf(GameEventType.gridComplete), hasLength(1));

    // After the celebration, the break screen opens with the voice line and
    // the calm melody.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.byType(BreakScreen), findsOneWidget);
    expect(game.tts.spoken.last, breakLine);
    expect(game.sounds.played.last, SoundEffect.breakSuggested);

    // The break screen is on top of the game here, so "home" closes it. The
    // game does not start a new grid until a parent allows it.
    await tapKey(tester, 'breakHomeButton');
    await tapKey(tester, 'nextGridButton');
    expect(find.byType(BreakScreen), findsOneWidget);
    expect(game.eventsOf(GameEventType.gridStart), hasLength(1));

    // A parent allows more play: the next grid starts at once.
    await tapKey(tester, 'breakParentButton');
    expect(find.byType(BreakScreen), findsNothing);
    expect(game.eventsOf(GameEventType.gridStart), hasLength(2));
    expect(find.byKey(const Key('pad_1')), findsOneWidget);
  });
}
