import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_scope.dart';
import '../../../core/midi/midi_service.dart';
import '../../../core/store/store_screen.dart';
import '../../../core/theme/theme.dart';
import '../../../core/tts/tts_scope.dart';
import '../../../core/ui/child_text.dart';
import '../../../core/ui/chubby_star.dart';
import '../music_lab_data.dart';
import '../logic/instrument_library.dart';
import 'instrument_pop_in.dart';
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

  /// The picture of the instrument that sounds. Give it to
  /// [TaskScaffold.popIn].
  final InstrumentPopInController popIn = InstrumentPopInController();
  final Map<int, InstrumentLook> _looks = {};

  /// The look of [instrument].
  InstrumentLook lookOf(Instrument instrument) =>
      InstrumentLook.of(session.data.instruments, instrument);

  /// Sets the picture that pops in when a note plays on [channel]. The
  /// drum channel has the drum kit at the start.
  void setLook(int channel, InstrumentLook? look) {
    if (look == null) {
      _looks.remove(channel);
    } else {
      _looks[channel] = look;
    }
  }

  /// The channels that the screen uses. The mixin stops them at the end.
  List<int> get channels => const [
    MidiChannels.child,
    MidiChannels.demo,
    MidiChannels.drums,
  ];

  /// Starts the synthesizer one time. [instrument] plays on the child
  /// channel, and its picture pops in with its notes. [program] is a
  /// 0-based program for the child channel with no picture. [onStart] runs
  /// after the first frame.
  void startTask({
    Instrument? instrument,
    int? program,
    VoidCallback? onStart,
  }) {
    if (_taskStarted) return;
    _taskStarted = true;
    midi = MidiScope.of(context);
    player = NotePlayer(midi)
      ..onNote = (channel, length) {
        final look = _looks[channel];
        if (look != null && mounted) popIn.sound(look, length);
      };
    final drums = InstrumentLook.drums(session.data.instruments);
    if (drums != null) _looks.putIfAbsent(MidiChannels.drums, () => drums);
    midi.ensureReady();
    if (instrument != null) {
      midi.programChange(MidiChannels.child, instrument.midiProgram);
      _looks[MidiChannels.child] = lookOf(instrument);
    } else if (program != null) {
      midi.programChange(MidiChannels.child, program);
    }
    if (onStart != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) onStart();
      });
    }
  }

  @override
  void dispose() {
    if (_taskStarted) player.stop(channels);
    popIn.dispose();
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
///
/// A tap on the chip calls [onTap] (the task opens the star store, brief
/// section 5.12).
class MusicStarChip extends StatelessWidget {
  const MusicStarChip({super.key, required this.stars, this.onTap});

  final int stars;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chip = Stitched(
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
    final tap = onTap;
    if (tap == null) return chip;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: tap,
        child: chip,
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
    this.popIn,
    this.popInEdge = InstrumentPopInEdge.top,
  });

  /// The picture of the instrument that sounds, or null.
  final InstrumentPopInController? popIn;

  /// The corner of the picture of the instrument.
  final InstrumentPopInEdge popInEdge;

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
              // The chip shows the new balance after a purchase.
              child: StatefulBuilder(
                builder: (context, setState) => MusicStarChip(
                  stars: session.progress.starBalance,
                  onTap: () async {
                    await _openStore(context);
                    if (context.mounted) setState(() {});
                  },
                ),
              ),
            ),
          ),
        ],
      ),
      body: _withPopIn(
        Column(
          // The full width, so that the body and the buttons are centered.
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ?top,
            Expanded(child: body),
            if (buttons.isNotEmpty)
              Padding(
                // With the picture of the instrument in the bottom left
                // corner, the buttons keep its width free on the two sides.
                // Thus they stay in the center.
                padding: EdgeInsets.fromLTRB(_buttonInset, 8, _buttonInset, 28),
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
      ),
    );
  }
}

extension on TaskScaffold {
  double get _buttonInset =>
      popIn != null && popInEdge == InstrumentPopInEdge.bottom
      ? InstrumentPopIn.visibleWidth + 8
      : 24;

  /// Opens the star store. The store changes the same progress object as
  /// the music lab, so a purchase is not lost at the next save of a task.
  Future<void> _openStore(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => StoreScreen(
        progress: session.progress,
        onSave: (_) => session.save(),
        source: musicLabGameId,
      ),
    ),
  );

  Widget _withPopIn(Widget body) {
    final controller = popIn;
    if (controller == null) return body;
    return Stack(
      children: [
        Positioned.fill(child: body),
        Positioned.fill(
          child: InstrumentPopIn(controller: controller, edge: popInEdge),
        ),
      ],
    );
  }
}
