import 'package:material_ui/material_ui.dart';

import '../core/audio/audio_scope.dart';
import '../core/audio/sound_effects.dart';
import '../core/debug/debug_labels.dart';
import '../core/debug/debug_labels_overlay.dart';
import '../core/debug/debug_labels_store.dart';
import '../core/events/game_event_scope.dart';
import '../core/events/game_events.dart';
import '../core/midi/midi_scope.dart';
import '../core/midi/midi_service.dart';
import '../core/midi/soundfont_midi_service.dart';
import '../core/play_time/play_time_controller.dart';
import '../core/play_time/play_time_store.dart';
import '../core/play_time/time_limit_assets.dart';
import '../core/play_time/time_limit_config.dart';
import '../core/profiles/first_run_profile_screen.dart';
import '../core/profiles/profile.dart';
import '../core/profiles/profile_controller.dart';
import '../core/profiles/profile_repository.dart';
import '../core/progress/progress_repository.dart';
import '../core/progress/progress_scope.dart';
import '../core/settings/voice_check_screen.dart';
import '../core/settings/voice_settings.dart';
import '../core/store/store_scope.dart';
import '../core/theme/theme.dart';
import '../core/tts/flutter_tts_service.dart';
import '../core/tts/tts_scope.dart';
import '../core/tts/tts_service.dart';
import '../core/tts/voice_check_store.dart';
import '../l10n/app_localizations.dart';
import 'home_screen.dart';

/// The default UI language. Hebrew gives a right-to-left (RTL) layout.
const Locale defaultLocale = Locale('he');

/// The localization delegates of the app.
///
/// The Material, Cupertino, and widgets delegates come from `material_ui`.
/// The generated list `AppLocalizations.localizationsDelegates` uses
/// deprecated delegates, so the app does not use it.
const List<LocalizationsDelegate<dynamic>> appLocalizationsDelegates = [
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];

/// The root widget of the app.
class AnastasiaApp extends StatefulWidget {
  const AnastasiaApp({
    super.key,
    this.locale = defaultLocale,
    this.profileRepository,
    this.tts,
    this.voiceCheckStore,
    this.eventBus,
    this.soundEffects,
    this.progressRepository,
    this.storeData,
    this.midi,
    this.debugLabelsStore,
    this.debugLabelMap,
    this.theme,
    this.playTimeStore,
    this.timeLimitConfig,
    this.playTimeClock,
    this.voiceSettingsStore,
  });

  /// Keeps the play time of the soft time limit. If null, the app uses the
  /// shared preferences. Tests give a store in memory.
  final PlayTimeStore? playTimeStore;

  /// The data of the soft time limit. If null, the app loads
  /// `curriculum/time_limit.yaml` from the assets.
  final TimeLimitConfig? timeLimitConfig;

  /// The clock of the play time. If null, the real time.
  final DateTime Function()? playTimeClock;

  /// Keeps the voice settings of the device. If null, the app uses the
  /// shared preferences. Tests give a store in memory.
  final VoiceSettingsStore? voiceSettingsStore;

  /// The theme. If null, the app uses the theme of the felt unicorns pack.
  /// The screenshot tools give a theme with fonts that they load.
  final ThemeData? theme;

  /// Keeps the switch of the UI debug labels. If null, the app uses the
  /// shared preferences. Tests give a store in memory.
  final DebugLabelsStore? debugLabelsStore;

  /// Loads the map of the ARB keys for the UI debug labels. If null, the app
  /// loads the ARB files from the assets. Tests read the files.
  final DebugLabelMapLoader? debugLabelMap;

  /// The MIDI synthesizer of the music lab. If null, the app uses
  /// [SoundFontMidiService]. It starts only when a music screen opens.
  /// Tests give a fake.
  final MidiService? midi;

  /// The data of the star store. If null, the app loads it from the assets.
  /// Tests give a catalog.
  final StoreData? storeData;

  /// The UI language. Tests can set a different locale.
  final Locale locale;

  /// Keeps the child profiles. If null, the app uses the shared
  /// preferences. Tests give a repository in memory.
  final ProfileRepository? profileRepository;

  /// The voice of the app. If null, the app uses [FlutterTtsService].
  /// Tests give a fake.
  final TtsService? tts;

  /// Remembers that the parent closed the first-run voice check. If null, the
  /// app uses the shared preferences.
  final VoiceCheckStore? voiceCheckStore;

  /// The bus of the game events. If null, the app makes a bus and writes
  /// each event to the log.
  final GameEventBus? eventBus;

  /// The sound effects. If null, the app uses [SilentSoundEffects] until the
  /// theme audio of M6.
  final SoundEffects? soundEffects;

  /// Keeps the progress of each profile. If null, the app uses the shared
  /// preferences. Tests give a repository in memory.
  final ProgressRepository? progressRepository;

  @override
  State<AnastasiaApp> createState() => _AnastasiaAppState();
}

class _AnastasiaAppState extends State<AnastasiaApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final TtsService _tts;
  late final bool _ownsTts;
  late final VoiceCheckStore _store;
  late final GameEventBus _bus;
  late final ProgressRepository _progress;
  late final ProfileController _profiles;
  late final StoreData _storeData = widget.storeData ?? StoreData.fromAssets();
  late final MidiService _midi = widget.midi ?? SoundFontMidiService();
  late final DebugLabelsController _debugLabels = DebugLabelsController(
    store: widget.debugLabelsStore,
    loadMap: widget.debugLabelMap,
  )..load();
  GameEventLogger? _eventLogger;
  late final PlayTimeController _playTime;
  late final VoiceSettingsController _voiceSettings;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _ownsTts = widget.tts == null;
    _tts = widget.tts ?? FlutterTtsService();
    _store = widget.voiceCheckStore ?? const SharedPreferencesVoiceCheckStore();
    _bus = widget.eventBus ?? GameEventBus();
    _progress =
        widget.progressRepository ?? SharedPreferencesProgressRepository();
    _profiles = ProfileController(
      repository:
          widget.profileRepository ?? SharedPreferencesProfileRepository(),
      progress: _progress,
    )..load();
    // M8 sends the events to the tutor. Until then, the app logs them.
    if (widget.eventBus == null) _eventLogger = GameEventLogger(_bus);
    _playTime = PlayTimeController(
      store: widget.playTimeStore ?? SharedPreferencesPlayTimeStore(),
      config: widget.timeLimitConfig,
      clock: widget.playTimeClock,
      bus: _bus,
    )..load();
    if (widget.timeLimitConfig == null) _loadTimeLimit();
    // The play time counts only while the app is in view.
    _lifecycle = AppLifecycleListener(
      onShow: () => _playTime.setForeground(true),
      onHide: () => _playTime.setForeground(false),
    );
    _voiceSettings = VoiceSettingsController(
      tts: _tts,
      store: widget.voiceSettingsStore ?? SharedPreferencesVoiceSettingsStore(),
    )..load();
    _firstRunVoiceCheck();
  }

  /// Loads the data of the soft time limit. With no valid data, there is no
  /// time limit, and the log tells why.
  Future<void> _loadTimeLimit() async {
    try {
      final config = await loadTimeLimitFromAssets();
      if (mounted) _playTime.config = config;
    } catch (error) {
      // ignore: avoid_print
      print('[play_time] cannot load the time limit data: $error');
    }
  }

  /// Checks the voice at the start (brief, section 3.3).
  ///
  /// If the voice is missing, show the voice check screen one time. The
  /// parent can close it. The game then shows text only.
  Future<void> _firstRunVoiceCheck() async {
    final state = await _tts.checkVoice();
    if (state.canSpeak || !mounted) return;
    bool dismissed;
    try {
      dismissed = await _store.wasDismissed();
    } catch (error) {
      ttsLog('cannot read the voice check flag: $error');
      dismissed = false;
    }
    final navigator = _navigatorKey.currentState;
    if (dismissed || !mounted || navigator == null) return;
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => const VoiceCheckScreen(firstRun: true),
      ),
    );
    try {
      await _store.setDismissed(true);
    } catch (error) {
      ttsLog('cannot save the voice check flag: $error');
    }
  }

  @override
  void dispose() {
    if (_ownsTts) _tts.dispose();
    _eventLogger?.cancel();
    if (widget.eventBus == null) _bus.close();
    _profiles.dispose();
    if (widget.midi == null) _midi.dispose();
    _debugLabels.dispose();
    _lifecycle.dispose();
    _playTime.dispose();
    _voiceSettings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TtsScope(
      tts: _tts,
      child: GameEventScope(
        bus: _bus,
        child: AudioScope(
          effects: widget.soundEffects ?? const SilentSoundEffects(),
          child: ProgressScope(
            repository: _progress,
            child: StoreScope(
              data: _storeData,
              child: MidiScope(
                midi: _midi,
                child: DebugLabelsScope(
                  controller: _debugLabels,
                  child: PlayTimeScope(
                    controller: _playTime,
                    child: VoiceSettingsScope(
                      controller: _voiceSettings,
                      child: ProfilesScope(
                        controller: _profiles,
                        child: ListenableBuilder(
                          listenable: _profiles,
                          builder: (context, child) => ProfileScope(
                            profile: _profiles.active ?? ChildProfile.none,
                            child: child!,
                          ),
                          child: MaterialApp(
                            navigatorKey: _navigatorKey,
                            onGenerateTitle: (context) =>
                                AppLocalizations.of(context).appTitle,
                            debugShowCheckedModeBanner: false,
                            locale: widget.locale,
                            supportedLocales: AppLocalizations.supportedLocales,
                            localizationsDelegates: appLocalizationsDelegates,
                            theme:
                                widget.theme ?? buildAppTheme(feltUnicornPack),
                            home: const AppStart(),
                            // The UI debug labels (see CLAUDE.md, Conventions).
                            builder: (context, child) =>
                                DebugLabelsOverlay(child: child!),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The first screen of the app.
///
/// Before the profiles are loaded, the screen is empty. If there is no
/// profile, it shows the first-run screen. Then it shows the home screen.
class AppStart extends StatelessWidget {
  const AppStart({super.key});

  @override
  Widget build(BuildContext context) {
    final profiles = ProfilesScope.of(context);
    if (!profiles.loaded) return const Scaffold();
    if (profiles.profiles.isEmpty) return const FirstRunProfileScreen();
    return const HomeScreen();
  }
}
