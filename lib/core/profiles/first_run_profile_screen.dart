import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../theme/theme.dart';
import '../ui/chubby_star.dart';
import 'profile_controller.dart';
import 'profile_widgets.dart';

/// The first-run screen: the app has no profile yet.
///
/// The parent (with the child) types the name and selects the gender. The
/// grade is [ChildProfile.defaultGrade]; the parent can change it later in
/// the settings. When the profile is saved, the app shows the home screen.
class FirstRunProfileScreen extends StatelessWidget {
  const FirstRunProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = ProfilesScope.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      key: const Key('firstRunProfileScreen'),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Stitched(
                color: Theme.of(context).colorScheme.surface,
                elevation: 3,
                padding: const EdgeInsets.fromLTRB(36, 28, 36, 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ChubbyStar(size: 64, face: false),
                        SizedBox(width: 12),
                        ChubbyStar(size: 104),
                        SizedBox(width: 12),
                        ChubbyStar(size: 64, face: false),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      l10n.firstRunTitle,
                      style: text.displaySmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.firstRunBody,
                      style: text.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 28),
                    ProfileForm(
                      showGrade: false,
                      submitLabel: l10n.firstRunStartButton,
                      onSubmit: (result) => controller.add(
                        name: result.name,
                        gender: result.gender,
                        grade: result.grade,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
