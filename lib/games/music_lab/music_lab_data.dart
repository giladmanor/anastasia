import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/events/game_events.dart';
import '../../core/midi/latency_store.dart';
import '../../core/midi/music_clock.dart';
import '../../core/progress/profile_progress.dart';
import '../../l10n/app_localizations.dart';
import 'logic/instrument_library.dart';
import 'logic/music_graph.dart';
import 'logic/pitch_config.dart';
import 'logic/rhythm_config.dart';

/// The asset of the instrument library.
const String instrumentsAsset = 'curriculum/music/instruments.yaml';

/// The asset of the modules and the learning graph.
const String modulesAsset = 'curriculum/music/modules.yaml';

/// The asset of the settings of the pitch module.
const String pitchAsset = 'curriculum/music/pitch.yaml';

/// The asset of the settings of the rhythm module.
const String rhythmAsset = 'curriculum/music/rhythm.yaml';

/// The data of the music lab: the instruments, the learning graph, and the
/// settings of the pitch module.
class MusicLabData {
  const MusicLabData({
    required this.instruments,
    required this.graph,
    required this.pitch,
    required this.rhythm,
  });

  final InstrumentLibrary instruments;
  final MusicGraph graph;
  final PitchConfig pitch;
  final RhythmConfig rhythm;
}

/// Loads the data of the music lab from the app assets. Throws a
/// `MusicDataException` if the data is not valid.
Future<MusicLabData> loadMusicLabDataFromAssets([AssetBundle? bundle]) async {
  final assets = bundle ?? rootBundle;
  return MusicLabData(
    instruments: InstrumentLibrary.parse(
      await assets.loadString(instrumentsAsset),
      name: instrumentsAsset,
    ),
    graph: MusicGraph.parse(
      await assets.loadString(modulesAsset),
      name: modulesAsset,
    ),
    pitch: PitchConfig.parse(
      await assets.loadString(pitchAsset),
      name: pitchAsset,
    ),
    rhythm: RhythmConfig.parse(
      await assets.loadString(rhythmAsset),
      name: rhythmAsset,
    ),
  );
}

/// The type of the event of one attempt in the music lab.
const String musicAttemptEvent = 'music_attempt';

/// The game ID of the music lab events.
const String musicLabGameId = 'music_lab';

/// The shared state of the music lab screens: the data, the progress of the
/// active profile, a function that saves the progress, the clock, the
/// latency store, and the event bus.
class MusicLabSession {
  MusicLabSession({
    required this.data,
    required this.progress,
    required this.save,
    MusicClock? clock,
    LatencyStore? latency,
    this.bus,
  }) : clock = clock ?? StopwatchMusicClock(),
       latency = latency ?? MemoryLatencyStore();

  final MusicLabData data;

  /// The progress of the active profile. The screens change this object,
  /// then call [save].
  final ProfileProgress progress;
  final void Function() save;

  /// The monotonic clock of the rhythm tasks.
  final MusicClock clock;

  /// The audio latency of the device.
  final LatencyStore latency;

  /// The game event bus, or null.
  final GameEventBus? bus;

  /// Records one counted attempt of a task.
  ///
  /// The function sends a `music_attempt` event with
  /// `{module, level, taskType, difficulty, correct, responseTimeMs,
  /// timestamp}`, gives one star for a correct answer (the same star
  /// balance as cross math), and saves the progress. The caller first puts
  /// the module record into the progress.
  void recordAttempt({
    required String module,
    required int level,
    required String taskType,
    required int difficulty,
    required bool correct,
    required int responseTimeMs,
  }) {
    final now = DateTime.now();
    if (correct) progress.stars += 1;
    bus?.emit(
      GameEvent(
        type: musicAttemptEvent,
        gameId: musicLabGameId,
        profileId: progress.profileId,
        time: now,
        data: {
          'module': module,
          'level': level,
          'taskType': taskType,
          'difficulty': difficulty,
          'correct': correct,
          'responseTimeMs': responseTimeMs,
          'timestamp': now.toUtc().toIso8601String(),
        },
      ),
    );
    save();
  }
}

/// Gives the data of the music lab to the widgets below it. Tests give data
/// that is ready at once.
class MusicLabScope extends InheritedWidget {
  const MusicLabScope({
    super.key,
    required this.data,
    this.clock,
    this.latency,
    required super.child,
  });

  final Future<MusicLabData> data;

  /// The monotonic clock. If null, a [StopwatchMusicClock].
  final MusicClock? clock;

  /// The latency store of the device. If null, the shared preferences.
  final LatencyStore? latency;

  /// Returns the clock of the music lab.
  static MusicClock clockOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MusicLabScope>()?.clock ??
      (_clock ??= StopwatchMusicClock());

  /// Returns the latency store of the device.
  static LatencyStore latencyOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MusicLabScope>()?.latency ??
      const SharedPreferencesLatencyStore();

  static MusicClock? _clock;

  /// Returns the data. If there is no scope, the data loads from the assets
  /// (one time).
  static Future<MusicLabData> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MusicLabScope>()?.data ??
      (_fallback ??= loadMusicLabDataFromAssets());

  static Future<MusicLabData>? _fallback;

  @override
  bool updateShouldNotify(MusicLabScope oldWidget) => oldWidget.data != data;
}

/// The IDs of the modules that the child mastered.
Set<String> masteredModules(ProfileProgress progress) => {
  for (final entry in progress.musicModules.entries)
    if (entry.value['mastered'] == true) entry.key,
};

/// Joins names into one text for the voice and the labels, for example
/// "גובה הצליל וקצב".
String joinNames(BuildContext context, List<String> names) {
  if (names.isEmpty) return '';
  if (names.length == 1) return names.single;
  final l10n = AppLocalizations.of(context);
  return l10n.musicListAnd(
    names.sublist(0, names.length - 1).join(', '),
    names.last,
  );
}
