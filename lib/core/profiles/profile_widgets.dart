import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../theme/theme.dart';
import 'profile.dart';
import 'profile_controller.dart';

/// Returns the label of [gender] ("בן" or "בת").
String genderLabel(AppLocalizations l10n, Gender gender) => switch (gender) {
  Gender.male => l10n.profileGenderMale,
  Gender.female => l10n.profileGenderFemale,
};

/// A round felt avatar with the first letter of the name.
///
/// The color comes from the ID, so each profile keeps its color.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.profile, this.size = 48});

  final ChildProfile profile;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = ThemePackTheme.of(context).palette;
    final colors = [
      (palette.primaryContainer, palette.onPrimaryContainer),
      (palette.secondaryContainer, palette.onSecondaryContainer),
      (palette.accent, palette.onAccent),
    ];
    final hash = profile.id.codeUnits.fold(0, (sum, c) => sum + c);
    final (fill, ink) = colors[hash % colors.length];
    final letter = profile.name.isEmpty
        ? '?'
        : String.fromCharCode(profile.name.runes.first);
    return SizedBox.square(
      dimension: size,
      child: Stitched(
        color: fill,
        surface: StitchSurface.small,
        borderRadius: BorderRadius.circular(size / 2),
        elevation: 1,
        child: Center(
          child: Text(
            letter,
            style: TextStyle(
              fontSize: size * 0.48,
              fontWeight: FontWeight.w700,
              color: ink,
              height: 1,
            ),
          ),
        ),
      ),
    );
  }
}

/// The values of a [ProfileForm].
typedef ProfileFormResult = ({String name, Gender gender, int grade});

/// The form of a profile: the name (Hebrew text, RTL), the gender, and
/// optionally the grade.
///
/// The submit button stays off until the name has text and the parent
/// selected a gender.
class ProfileForm extends StatefulWidget {
  const ProfileForm({
    super.key,
    this.initial,
    this.showGrade = true,
    required this.submitLabel,
    required this.onSubmit,
  });

  /// The profile to edit. If null, the form is empty.
  final ChildProfile? initial;

  /// If false, the form has no grade choice. The grade is then the grade of
  /// [initial], or [ChildProfile.defaultGrade].
  final bool showGrade;

  final String submitLabel;
  final Future<void> Function(ProfileFormResult result) onSubmit;

  @override
  State<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<ProfileForm> {
  late final TextEditingController _name = TextEditingController(
    text: widget.initial?.name ?? '',
  );
  late Gender? _gender = widget.initial?.gender;
  late int _grade = widget.initial?.grade ?? ChildProfile.defaultGrade;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _valid => _name.text.trim().isNotEmpty && _gender != null;

  Future<void> _submit() async {
    if (!_valid || _busy) return;
    setState(() => _busy = true);
    try {
      await widget.onSubmit((
        name: _name.text.trim(),
        gender: _gender!,
        grade: _grade,
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          key: const Key('profileNameField'),
          controller: _name,
          autofocus: widget.initial == null,
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.start,
          style: theme.textTheme.headlineSmall,
          inputFormatters: [
            LengthLimitingTextInputFormatter(ChildProfile.maxNameLength),
          ],
          decoration: InputDecoration(
            labelText: l10n.profileNameLabel,
            hintText: l10n.profileNameHint,
            // A light example, so that it does not look like a real name.
            hintStyle: theme.textTheme.headlineSmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.35),
            ),
            prefixIcon: const Icon(Icons.edit_rounded),
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.profilePrivacyNote,
          style: theme.textTheme.bodyMedium,
          textAlign: TextAlign.start,
        ),
        const SizedBox(height: 20),
        Text(l10n.profileGenderLabel, style: theme.textTheme.titleLarge),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final gender in Gender.values) ...[
              Expanded(
                child: _GenderChoice(
                  gender: gender,
                  selected: _gender == gender,
                  onTap: () => setState(() => _gender = gender),
                ),
              ),
              if (gender != Gender.values.last) const SizedBox(width: 16),
            ],
          ],
        ),
        if (widget.showGrade) ...[
          const SizedBox(height: 20),
          Text(l10n.profileGradeLabel, style: theme.textTheme.titleLarge),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (
                var grade = ChildProfile.minGrade;
                grade <= ChildProfile.maxGrade;
                grade++
              )
                ChoiceChip(
                  key: Key('grade_$grade'),
                  label: Text(l10n.profileGradeValue(grade)),
                  selected: _grade == grade,
                  onSelected: (_) => setState(() => _grade = grade),
                ),
            ],
          ),
        ],
        const SizedBox(height: 28),
        Center(
          child: FilledButton.icon(
            key: const Key('profileSaveButton'),
            icon: const Icon(Icons.check_rounded),
            label: Text(widget.submitLabel),
            onPressed: _valid && !_busy ? _submit : null,
          ),
        ),
      ],
    );
  }
}

/// One big felt tile of the gender choice ("בן" or "בת").
class _GenderChoice extends StatelessWidget {
  const _GenderChoice({
    required this.gender,
    required this.selected,
    required this.onTap,
  });

  final Gender gender;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(22);
    return Semantics(
      selected: selected,
      button: true,
      child: Stitched(
        key: Key('gender_${gender.name}'),
        color: selected ? scheme.primaryContainer : scheme.surface,
        borderRadius: radius,
        elevation: selected ? 3 : 1,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: SizedBox(
              height: 88,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    gender == Gender.male
                        ? Icons.boy_rounded
                        : Icons.girl_rounded,
                    size: 52,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    genderLabel(l10n, gender),
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  if (selected) ...[
                    const SizedBox(width: 8),
                    const Icon(Icons.check_circle_rounded, size: 32),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The profile switcher of the home screen: one felt chip for each child,
/// with the avatar and the name. A tap makes the profile active.
///
/// The switcher shows nothing if there is only one profile.
class ProfileSwitcher extends StatelessWidget {
  const ProfileSwitcher({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = ProfilesScope.maybeOf(context);
    if (controller == null || controller.profiles.length < 2) {
      return const SizedBox.shrink();
    }
    final active = controller.active?.id;
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      key: const Key('profileSwitcher'),
      spacing: 14,
      runSpacing: 10,
      children: [
        for (final profile in controller.profiles)
          Builder(
            builder: (context) {
              final selected = profile.id == active;
              final radius = BorderRadius.circular(36);
              return Semantics(
                selected: selected,
                button: true,
                child: Stitched(
                  key: Key('profileChip_${profile.id}'),
                  color: selected ? scheme.primaryContainer : scheme.surface,
                  surface: StitchSurface.small,
                  borderRadius: radius,
                  elevation: selected ? 3 : 1,
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      borderRadius: radius,
                      onTap: () => controller.setActive(profile.id),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          8,
                          8,
                          20,
                          8,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ProfileAvatar(profile: profile, size: 52),
                            const SizedBox(width: 10),
                            Text(
                              profile.name,
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}
