import 'package:material_ui/material_ui.dart';

import '../logic/instrument_library.dart';
import '../logic/music_graph.dart';
import '../music_lab_data.dart';
import '../ui/module_hub_screen.dart';
import '../ui/task_kit.dart';
import 'beat_grid_screen.dart';
import 'blocks_screen.dart';
import 'calibration_screen.dart';
import 'dragon_screen.dart';
import 'echo_screen.dart';
import 'rhythm_hear_it_screen.dart';
import 'tap_beat_screen.dart';
import 'tempo_screen.dart';

/// The screen of the rhythm module (brief, section 13.2.11): "Hear it"
/// (the ball, the turtle and the rabbit, the blocks), "Play with it" (the
/// Beat Grid), and "Show it" (five tasks and the drum check).
class RhythmModuleScreen extends StatelessWidget {
  const RhythmModuleScreen({
    super.key,
    required this.session,
    required this.module,
  });

  final MusicLabSession session;
  final MusicModule module;

  @override
  Widget build(BuildContext context) {
    Instrument pick(Instrument? i) =>
        i ?? session.data.instruments.defaultInstrument;
    return ModuleHubScreen(
      session: session,
      module: module,
      intro: (l10n, g) => l10n.rhythmModuleIntro(g),
      playIcon: Icons.grid_on_rounded,
      needsInstrument: false,
      hearIt: (_) => RhythmHearItScreen(session: session),
      playWithIt: (i) => BeatGridScreen(session: session, instrument: pick(i)),
      showIt: (_) => TaskMenuScreen(
        module: module,
        tasks: [
          TaskEntry(
            id: 'blocks',
            label: (l10n, g) => l10n.taskBlocks(g),
            icon: Icons.view_week_rounded,
            level: 1,
            builder: (_) => BlocksScreen(session: session),
          ),
          TaskEntry(
            id: 'tempo',
            label: (l10n, g) => l10n.taskTempo(g),
            icon: Icons.speed_rounded,
            level: 1,
            builder: (_) => TempoScreen(session: session),
          ),
          TaskEntry(
            id: 'tap_beat',
            label: (l10n, g) => l10n.taskTapBeat(g),
            icon: Icons.touch_app_rounded,
            level: 2,
            builder: (_) => TapBeatScreen(session: session),
          ),
          TaskEntry(
            id: 'echo',
            label: (l10n, g) => l10n.taskEcho(g),
            icon: Icons.record_voice_over_rounded,
            level: 2,
            builder: (_) => EchoScreen(session: session),
          ),
          TaskEntry(
            id: 'dragon',
            label: (l10n, g) => l10n.taskDragon(g),
            icon: Icons.celebration_rounded,
            level: 3,
            builder: (_) => DragonScreen(session: session),
          ),
        ],
        extra: [
          Builder(
            builder: (context) => FeltButton(
              key: const Key('rhythmCalibrate'),
              icon: Icons.tune_rounded,
              label: (l10n, g) => l10n.calibrationButton(g),
              big: false,
              onTap: () =>
                  openMusicScreen(context, CalibrationScreen(session: session)),
            ),
          ),
        ],
      ),
    );
  }
}
