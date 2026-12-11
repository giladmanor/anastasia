import 'package:material_ui/material_ui.dart';

import '../core/settings/parent_gate_screen.dart';
import '../core/ui/child_text.dart';
import '../games/cross_math/cross_math_screen.dart';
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

/// The games of the app. M1 has one placeholder game.
final List<GameEntry> games = [
  GameEntry(
    id: 'cross_math',
    name: (l10n) => l10n.crossMathName,
    icon: Icons.grid_on,
    builder: (_) => const CrossMathScreen(),
  ),
];

/// The start screen: a greeting and the game list.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actions: [
          IconButton(
            key: const Key('settingsButton'),
            icon: const Icon(Icons.settings),
            tooltip: l10n.settingsTitle,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ParentGateScreen()),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          ChildText(
            (l10n, gender) => l10n.greeting(gender),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 24),
          Text(l10n.gamesTitle, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          for (final game in games)
            Card(
              child: ListTile(
                key: Key('game_${game.id}'),
                // The child UI needs touch targets of at least 64 x 64 dp.
                minTileHeight: 72,
                leading: Icon(game.icon, size: 40),
                title: Text(game.name(l10n)),
                onTap: () =>
                    Navigator.of(context)
                        .push(MaterialPageRoute<void>(builder: game.builder)),
              ),
            ),
        ],
      ),
    );
  }
}
