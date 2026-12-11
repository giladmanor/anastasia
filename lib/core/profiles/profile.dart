import 'package:material_ui/material_ui.dart';

/// The gender of a child profile. The text for the child uses it.
enum Gender {
  male,
  female;

  /// The value for the ICU `select` of the ARB strings.
  String get icuValue => name;
}

/// A child profile. M1 has only the fields that the UI needs.
class ChildProfile {
  const ChildProfile({required this.id, required this.gender});

  /// A random ID. Never send the name of the child to a different system.
  final String id;
  final Gender gender;

  /// The stub profile for M1. M5 adds real profiles.
  static const ChildProfile stub = ChildProfile(
    id: 'stub',
    gender: Gender.female,
  );
}

/// Gives the current child profile to the widgets below it.
class ProfileScope extends InheritedWidget {
  const ProfileScope({super.key, required this.profile, required super.child});

  final ChildProfile profile;

  /// Returns the current profile. Returns the stub profile if there is no scope.
  static ChildProfile of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ProfileScope>();
    return scope?.profile ?? ChildProfile.stub;
  }

  @override
  bool updateShouldNotify(ProfileScope oldWidget) =>
      oldWidget.profile != profile;
}
