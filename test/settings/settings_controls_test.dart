import 'dart:convert';

import 'package:anastasia/app/app.dart';
import 'package:anastasia/core/debug/debug_labels_store.dart';
import 'package:anastasia/core/events/game_event_scope.dart';
import 'package:anastasia/core/events/game_events.dart';
import 'package:anastasia/core/play_time/play_time_store.dart';
import 'package:anastasia/core/profiles/profile.dart';
import 'package:anastasia/core/profiles/profile_repository.dart';
import 'package:anastasia/core/progress/profile_progress.dart';
import 'package:anastasia/core/progress/progress_repository.dart';
import 'package:anastasia/core/progress/progress_scope.dart';
import 'package:anastasia/core/settings/settings_screen.dart';
import 'package:anastasia/core/settings/voice_settings.dart';
import 'package:anastasia/core/tts/tts_scope.dart';
import 'package:anastasia/core/tts/voice_check_store.dart';
import 'package:anastasia/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../play_time/time_limit_config_test.dart' show loadTimeLimitFile;
import '../support/curriculum_files.dart';
import '../support/fake_tts.dart';
import '../support/test_profiles.dart';

/// The app with [noa], fakes, and the stores in memory.
class SettingsApp {
  SettingsApp({String? voiceText})
    : voiceStore = MemoryVoiceSettingsStore(voiceText);

  final MemoryProfileRepository profiles = profilesOf();
  final MemoryProgressRepository progress = MemoryProgressRepository({
    noa.id: jsonEncode(
      ProfileProgress(profileId: noa.id, levelId: 'level_01').toJson(),
    ),
  });
  final MemoryVoiceSettingsStore voiceStore;
  final MemoryPlayTimeStore playTimeStore = MemoryPlayTimeStore();
  final FakeTtsService tts = FakeTtsService();
  final GameEventBus bus = GameEventBus();
  final List<GameEvent> events = [];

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
        progressRepository: progress,
        profileRepository: profiles,
        playTimeStore: playTimeStore,
        timeLimitConfig: loadTimeLimitFile(),
        voiceSettingsStore: voiceStore,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openSettings(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('settingsButton')));
    await tester.pumpAndSettle();
  }
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('The app gives the stored voice settings to the voice', (
    tester,
  ) async {
    final app = SettingsApp(
      voiceText: jsonEncode(
        const VoiceSettings(volume: 0.6, speed: VoiceSpeed.fast).toJson(),
      ),
    );
    await app.pump(tester);
    expect(app.tts.volume, 0.6);
    expect(app.tts.rateFactor, VoiceSpeed.fast.factor);
  });

  testWidgets('The parent changes the voice speed and volume', (tester) async {
    final app = SettingsApp();
    await app.pump(tester);
    await app.openSettings(tester);

    await tapVisible(tester, find.byKey(const Key('voiceSpeed_slow')));
    expect(app.tts.rateFactor, VoiceSpeed.slow.factor);
    expect(app.voiceStore.text, contains('"speed":"slow"'));

    final slider = find.byKey(const Key('voiceVolumeSlider'));
    await tester.ensureVisible(slider);
    await tester.pumpAndSettle();
    // In the RTL layout, the low end of the slider is on the right.
    await tester.tapAt(tester.getTopRight(slider) + const Offset(-30, 20));
    await tester.pumpAndSettle();
    expect(app.tts.volume, lessThan(0.5));
    expect(app.tts.volume, greaterThanOrEqualTo(VoiceSettings.minVolume));
  });

  testWidgets('The parent sets the session length of the active profile', (
    tester,
  ) async {
    final app = SettingsApp();
    await app.pump(tester);
    await app.openSettings(tester);
    expect(find.text('20 דקות (ברירת מחדל)'), findsOneWidget);
    expect(find.byKey(const Key('timeLimitPlayed')), findsOneWidget);

    await tapVisible(tester, find.byKey(const Key('timeLimitDropdown')));
    await tester.tap(find.byKey(const Key('timeLimit_30')).last);
    await tester.pumpAndSettle();
    expect(app.profiles.text, contains('"session_minutes":30'));
    expect(app.profiles.text, contains('"format":2'));

    await tapVisible(tester, find.byKey(const Key('timeLimitDropdown')));
    await tester.tap(find.byKey(const Key('timeLimit_0')).last);
    await tester.pumpAndSettle();
    expect(app.profiles.text, contains('"session_minutes":0'));
    expect(find.text('ללא הגבלה'), findsOneWidget);

    await tapVisible(tester, find.byKey(const Key('newSessionButton')));
    expect(find.text('זמן המשחק התחיל מחדש.'), findsOneWidget);
  });

  testWidgets('The parent selects a different level', (tester) async {
    tester.view.physicalSize = const Size(1920, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final progress = MemoryProgressRepository({
      'p1': jsonEncode(
        ProfileProgress(profileId: 'p1', levelId: 'level_01').toJson(),
      ),
    });
    final bus = GameEventBus();
    final events = <GameEvent>[];
    bus.events.listen(events.add);
    await tester.pumpWidget(
      TtsScope(
        tts: FakeTtsService(),
        child: GameEventScope(
          bus: bus,
          child: ProgressScope(
            repository: progress,
            child: ProfileScope(
              profile: const ChildProfile(id: 'p1', gender: Gender.female),
              child: MaterialApp(
                locale: const Locale('he'),
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: appLocalizationsDelegates,
                home: SettingsScreen(curriculum: loadCurriculumFiles()),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tapVisible(tester, find.byKey(const Key('levelDropdown')));
    await tester.tap(find.byKey(const Key('levelOption_level_03')).last);
    await tester.pumpAndSettle();
    final stored = ProfileProgress.fromJson(
      jsonDecode(progress.data['p1']!) as Map<String, Object?>,
    );
    expect(stored.levelId, 'level_03');
    expect(stored.position, 3.0);
    final change = events.singleWhere(
      (e) => e.type == GameEventType.levelChange,
    );
    expect(change.data, {
      'from': 1.0,
      'to': 3.0,
      'from_level': 'level_01',
      'to_level': 'level_03',
      'move': 'set',
      'reason': 'parent',
      'source': 'parent',
    });
    expect(find.text('השלב השתנה. התשבץ הבא יהיה בשלב החדש.'), findsOneWidget);
  });
}
