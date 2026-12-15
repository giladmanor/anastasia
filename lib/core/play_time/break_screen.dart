import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../audio/audio_scope.dart';
import '../audio/sound_effects.dart';
import '../profiles/profile.dart';
import '../theme/theme.dart';
import '../tts/tts_scope.dart';
import '../ui/child_text.dart';
import '../ui/chubby_star.dart';
import 'play_time_controller.dart';

/// Suggests a break if the play time of the active profile is at the limit
/// (brief, section 7.4).
///
/// A game calls this before it starts a new grid or a new activity. If no
/// break is due, the function returns true at once. Else it opens the
/// [BreakScreen]:
///
/// - The child goes back to the home screen. The function returns false,
///   and the game must not start the next grid.
/// - A parent allows more play. A new session starts, and the function
///   returns true.
///
/// With no [PlayTimeScope] (for example, a test of one game), the function
/// returns true.
Future<bool> offerBreakIfDue(BuildContext context) async {
  final controller = PlayTimeScope.read(context);
  final profile = ProfileScope.of(context);
  if (controller == null || !controller.breakDue(profile)) return true;
  final result = await Navigator.of(context).push<bool>(
    MaterialPageRoute<bool>(
      builder: (_) => BreakScreen(controller: controller),
    ),
  );
  return result == true;
}

/// The break suggestion: the felt star yawns and stretches, and the voice
/// says "You worked well. Let us rest a little." (brief, section 5.8).
///
/// The break is soft. The child goes back to the home screen. A game does
/// not start a new grid until a parent allows more play (the small button
/// for adults at the bottom). A later parent gate can protect this button.
class BreakScreen extends StatefulWidget {
  const BreakScreen({super.key, required this.controller});

  final PlayTimeController controller;

  /// The time of one stretch of the star. Each effect stays under about 1.5
  /// seconds.
  static const Duration stretchTime = Duration(milliseconds: 1400);

  @override
  State<BreakScreen> createState() => _BreakScreenState();
}

class _BreakScreenState extends State<BreakScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _stretch = AnimationController(
    vsync: this,
    duration: BreakScreen.stretchTime,
  );
  bool _started = false;

  /// True after the child or the parent made a choice.
  bool _closed = false;

  late final ChildProfile _profile;

  @override
  void initState() {
    super.initState();
    widget.controller.setBreakOpen(true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _profile = ProfileScope.of(context);
    widget.controller.breakSuggested(_profile);
    AudioScope.of(context).play(SoundEffect.breakSuggested);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _yawn();
    });
  }

  @override
  void dispose() {
    _stretch.dispose();
    widget.controller.setBreakOpen(false);
    super.dispose();
  }

  String _line() =>
      ChildText.resolve(context, (l10n, g) => l10n.breakSuggested(g));

  /// The star stretches one time, and the voice speaks the line.
  void _yawn() {
    TtsScope.of(context).speak(_line());
    if (MediaQuery.maybeDisableAnimationsOf(context) == true) return;
    _stretch.forward(from: 0);
  }

  /// The child takes the break: back to the home screen.
  void _goHome() {
    if (_closed) return;
    _closed = true;
    widget.controller.breakTaken(_profile);
    TtsScope.of(context).stop();
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  /// A parent allows more play: a new session starts.
  void _parentContinue() {
    if (_closed) return;
    _closed = true;
    widget.controller.newSession(_profile);
    TtsScope.of(context).stop();
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return PopScope(
      canPop: false,
      // The system back button also takes the break. It does not go back to
      // the game.
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goHome();
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Stitched(
                  key: const Key('breakPanel'),
                  color: theme.colorScheme.surface,
                  elevation: 3,
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GestureDetector(
                        key: const Key('breakStar'),
                        onTap: _yawn,
                        child: AnimatedBuilder(
                          animation: _stretch,
                          builder: (context, child) {
                            final t = sin(pi * _stretch.value);
                            return Transform(
                              alignment: Alignment.bottomCenter,
                              transform: Matrix4.diagonal3Values(
                                1 - 0.06 * t,
                                1 + 0.14 * t,
                                1,
                              )..rotateZ(0.06 * sin(2 * pi * _stretch.value)),
                              child: child,
                            );
                          },
                          child: const ChubbyStar(size: 200, sleepy: true),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: ChildText(
                              (l10n, g) => l10n.breakSuggested(g),
                              key: const Key('breakLine'),
                              style: theme.textTheme.headlineMedium,
                              textAlign: TextAlign.center,
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            key: const Key('breakSpeak'),
                            iconSize: 40,
                            icon: const Icon(Icons.volume_up),
                            tooltip: l10n.speakAgainTooltip,
                            onPressed: _yawn,
                          ),
                        ],
                      ),
                      const SizedBox(height: 32),
                      SizedBox(
                        height: 72,
                        child: FilledButton.icon(
                          key: const Key('breakHomeButton'),
                          icon: const Icon(Icons.home_rounded, size: 36),
                          label: ChildText(
                            (l10n, g) => l10n.breakHomeButton(g),
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: theme.colorScheme.onPrimary,
                            ),
                          ),
                          onPressed: _goHome,
                        ),
                      ),
                      const SizedBox(height: 40),
                      // For adults: no gender form, a small button.
                      TextButton.icon(
                        key: const Key('breakParentButton'),
                        icon: const Icon(Icons.lock_open_rounded),
                        label: Text(l10n.breakParentContinue),
                        onPressed: _parentContinue,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
