import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../theme/theme.dart';
import 'profile.dart';
import 'profile_controller.dart';
import 'profile_widgets.dart';

/// The list of the child profiles, for the parents (brief, section 6).
///
/// The parent can add, edit, and delete a profile, and choose the active
/// profile. A delete needs a confirmation in an in-app dialog.
class ProfileListScreen extends StatelessWidget {
  const ProfileListScreen({super.key});

  Future<void> _confirmDelete(
    BuildContext context,
    ProfileController controller,
    ChildProfile profile,
  ) async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.profileDeleteTitle(profile.name)),
        content: Text(l10n.profileDeleteBody),
        actions: [
          TextButton(
            key: const Key('deleteCancelButton'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancelButton),
          ),
          FilledButton(
            key: const Key('deleteConfirmButton'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.profileDeleteButton),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await controller.delete(profile.id);
    // With no profile, the app shows the first-run screen at the root.
    if (controller.profiles.isEmpty) {
      navigator.popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = ProfilesScope.of(context);
    final theme = Theme.of(context);
    final active = controller.active?.id;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.profilesTitle)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final profile in controller.profiles)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Stitched(
                      key: Key('profileRow_${profile.id}'),
                      color: theme.colorScheme.surface,
                      elevation: profile.id == active ? 3 : 1,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          ProfileAvatar(profile: profile, size: 56),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  profile.name,
                                  style: theme.textTheme.titleLarge,
                                ),
                                Text(
                                  '${genderLabel(l10n, profile.gender)} · '
                                  '${l10n.profileGradeValue(profile.grade)}',
                                  style: theme.textTheme.bodyLarge,
                                ),
                              ],
                            ),
                          ),
                          if (profile.id == active)
                            Chip(
                              key: Key('activeMark_${profile.id}'),
                              avatar: const Icon(Icons.star_rounded),
                              label: Text(l10n.profileActiveLabel),
                            )
                          else
                            OutlinedButton(
                              key: Key('chooseProfile_${profile.id}'),
                              onPressed: () => controller.setActive(profile.id),
                              child: Text(l10n.profileMakeActive),
                            ),
                          const SizedBox(width: 8),
                          IconButton(
                            key: Key('editProfile_${profile.id}'),
                            iconSize: 32,
                            tooltip: l10n.profileEditButton,
                            icon: const Icon(Icons.edit_rounded),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    ProfileEditScreen(profile: profile),
                              ),
                            ),
                          ),
                          IconButton(
                            key: Key('deleteProfile_${profile.id}'),
                            iconSize: 32,
                            tooltip: l10n.profileDeleteButton,
                            icon: const Icon(Icons.delete_outline_rounded),
                            onPressed: () =>
                                _confirmDelete(context, controller, profile),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
                Center(
                  child: FilledButton.icon(
                    key: const Key('addProfileButton'),
                    icon: const Icon(Icons.person_add_alt_1_rounded),
                    label: Text(l10n.profileAddButton),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ProfileEditScreen(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Adds a profile ([profile] is null) or edits [profile].
class ProfileEditScreen extends StatelessWidget {
  const ProfileEditScreen({super.key, this.profile});

  final ChildProfile? profile;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = ProfilesScope.of(context);
    final old = profile;
    return Scaffold(
      appBar: AppBar(
        title: Text(old == null ? l10n.profileAddTitle : l10n.profileEditTitle),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Stitched(
              color: Theme.of(context).colorScheme.surface,
              elevation: 2,
              padding: const EdgeInsets.all(28),
              child: ProfileForm(
                initial: old,
                submitLabel: l10n.profileSaveButton,
                onSubmit: (result) async {
                  final navigator = Navigator.of(context);
                  if (old == null) {
                    await controller.add(
                      name: result.name,
                      gender: result.gender,
                      grade: result.grade,
                    );
                  } else {
                    await controller.update(
                      old.copyWith(
                        name: result.name,
                        gender: result.gender,
                        grade: result.grade,
                      ),
                    );
                  }
                  navigator.pop();
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
