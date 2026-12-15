import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../adapt/adaptation_assets.dart';
import '../adapt/adaptation_config.dart';
import '../adapt/adaptation_rules.dart';
import '../curriculum/curriculum.dart';
import '../curriculum/curriculum_assets.dart';
import '../events/game_event_scope.dart';
import '../events/game_events.dart';
import '../profiles/profile.dart';
import '../progress/profile_progress.dart';
import '../progress/progress_repository.dart';
import '../progress/progress_scope.dart';
import '../theme/theme.dart';
import '../ui/chubby_star.dart';

/// The progress of the current profile, for the parents: the level and the
/// position, the level mix of the next grid (brief, section 7.2), a level
/// choice (it sets the position; brief 4.3 and 5.11), the stars, the
/// accuracy of each level and each skill, and a "reset progress" button.
///
/// The text is for adults, so it has no gender forms.
class ProgressPanel extends StatefulWidget {
  const ProgressPanel({super.key, this.curriculum, this.adaptation});

  /// The curriculum for the level and skill names. If null, the panel loads
  /// it from the assets.
  final Curriculum? curriculum;

  /// The adaptation values for the level mix. If null, the panel loads them
  /// from the assets.
  final AdaptationConfig? adaptation;

  @override
  State<ProgressPanel> createState() => _ProgressPanelState();
}

class _ProgressPanelState extends State<ProgressPanel> {
  late ProgressRepository _repository;
  String? _profileId;
  Future<(Curriculum?, ProfileProgress)>? _loading;
  AdaptationConfig? _adaptation;

  @override
  void initState() {
    super.initState();
    _adaptation = widget.adaptation;
    // The mix is not necessary for the rest of the panel: the panel does not
    // wait for it.
    if (_adaptation == null) _loadAdaptation();
  }

  Future<void> _loadAdaptation() async {
    try {
      final config = await loadAdaptationFromAssets();
      if (mounted) setState(() => _adaptation = config);
    } catch (_) {
      // The panel then shows no mix.
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _repository = ProgressScope.of(context);
    final id = ProfileScope.of(context).id;
    // A new active profile gives a new load.
    if (id != _profileId) {
      _profileId = id;
      _loading = _load();
    }
  }

  Future<(Curriculum?, ProfileProgress)> _load() async {
    Curriculum? curriculum = widget.curriculum;
    if (curriculum == null) {
      try {
        curriculum = await loadCurriculumFromAssets();
      } catch (_) {
        // The panel shows the level ID if it cannot read the names.
      }
    }

    return (curriculum, await _repository.load(_profileId!));
  }

  Future<void> _confirmReset() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.resetProgressTitle),
        content: Text(l10n.resetProgressBody),
        actions: [
          TextButton(
            key: const Key('resetCancelButton'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancelButton),
          ),
          FilledButton(
            key: const Key('resetConfirmButton'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.resetProgressConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _repository.reset(_profileId!);
    if (!mounted) return;
    final reload = _load();
    setState(() {
      _loading = reload;
    });
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(l10n.progressResetDone)));
  }

  /// The parent selects a different level. The position goes to the step of
  /// the level (no part of the next level). The next grid uses it.
  Future<void> _setLevel(
    ProfileProgress progress,
    Curriculum curriculum,
    String from,
    String to,
  ) async {
    if (from == to) return;
    final l10n = AppLocalizations.of(context);
    final bus = GameEventScope.maybeOf(context);
    final before = AdaptationRules.positionOf(curriculum, progress);
    final level = curriculum.level(to);
    progress.setPosition(level.step.toDouble(), level.id);
    await _repository.save(progress);
    bus?.emit(
      GameEvent(
        type: GameEventType.levelChange,
        gameId: 'cross_math',
        profileId: progress.profileId,
        data: {
          'from': double.parse(before.toStringAsFixed(3)),
          'to': level.step.toDouble(),
          'from_level': from,
          'to_level': to,
          'move': 'set',
          'reason': 'parent',
          'source': 'parent',
        },
      ),
    );
    if (!mounted) return;
    final reload = _load();
    setState(() {
      _loading = reload;
    });
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(l10n.progressLevelChanged)));
  }

  static String _levelName(
    AppLocalizations l10n,
    Curriculum? curriculum,
    String id,
  ) {
    for (final level in curriculum?.levels ?? const <Level>[]) {
      if (level.id == id) return l10n.progressLevel(level.step, level.nameHe);
    }
    return id;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<(Curriculum?, ProfileProgress)>(
      future: _loading,
      builder: (context, snapshot) {
        final data = snapshot.data;
        // No spinner while the panel loads: the load is short.
        if (data == null) return const SizedBox(height: 48);
        return _panel(context, data.$1, data.$2);
      },
    );
  }

  Widget _panel(
    BuildContext context,
    Curriculum? curriculum,
    ProfileProgress progress,
  ) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final text = theme.textTheme;

    final position = curriculum == null
        ? null
        : AdaptationRules.positionOf(curriculum, progress);
    final level = curriculum == null
        ? null
        : AdaptationRules.levelAt(curriculum, position!);
    final adaptation = _adaptation;
    final shares = curriculum == null || adaptation == null
        ? null
        : AdaptationRules(adaptation).sharesAt(position!, curriculum.maxStep);
    final levelStats = progress.levelStats.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    final levelText = level == null
        ? (progress.levelId ?? '-')
        : l10n.progressLevel(level.step, level.nameHe);

    String skillName(String id) => curriculum?.skills[id]?.nameHe ?? id;
    final skills = progress.skills.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: Stitched(
        key: const Key('progressPanel'),
        color: theme.colorScheme.surface,
        elevation: 2,
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.progressTitle, style: text.headlineSmall),
            const SizedBox(height: 12),
            Text(
              levelText,
              key: const Key('progressLevel'),
              style: text.titleMedium,
            ),
            if (position != null && level != null)
              Text(
                l10n.progressPosition(position.toStringAsFixed(1), level.step),
                key: const Key('progressPosition'),
              ),
            if (shares != null)
              Text(
                [
                  l10n.progressMixTitle,
                  [
                    for (final e in shares.entries)
                      l10n.progressMixItem(e.key, (e.value * 100).round()),
                  ].join(', '),
                ].join(' '),
                key: const Key('progressMix'),
              ),
            if (curriculum != null && level != null)
              Row(
                children: [
                  Text(l10n.progressLevelLabel),
                  const SizedBox(width: 12),
                  Flexible(
                    child: DropdownButton<String>(
                      key: const Key('levelDropdown'),
                      isExpanded: true,
                      value: level.id,
                      items: [
                        for (final option in curriculum.levels)
                          DropdownMenuItem(
                            value: option.id,
                            child: Text(
                              l10n.progressLevel(option.step, option.nameHe),
                              key: Key('levelOption_${option.id}'),
                            ),
                          ),
                      ],
                      onChanged: (id) {
                        if (id != null) {
                          _setLevel(progress, curriculum, level.id, id);
                        }
                      },
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 24,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const ChubbyStar(size: 32, face: false),
                    const SizedBox(width: 8),
                    Text(
                      l10n.progressStars(progress.stars),
                      key: const Key('progressStars'),
                      style: text.titleMedium,
                    ),
                  ],
                ),
                Text(
                  l10n.progressStarsSpent(progress.starsSpent),
                  key: const Key('progressStarsSpent'),
                  style: text.titleMedium,
                ),
                Text(
                  l10n.progressStarBalance(progress.starBalance),
                  key: const Key('progressStarBalance'),
                  style: text.titleMedium,
                ),
                Text(
                  l10n.progressGrids(progress.grids.length),
                  style: text.titleMedium,
                ),
              ],
            ),
            if (levelStats.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(l10n.progressLevelsTitle, style: text.titleMedium),
              for (final entry in levelStats)
                Padding(
                  key: Key('progressLevelStats_${entry.key}'),
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    '${_levelName(l10n, curriculum, entry.key)} · '
                    '${l10n.progressSkillLine(((entry.value.firstTryRate ?? 0) * 100).round(), entry.value.firstTry, entry.value.answers, entry.value.wrong, entry.value.hints)}',
                  ),
                ),
            ],
            const SizedBox(height: 16),
            Text(l10n.progressSkillsTitle, style: text.titleMedium),
            const SizedBox(height: 8),
            if (skills.isEmpty) Text(l10n.progressNoAnswers),
            for (final entry in skills)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  key: Key('progressSkill_${entry.key}'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      skillName(entry.key),
                      style: text.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      l10n.progressSkillLine(
                        ((entry.value.firstTryRate ?? 0) * 100).round(),
                        entry.value.firstTry,
                        entry.value.answers,
                        entry.value.wrong,
                        entry.value.hints,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              key: const Key('resetProgressButton'),
              icon: const Icon(Icons.restart_alt_rounded),
              label: Text(l10n.resetProgressButton),
              onPressed: _confirmReset,
            ),
          ],
        ),
      ),
    );
  }
}
