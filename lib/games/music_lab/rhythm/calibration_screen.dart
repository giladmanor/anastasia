import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_service.dart';
import '../logic/rhythm.dart';
import '../music_lab_data.dart';
import '../ui/task_kit.dart';
import 'rhythm_kit.dart';

/// The one-time "tap to the click" calibration (brief, section 13.2.11).
///
/// The game plays clicks at a steady tempo. The child taps the drum with
/// each click. The median delay of the taps is the latency of the device
/// (the sound output and the touch screen). The app saves it for the
/// device, not for the profile, and takes it away from the taps of "Tap
/// the beat".
class CalibrationScreen extends StatefulWidget {
  const CalibrationScreen({super.key, required this.session});

  final MusicLabSession session;

  @override
  State<CalibrationScreen> createState() => _CalibrationScreenState();
}

class _CalibrationScreenState extends State<CalibrationScreen>
    with MusicTaskMixin, RhythmTaskMixin {
  @override
  MusicLabSession get session => widget.session;

  bool _running = false;
  bool _lit = false;
  int? _current;
  final List<Duration> _taps = [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(onStart: () => say((l10n, g) => l10n.calibrationIntro(g)));
    // No picture: the child looks at the beat and taps with it.
    setLook(MidiChannels.drums, null);
  }

  Future<void> _start() async {
    if (_running) return;
    final config = session.data.rhythm;
    final beat = beatAt(config.calibrationBpm);
    _taps.clear();
    setState(() => _running = true);
    final clicks = [
      for (var i = 0; i < config.calibrationClicks; i++) beat * i,
    ];
    await runEvents(
      clicks,
      (index) {
        click(accent: index == 0);
        setState(() => _current = index);
      },
      lead: const Duration(milliseconds: 600),
      tail: beat,
    );
    if (!mounted) return;
    final offset = calibrationOffset(
      [for (final c in clicks) origin + c],
      _taps,
      maxOffsetMs: config.calibrationMaxOffsetMs,
      minTaps: config.calibrationMinTaps,
    );
    setState(() {
      _running = false;
      _current = null;
    });
    if (offset == null) {
      await say((l10n, g) => l10n.calibrationAgain(g));
      return;
    }
    await session.latency.save(offset);
    await say((l10n, g) => l10n.calibrationDone(g));
    if (mounted) Navigator.of(context).maybePop();
  }

  Future<void> _tap() async {
    if (!_running) return;
    _taps.add(session.clock.now);
    patternHit();
    setState(() => _lit = true);
    if (await wait(const Duration(milliseconds: 100))) {
      setState(() => _lit = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = session.data.rhythm;
    return TaskScaffold(
      title: (l10n, g) => l10n.calibrationButton(g),
      session: session,
      popIn: popIn,
      top: Padding(
        padding: const EdgeInsets.only(top: 20),
        child: BeatDots(count: config.calibrationClicks, current: _current),
      ),
      body: Center(
        child: DrumPad(onTap: _tap, enabled: _running, lit: _lit),
      ),
      buttons: [
        FeltButton(
          key: const Key('rhythmReady'),
          icon: Icons.play_arrow_rounded,
          label: (l10n, g) => l10n.musicReady(g),
          enabled: !_running,
          onTap: _start,
        ),
      ],
    );
  }
}
