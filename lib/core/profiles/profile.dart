import 'package:material_ui/material_ui.dart';

/// The gender of a child profile. The text for the child uses it.
enum Gender {
  male,
  female;

  /// The value for the ICU `select` of the ARB strings.
  String get icuValue => name;

  /// Reads a stored value. Returns null if the value is not known.
  static Gender? fromName(Object? value) {
    for (final gender in values) {
      if (gender.name == value) return gender;
    }
    return null;
  }
}

/// A child profile (brief, section 6).
///
/// Privacy: the [name] stays on the device. Other systems (the tutor, the
/// hub, the event log) get only the random [id].
@immutable
class ChildProfile {
  const ChildProfile({
    required this.id,
    required this.gender,
    this.name = '',
    this.grade = defaultGrade,
  });

  /// The grade of a new profile.
  static const int defaultGrade = 2;

  /// The grades that the parent can select.
  static const int minGrade = 1;
  static const int maxGrade = 6;

  /// The maximum length of the name.
  static const int maxNameLength = 20;

  /// A random ID, for example `p_3f9a0c2b71de`. The progress storage uses it
  /// as the key. Never send the name of the child to a different system.
  final String id;

  /// The first name of the child. It is shown on the screen only.
  final String name;

  final Gender gender;

  /// The school grade (1 to 6).
  final int grade;

  /// The profile of a widget with no [ProfileScope] (for example, a widget
  /// test of one widget). The app always has a scope with a real profile.
  static const ChildProfile none = ChildProfile(
    id: 'none',
    gender: Gender.female,
  );

  ChildProfile copyWith({String? name, Gender? gender, int? grade}) =>
      ChildProfile(
        id: id,
        name: name ?? this.name,
        gender: gender ?? this.gender,
        grade: grade ?? this.grade,
      );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'gender': gender.name,
    'grade': grade,
  };

  /// Reads the stored format. Throws a [FormatException] if the data is not
  /// valid.
  factory ChildProfile.fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final name = json['name'];
    final gender = Gender.fromName(json['gender']);
    final grade = json['grade'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('a profile must have an ID');
    }
    if (name is! String) throw const FormatException('the name is not a text');
    if (gender == null) throw const FormatException('the gender is not known');
    if (grade is! int || grade < minGrade || grade > maxGrade) {
      throw const FormatException('the grade is not valid');
    }
    return ChildProfile(id: id, name: name, gender: gender, grade: grade);
  }

  @override
  bool operator ==(Object other) =>
      other is ChildProfile &&
      other.id == id &&
      other.name == name &&
      other.gender == gender &&
      other.grade == grade;

  @override
  int get hashCode => Object.hash(id, name, gender, grade);

  @override
  String toString() => 'ChildProfile($id, $gender, grade $grade)';
}

/// Gives the active child profile to the widgets below it.
class ProfileScope extends InheritedWidget {
  const ProfileScope({super.key, required this.profile, required super.child});

  final ChildProfile profile;

  /// Returns the active profile. Returns [ChildProfile.none] if there is no
  /// scope.
  static ChildProfile of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ProfileScope>();
    return scope?.profile ?? ChildProfile.none;
  }

  @override
  bool updateShouldNotify(ProfileScope oldWidget) =>
      oldWidget.profile != profile;
}
