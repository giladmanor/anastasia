import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../curriculum/curriculum.dart';
import '../debug/debug_labels.dart';
import '../play_time/play_time_controller.dart';
import '../play_time/time_limit_config.dart';
import '../profiles/profile.dart';
import '../profiles/profile_controller.dart';
import '../profiles/profile_list_screen.dart';
import '../tts/tts_scope.dart';
import 'progress_panel.dart';
import 'voice_check_screen.dart';
import 'voice_settings.dart';

/// The settings screen for the parents (brief, section 5.11).
///
/// The settings button of the home screen opens this screen directly. There
/// is no parent gate for now. A gate is a later option.
///
/// The screen has the child profiles, the voice buttons and the voice
/// settings, the soft time limit of the active profile, and the progress of
/// the active profile. A small developer section comes at the end.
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
            const SizedBox(height: 24),
            const _VoiceSection(),
            const _TimeLimitSection(),
            const SizedBox(height: 32),
            ProgressPanel(curriculum: curriculum),
            const _DeveloperSection(),
          ],
        ),
      ),
    );
  }
}

/// A section of the settings: a title and the controls, in a column of a
/// limited width.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// The voice settings of the device: the volume and the speed (brief,
/// section 5.11). The section shows only if there is a
/// [VoiceSettingsScope].
class _VoiceSection extends StatelessWidget {
  const _VoiceSection();

  @override
  Widget build(BuildContext context) {
    final controller = VoiceSettingsScope.maybeOf(context);
    if (controller == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final settings = controller.settings;
    return _Section(
      title: l10n.settingsVoiceTitle,
      children: [
        Text(l10n.voiceVolumeLabel),
        Slider(
          key: const Key('voiceVolumeSlider'),
          value: settings.volume,
          min: VoiceSettings.minVolume,
          divisions: 8,
          label: '${(settings.volume * 100).round()}%',
          onChanged: (value) =>
              controller.set(settings.copyWith(volume: value)),
        ),
        const SizedBox(height: 8),
        Text(l10n.voiceSpeedLabel),
        const SizedBox(height: 8),
        SegmentedButton<VoiceSpeed>(
          key: const Key('voiceSpeedButtons'),
          segments: [
            ButtonSegment(
              value: VoiceSpeed.slow,
              label: Text(
                l10n.voiceSpeedSlow,
                key: const Key('voiceSpeed_slow'),
              ),
            ),
            ButtonSegment(
              value: VoiceSpeed.normal,
              label: Text(
                l10n.voiceSpeedNormal,
                key: const Key('voiceSpeed_normal'),
              ),
            ),
            ButtonSegment(
              value: VoiceSpeed.fast,
              label: Text(
                l10n.voiceSpeedFast,
                key: const Key('voiceSpeed_fast'),
              ),
            ),
          ],
          selected: {settings.speed},
          onSelectionChanged: (selected) =>
              controller.set(settings.copyWith(speed: selected.first)),
        ),
      ],
    );
  }
}

/// The soft time limit of the active profile (brief, sections 5.11 and
/// 7.4): the session length, the play time of the current session, and a
/// button that starts a new session. The section shows only if there is a
/// [PlayTimeScope] and the data of the time limit loaded.
class _TimeLimitSection extends StatelessWidget {
  const _TimeLimitSection();

  @override
  Widget build(BuildContext context) {
    final playTime = PlayTimeScope.maybeOf(context);
    final profiles = ProfilesScope.maybeOf(context);
    final config = playTime?.config;
    final profile = ProfileScope.of(context);
    if (playTime == null || profiles == null || config == null) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    String label(int minutes) => minutes == TimeLimitConfig.noLimit
        ? l10n.timeLimitOff
        : minutes == config.defaultMinutes
        ? l10n.timeLimitDefault(minutes)
        : l10n.timeLimitMinutes(minutes);
    final current = config.minutesFor(profile.sessionMinutes);
    final choices = {...config.choices, current}.toList()..sort();
    return _Section(
      title: l10n.settingsTimeLimitTitle,
      children: [
        Text(l10n.timeLimitHint),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: Text(l10n.timeLimitLabel)),
            DropdownButton<int>(
              key: const Key('timeLimitDropdown'),
              value: current,
              items: [
                for (final minutes in choices)
                  DropdownMenuItem(
                    value: minutes,
                    child: Text(label(minutes), key: Key('timeLimit_$minutes')),
                  ),
              ],
              onChanged: (minutes) {
                if (minutes == null || minutes == current) return;
                profiles.update(profile.withSessionMinutes(minutes));
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          l10n.timeLimitPlayed(playTime.playedOf(profile).inMinutes),
          key: const Key('timeLimitPlayed'),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton.icon(
            key: const Key('newSessionButton'),
            icon: const Icon(Icons.timer_outlined),
            label: Text(l10n.timeLimitNewSession),
            onPressed: () {
              playTime.newSession(profile);
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                SnackBar(content: Text(l10n.timeLimitNewSessionDone)),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// The developer section: the switch of the UI debug labels.
///
/// The section shows only if there is a [DebugLabelsScope].
class _DeveloperSection extends StatelessWidget {
  const _DeveloperSection();

  @override
  Widget build(BuildContext context) {
    final controller = DebugLabelsScope.maybeOf(context);
    if (controller == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 32),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.settingsDeveloperTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            SwitchListTile(
              key: const Key('debugLabelsSwitch'),
              title: Text(l10n.settingsDebugLabels),
              subtitle: Text(l10n.settingsDebugLabelsHint),
              value: controller.enabled,
              onChanged: controller.setEnabled,
            ),
          ],
        ),
      ),
    );
  }
}
