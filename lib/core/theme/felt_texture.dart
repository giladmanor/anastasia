import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'theme_pack.dart';

/// Makes the procedural felt (fleece) tile of a [FeltTextureSpec].
///
/// The tile has two layers:
///
/// 1. The base: light and dark patches from layered periodic value noise,
///    and a fine grain. This is pure Dart, so it runs in a background
///    isolate ([feltBasePixels]).
/// 2. The fibers: many short, soft, curved hairs with a blurred halo. The
///    canvas paints them on top of the base ([paintFeltFibers]).
///
/// The noise and the fibers wrap at the edges, so the tile is seamless.
/// The same spec always gives the same tile, because the seed is fixed.
Future<ui.Image> generateFeltTile(
  FeltTextureSpec spec, {
  double pixelRatio = 1,
}) async {
  final size = feltTilePixels(spec, pixelRatio);
  final pixels = await Isolate.run(() => feltBasePixels(spec, size));
  final base = await _imageFromPixels(pixels, size);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..drawImage(base, Offset.zero, Paint());
  paintFeltFibers(canvas, spec, size, size / spec.tileSize);
  final picture = recorder.endRecording();
  try {
    return await picture.toImage(size, size);
  } finally {
    picture.dispose();
    base.dispose();
  }
}

/// The edge length of the tile image in physical pixels.
int feltTilePixels(FeltTextureSpec spec, double pixelRatio) =>
    math.max(16, (spec.tileSize * pixelRatio).round());

Future<ui.Image> _imageFromPixels(Uint8List pixels, int size) {
  final completer = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    pixels,
    size,
    size,
    ui.PixelFormat.rgba8888,
    completer.complete,
  );
  return completer.future;
}

/// A square grid of random values that repeats after [period] cells.
class _PeriodicNoise {
  _PeriodicNoise(math.Random random, this.period)
    : _values = Float64List.fromList([
        for (var i = 0; i < period * period; i++) random.nextDouble(),
      ]);

  final int period;
  final Float64List _values;

  double _at(int x, int y) => _values[(y % period) * period + (x % period)];

  /// The smooth value at ([u], [v]). The unit square is one full period.
  double sample(double u, double v) {
    final x = u * period;
    final y = v * period;
    final x0 = x.floor();
    final y0 = y.floor();
    final fx = _smooth(x - x0);
    final fy = _smooth(y - y0);
    final top = _lerp(_at(x0, y0), _at(x0 + 1, y0), fx);
    final bottom = _lerp(_at(x0, y0 + 1), _at(x0 + 1, y0 + 1), fx);
    return _lerp(top, bottom, fy);
  }

  static double _smooth(double t) => t * t * (3 - 2 * t);
  static double _lerp(double a, double b, double t) => a + (b - a) * t;
}

/// Layered noise: each octave has double the cells and half the strength.
class _Fbm {
  _Fbm(math.Random random, int period, int octaves)
    : _octaves = [
        for (var i = 0; i < octaves; i++) _PeriodicNoise(random, period << i),
      ];

  final List<_PeriodicNoise> _octaves;

  /// A value from 0 to 1.
  double sample(double u, double v) {
    var sum = 0.0;
    var weight = 0.0;
    var amplitude = 1.0;
    for (final octave in _octaves) {
      sum += octave.sample(u, v) * amplitude;
      weight += amplitude;
      amplitude *= 0.5;
    }
    return sum / weight;
  }
}

/// The RGBA pixels of the base layer of the felt tile ([size] x [size]).
///
/// This is a pure function. It runs in a background isolate.
Uint8List feltBasePixels(FeltTextureSpec spec, int size) {
  final random = math.Random(spec.seed);
  final patches = _Fbm(random, 3, 3);
  final clumps = _Fbm(random, 24, 2);
  final grainRandom = math.Random(spec.seed ^ 0x5bd1e995);
  final base = _rgb(spec.baseColor);
  final light = _rgb(spec.lightColor);
  final dark = _rgb(spec.darkColor);
  final grain = spec.grain * 255;
  final out = Uint8List(size * size * 4);
  var i = 0;
  for (var y = 0; y < size; y++) {
    final v = y / size;
    for (var x = 0; x < size; x++) {
      final u = x / size;
      // -1 is the darkest patch, +1 is the lightest patch.
      var t =
          (patches.sample(u, v) - 0.5) * 2.4 * spec.mottle +
          (clumps.sample(u, v) - 0.5) * 1.2 * spec.mottle;
      t = t.clamp(-1.0, 1.0);
      final target = t >= 0 ? light : dark;
      final k = t.abs();
      final noise = (grainRandom.nextDouble() - 0.5) * 2 * grain;
      for (var c = 0; c < 3; c++) {
        final value = base[c] + (target[c] - base[c]) * k + noise;
        out[i + c] = value.round().clamp(0, 255);
      }
      out[i + 3] = 255;
      i += 4;
    }
  }
  return out;
}

List<double> _rgb(Color color) => [color.r * 255, color.g * 255, color.b * 255];

/// Paints the soft fibers of the felt tile on [canvas].
///
/// [size] is the edge of the tile in pixels. [scale] is the number of tile
/// pixels in one logical pixel. Fibers near an edge are also painted on the
/// other side, so the tile stays seamless.
void paintFeltFibers(
  Canvas canvas,
  FeltTextureSpec spec,
  int size,
  double scale,
) {
  final random = math.Random(spec.seed * 31 + 7);
  final s = size.toDouble();
  final logical = spec.tileSize;
  final count = (spec.fiberDensity * logical * logical / 10000).round();
  // Three light buckets and two dark buckets, so that the canvas paints a
  // few large paths and not thousands of small ones.
  final light = List.generate(3, (_) => Path());
  final dark = List.generate(2, (_) => Path());
  for (var n = 0; n < count; n++) {
    final x = random.nextDouble() * s;
    final y = random.nextDouble() * s;
    final length = spec.fiberLength * scale * (0.5 + random.nextDouble());
    final angle = random.nextDouble() * math.pi * 2;
    final bend = (random.nextDouble() - 0.5) * length * 0.8;
    final dx = math.cos(angle) * length;
    final dy = math.sin(angle) * length;
    final fiber = Path()
      ..moveTo(x, y)
      ..quadraticBezierTo(
        x + dx / 2 - dy / length * bend,
        y + dy / 2 + dx / length * bend,
        x + dx,
        y + dy,
      );
    final isLight = random.nextDouble() < 0.65;
    final bucket = isLight
        ? light[random.nextInt(light.length)]
        : dark[random.nextInt(dark.length)];
    final reach = length + 2 * scale;
    for (final ox in _wrapOffsets(x, reach, s)) {
      for (final oy in _wrapOffsets(y, reach, s)) {
        bucket.addPath(fiber, Offset(ox, oy));
      }
    }
  }

  final blur = spec.softness * scale;
  Paint stroke(Color color, double width, double sigma) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width
      ..color = color;
    if (sigma > 0) paint.maskFilter = MaskFilter.blur(BlurStyle.normal, sigma);
    return paint;
  }

  // The halo: wide, faint, very soft strokes. They make the surface fluffy.
  if (spec.fluff > 0) {
    final halo = stroke(
      spec.fiberLightColor.withValues(
        alpha: spec.fiberLightColor.a * 0.22 * spec.fluff,
      ),
      3.2 * scale,
      blur * 2.5 + scale,
    );
    for (final path in light) {
      canvas.drawPath(path, halo);
    }
  }
  for (var i = 0; i < dark.length; i++) {
    final alpha = spec.fiberDarkColor.a * (0.5 + 0.5 * i);
    canvas.drawPath(
      dark[i],
      stroke(spec.fiberDarkColor.withValues(alpha: alpha), 0.9 * scale, blur),
    );
  }
  for (var i = 0; i < light.length; i++) {
    final alpha = spec.fiberLightColor.a * (0.35 + 0.3 * i);
    canvas.drawPath(
      light[i],
      stroke(
        spec.fiberLightColor.withValues(alpha: alpha),
        (0.8 + 0.25 * i) * scale,
        blur,
      ),
    );
  }
}

/// The offsets (0, and -size or +size near an edge) for a seamless tile.
List<double> _wrapOffsets(double p, double reach, double size) => [
  0,
  if (p < reach) size,
  if (p > size - reach) -size,
];

/// Makes each felt tile one time and keeps it for the life of the app.
///
/// The key is the spec and the tile size in pixels. Two screens with the same
/// theme share one image. The background does not make the tile again on
/// each frame.
class FeltTextureCache {
  FeltTextureCache._();

  static final Map<(FeltTextureSpec, int), Future<ui.Image>> _pending = {};
  static final Map<(FeltTextureSpec, int), ui.Image> _ready = {};
  static int _generated = 0;

  /// The number of tiles that the cache made. Tests use it.
  static int get generatedCount => _generated;

  /// The tile, if it is ready. Else null.
  static ui.Image? peek(FeltTextureSpec spec, double pixelRatio) =>
      _ready[(spec, feltTilePixels(spec, pixelRatio))];

  /// Gives the tile. Makes it only on the first call for this key.
  static Future<ui.Image> obtain(FeltTextureSpec spec, double pixelRatio) {
    final key = (spec, feltTilePixels(spec, pixelRatio));
    final ready = _ready[key];
    if (ready != null) return SynchronousFuture(ready);
    return _pending.putIfAbsent(key, () async {
      _generated++;
      try {
        final image = await generateFeltTile(spec, pixelRatio: pixelRatio);
        _ready[key] = image;
        return image;
      } finally {
        _pending.remove(key);
      }
    });
  }

  /// Removes all tiles and frees their memory. Tests use it.
  static void clear() {
    for (final image in _ready.values) {
      image.dispose();
    }
    _ready.clear();
    _pending.clear();
    _generated = 0;
  }
}
