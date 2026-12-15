import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_service.dart';
import '../../../core/midi/music_clock.dart';
import '../../../core/theme/theme.dart';
import '../logic/rhythm.dart';
import '../logic/rhythm_record.dart';
import '../music_lab_data.dart';
import '../ui/module_hub_screen.dart';
import '../ui/task_kit.dart';
import 'calibration_screen.dart';

/// Reads the rhythm record of the active profile.
RhythmRecord loadRhythmRecord(MusicLabSession session) =>
    RhythmRecord.fromJson(session.progress.musicModules['rhythm']);

/// Records one counted attempt of a rhythm task: updates the mastery, puts
/// the record into the progress, logs the attempt, gives a star for a
/// correct answer, and saves. Returns true if the module became mastered
/// now.
bool recordRhythmAttempt(
  MusicLabSession session,
  RhythmRecord record, {
  required String taskType,
  required int level,
  required int difficulty,
  required bool correct,
  required int responseTimeMs,
}) {
  final masteredNow = record.updateMastery(session.data.rhythm);
  session.progress.musicModules['rhythm'] = record.toJson();
  session.recordAttempt(
    module: 'rhythm',
    level: level,
    taskType: taskType,
    difficulty: difficulty,
    correct: correct,
    responseTimeMs: responseTimeMs,
  );
  return masteredNow;
}

/// Returns the latency of the device. If there is no saved latency, the
/// calibration opens first. Returns null if the child closed it.
Future<int?> ensureLatency(
  BuildContext context,
  MusicLabSession session,
) async {
  final saved = await session.latency.load();
  if (saved != null || !context.mounted) return saved;
  await openMusicScreen(context, CalibrationScreen(session: session));
  return session.latency.load();
}

/// The timed parts of a rhythm task: the beat scheduler on the monotonic
/// clock of the session, the drum sounds, and the playback of a pattern.
mixin RhythmTaskMixin<T extends StatefulWidget> on MusicTaskMixin<T> {
  late final BeatScheduler scheduler = BeatScheduler(session.clock);
  Completer<void>? _pending;

  /// The clock time of the start of the last [runEvents].
  Duration origin = Duration.zero;

  static const Duration _hit = Duration(milliseconds: 120);

  @override
  void dispose() {
    scheduler.cancel();
    _complete();
    super.dispose();
  }

  void _complete() {
    final pending = _pending;
    _pending = null;
    if (pending != null && !pending.isCompleted) pending.complete();
  }

  /// Runs [onEvent] at each of [times] after [lead]. Completes [tail] after
  /// the last event, or at once when a new run starts or the screen closes.
  /// The times come from the clock, so they do not drift.
  Future<void> runEvents(
    List<Duration> times,
    void Function(int index) onEvent, {
    Duration tail = Duration.zero,
    Duration lead = const Duration(milliseconds: 150),
  }) {
    _complete();
    final completer = Completer<void>();
    _pending = completer;
    origin = scheduler.start(
      times,
      (index) {
        if (mounted) onEvent(index);
      },
      onDone: () {
        if (identical(_pending, completer)) _complete();
      },
      lead: lead,
      tail: tail,
    );
    return completer.future;
  }

  /// Stops the timed events.
  void stopEvents() {
    scheduler.cancel();
    _complete();
  }

  /// The click of a beat. An accent is louder and higher.
  void click({bool accent = false}) {
    final config = session.data.rhythm;
    player.play(
      MidiChannels.drums,
      accent ? config.accentKey : config.clickKey,
      config.velocity,
      _hit,
    );
  }

  /// The drum sound of a note of a pattern (and of a tap of the child).
  void patternHit() {
    final config = session.data.rhythm;
    player.play(MidiChannels.drums, config.patternKey, config.velocity, _hit);
  }

  /// Plays [pattern] at [bpm] with the drum. [onNote] gets the index of the
  /// block of each note, and null at the end. The future completes one beat
  /// after the end of the pattern.
  Future<void> playPattern(
    RhythmPattern pattern,
    num bpm, {
    void Function(int? block)? onNote,
  }) async {
    final notes = <(Duration, int)>[];
    final eighth = eighthAt(bpm);
    var at = 0;
    for (var i = 0; i < pattern.length; i++) {
      if (pattern[i] > 0) notes.add((eighth * at, i));
      at += pattern[i].abs();
    }
    final lastStart = notes.isEmpty ? Duration.zero : notes.last.$1;
    await runEvents([for (final n in notes) n.$1], (index) {
      patternHit();
      onNote?.call(notes[index].$2);
    }, tail: eighth * at - lastStart + eighth * 2);
    if (mounted) onNote?.call(null);
  }
}

/// A row of felt blocks: one block for each note of a pattern. The width
/// of a block is its length. A rest is a gap with a dashed edge.
class PatternBlocks extends StatelessWidget {
  const PatternBlocks({
    super.key,
    required this.pattern,
    this.active,
    this.color = const Color(0xFFF4A3A8),
    this.eighthWidth = 56,
    this.height = 64,
    this.syllables,
  });

  final RhythmPattern pattern;

  /// The Kodály syllables (ta, ti). If not null, each block shows the
  /// syllable of its note.
  final RhythmSyllables? syllables;

  /// The block that sounds now, or null.
  final int? active;
  final Color color;
  final double eighthWidth;
  final double height;

  @override
  Widget build(BuildContext context) {
    final names = syllables?.of(pattern);
    final style = TextStyle(
      fontSize: (height * 0.36).clamp(12.0, 40.0),
      fontWeight: FontWeight.w800,
      color: const Color(0xFF3B2232),
    );
    Widget? label(int i) => names == null
        ? null
        : Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  names[i],
                  key: Key('syllable_$i'),
                  style: style,
                  textDirection: TextDirection.rtl,
                ),
              ),
            ),
          );
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < pattern.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: SizedBox(
                width: eighthWidth * pattern[i].abs() - 6,
                height: height,
                child: pattern[i] > 0
                    ? Stitched(
                        color: i == active
                            ? Color.lerp(color, Colors.white, 0.45)!
                            : color,
                        elevation: i == active ? 4 : 1.5,
                        borderRadius: BorderRadius.circular(14),
                        child: label(i) ?? const SizedBox.expand(),
                      )
                    : DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: const Color(0x553B2232),
                            width: 2,
                          ),
                        ),
                        child: label(i),
                      ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A big felt drum. It calls [onTap] on the pointer down, with no delay.
class DrumPad extends StatelessWidget {
  const DrumPad({
    super.key,
    required this.onTap,
    this.enabled = true,
    this.size = 260,
    this.lit = false,
  });

  final VoidCallback onTap;
  final bool enabled;
  final double size;

  /// True for a short flash (a beat or a tap).
  final bool lit;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: enabled,
      child: Listener(
        key: const Key('drumPad'),
        behavior: HitTestBehavior.opaque,
        onPointerDown: enabled ? (_) => onTap() : null,
        child: Opacity(
          opacity: enabled ? 1 : 0.55,
          child: SizedBox(
            width: size,
            height: size,
            child: Stitched(
              color: lit ? const Color(0xFFFFD180) : const Color(0xFFE57373),
              elevation: lit ? 5 : 2.5,
              borderRadius: BorderRadius.circular(size / 2),
              child: Center(
                child: Container(
                  width: size * 0.62,
                  height: size * 0.62,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFFFF3E0),
                    border: Border.all(
                      color: const Color(0x663B2232),
                      width: 3,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A row of dots for the beats of a run. A lit dot is the beat that sounds
/// now. After the run, a hit shows a star color. A miss stays plain (never
/// a negative mark).
class BeatDots extends StatelessWidget {
  const BeatDots({super.key, required this.count, this.current, this.hits});

  final int count;
  final int? current;
  final List<bool>? hits;

  @override
  Widget build(BuildContext context) {
    return Row(
      key: const Key('beatDots'),
      mainAxisAlignment: MainAxisAlignment.center,
      textDirection: TextDirection.ltr,
      children: [
        for (var i = 0; i < count; i++)
          Container(
            key: Key('beatDot_$i'),
            margin: const EdgeInsets.symmetric(horizontal: 7),
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: (hits != null && i < hits!.length && hits![i])
                  ? const Color(0xFFF6C453)
                  : i == current
                  ? const Color(0xFFF48FB1)
                  : Colors.transparent,
              border: Border.all(color: const Color(0xFF3B2232), width: 3),
            ),
          ),
      ],
    );
  }
}
