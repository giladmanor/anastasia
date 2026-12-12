/// The settings of the peeking character (brief, section 5.13). Pure Dart.
///
/// The data is in `store/peek.yaml`.
library;

import 'package:yaml/yaml.dart';

/// The edges of the screen where a character can peek in.
enum PeekEdge { left, right, bottom }

/// A range of seconds.
class SecondsRange {
  const SecondsRange(this.min, this.max);

  final double min;
  final double max;

  /// The value at [t], from 0 ([min]) to 1 ([max]).
  Duration at(double t) =>
      Duration(milliseconds: ((min + (max - min) * t) * 1000).round());
}

/// The settings of the peeks.
class PeekConfig {
  const PeekConfig({
    this.firstDelay = const SecondsRange(20, 40),
    this.interval = const SecondsRange(40, 90),
    this.stay = const SecondsRange(1.5, 3),
    this.slideSeconds = 0.45,
    this.visiblePart = 0.6,
    this.heightPart = 0.3,
    this.tiltDegrees = 18,
    this.edges = PeekEdge.values,
    this.voiceGapSeconds = 30,
    this.retrySeconds = 5,
  });

  final SecondsRange firstDelay;
  final SecondsRange interval;
  final SecondsRange stay;
  final double slideSeconds;

  /// The part of the character that shows, from 0 to 1.
  final double visiblePart;

  /// The height of the character, as a part of the screen height.
  final double heightPart;
  final double tiltDegrees;
  final List<PeekEdge> edges;

  /// The minimum time between two voice lines after a tap.
  final double voiceGapSeconds;

  /// The wait before the next try when a peek cannot show.
  final double retrySeconds;

  Duration get slide => Duration(milliseconds: (slideSeconds * 1000).round());
  Duration get voiceGap =>
      Duration(milliseconds: (voiceGapSeconds * 1000).round());
  Duration get retry => Duration(milliseconds: (retrySeconds * 1000).round());

  /// Parses `store/peek.yaml`. Throws a [FormatException] with all the
  /// errors.
  static PeekConfig parse(String text) {
    final doc = loadYaml(text);
    if (doc is! YamlMap) throw const FormatException('peek: not a map');
    final errors = <String>[];
    const d = PeekConfig();

    double number(String key, double fallback, {double min = 0}) {
      final value = doc[key];
      if (value == null) return fallback;
      if (value is! num || value < min) {
        errors.add('"$key" must be a number, $min or more');
        return fallback;
      }
      return value.toDouble();
    }

    SecondsRange range(String key, SecondsRange fallback) {
      final value = doc[key];
      if (value == null) return fallback;
      if (value is! YamlMap ||
          value['min'] is! num ||
          value['max'] is! num ||
          (value['min'] as num) < 0 ||
          (value['max'] as num) < (value['min'] as num)) {
        errors.add('"$key" must have "min" and "max" (0 <= min <= max)');
        return fallback;
      }
      return SecondsRange(
        (value['min'] as num).toDouble(),
        (value['max'] as num).toDouble(),
      );
    }

    var edges = d.edges;
    final rawEdges = doc['edges'];
    if (rawEdges != null) {
      final parsed = <PeekEdge>[];
      if (rawEdges is YamlList) {
        for (final e in rawEdges) {
          final edge = PeekEdge.values.where((v) => v.name == e);
          if (edge.isEmpty) {
            errors.add('unknown edge "$e"');
          } else {
            parsed.add(edge.first);
          }
        }
      }
      if (parsed.isEmpty) {
        errors.add('"edges" must be a list of left, right, bottom');
      } else {
        edges = parsed;
      }
    }

    final config = PeekConfig(
      firstDelay: range('first_delay', d.firstDelay),
      interval: range('interval', d.interval),
      stay: range('stay', d.stay),
      slideSeconds: number('slide', d.slideSeconds, min: 0.05),
      visiblePart: number('visible_part', d.visiblePart, min: 0.1),
      heightPart: number('height_part', d.heightPart, min: 0.05),
      tiltDegrees: number('tilt', d.tiltDegrees),
      edges: edges,
      voiceGapSeconds: number('voice_gap', d.voiceGapSeconds),
      retrySeconds: number('retry', d.retrySeconds, min: 0.5),
    );
    if (config.visiblePart > 1 || config.heightPart > 0.8) {
      errors.add('"visible_part" must be 1 or less, "height_part" 0.8 or less');
    }
    if (errors.isNotEmpty) throw FormatException('peek: ${errors.join('; ')}');
    return config;
  }
}
