import 'package:material_ui/material_ui.dart';

import '../core/play_time/break_screen.dart';
import '../core/play_time/play_time_controller.dart';
import '../core/profiles/profile.dart';
import '../core/profiles/profile_widgets.dart';
import '../core/progress/progress_scope.dart';
import '../core/settings/settings_screen.dart';
import '../core/store/peek_layer.dart';
import '../core/store/store_screen.dart';
import '../core/theme/theme.dart';
import '../core/tts/tts_scope.dart';
import '../core/tts/tts_service.dart';
import '../core/ui/child_text.dart';
import '../core/ui/chubby_star.dart';
import '../games/cross_math/cross_math_screen.dart';
import '../games/cross_math/logic/hint_progress.dart';
import '../games/music_lab/music_lab_screen.dart';
import '../l10n/app_localizations.dart';

/// One entry in the game list.
class GameEntry {
  const GameEntry({
    required this.id,
    required this.name,
    required this.icon,
    required this.builder,
  });

  final String id;
  final String Function(AppLocalizations l10n) name;
  final IconData icon;
  final WidgetBuilder builder;
}

/// The games of the app.
final List<GameEntry> games = [
  GameEntry(
    id: 'cross_math',
    name: (l10n) => l10n.crossMathName,
    icon: Icons.grid_on,
    // The hint levels are saved with the progress of the profile.
    builder: (_) => const CrossMathScreen(hintStoreFor: ProgressHintStore.new),
  ),
  GameEntry(
    id: 'music_lab',
    name: (l10n) => l10n.musicLabName,
    icon: Icons.music_note_rounded,
    builder: (_) => const MusicLabScreen(),
  ),
];

/// Returns the greeting for the active profile, with the name of the child.
///
/// The text on the screen and the spoken text use this one string.
String homeGreeting(BuildContext context) {
  final name = ProfileScope.of(context).name;
  return ChildText.resolve(
    context,
    (l10n, g) => name.isEmpty ? l10n.greeting(g) : l10n.greetingName(g, name),
  );
}

/// The start screen: a greeting with the name of the child, the stars, the
/// profile switcher, and the game list.
///
/// The voice speaks the greeting when the voice is ready, and again when a
/// different profile becomes active. The star count loads again when the
/// child comes back from a game or from the settings.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  TtsService? _tts;

  /// The profile that got the last spoken greeting.
  String? _greetedId;
  String? _profileId;
  int? _stars;

  /// The IDs of the owned store items. The owned characters peek in.
  List<String> _owned = const [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final tts = TtsScope.of(context);
    if (tts != _tts) {
      _tts?.state.removeListener(_onVoiceState);
      _tts = tts..state.addListener(_onVoiceState);
    }
    final id = ProfileScope.of(context).id;
    if (id != _profileId) {
      _profileId = id;
      _stars = null;
      _loadStars();
    }
    _onVoiceState();
  }

  @override
  void dispose() {
    _tts?.state.removeListener(_onVoiceState);
    super.dispose();
  }

  Future<void> _loadStars() async {
    final id = _profileId;
    if (id == null) return;
    final progress = await ProgressScope.of(context).load(id);
    if (!mounted || id != _profileId) return;
    setState(() {
      _stars = progress.starBalance;
      _owned = List.of(progress.owned);
    });
  }

  void _onVoiceState() {
    if (!mounted || !(_tts?.state.value.canSpeak ?? false)) return;
    if (_greetedId == _profileId) return;
    _greetedId = _profileId;
    _speakGreeting();
  }

  void _speakGreeting() {
    _tts?.speak(homeGreeting(context));
  }

  /// Opens a screen. When the child comes back, the stars load again.
  Future<void> _open(WidgetBuilder builder) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: builder));
    if (mounted) await _loadStars();
  }

  /// Opens a game. The play time counts while the game is open (brief,
  /// section 7.4). If a break is due, the break screen opens first, and the
  /// game opens only if a parent allows more play.
  Future<void> _openGame(GameEntry game) async {
    if (!await offerBreakIfDue(context) || !mounted) return;
    await _open(
      (context) => GamePlayTime(gameId: game.id, child: game.builder(context)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tts = TtsScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actions: [
          IconButton(
            key: const Key('settingsButton'),
            icon: const Icon(Icons.settings),
            tooltip: l10n.settingsTitle,
            onPressed: () => _open((_) => const SettingsScreen()),
          ),
        ],
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      homeGreeting(context),
                      key: const Key('homeGreeting'),
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  ValueListenableBuilder<VoiceState>(
                    valueListenable: tts.state,
                    builder: (context, state, _) => state.canSpeak
                        ? IconButton(
                            key: const Key('speakGreetingButton'),
                            iconSize: 40,
                            icon: const Icon(Icons.volume_up),
                            tooltip: l10n.speakAgainTooltip,
                            onPressed: _speakGreeting,
                          )
                        : Tooltip(
                            message: l10n.noVoiceTooltip,
                            child: const Icon(
                              Icons.volume_off,
                              key: Key('noVoiceIcon'),
                              size: 40,
                            ),
                          ),
                  ),
                  const SizedBox(width: 16),
                  HomeStarChip(
                    stars: _stars,
                    onTap: () =>
                        _open((_) => const StoreScreen(source: 'home')),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const ProfileSwitcher(),
              const SizedBox(height: 24),
              Text(
                l10n.gamesTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              for (final game in games)
                Card(
                  child: ListTile(
                    key: Key('game_${game.id}'),
                    // The child UI needs touch targets of at least 64 x 64 dp.
                    minTileHeight: 72,
                    leading: Icon(game.icon, size: 40),
                    title: Text(game.name(l10n)),
                    // The voice speaks the name of the game for a child who
                    // cannot read.
                    trailing: IconButton(
                      key: Key('speakGame_${game.id}'),
                      iconSize: 36,
                      icon: const Icon(Icons.volume_up),
                      tooltip: l10n.gameNameSpeakTooltip,
                      onPressed: () => tts.speak(game.name(l10n)),
                    ),
                    onTap: () => _openGame(game),
                  ),
                ),
            ],
          ),
          // An owned character peeks in from time to time.
          Positioned.fill(child: OwnedCharacterPeek(owned: _owned)),
        ],
      ),
    );
  }
}

/// The star balance of the active profile in a stitched felt chip: the same
/// stored count as the star counter of the game. A tap opens the star store.
class HomeStarChip extends StatelessWidget {
  const HomeStarChip({super.key, required this.stars, this.onTap});

  /// The star balance. Null while the count loads.
  final int? stars;

  /// Opens the star store.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: AppLocalizations.of(context).storeOpenTooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Stitched(
          key: const Key('homeStarChip'),
          color: Theme.of(context).colorScheme.surface,
          surface: StitchSurface.small,
          borderRadius: BorderRadius.circular(22),
          elevation: 1.5,
          padding: const EdgeInsetsDirectional.fromSTEB(8, 4, 18, 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ChubbyStar(size: 52),
              const SizedBox(width: 8),
              Text(
                stars == null ? '' : '${stars!}',
                key: const Key('homeStarCount'),
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
