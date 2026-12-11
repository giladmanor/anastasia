import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// A placeholder for the parent gate. The gate protects the settings.
///
/// M5 adds the real gate: hold the two circles for 3 seconds.
class ParentGateScreen extends StatelessWidget {
  const ParentGateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final color = Theme.of(context).colorScheme.primaryContainer;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.parentGateTitle)),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
          ],
        ),
      ),
    );
  }
}
