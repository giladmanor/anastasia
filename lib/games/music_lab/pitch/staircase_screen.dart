import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_scope.dart';
import '../../../core/midi/midi_service.dart';
import '../../../core/theme/theme.dart';
import '../../../core/tts/tts_scope.dart';
import '../../../core/ui/child_text.dart';
import '../logic/instrument_library.dart';
import '../logic/staircase.dart';
import '../music_lab_data.dart';
import '../ui/note_player.dart';
import '../ui/stairs_view.dart';
import '../ui/module_hub_screen.dart';

/// The pitch staircase ("Play with it", brief, section 13.2.5).
///
/// The screen shows 8 steps. A tap on a step moves the character there and
/// plays the note of the step at once (on the pointer down). The arrow
/// buttons move one step. The "giant leap" buttons move all the steps one
/// octave up or down, if the range of the instrument permits it.
///
/// The steps go from left (low) to right (high), as on a piano, also in
/// the right-to-left layout.
class StaircaseScreen extends StatefulWidget {
  const StaircaseScreen({
    super.key,
    required this.session,
    required this.instrument,
  });

  final MusicLabSession session;
  final Instrument instrument;

  @override
  State<StaircaseScreen> createState() => _StaircaseScreenState();
}

class _StaircaseScreenState extends State<StaircaseScreen> {
  late Instrument _instrument = widget.instrument;
  late Staircase _stairs = _makeStairs();
  NotePlayer? _player;
  bool _started = false;

  Staircase _makeStairs() =>
      Staircase.forInstrument(widget.session.data.pitch.staircase, _instrument);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final midi = MidiScope.of(context);
    _player = NotePlayer(midi);
    midi.ensureReady();
    midi.programChange(MidiChannels.child, _instrument.midiProgram);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _speak((l10n, g) => l10n.staircaseIntro(g));
    });
  }

  @override
  void dispose() {
    _player?.stop(const [MidiChannels.child]);
    super.dispose();
  }

  void _speak(GenderedString line) =>
      TtsScope.of(context).speak(ChildText.resolve(context, line));

  void _play(int? note) {
    if (note == null) return;
    final config = widget.session.data.pitch.staircase;
    _player?.play(
      MidiChannels.child,
      note,
      config.velocity,
      Duration(milliseconds: config.noteMs),
    );
    setState(() {});
  }

  void _leap(bool up) {
    final note = up ? _stairs.leapUp() : _stairs.leapDown();
    if (note == null) {
      _speak((l10n, g) => l10n.staircaseLeapBlocked(g));
      return;
    }
    _speak(
      up
          ? (l10n, g) => l10n.staircaseLeapUp(g)
          : (l10n, g) => l10n.staircaseLeapDown(g),
    );
    _play(note);
  }

  Future<void> _changeInstrument() async {
    final instrument = await chooseInstrument(context, widget.session);
    if (instrument == null || !mounted) return;
    MidiScope.of(context)
        .programChange(MidiChannels.child, instrument.midiProgram);
    setState(() {
      _instrument = instrument;
      final position = _stairs.position;
      _stairs = _makeStairs()..position = position;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final midi = MidiScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: ChildText((l10n, g) => l10n.musicPlayWithIt(g)),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 16),
            child: InstrumentChip(
              instrument: _instrument,
              onTap: _changeInstrument,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          ValueListenableBuilder<MidiStatus>(
            valueListenable: midi.status,
            builder: (context, status, _) => status == MidiStatus.unavailable
                ? Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: ChildText(
                      (l10n, g) => l10n.musicNoSound(g),
                      key: const Key('musicNoSound'),
                      style: theme.textTheme.titleMedium,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(32, 16, 32, 8),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  children: [
                    _OctaveMeter(stairs: _stairs),
                    const SizedBox(width: 24),
                    Expanded(
                      child: StairsView(
                        stepCount: _stairs.stepCount,
                        position: _stairs.position,
                        onStep: (step) => _play(_stairs.goTo(step)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child: Wrap(
              // Low on the left, high on the right, as the steps. The text
              // in each button keeps the direction of the app.
              textDirection: TextDirection.ltr,
              alignment: WrapAlignment.center,
              spacing: 20,
              runSpacing: 12,
              children: [
                _ControlButton(
                  key: const Key('stairsLeapDown'),
                  icon: Icons.keyboard_double_arrow_down_rounded,
                  label: (l10n, g) => l10n.staircaseLeapDown(g),
                  enabled: _stairs.canLeapDown,
                  onTap: () => _leap(false),
                ),
                _ControlButton(
                  key: const Key('stairsDown'),
                  icon: Icons.arrow_downward_rounded,
                  label: (l10n, g) => l10n.staircaseDown(g),
                  enabled: _stairs.canStepDown,
                  onTap: () => _play(_stairs.stepDown()),
                ),
                _ControlButton(
                  key: const Key('stairsUp'),
                  icon: Icons.arrow_upward_rounded,
                  label: (l10n, g) => l10n.staircaseUp(g),
                  enabled: _stairs.canStepUp,
                  onTap: () => _play(_stairs.stepUp()),
                ),
                _ControlButton(
                  key: const Key('stairsLeapUp'),
                  icon: Icons.keyboard_double_arrow_up_rounded,
                  label: (l10n, g) => l10n.staircaseLeapUp(g),
                  enabled: _stairs.canLeapUp,
                  onTap: () => _leap(true),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Shows the octave of the staircase inside the range of the instrument:
/// one dot for each octave, the current one full.
class _OctaveMeter extends StatelessWidget {
  const _OctaveMeter({required this.stairs});

  final Staircase stairs;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final below =
        ((stairs.steps.first + stairs.shift - stairs.low) ~/ stairs.leap).clamp(
          0,
          6,
        );
    final above =
        ((stairs.high - stairs.steps.last - stairs.shift) ~/ stairs.leap).clamp(
          0,
          6,
        );
    return Column(
      key: const Key('stairsOctaveMeter'),
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < above + below + 1; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i == above ? scheme.primary : Colors.transparent,
                border: Border.all(color: scheme.primary, width: 3),
              ),
            ),
          ),
      ],
    );
  }
}

/// A big felt button with an icon and a label. The child can tap it also
/// when it is not enabled: then it does nothing, and it looks pale.
class _ControlButton extends StatelessWidget {
  const _ControlButton({
    super.key,
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final GenderedString label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        // The note starts on the pointer down, with no delay.
        onPointerDown: (_) => onTap(),
        child: Stitched(
          color: theme.colorScheme.surface,
          elevation: 2,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 44),
              const SizedBox(width: 8),
              ChildText(
                label,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
