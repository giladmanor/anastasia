import 'package:material_ui/material_ui.dart';

import '../../../core/theme/theme.dart';
import '../../../core/ui/child_text.dart';
import '../../../core/ui/chubby_star.dart';
import '../logic/music_graph.dart';
import 'music_motifs.dart';

/// One tile of the music lab menu: the picture and the name of a module,
/// and its state.
///
/// - Mastered: a [ChubbyStar] and "done".
/// - Available: the full color. A suggested module has a badge and a
///   thicker shadow.
/// - Locked: a pale tile with a lock and the names of the missing parents.
class ModuleTile extends StatelessWidget {
  const ModuleTile({
    super.key,
    required this.module,
    required this.state,
    required this.suggested,
    required this.missingParents,
    required this.onTap,
  });

  final MusicModule module;
  final ModuleState state;
  final bool suggested;

  /// The names of the missing solid parents, joined. Empty if the module is
  /// not locked.
  final String missingParents;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final locked = state == ModuleState.locked;
    final base = Color(module.color);
    final felt = locked
        ? Color.lerp(base, theme.colorScheme.surface, 0.7)!
        : base;
    final ink = locked
        ? theme.colorScheme.onSurface.withValues(alpha: 0.45)
        : const Color(0xFF4A2B3D);
    final nameStyle = theme.textTheme.titleLarge?.copyWith(
      fontWeight: FontWeight.w700,
      color: locked ? ink : const Color(0xFF3B2232),
    );
    final labelStyle = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
      color: ink,
    );
    final tile = Stitched(
      color: felt,
      surface: locked ? StitchSurface.small : StitchSurface.light,
      elevation: locked ? 0.5 : (suggested ? 4 : 2),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: ModuleIconPainter(moduleId: module.id, color: ink),
                  ),
                ),
                if (locked)
                  PositionedDirectional(
                    top: 0,
                    end: 0,
                    child: Icon(
                      Icons.lock_rounded,
                      key: Key('musicLocked_${module.id}'),
                      size: 34,
                      color: ink,
                    ),
                  ),
                if (state == ModuleState.mastered)
                  PositionedDirectional(
                    top: 0,
                    end: 0,
                    child: ChubbyStar(
                      key: Key('musicMastered_${module.id}'),
                      size: 52,
                    ),
                  ),
                if (suggested)
                  PositionedDirectional(
                    top: 0,
                    start: 0,
                    child: _Badge(moduleId: module.id),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(module.name, style: nameStyle, textAlign: TextAlign.center),
          SizedBox(
            height: 30,
            child: Center(
              child: switch (state) {
                ModuleState.locked => ChildText(
                  (l10n, g) => l10n.musicLockedNeeds(g, missingParents),
                  style: labelStyle,
                  textAlign: TextAlign.center,
                ),
                ModuleState.mastered => ChildText(
                  (l10n, g) => l10n.musicMastered(g),
                  style: labelStyle,
                ),
                ModuleState.available => const SizedBox.shrink(),
              },
            ),
          ),
        ],
      ),
    );
    return Semantics(
      button: true,
      label: module.name,
      child: GestureDetector(
        key: Key('musicModule_${module.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: tile,
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.moduleId});

  final String moduleId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Stitched(
      key: Key('musicSuggested_$moduleId'),
      color: theme.colorScheme.surface,
      surface: StitchSurface.small,
      borderRadius: BorderRadius.circular(16),
      elevation: 1,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.favorite_rounded,
            size: 20,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: 4),
          ChildText(
            (l10n, g) => l10n.musicSuggested(g),
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
