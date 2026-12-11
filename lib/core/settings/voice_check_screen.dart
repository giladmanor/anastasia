import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../tts/tts_scope.dart';
import '../tts/tts_service.dart';
import '../tts/tts_system_settings.dart';

/// The voice check screen for the parent (brief, section 3.3).
///
/// The screen shows the state of the Hebrew voice. If the voice is missing, it
/// shows the steps and the buttons that open the system screens. The game
/// works without a voice, so the screen never blocks the game.
class VoiceCheckScreen extends StatefulWidget {
  const VoiceCheckScreen({
    super.key,
    this.firstRun = false,
    this.systemSettings = const TtsSystemSettings(),
  });

  /// True if the app opened the screen at the start.
  final bool firstRun;

  final TtsSystemSettings systemSettings;

  @override
  State<VoiceCheckScreen> createState() => _VoiceCheckScreenState();
}

enum _Heard { unknown, yes, no }

class _VoiceCheckScreenState extends State<VoiceCheckScreen> {
  late final AppLifecycleListener _lifecycle;
  _Heard _heard = _Heard.unknown;
  bool _tested = false;

  @override
  void initState() {
    super.initState();
    // The parent can install the voice in the system settings. When the app
    // comes back to the front, check the voice again.
    _lifecycle = AppLifecycleListener(onResume: _recheck);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _recheck() async {
    if (!mounted) return;
    setState(() {
      _heard = _Heard.unknown;
      _tested = false;
    });
    await TtsScope.of(context).checkVoice();
  }

  Future<void> _test() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _tested = true;
      _heard = _Heard.unknown;
    });
    await TtsScope.of(context).speak(l10n.voiceTestSentence);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tts = TtsScope.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.voiceCheckTitle)),
      body: ValueListenableBuilder<VoiceState>(
        valueListenable: tts.state,
        builder: (context, state, _) => ListView(
          padding: const EdgeInsets.all(24),
          children: [
            _statusRow(context, l10n, state),
            const SizedBox(height: 16),
            if (state.status != VoiceStatus.ready &&
                state.status != VoiceStatus.checking) ...[
              Text(l10n.voiceTextOnly),
              const SizedBox(height: 16),
              ..._steps(context, l10n, state),
            ],
            if (state.canSpeak) ..._testSection(context, l10n),
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                OutlinedButton.icon(
                  key: const Key('voiceRecheckButton'),
                  icon: const Icon(Icons.refresh),
                  label: Text(l10n.voiceRecheck),
                  onPressed: state.status == VoiceStatus.checking
                      ? null
                      : _recheck,
                ),
                FilledButton(
                  key: const Key('voiceCloseButton'),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    widget.firstRun && !state.canSpeak
                        ? l10n.voiceContinueWithout
                        : l10n.voiceClose,
                  ),
                ),
              ],
            ),
            if (state.voiceName != null || state.engine != null) ...[
              const SizedBox(height: 24),
              Text(
                [
                  if (state.engine != null) state.engine!,
                  if (state.voiceName != null) state.voiceName!,
                ].join(' · '),
                textDirection: TextDirection.ltr,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statusRow(
    BuildContext context,
    AppLocalizations l10n,
    VoiceState state,
  ) {
    final (icon, text) = switch (state.status) {
      VoiceStatus.checking => (Icons.hourglass_empty, l10n.voiceStatusChecking),
      VoiceStatus.ready => (Icons.record_voice_over, l10n.voiceStatusReady),
      VoiceStatus.engineMissing => (
        Icons.voice_over_off,
        l10n.voiceStatusEngineMissing,
      ),
      VoiceStatus.hebrewMissing => (
        Icons.voice_over_off,
        l10n.voiceStatusHebrewMissing,
      ),
      VoiceStatus.failed => (Icons.error_outline, l10n.voiceStatusFailed),
      VoiceStatus.unsupported => (
        Icons.voice_over_off,
        l10n.voiceStatusUnsupported,
      ),
    };
    return Row(
      children: [
        Icon(icon, size: 40),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            text,
            key: Key('voiceStatus_${state.status.name}'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      ],
    );
  }

  List<Widget> _steps(
    BuildContext context,
    AppLocalizations l10n,
    VoiceState state,
  ) {
    final settings = widget.systemSettings;
    final android = state.platform == TtsPlatform.android;
    final macos = state.platform == TtsPlatform.macos;
    final List<String> steps;
    final List<Widget> buttons;
    if (android && state.status == VoiceStatus.engineMissing) {
      steps = [l10n.voiceStepAndroidStore, l10n.voiceStepAndroidReturn];
      buttons = [
        _button(
          'voiceOpenStoreButton',
          l10n.voiceOpenStore,
          Icons.shop,
          settings.openGoogleTtsStore,
        ),
      ];
    } else if (android) {
      steps = [
        l10n.voiceStepAndroidInstall,
        l10n.voiceStepAndroidEngine,
        l10n.voiceStepRecheck,
      ];
      buttons = [
        _button(
          'voiceInstallDataButton',
          l10n.voiceInstallData,
          Icons.download,
          settings.openVoiceInstaller,
        ),
        _button(
          'voiceTtsSettingsButton',
          l10n.voiceOpenTtsSettings,
          Icons.settings_voice,
          settings.openTtsSettings,
        ),
      ];
    } else if (macos) {
      steps = [
        l10n.voiceStepMacOpen,
        l10n.voiceStepMacVoice,
        l10n.voiceStepMacCarmit,
        l10n.voiceStepRecheck,
      ];
      buttons = [
        _button(
          'voiceMacSettingsButton',
          l10n.voiceOpenMacSettings,
          Icons.settings,
          settings.openSpokenContentSettings,
        ),
      ];
    } else {
      return const [];
    }
    return [
      Text(l10n.voiceStepsTitle, style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 8),
      for (var i = 0; i < steps.length; i++)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text('${i + 1}. ${steps[i]}'),
        ),
      const SizedBox(height: 16),
      Wrap(spacing: 12, runSpacing: 12, children: buttons),
    ];
  }

  Widget _button(
    String key,
    String label,
    IconData icon,
    Future<bool> Function() onPressed,
  ) {
    return FilledButton.tonalIcon(
      key: Key(key),
      icon: Icon(icon),
      label: Text(label),
      onPressed: onPressed,
    );
  }

  List<Widget> _testSection(BuildContext context, AppLocalizations l10n) {
    final android =
        TtsScope.of(context).state.value.platform == TtsPlatform.android;
    return [
      FilledButton.icon(
        key: const Key('voiceTestButton'),
        icon: const Icon(Icons.volume_up),
        label: Text(l10n.voiceTestButton),
        onPressed: _test,
      ),
      if (_tested) ...[
        const SizedBox(height: 16),
        Text(l10n.voiceHeardQuestion),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          children: [
            OutlinedButton(
              key: const Key('voiceHeardYes'),
              onPressed: () => setState(() => _heard = _Heard.yes),
              child: Text(l10n.yes),
            ),
            OutlinedButton(
              key: const Key('voiceHeardNo'),
              onPressed: () => setState(() => _heard = _Heard.no),
              child: Text(l10n.no),
            ),
          ],
        ),
        if (_heard == _Heard.yes) ...[
          const SizedBox(height: 8),
          Text(l10n.voiceHeardThanks),
        ],
        if (_heard == _Heard.no) ...[
          const SizedBox(height: 8),
          Text(l10n.voiceNotHeardHelp),
          if (android) ...[
            const SizedBox(height: 8),
            Wrap(
              children: [
                _button(
                  'voiceTtsSettingsButton',
                  l10n.voiceOpenTtsSettings,
                  Icons.settings_voice,
                  widget.systemSettings.openTtsSettings,
                ),
              ],
            ),
          ],
        ],
      ],
    ];
  }
}
