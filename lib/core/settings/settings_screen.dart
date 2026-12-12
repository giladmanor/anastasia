import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../curriculum/curriculum.dart';
import '../profiles/profile.dart';
import '../profiles/profile_list_screen.dart';
import '../tts/tts_scope.dart';
import 'progress_panel.dart';
import 'voice_check_screen.dart';

/// The settings screen for the parents (brief, section 5.11).
///
/// The settings button of the home screen opens this screen directly. There
/// is no parent gate for now. A gate is a later option.
///
/// The screen has the child profiles, the voice buttons, and the progress
/// of the active profile.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, this.curriculum});

  /// The curriculum for the level names. If null, the progress panel loads
  /// it from the assets.
  final Curriculum? curriculum;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final profile = ProfileScope.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (profile.name.isNotEmpty)
              Text(
                l10n.profileActiveName(profile.name),
                key: const Key('activeProfileName'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.icon(
                  key: const Key('profilesButton'),
                  icon: const Icon(Icons.face_rounded),
                  label: Text(l10n.profilesTitle),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ProfileListScreen(),
                    ),
                  ),
                ),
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
