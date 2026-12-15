/// The settings of the soft time limit (brief, section 7.4). Pure Dart.
///
/// The values come from `curriculum/time_limit.yaml`. Do not put the values
/// in code: edit the data file.
library;

import 'package:yaml/yaml.dart';

/// The data of the soft time limit.
class TimeLimitConfig {
  const TimeLimitConfig({
    required this.defaultMinutes,
    required this.choices,
    required this.newSessionAfter,
  });

  /// The version of the file format.
  static const int version = 1;

  /// The value of "no limit" in [choices] and in a profile.
  static const int noLimit = 0;

  /// The session length of a profile that has no value of its own, in
  /// minutes.
  final int defaultMinutes;

  /// The session lengths that the parent can select, in minutes, from the
  /// shortest. [noLimit] is "no limit".
  final List<int> choices;

  /// A pause with no play of this length or more starts a new session.
  final Duration newSessionAfter;

  /// The session length of a profile, in minutes. [profileMinutes] is the
  /// value of the profile, or null for the default.
  int minutesFor(int? profileMinutes) => profileMinutes ?? defaultMinutes;

  /// True if [played] is at the limit of [minutes] or more. With
  /// [noLimit], never true.
  static bool reached(Duration played, int minutes) =>
      minutes > noLimit && played >= Duration(minutes: minutes);

  /// The play time until the limit of [minutes]. Null with [noLimit].
  /// [Duration.zero] if the limit is reached.
  static Duration? remaining(Duration played, int minutes) {
    if (minutes <= noLimit) return null;
    final left = Duration(minutes: minutes) - played;
    return left.isNegative ? Duration.zero : left;
  }

  /// Parses and validates the YAML text of `curriculum/time_limit.yaml`.
  ///
  /// Throws a [FormatException] with all the errors that it finds.
  static TimeLimitConfig parse(String text, {String name = 'time_limit'}) {
    final errors = <String>[];
    Object? root;
    try {
      root = loadYaml(text);
    } on YamlException catch (error) {
      throw FormatException('$name: YAML error: ${error.message}');
    }
    if (root is! Map) throw FormatException('$name: the file is not a map');

    if (root['version'] != version) {
      errors.add('"version" must be $version');
    }
    final choices = <int>[];
    final rawChoices = root['choices'];
    if (rawChoices is! List || rawChoices.isEmpty) {
      errors.add('"choices" must be a list of minutes');
    } else {
      for (final value in rawChoices) {
        if (value is int && value >= 0) {
          choices.add(value);
        } else {
          errors.add(
            'each item of "choices" must be a whole number, 0 or more',
          );
        }
      }
      if (choices.toSet().length != choices.length) {
        errors.add('"choices" has the same value two times');
      }
      for (var i = 1; i < choices.length; i++) {
        if (choices[i] <= choices[i - 1]) {
          errors.add('"choices" must go from the shortest to the longest');
          break;
        }
      }
    }
    final defaultMinutes = root['default_minutes'];
    if (defaultMinutes is! int || defaultMinutes < 1) {
      errors.add('"default_minutes" must be a whole number, 1 or more');
    } else if (choices.isNotEmpty && !choices.contains(defaultMinutes)) {
      errors.add('"default_minutes" must be one of "choices"');
    }
    final newSession = root['new_session_after_minutes'];
    if (newSession is! int || newSession < 1) {
      errors.add(
        '"new_session_after_minutes" must be a whole number, 1 or more',
      );
    }
    if (errors.isNotEmpty) {
      throw FormatException('$name: ${errors.join('; ')}');
    }
    return TimeLimitConfig(
      defaultMinutes: defaultMinutes as int,
      choices: List.unmodifiable(choices),
      newSessionAfter: Duration(minutes: newSession as int),
    );
  }
}
