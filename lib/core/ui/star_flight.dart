import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'chubby_star.dart';

/// The duration of one star flight: the pop and the flight.
const Duration starFlightDuration = Duration(milliseconds: 1000);

/// The part of [starFlightDuration] for the pop out of the cell.
const double _popPart = 0.28;

/// The size of the star that the overlay paints. A `Transform` scales it.
const double _paintSize = 64;

/// Flies reward stars in the [Overlay]: each star pops out of a widget and
/// flies on a curve to a target widget (the star counter).
///
/// More than one star can fly at the same time. Each star has its own
/// [AnimationController]. The star widget does not paint again while it
/// moves: only its transform changes, so the flight is light on the tablet.
class StarFlights {
  StarFlights(this.vsync);

  final TickerProvider vsync;
  final List<_Flight> _flights = [];

  /// The number of stars in the air.
  int get inFlight => _flights.length;

  /// Starts a star at [from] and flies it to [to]. The rectangles are global
  /// (screen) positions. [onArrive] runs when the star reaches [to].
  void launch({
    required OverlayState overlay,
    required Rect from,
    required Rect to,
    required VoidCallback onArrive,
  }) {
    final box = overlay.context.findRenderObject() as RenderBox?;
    Rect local(Rect r) {
      if (box == null) return r;
      final topLeft = box.globalToLocal(r.topLeft);
      return topLeft & r.size;
    }

    final controller = AnimationController(
      vsync: vsync,
      duration: starFlightDuration,
    );
    final path = StarPath(local(from), local(to));
    late final _Flight flight;
    final entry = OverlayEntry(
      builder: (context) => AnimatedBuilder(
        animation: controller,
        builder: (context, child) {
          final pose = path.at(controller.value);
          // Positioned must be the direct child of the overlay.
          return Positioned(
            left: pose.center.dx - _paintSize / 2,
            top: pose.center.dy - _paintSize / 2,
            child: IgnorePointer(
              child: Transform.rotate(
                angle: pose.angle,
                child: Transform.scale(scale: pose.scale, child: child),
              ),
            ),
          );
        },
        child: const ChubbyStar(key: Key('flyingStar'), size: _paintSize),
      ),
    );
    flight = _Flight(controller, entry);
    _flights.add(flight);
    overlay.insert(entry);
    controller.forward().whenComplete(() {
      if (!_flights.remove(flight)) return;
      flight.dispose();
      onArrive();
    });
  }

  /// Removes all stars, with no [onArrive] calls.
  void dispose() {
    for (final flight in _flights) {
      flight.dispose();
    }
    _flights.clear();
  }
}

class _Flight {
  _Flight(this.controller, this.entry);

  final AnimationController controller;
  final OverlayEntry entry;

  void dispose() {
    entry.remove();
    controller.dispose();
  }
}

/// The position, the size, and the angle of a star at one time.
class StarPose {
  const StarPose(this.center, this.scale, this.angle);

  final Offset center;
  final double scale;
  final double angle;
}

/// The path of one star: a pop with a small bounce at [from], then a curve
/// to [to]. Pure math, so a test can check it.
class StarPath {
  StarPath(this.from, this.to)
    : _start = from.center - Offset(0, from.height * 0.25),
      _control = Offset(
        from.center.dx - (to.center.dx - from.center.dx).sign * 80,
        to.center.dy + (from.center.dy - to.center.dy) * 0.2,
      ),
      _startScale = from.shortestSide * 0.8 / _paintSize,
      _endScale = to.shortestSide / _paintSize;

  final Rect from;
  final Rect to;
  final Offset _start;
  final Offset _control;
  final double _startScale;
  final double _endScale;

  /// The pose at [t], from 0 (start) to 1 (arrival).
  StarPose at(double t) {
    if (t < _popPart) {
      // The star pops out of the cell: it grows past its size and settles.
      final u = t / _popPart;
      final grow = Curves.easeOutBack.transform(u);
      final center = Offset.lerp(
        from.center,
        _start,
        Curves.easeOut.transform(u),
      )!;
      return StarPose(center, _startScale * grow, 0);
    }
    final v = Curves.easeInOutCubic.transform((t - _popPart) / (1 - _popPart));
    // A quadratic Bézier curve: up first, then to the counter.
    final a = Offset.lerp(_start, _control, v)!;
    final b = Offset.lerp(_control, to.center, v)!;
    final center = Offset.lerp(a, b, v)!;
    final scale = _startScale + (_endScale - _startScale) * v;
    return StarPose(center, scale, sin(v * pi) * 0.5);
  }
}
