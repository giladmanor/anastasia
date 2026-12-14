import 'package:material_ui/material_ui.dart';

import '../../../core/ui/child_text.dart';
import '../music_lab_data.dart';
import 'task_kit.dart';
import 'task_sound.dart';

/// One demonstration of a "Hear it" screen.
class DemoEntry {
  const DemoEntry({
    required this.id,
    required this.icon,
    required this.label,
    required this.line,
    required this.run,
  });

  /// The ID. The key of the button is the ID.
  final String id;
  final IconData icon;
  final GenderedString label;

  /// The voice line before the demonstration.
  final GenderedString line;

  /// Plays the demonstration. Returns false if the sound stopped.
  final Future<bool> Function(TaskSound s) run;
}

/// What the picture of a "Hear it" screen shows now.
class DemoView {
  const DemoView({required this.active, this.lit, this.level});

  /// The ID of the demonstration that plays, or null.
  final String? active;

  /// The part that sounds now, or null.
  final int? lit;

  /// A loudness from 0 to 1, or null.
  final double? level;
}

/// A generic "Hear it" screen (brief, section 13.2.2): a picture and one
/// button for each demonstration. Each demonstration changes one variable
/// only. A tap speaks the line of the demonstration, then plays it.
class DemoScreen extends StatefulWidget {
  const DemoScreen({
    super.key,
    required this.session,
    required this.demos,
    required this.picture,
    this.setup,
  });

  final MusicLabSession session;
  final List<DemoEntry> demos;
  final Widget Function(BuildContext context, DemoView view) picture;

  /// Selects the instruments, one time at the start.
  final void Function(TaskSound s)? setup;

  @override
  State<DemoScreen> createState() => _DemoScreenState();
}

class _DemoScreenState extends State<DemoScreen>
    with MusicTaskMixin
    implements TaskSound {
  @override
  MusicLabSession get session => widget.session;

  String? _active;
  int? _lit;
  double? _level;
  int _run = 0;

  @override
  List<int> get channels => const [1, 2, 3, 4, 10];

  @override
  void light(int? index, {double? level}) {
    if (!mounted) return;
    setState(() {
      _lit = index;
      _level = level;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    startTask(
      onStart: () {
        widget.setup?.call(this);
        say((l10n, g) => l10n.pitchHearIntro(g));
      },
    );
  }

  Future<void> _play(DemoEntry demo) async {
    final run = ++_run;
    player.stop(channels);
    setState(() {
      _active = demo.id;
      _lit = null;
      _level = null;
    });
    await say(demo.line);
    if (!mounted || run != _run) return;
    await demo.run(this);
    if (!mounted || run != _run) return;
    setState(() {
      _active = null;
      _lit = null;
      _level = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return TaskScaffold(
      title: (l10n, g) => l10n.musicHearIt(g),
      session: session,
      popIn: popIn,
      body: Center(
        child: widget.picture(
          context,
          DemoView(active: _active, lit: _lit, level: _level),
        ),
      ),
      buttons: [
        for (final demo in widget.demos)
          FeltButton(
            key: Key(demo.id),
            icon: demo.icon,
            label: demo.label,
            big: false,
            color: _active == demo.id ? const Color(0xFFFFE082) : null,
            onTap: () => _play(demo),
          ),
      ],
    );
  }
}
