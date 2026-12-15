import 'dart:convert';
import 'dart:io';

import 'package:anastasia/app/app.dart';
import 'package:anastasia/core/debug/debug_labels_store.dart';
import 'package:anastasia/core/events/game_events.dart';
import 'package:anastasia/core/midi/latency_store.dart';
import 'package:anastasia/core/midi/music_clock.dart';
import 'package:anastasia/core/play_time/play_time_store.dart';
import 'package:anastasia/core/play_time/time_limit_config.dart';
import 'package:anastasia/core/progress/profile_progress.dart';
import 'package:anastasia/core/progress/progress_repository.dart';
import 'package:anastasia/core/store/store_scope.dart';
import 'package:anastasia/core/tts/voice_check_store.dart';
import 'package:anastasia/games/music_lab/logic/music_graph.dart';
import 'package:anastasia/games/music_lab/music_lab_data.dart';
import 'package:anastasia/games/music_lab/music_lab_screen.dart';
import 'package:anastasia/games/music_lab/pitch/pitch_module_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_midi.dart';
import 'fake_tts.dart';
import 'label_map_files.dart';
import 'music_files.dart';
import 'store_files.dart';
import 'test_profiles.dart';

final MusicLabData musicData = loadMusicLabFiles();

/// The app with [noa] (a girl), the music data from the files, and fakes.
class MusicTestApp {
  MusicTestApp([
    ProfileProgress? progress,
    int? latencyMs = 0,
    this.debugLabels = false,
  ]) : repository = MemoryProgressRepository({
         if (progress != null)
           progress.profileId: jsonEncode(progress.toJson()),
       }),
       latency = MemoryLatencyStore(latencyMs);

  final MemoryProgressRepository repository;
  final FakeTtsService tts = FakeTtsService();
  final RecordingMidiService midi = RecordingMidiService();
  final GameEventBus bus = GameEventBus();
  final List<GameEvent> events = [];
  final MemoryLatencyStore latency;

  /// True to start the app with the UI debug labels on.
  final bool debugLabels;

  /// The data of the music lab. A test can change it before [pump].
  MusicLabData data = musicData;

  /// The play time of the soft time limit. A test can set it before [pump].
  PlayTimeStore playTimeStore = MemoryPlayTimeStore();
  TimeLimitConfig? timeLimitConfig;
  DateTime Function()? playTimeClock;

  /// The `music_attempt` events.
  List<Map<String, Object?>> get attempts => [
    for (final e in events)
      if (e.type == musicAttemptEvent) e.data,
  ];

  ProfileProgress get stored => ProfileProgress.fromJson(
    jsonDecode(repository.data[noa.id]!) as Map<String, Object?>,
  );

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920, 1200);
    tester.view.devicePixelRatio = 1.5;
    addTearDown(tester.view.reset);
    bus.events.listen(events.add);
    final start = tester.binding.clock.now();
    await tester.pumpWidget(
      MusicLabScope(
        data: Future.value(data),
        clock: FunctionMusicClock(
          () => tester.binding.clock.now().difference(start),
        ),
        latency: latency,
        child: AnastasiaApp(
          debugLabelsStore: MemoryDebugLabelsStore(enabled: debugLabels),
          debugLabelMap: debugLabels ? () async => repositoryLabelMap() : null,
          tts: tts,
          midi: midi,
          eventBus: bus,
          voiceCheckStore: MemoryVoiceCheckStore(),
          progressRepository: repository,
          profileRepository: profilesOf(),
          storeData: StoreData.of(loadStoreCatalogFiles()),
          playTimeStore: playTimeStore,
          timeLimitConfig: timeLimitConfig,
          playTimeClock: playTimeClock,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openMusicLab(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('game_music_lab')));
    await tester.pumpAndSettle();
    expect(find.byType(MusicLabScreen), findsOneWidget);
  }

  Future<void> openPitch(WidgetTester tester) async {
    await openMusicLab(tester);
    await tester.tap(find.byKey(const Key('musicModule_pitch')));
    await tester.pumpAndSettle();
    expect(find.byType(PitchModuleScreen), findsOneWidget);
  }

  /// Opens the music lab, then the module [id].
  Future<void> openModule(WidgetTester tester, String id) async {
    await openMusicLab(tester);
    await tester.tap(find.byKey(Key('musicModule_$id')));
    await tester.pumpAndSettle();
  }

  /// Opens "Show it" of the open module, then the task [id].
  ///
  /// The test pumps [after] at the end. Give [Duration.zero] to measure the
  /// first sounds of the task.
  Future<void> openTask(
    WidgetTester tester,
    String id, {
    Duration after = const Duration(milliseconds: 500),
  }) async {
    final showIt = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.endsWith('ShowIt'),
    );
    await tester.tap(showIt);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('task_$id')));
    await tester.pump();
    if (after > Duration.zero) await tester.pump(after);
  }
}

/// The music data with the module [id] not built (it opens "coming
/// soon").
MusicLabData unbuiltData(String id) {
  final text = File(modulesAsset).readAsStringSync().replaceAllMapped(
    RegExp('(- id: $id\n(?:    .*\n)*?)    built: true\n'),
    (m) => m[1]!,
  );
  return musicData.copyWith(graph: MusicGraph.parse(text));
}

ProfileProgress progressWith({
  Set<String> mastered = const {},
  String? instrument,
}) => ProfileProgress(profileId: noa.id)
  ..musicInstrument = instrument
  ..musicModules.addAll({
    for (final id in mastered) id: {'mastered': true},
  });

/// Pumps in small steps until [condition] is true. Fails after [limit].
Future<void> pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  Duration step = const Duration(milliseconds: 10),
  Duration limit = const Duration(seconds: 20),
}) async {
  var waited = Duration.zero;
  while (!condition()) {
    if (waited > limit) fail('The condition did not come true.');
    await tester.pump(step);
    waited += step;
  }
}
