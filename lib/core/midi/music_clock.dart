import 'dart:async';

/// A monotonic clock for the music: the time does not jump when the system
/// time changes. The rhythm tasks read the time of each beat and each tap
/// from this clock.
abstract class MusicClock {
  /// The time since a fixed point.
  Duration get now;
}

/// A [MusicClock] that uses a [Stopwatch] (monotonic).
class StopwatchMusicClock implements MusicClock {
  StopwatchMusicClock() : _watch = Stopwatch()..start();

  final Stopwatch _watch;

  @override
  Duration get now => _watch.elapsed;
}

/// A [MusicClock] that reads the time from a function. Tests give the
/// fake time of the test.
class FunctionMusicClock implements MusicClock {
  FunctionMusicClock(this._now);

  final Duration Function() _now;

  @override
  Duration get now => _now();
}

/// Plays timed events from a [MusicClock].
///
/// The scheduler computes the wait for each event again from the clock, so
/// the events do not drift (a timer that is late does not move the next
/// events).
class BeatScheduler {
  BeatScheduler(this.clock);

  final MusicClock clock;
  Timer? _timer;
  int _run = 0;

  /// Starts the events: [times] are the times of the events from the start,
  /// in order. The start is [lead] after now. [onEvent] gets the index of
  /// each event. [onDone] comes [tail] after the last event. A new start
  /// cancels the events of the last start. Returns the clock time of the
  /// start.
  Duration start(
    List<Duration> times,
    void Function(int index) onEvent, {
    void Function()? onDone,
    Duration lead = const Duration(milliseconds: 150),
    Duration tail = Duration.zero,
  }) {
    cancel();
    final run = _run;
    final origin = clock.now + lead;
    var next = 0;
    void step() {
      if (run != _run) return;
      while (next < times.length && clock.now >= origin + times[next]) {
        onEvent(next++);
        if (run != _run) return;
      }
      final Duration target;
      if (next < times.length) {
        target = origin + times[next];
      } else {
        final end =
            origin + (times.isEmpty ? Duration.zero : times.last) + tail;
        if (clock.now >= end) {
          _timer = null;
          onDone?.call();
          return;
        }
        target = end;
      }
      final wait = target - clock.now;
      _timer = Timer(wait.isNegative ? Duration.zero : wait, step);
    }

    _timer = Timer(lead, step);
    return origin;
  }

  /// Cancels the events.
  void cancel() {
    _run++;
    _timer?.cancel();
    _timer = null;
  }

  /// True while events wait.
  bool get running => _timer != null;
}
