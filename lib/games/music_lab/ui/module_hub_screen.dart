import 'package:material_ui/material_ui.dart';

import '../../../core/play_time/break_screen.dart';
import '../../../core/theme/theme.dart';
import '../../../core/tts/tts_scope.dart';
import '../../../core/ui/child_text.dart';
import '../logic/instrument_library.dart';
import '../logic/music_graph.dart';
import '../music_lab_data.dart';
import 'instrument_picker.dart';

/// Returns the instrument that the child selected, or null.
Instrument? selectedInstrument(MusicLabSession session) =>
    session.data.instruments.instrument(session.progress.musicInstrument);

/// Opens the instrument picker and saves the choice. Returns the chosen
/// instrument, or null if the child closed the picker.
Future<Instrument?> chooseInstrument(
  BuildContext context,
  MusicLabSession session,
) async {
  final instrument = await pickInstrument(context, session.data.instruments);
  if (instrument != null) {
    session.progress.musicInstrument = instrument.id;
    session.save();
  }
  return instrument;
}

/// Opens a screen of the music lab.
///
/// If the play time is at the soft time limit, the break screen opens first
/// (brief, section 7.4). The screen opens only if a parent allows more play.
Future<void> openMusicScreen(BuildContext context, Widget screen) async {
  if (!await offerBreakIfDue(context) || !context.mounted) return;
  await Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => screen));
}

/// Builds the screen of one activity. [instrument] is the selected
/// instrument, or null if the activity does not need one.
typedef ActivityBuilder = Widget Function(Instrument? instrument);

/// The screen of one module: the three activities "Hear it", "Play with
/// it", and "Show it" (brief, section 13.2.2), and the button that changes
/// the instrument.
///
/// If [needsInstrument] is true and the child did not select an instrument,
/// the picker opens before the activity.
class ModuleHubScreen extends StatefulWidget {
  const ModuleHubScreen({
    super.key,
    required this.session,
    required this.module,
    required this.intro,
    required this.hearIt,
    required this.playWithIt,
    required this.showIt,
    this.playIcon = Icons.music_note_rounded,
    this.needsInstrument = true,
  });

  final MusicLabSession session;
  final MusicModule module;

  /// The voice line when the screen opens.
  final GenderedString intro;
  final ActivityBuilder hearIt;
  final ActivityBuilder playWithIt;
  final ActivityBuilder showIt;
  final IconData playIcon;
  final bool needsInstrument;

  @override
  State<ModuleHubScreen> createState() => _ModuleHubScreenState();
}

class _ModuleHubScreenState extends State<ModuleHubScreen> {
  bool _spoken = false;

  void _speak(GenderedString line) =>
      TtsScope.of(context).speak(ChildText.resolve(context, line));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_spoken) return;
    _spoken = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _speak(widget.intro);
    });
  }

  Future<void> _open(GenderedString label, ActivityBuilder builder) async {
    // At the soft time limit, the break comes before the instrument picker.
    if (!await offerBreakIfDue(context) || !mounted) return;
    _speak(label);
    var instrument = selectedInstrument(widget.session);
    if (instrument == null && widget.needsInstrument) {
      instrument = await chooseInstrument(context, widget.session);
      if (instrument == null) return;
    }
    if (!mounted) return;
    await openMusicScreen(context, builder(instrument));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final id = widget.module.id;
    final color = Color(widget.module.color);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.module.name),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 16),
            child: InstrumentChip(
              instrument: selectedInstrument(session),
              onTap: () async {
                await chooseInstrument(context, session);
                if (mounted) setState(() {});
              },
            ),
          ),
        ],
      ),
      body: Center(
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 32,
          runSpacing: 32,
          children: [
            ActivityCard(
              key: Key('${id}HearIt'),
              icon: Icons.hearing_rounded,
              label: (l10n, g) => l10n.musicHearIt(g),
              color: color,
              onTap: () =>
                  _open((l10n, g) => l10n.musicHearIt(g), widget.hearIt),
            ),
            ActivityCard(
              key: Key('${id}PlayWithIt'),
              icon: widget.playIcon,
              label: (l10n, g) => l10n.musicPlayWithIt(g),
              color: color,
              onTap: () => _open(
                (l10n, g) => l10n.musicPlayWithIt(g),
                widget.playWithIt,
              ),
            ),
            ActivityCard(
              key: Key('${id}ShowIt'),
              icon: Icons.emoji_events_rounded,
              label: (l10n, g) => l10n.musicShowIt(g),
              color: color,
              onTap: () =>
                  _open((l10n, g) => l10n.musicShowIt(g), widget.showIt),
            ),
          ],
        ),
      ),
    );
  }
}

/// One task of a "Show it" list.
class TaskEntry {
  const TaskEntry({
    required this.id,
    required this.label,
    required this.icon,
    required this.level,
    required this.builder,
  });

  /// The task type, for example `higher_lower`. The key of the card is
  /// `task_<id>`.
  final String id;
  final GenderedString label;
  final IconData icon;

  /// The level: 1 discriminate, 2 manipulate, 3 create.
  final int level;
  final WidgetBuilder builder;
}

/// The list of the tasks of "Show it". A tap speaks the name of the task
/// and opens it.
class TaskMenuScreen extends StatefulWidget {
  const TaskMenuScreen({
    super.key,
    required this.module,
    required this.tasks,
    this.extra = const [],
  });

  final MusicModule module;
  final List<TaskEntry> tasks;

  /// More buttons under the tasks (for example the calibration).
  final List<Widget> extra;

  @override
  State<TaskMenuScreen> createState() => _TaskMenuScreenState();
}

class _TaskMenuScreenState extends State<TaskMenuScreen> {
  bool _spoken = false;

  void _speak(GenderedString line) =>
      TtsScope.of(context).speak(ChildText.resolve(context, line));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_spoken) return;
    _spoken = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _speak((l10n, g) => l10n.musicChooseTask(g));
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const ink = Color(0xFF3B2232);
    final color = Color(widget.module.color);
    return Scaffold(
      appBar: AppBar(title: ChildText((l10n, g) => l10n.musicShowIt(g))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 24,
              runSpacing: 24,
              children: [
                for (final task in widget.tasks)
                  Semantics(
                    button: true,
                    child: GestureDetector(
                      key: Key('task_${task.id}'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () async {
                        _speak(task.label);
                        await openMusicScreen(context, task.builder(context));
                        if (mounted) setState(() {});
                      },
                      child: SizedBox(
                        width: 320,
                        height: 210,
                        child: Stitched(
                          color: color,
                          elevation: 2,
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(task.icon, size: 72, color: ink),
                              const SizedBox(height: 6),
                              ChildText(
                                task.label,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: ink,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              ChildText(
                                (l10n, g) => l10n.musicTaskLevel(g, task.level),
                                style: theme.textTheme.titleSmall?.copyWith(
                                  color: ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (widget.extra.isNotEmpty) ...[
              const SizedBox(height: 28),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 16,
                children: widget.extra,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The button that shows the selected instrument and opens the picker.
class InstrumentChip extends StatelessWidget {
  const InstrumentChip({super.key, required this.instrument, this.onTap});

  final Instrument? instrument;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
    );
    return GestureDetector(
      key: const Key('instrumentChip'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Stitched(
        color: theme.colorScheme.surface,
        surface: StitchSurface.small,
        borderRadius: BorderRadius.circular(22),
        elevation: 1.5,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (instrument == null)
              const Icon(Icons.music_note_rounded)
            else
              SizedBox.square(
                dimension: 30,
                child: Image.asset(
                  instrument!.image,
                  errorBuilder: (_, _, _) =>
                      const Icon(Icons.music_note_rounded),
                ),
              ),
            const SizedBox(width: 6),
            instrument == null
                ? ChildText((l10n, g) => l10n.instrumentChange(g), style: style)
                : Text(instrument!.name, style: style),
          ],
        ),
      ),
    );
  }
}

/// A big felt card of one activity.
class ActivityCard extends StatelessWidget {
  const ActivityCard({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final GenderedString label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF3B2232);
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 280,
          height: 280,
          child: Stitched(
            color: color,
            elevation: 2.5,
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 120, color: ink),
                const SizedBox(height: 12),
                ChildText(
                  label,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(color: ink, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
