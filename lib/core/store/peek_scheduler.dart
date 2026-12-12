/// The scheduler of the peeking character (brief, section 5.13). Pure Dart.
library;

import 'dart:math';

import 'peek_config.dart';

/// One peek: the character, the edge, the place along the edge, and the
/// time on the screen.
class PeekPlan {
  const PeekPlan({
    required this.characterId,
    required this.edge,
    required this.along,
    required this.stay,
  });

  final String characterId;
  final PeekEdge edge;

  /// The place along the edge, from 0 (top or left) to 1 (bottom or right).
  final double along;
  final Duration stay;
}

/// Decides when the next peek comes and which character peeks.
///
/// The host calls [poll] from time to time (for example each second) with
/// the current time. When a peek is due and the host is not busy, [poll]
/// returns a [PeekPlan]. When the host is busy (a hint, a star flight, a
/// celebration), the scheduler tries again after [PeekConfig.retry].
///
/// Each peek selects a random character of all the owned characters. With 2
/// or more characters, the same character never peeks two times in a row.
class PeekScheduler {
  PeekScheduler({required this.config, required DateTime start, Random? random})
    : _random = random ?? Random() {
    _nextAt = start.add(config.firstDelay.at(_random.nextDouble()));
  }

  final PeekConfig config;
  final Random _random;
  late DateTime _nextAt;
  String? _lastCharacter;

  /// The time of the next peek.
  DateTime get nextAt => _nextAt;

  /// The character of the last peek.
  String? get lastCharacter => _lastCharacter;

  /// Returns a peek if one is due at [now], else null.
  ///
  /// [characters] are the IDs of the owned characters. With no characters,
  /// there is no peek. If [busy] is true, the peek waits. [fits] tells if a
  /// peek at an edge and a place along it is free (it covers nothing that
  /// the child needs). The scheduler tries some places. If no place is free,
  /// the peek waits.
  PeekPlan? poll(
    DateTime now, {
    required List<String> characters,
    bool busy = false,
    bool Function(PeekEdge edge, double along)? fits,
  }) {
    if (characters.isEmpty || now.isBefore(_nextAt)) return null;
    if (busy) {
      _nextAt = now.add(config.retry);
      return null;
    }
    final place = _place(fits);
    if (place == null) {
      _nextAt = now.add(config.retry);
      return null;
    }
    final character = _pickCharacter(characters);
    _lastCharacter = character;
    final stay = config.stay.at(_random.nextDouble());
    // The next interval starts after this peek ends.
    _nextAt = now
        .add(config.slide * 2 + stay)
        .add(config.interval.at(_random.nextDouble()));
    return PeekPlan(
      characterId: character,
      edge: place.$1,
      along: place.$2,
      stay: stay,
    );
  }

  String _pickCharacter(List<String> characters) {
    final choices = characters.length > 1
        ? characters.where((id) => id != _lastCharacter).toList()
        : characters;
    return choices[_random.nextInt(choices.length)];
  }

  (PeekEdge, double)? _place(bool Function(PeekEdge, double)? fits) {
    final edges = [...config.edges]..shuffle(_random);
    for (final edge in edges) {
      // Try some random places on this edge, then the fixed places.
      final tries = [
        for (var i = 0; i < 3; i++) 0.15 + 0.7 * _random.nextDouble(),
        0.2,
        0.5,
        0.8,
      ];
      for (final along in tries) {
        if (fits == null || fits(edge, along)) return (edge, along);
      }
    }
    return null;
  }
}
