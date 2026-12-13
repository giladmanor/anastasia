import 'package:material_ui/material_ui.dart';

import '../core/audio/audio_scope.dart';
import '../core/audio/sound_effects.dart';
import '../core/events/game_event_scope.dart';
import '../core/events/game_events.dart';
import '../core/midi/midi_scope.dart';
import '../core/midi/midi_service.dart';
import '../core/midi/soundfont_midi_service.dart';
import '../core/profiles/first_run_profile_screen.dart';
import '../core/profiles/profile.dart';
import '../core/profiles/profile_controller.dart';
import '../core/profiles/profile_repository.dart';
import '../core/progress/progress_repository.dart';
import '../core/progress/progress_scope.dart';
import '../core/settings/voice_check_screen.dart';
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
  });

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
  GameEventLogger? _eventLogger;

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
    _firstRunVoiceCheck();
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
                      theme: buildAppTheme(feltUnicornPack),
                      home: const AppStart(),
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
