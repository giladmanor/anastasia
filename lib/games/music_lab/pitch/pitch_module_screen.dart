import 'package:material_ui/material_ui.dart';

import '../logic/instrument_library.dart';
import '../logic/music_graph.dart';
import '../music_lab_data.dart';
import '../ui/module_hub_screen.dart';
import 'contour_screen.dart';
import 'find_note_screen.dart';
import 'higher_lower_screen.dart';
import 'pitch_hear_it_screen.dart';
import 'same_tune_screen.dart';
import 'staircase_screen.dart';
import 'tune_memory_screen.dart';

/// The screen of the pitch module (brief, section 13.2.5): "Hear it" (the
/// elevator, the bear, and the bird), "Play with it" (the staircase), and
/// "Show it" (five tasks).
class PitchModuleScreen extends StatelessWidget {
  const PitchModuleScreen({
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
      intro: (l10n, g) => l10n.pitchModuleIntro(g),
      playIcon: Icons.stairs_rounded,
      hearIt: (i) => PitchHearItScreen(session: session, instrument: pick(i)),
      playWithIt: (i) => StaircaseScreen(session: session, instrument: pick(i)),
      showIt: (i) => TaskMenuScreen(
        module: module,
        tasks: [
          TaskEntry(
            id: 'higher_lower',
            label: (l10n, g) => l10n.taskHigherLower(g),
            icon: Icons.swap_vert_rounded,
            level: 1,
            builder: (_) =>
                HigherLowerScreen(session: session, instrument: pick(i)),
          ),
          TaskEntry(
            id: 'contour',
            label: (l10n, g) => l10n.taskContour(g),
            icon: Icons.trending_up_rounded,
            level: 1,
            builder: (_) =>
                ContourScreen(session: session, instrument: pick(i)),
          ),
          TaskEntry(
            id: 'find_note',
            label: (l10n, g) => l10n.taskFindNote(g),
            icon: Icons.search_rounded,
            level: 2,
            builder: (_) =>
                FindNoteScreen(session: session, instrument: pick(i)),
          ),
          TaskEntry(
            id: 'same_tune',
            label: (l10n, g) => l10n.taskSameTune(g),
            icon: Icons.compare_arrows_rounded,
            level: 2,
            builder: (_) =>
                SameTuneScreen(session: session, instrument: pick(i)),
          ),
          TaskEntry(
            id: 'tune_memory',
            label: (l10n, g) => l10n.taskTuneMemory(g),
            icon: Icons.radio_button_checked_rounded,
            level: 3,
            builder: (_) =>
                TuneMemoryScreen(session: session, instrument: pick(i)),
          ),
        ],
      ),
    );
  }
}
