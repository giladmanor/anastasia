import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/events/game_event_scope.dart';
import '../../core/midi/midi_scope.dart';
import '../../core/play_time/break_screen.dart';
import '../../core/profiles/profile.dart';
import '../../core/progress/progress_scope.dart';
import '../../core/tts/tts_scope.dart';
import '../../core/ui/child_text.dart';
import '../../l10n/app_localizations.dart';
import 'capstone/capstone_screen.dart';
import 'coming_soon_screen.dart';
import 'dynamics/dynamics_module_screen.dart';
import 'form/form_module_screen.dart';
import 'harmony/harmony_module_screen.dart';
import 'logic/music_graph.dart';
import 'melody/melody_module_screen.dart';
import 'music_lab_data.dart';
import 'pitch/pitch_module_screen.dart';
import 'rhythm/rhythm_module_screen.dart';
import 'timbre/timbre_module_screen.dart';
import 'ui/module_tile.dart';
import 'ui/music_motifs.dart';

/// The menu of the music lab (game 2, brief, section 13.2).
///
/// The screen shows one tile for each module of the learning graph, with
/// its state: mastered, available, or locked. A tap speaks the name of the
/// module. An available or mastered module opens its screen, or a "coming
/// soon" screen if the module is not built yet. The screen starts the MIDI
/// synthesizer, so that the first note of a toy sounds at once.
class MusicLabScreen extends StatefulWidget {
  const MusicLabScreen({super.key});

  @override
  State<MusicLabScreen> createState() => _MusicLabScreenState();
}

class _MusicLabScreenState extends State<MusicLabScreen> {
  Future<MusicLabSession>? _loading;
  bool _greeted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loading == null) {
      _loading = _load();
      MidiScope.of(context).ensureReady();
    }
  }

  Future<MusicLabSession> _load() async {
    final dataFuture = MusicLabScope.of(context);
    final clock = MusicLabScope.clockOf(context);
    final latency = MusicLabScope.latencyOf(context);
    final bus = GameEventScope.maybeOf(context);
    final repository = ProgressScope.of(context);
    final profileId = ProfileScope.of(context).id;
    final data = await dataFuture;
    final progress = await repository.load(profileId);
    return MusicLabSession(
      data: data,
      progress: progress,
      save: () => repository.save(progress),
      clock: clock,
      latency: latency,
      bus: bus,
    );
  }

  void _speak(GenderedString line) =>
      TtsScope.of(context).speak(ChildText.resolve(context, line));

  void _greet() {
    if (_greeted || !mounted) return;
    _greeted = true;
    _speak((l10n, g) => l10n.musicLabIntro(g));
  }

  Future<void> _onTap(MusicLabSession session, MusicModule module) async {
    final graph = session.data.graph;
    final mastered = masteredModules(session.progress);
    final state = graph.stateOf(module.id, mastered);
    final tts = TtsScope.of(context);
    if (state == ModuleState.locked) {
      final parents = joinNames(context, [
        for (final m in graph.missingParents(module.id, mastered)) m.name,
      ]);
      _speak((l10n, g) => l10n.musicLockedLine(g, module.name, parents));
      return;
    }
    // A new module is a new activity: at the soft time limit, the break
    // screen opens first (brief, section 7.4).
    if (!await offerBreakIfDue(context) || !mounted) return;
    tts.speak(module.name);
    final screen = _screenFor(session, module);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => screen ?? ComingSoonScreen(module: module),
      ),
    );
    if (mounted) setState(() {});
  }

  /// The screen of a built module, or null.
  Widget? _screenFor(MusicLabSession session, MusicModule module) {
    if (!module.built) return null;
    return switch (module.id) {
      'pitch' => PitchModuleScreen(session: session, module: module),
      'rhythm' => RhythmModuleScreen(session: session, module: module),
      'timbre' => TimbreModuleScreen(session: session, module: module),
      'dynamics' => DynamicsModuleScreen(session: session, module: module),
      'melody' => MelodyModuleScreen(session: session, module: module),
      'harmony' => HarmonyModuleScreen(session: session, module: module),
      'form' => FormModuleScreen(session: session, module: module),
      'capstone' => CapstoneScreen(session: session, module: module),
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.musicLabName, key: const Key('musicLabTitle')),
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: MusicMotifPainter(
                  color: theme.colorScheme.primary.withValues(alpha: 0.16),
                ),
              ),
            ),
          ),
          FutureBuilder<MusicLabSession>(
            future: _loading,
            builder: (context, snapshot) {
              final session = snapshot.data;
              if (session == null) {
                return Center(
                  child: snapshot.hasError
                      ? Text(l10n.musicDataError, key: const Key('musicError'))
                      : const CircularProgressIndicator(),
                );
              }
              WidgetsBinding.instance.addPostFrameCallback((_) => _greet());
              return _grid(session);
            },
          ),
        ],
      ),
    );
  }

  Widget _grid(MusicLabSession session) {
    final graph = session.data.graph;
    final mastered = masteredModules(session.progress);
    final suggested = {for (final m in graph.suggestions(mastered)) m.id};
    final modules = graph.modules;
    return LayoutBuilder(
      builder: (context, box) {
        const spacing = 20.0;
        const pad = EdgeInsets.fromLTRB(32, 72, 32, 72);
        final columns = (box.maxWidth / 260).floor().clamp(2, 4);
        final rows = (modules.length / columns).ceil();
        final width =
            (box.maxWidth - pad.horizontal - spacing * (columns - 1)) / columns;
        final height =
            (box.maxHeight - pad.vertical - spacing * (rows - 1)) /
            max(1, rows);
        final ratio = (width / max(1, height)).clamp(0.7, 1.6);
        return GridView.builder(
          padding: pad,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: spacing,
            crossAxisSpacing: spacing,
            childAspectRatio: ratio,
          ),
          itemCount: modules.length,
          itemBuilder: (context, i) {
            final module = modules[i];
            final state = graph.stateOf(module.id, mastered);
            return ModuleTile(
              module: module,
              state: state,
              suggested: suggested.contains(module.id),
              missingParents: state == ModuleState.locked
                  ? joinNames(context, [
                      for (final m in graph.missingParents(module.id, mastered))
                        m.name,
                    ])
                  : '',
              onTap: () => _onTap(session, module),
            );
          },
        );
      },
    );
  }
}
