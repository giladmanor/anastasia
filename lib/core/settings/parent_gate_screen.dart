import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../curriculum/curriculum.dart';
import '../tts/tts_scope.dart';
import 'progress_panel.dart';
import 'voice_check_screen.dart';

/// A placeholder for the parent gate. The gate protects the settings.
///
/// M5 adds the real gate: hold the two circles for 3 seconds. Until then, the
/// screen has the voice buttons of the settings and the progress panel
/// (brief, section 5.11).
class ParentGateScreen extends StatelessWidget {
  const ParentGateScreen({super.key, this.curriculum});

  /// The curriculum for the level names. If null, the progress panel loads
  /// it from the assets.
  final Curriculum? curriculum;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final color = Theme.of(context).colorScheme.primaryContainer;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.parentGateTitle)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(l10n.parentGateInstruction),
            const SizedBox(height: 32),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 2; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 48),
                    child: CircleAvatar(radius: 40, backgroundColor: color),
                  ),
              ],
            ),
            const SizedBox(height: 32),
            Text(l10n.comingSoon),
            const SizedBox(height: 32),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.icon(
                  key: const Key('testVoiceButton'),
                  icon: const Icon(Icons.volume_up),
                  label: Text(l10n.voiceTestButton),
                  onPressed: () =>
                      TtsScope.of(context).speak(l10n.voiceTestSentence),
                ),
                OutlinedButton.icon(
                  key: const Key('voiceCheckButton'),
                  icon: const Icon(Icons.record_voice_over),
                  label: Text(l10n.voiceCheckTitle),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const VoiceCheckScreen(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            ProgressPanel(curriculum: curriculum),
          ],
        ),
      ),
    );
  }
}
