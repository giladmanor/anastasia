import 'package:material_ui/material_ui.dart';

import '../../core/theme/theme.dart';
import '../../core/tts/tts_scope.dart';
import '../../core/ui/child_text.dart';
import 'logic/music_graph.dart';
import 'ui/music_motifs.dart';

/// A friendly screen for a module that is not built yet. The voice speaks
/// the text when the screen opens and on a tap on the speaker.
class ComingSoonScreen extends StatefulWidget {
  const ComingSoonScreen({super.key, required this.module});

  final MusicModule module;

  @override
  State<ComingSoonScreen> createState() => _ComingSoonScreenState();
}

class _ComingSoonScreenState extends State<ComingSoonScreen> {
  bool _spoken = false;

  String _text(BuildContext context) => ChildText.resolve(
    context,
    (l10n, g) => l10n.musicComingSoon(g, widget.module.name),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_spoken) return;
    _spoken = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) TtsScope.of(context).speak(_text(context));
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final module = widget.module;
    return Scaffold(
      appBar: AppBar(title: Text(module.name)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Stitched(
            key: const Key('musicComingSoon'),
            color: Color(module.color),
            elevation: 3,
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 180,
                  height: 180,
                  child: CustomPaint(
                    painter: ModuleIconPainter(
                      moduleId: module.id,
                      color: const Color(0xFF4A2B3D),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        _text(context),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: const Color(0xFF3B2232),
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    IconButton(
                      key: const Key('musicComingSoonSpeak'),
                      iconSize: 40,
                      icon: const Icon(Icons.volume_up),
                      onPressed: () =>
                          TtsScope.of(context).speak(_text(context)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
