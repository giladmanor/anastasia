import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_scope.dart';
import '../../../core/midi/midi_service.dart';
import '../../../core/theme/theme.dart';
import '../../../core/tts/tts_scope.dart';
import '../../../core/ui/child_text.dart';
import '../../../core/ui/chubby_star.dart';
import '../music_lab_data.dart';
import 'note_player.dart';

/// The shared parts of a screen of the music lab with sound: the MIDI
/// service, a [NotePlayer], the voice, and the time of an answer.
///
/// Call [startTask] in `didChangeDependencies`. The mixin stops the notes
/// when the screen closes.
mixin MusicTaskMixin<T extends StatefulWidget> on State<T> {
  /// The session of the music lab.
  MusicLabSession get session;

  late MidiService midi;
  late NotePlayer player;
  bool _taskStarted = false;
  Duration? _answerStart;
  int _compliment = 0;

  /// The channels that the screen uses. The mixin stops them at the end.
  List<int> get channels => const [
    MidiChannels.child,
    MidiChannels.demo,
    MidiChannels.drums,
  ];

  /// Starts the synthesizer one time. [program] is the 0-based program of
  /// the child channel, if any. [onStart] runs after the first frame.
  void startTask({int? program, VoidCallback? onStart}) {
    if (_taskStarted) return;
    _taskStarted = true;
    midi = MidiScope.of(context);
    player = NotePlayer(midi);
    midi.ensureReady();
    if (program != null) midi.programChange(MidiChannels.child, program);
    if (onStart != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) onStart();
      });
    }
  }

  @override
  void dispose() {
    if (_taskStarted) player.stop(channels);
    super.dispose();
  }

  /// Speaks a line for the child and waits for the end of the speech.
  Future<void> say(GenderedString line) async {
    if (!mounted) return;
    await TtsScope.of(context).speak(ChildText.resolve(context, line));
  }

  /// Speaks one of the compliments, never the same one two times in a row.
  Future<void> compliment() {
    _compliment = 1 - _compliment;
    return say(
      _compliment == 1
          ? (l10n, g) => l10n.higherLowerCorrect1(g)
          : (l10n, g) => l10n.higherLowerCorrect2(g),
    );
  }

  /// Marks the time when the child can answer.
  void startAnswerTimer() => _answerStart = session.clock.now;

  /// The milliseconds from [startAnswerTimer] to now.
  int get responseTimeMs {
    final start = _answerStart;
    if (start == null) return 0;
    return (session.clock.now - start).inMilliseconds.clamp(0, 1 << 30);
  }

  /// Waits for [duration]. Returns false if the screen closed.
  Future<bool> wait(Duration duration) async =>
      await player.pause(duration) && mounted;
}

/// A big felt button with an icon and a label for the child.
class FeltButton extends StatelessWidget {
  const FeltButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.enabled = true,
    this.color,
    this.big = true,
    this.onPointerDown = false,
  });

  final GenderedString label;
  final IconData? icon;
  final VoidCallback onTap;
  final bool enabled;
  final Color? color;
  final bool big;

  /// True to act on the pointer down (for a sound with no delay).
  final bool onPointerDown;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = Stitched(
      color: color ?? theme.colorScheme.surface,
      elevation: 2,
      padding: EdgeInsets.symmetric(
        horizontal: big ? 26 : 18,
        vertical: big ? 12 : 8,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: big ? 48 : 36),
            const SizedBox(width: 8),
          ],
          ChildText(
            label,
            style:
                (big
                        ? theme.textTheme.headlineSmall
                        : theme.textTheme.titleLarge)
                    ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
    return Semantics(
      button: true,
      enabled: enabled,
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: onPointerDown
            ? Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: enabled ? (_) => onTap() : null,
                child: content,
              )
            : GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: enabled ? onTap : null,
                child: content,
              ),
      ),
    );
  }
}

/// The star balance in a small felt chip, for the app bar of a task.
class MusicStarChip extends StatelessWidget {
  const MusicStarChip({super.key, required this.stars});

  final int stars;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Stitched(
      key: const Key('musicStarChip'),
      color: theme.colorScheme.surface,
      surface: StitchSurface.small,
      borderRadius: BorderRadius.circular(20),
      elevation: 1.5,
      padding: const EdgeInsetsDirectional.fromSTEB(6, 2, 14, 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ChubbyStar(size: 40),
          const SizedBox(width: 6),
          Text(
            '$stars',
            key: const Key('musicStarCount'),
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// The frame of a task screen: the title, the star balance, the body, and
/// a row of buttons at the bottom.
class TaskScaffold extends StatelessWidget {
  const TaskScaffold({
    super.key,
    required this.title,
    required this.session,
    required this.body,
    this.buttons = const [],
    this.top,
  });

  final GenderedString title;
  final MusicLabSession session;
  final Widget body;
  final List<Widget> buttons;

  /// An optional line above the body (for example a result).
  final Widget? top;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: ChildText(title),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 16),
            child: Center(
              child: MusicStarChip(stars: session.progress.starBalance),
            ),
          ),
        ],
      ),
      body: Column(
        // The full width, so that the body and the buttons are centered.
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?top,
          Expanded(child: body),
          if (buttons.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 20,
                runSpacing: 12,
                children: buttons,
              ),
            ),
        ],
      ),
    );
  }
}
