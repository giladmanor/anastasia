import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// The look of a running stitch: a dashed thread line a little inside the
/// edge of a shape.
///
/// A theme pack gives the values. All lengths are in logical pixels.
@immutable
class StitchStyle {
  const StitchStyle({
    this.color = const Color(0xFFFFF4E6),
    this.width = 2.0,
    this.dashLength = 7.0,
    this.gapLength = 5.0,
    this.inset = 5.0,
    this.holeColor,
    this.holeRadius = 1.3,
    this.shadowColor,
    this.shadowOffset = const Offset(0.6, 1.0),
  });

  /// Reads a stitch style from the JSON of a theme pack.
  ///
  /// A missing key gives the default value.
  factory StitchStyle.fromJson(Map<String, Object?> json) {
    const d = StitchStyle();
    double n(String key, double fallback) =>
        (json[key] as num?)?.toDouble() ?? fallback;
    final shadow = json['shadowOffset'] as List<Object?>?;
    return StitchStyle(
      color: colorFromHex(json['color'] as String?) ?? d.color,
      width: n('width', d.width),
      dashLength: n('dashLength', d.dashLength),
      gapLength: n('gapLength', d.gapLength),
      inset: n('inset', d.inset),
      holeColor: colorFromHex(json['holeColor'] as String?),
      holeRadius: n('holeRadius', d.holeRadius),
      shadowColor: colorFromHex(json['shadowColor'] as String?),
      shadowOffset: shadow == null
          ? d.shadowOffset
          : Offset(
              (shadow[0] as num).toDouble(),
              (shadow[1] as num).toDouble(),
            ),
    );
  }

  /// The color of the thread.
  final Color color;

  /// The thickness of the thread.
  final double width;

  /// The length of one stitch (one visible thread dash).
  final double dashLength;

  /// The length of the space between two stitches.
  final double gapLength;

  /// The distance from the edge of the shape to the center of the thread.
  final double inset;

  /// The color of the small holes at the ends of each stitch. If null, the
  /// border paints no holes.
  final Color? holeColor;

  /// The radius of a stitch hole.
  final double holeRadius;

  /// The color of the thread shadow. If null, the border paints no shadow.
  final Color? shadowColor;

  /// The offset of the thread shadow from the thread.
  final Offset shadowOffset;

  StitchStyle copyWith({
    Color? color,
    double? width,
    double? dashLength,
    double? gapLength,
    double? inset,
    Color? holeColor,
    double? holeRadius,
    Color? shadowColor,
    Offset? shadowOffset,
  }) {
    return StitchStyle(
      color: color ?? this.color,
      width: width ?? this.width,
      dashLength: dashLength ?? this.dashLength,
      gapLength: gapLength ?? this.gapLength,
      inset: inset ?? this.inset,
      holeColor: holeColor ?? this.holeColor,
      holeRadius: holeRadius ?? this.holeRadius,
      shadowColor: shadowColor ?? this.shadowColor,
      shadowOffset: shadowOffset ?? this.shadowOffset,
    );
  }

  /// Multiplies all lengths by [t].
  StitchStyle scale(double t) => StitchStyle(
    color: color,
    width: width * t,
    dashLength: dashLength * t,
    gapLength: gapLength * t,
    inset: inset * t,
    holeColor: holeColor,
    holeRadius: holeRadius * t,
    shadowColor: shadowColor,
    shadowOffset: shadowOffset * t,
  );

  static StitchStyle lerp(StitchStyle a, StitchStyle b, double t) {
    if (identical(a, b)) return a;
    return StitchStyle(
      color: Color.lerp(a.color, b.color, t)!,
      width: ui.lerpDouble(a.width, b.width, t)!,
      dashLength: ui.lerpDouble(a.dashLength, b.dashLength, t)!,
      gapLength: ui.lerpDouble(a.gapLength, b.gapLength, t)!,
      inset: ui.lerpDouble(a.inset, b.inset, t)!,
      holeColor: Color.lerp(a.holeColor, b.holeColor, t),
      holeRadius: ui.lerpDouble(a.holeRadius, b.holeRadius, t)!,
      shadowColor: Color.lerp(a.shadowColor, b.shadowColor, t),
      shadowOffset: Offset.lerp(a.shadowOffset, b.shadowOffset, t)!,
    );
  }

  Map<String, Object?> toJson() => {
    'color': colorToHex(color),
    'width': width,
    'dashLength': dashLength,
    'gapLength': gapLength,
    'inset': inset,
    if (holeColor != null) 'holeColor': colorToHex(holeColor!),
    'holeRadius': holeRadius,
    if (shadowColor != null) 'shadowColor': colorToHex(shadowColor!),
    'shadowOffset': [shadowOffset.dx, shadowOffset.dy],
  };

  @override
  bool operator ==(Object other) =>
      other is StitchStyle &&
      other.color == color &&
      other.width == width &&
      other.dashLength == dashLength &&
      other.gapLength == gapLength &&
      other.inset == inset &&
      other.holeColor == holeColor &&
      other.holeRadius == holeRadius &&
      other.shadowColor == shadowColor &&
      other.shadowOffset == shadowOffset;

  @override
  int get hashCode => Object.hash(
    color,
    width,
    dashLength,
    gapLength,
    inset,
    holeColor,
    holeRadius,
    shadowColor,
    shadowOffset,
  );

  @override
  String toString() =>
      'StitchStyle(${colorToHex(color)}, width: $width, '
      'dash: $dashLength, gap: $gapLength, inset: $inset)';
}

/// Reads a color in the form `#RRGGBB` or `#AARRGGBB`. Null gives null.
Color? colorFromHex(String? hex) {
  if (hex == null) return null;
  var value = hex.startsWith('#') ? hex.substring(1) : hex;
  if (value.length == 6) value = 'FF$value';
  if (value.length != 8) {
    throw FormatException('The color must be #RRGGBB or #AARRGGBB', hex);
  }
  return Color(int.parse(value, radix: 16));
}

/// Writes a color in the form `#RRGGBB`, or `#AARRGGBB` if it is not opaque.
String colorToHex(Color color) {
  final argb = color.toARGB32();
  final text = argb.toRadixString(16).padLeft(8, '0').toUpperCase();
  return '#${text.startsWith('FF') ? text.substring(2) : text}';
}

/// The dashes and the hole positions of one stitched outline.
class _StitchGeometry {
  _StitchGeometry(this.dashes, this.holes);

  final Path dashes;
  final List<Offset> holes;
}

/// Keeps the stitch geometry of recent outlines, so that a repaint (for
/// example the ink of a button press) does not measure the path again.
final LinkedHashMap<Object, _StitchGeometry> _geometryCache = LinkedHashMap();
const int _geometryCacheSize = 128;

/// Gives the stitches along each contour of the path from [outline].
///
/// [key] identifies the outline. The cache uses it, so [outline] runs only
/// when the cache has no entry for [key].
_StitchGeometry _stitchGeometry(
  Object key,
  Path Function() outline,
  double dash,
  double gap,
) {
  final cacheKey = (key, dash, gap);
  final cached = _geometryCache.remove(cacheKey);
  if (cached != null) {
    _geometryCache[cacheKey] = cached;
    return cached;
  }
  final dashes = Path();
  final holes = <Offset>[];
  final period = dash + gap;
  for (final metric in outline().computeMetrics()) {
    final length = metric.length;
    if (length <= 0 || period <= 0) continue;
    // Fit a whole number of stitches into the contour, so that there is no
    // short or long stitch where the line closes or ends.
    final count = math.max(metric.isClosed ? 2 : 1, (length / period).round());
    final step = length / count;
    final stitch = step * dash / period;
    final start = (step - stitch) / 2;
    for (var i = 0; i < count; i++) {
      final from = start + i * step;
      final to = from + stitch;
      dashes.addPath(metric.extractPath(from, to), Offset.zero);
      holes
        ..add(metric.getTangentForOffset(from)!.position)
        ..add(metric.getTangentForOffset(to)!.position);
    }
  }
  final geometry = _StitchGeometry(dashes, holes);
  _geometryCache[cacheKey] = geometry;
  if (_geometryCache.length > _geometryCacheSize) {
    _geometryCache.remove(_geometryCache.keys.first);
  }
  return geometry;
}

/// The edges of a shape that get stitches.
enum StitchSides {
  /// A closed stitch line around the full shape.
  all,

  /// Only the top edge and the bottom edge, for example on a bar that goes
  /// across the full screen. The lines stop before round corners.
  horizontal,
}

/// Paints a running stitch [StitchStyle.inset] inside the edge of [outer].
///
/// Other borders and widgets can use this function to sew their own shapes.
void paintRunningStitch(
  Canvas canvas,
  RRect outer,
  StitchStyle stitch, {
  StitchSides sides = StitchSides.all,
}) {
  final shape = outer.scaleRadii();
  final line = shape.deflate(stitch.inset);
  if (line.width <= stitch.width * 2 || line.height <= stitch.width * 2) {
    return;
  }
  // The geometry is cached at the origin. Move the canvas to the outline.
  final origin = Offset(line.left, line.top);
  final atOrigin = line.shift(-origin);
  final _StitchGeometry geometry;
  if (sides == StitchSides.all) {
    geometry = _stitchGeometry(
      atOrigin,
      () => Path()..addRRect(atOrigin),
      stitch.dashLength,
      stitch.gapLength,
    );
  } else {
    final inset = stitch.inset;
    final w = atOrigin.width;
    final h = atOrigin.height;
    final topStart = math.max(0.0, shape.tlRadiusX - inset);
    final topEnd = w - math.max(0.0, shape.trRadiusX - inset);
    final bottomStart = math.max(0.0, shape.blRadiusX - inset);
    final bottomEnd = w - math.max(0.0, shape.brRadiusX - inset);
    geometry = _stitchGeometry(
      (sides, w, h, topStart, topEnd, bottomStart, bottomEnd),
      () => Path()
        ..moveTo(topStart, 0)
        ..lineTo(topEnd, 0)
        ..moveTo(bottomStart, h)
        ..lineTo(bottomEnd, h),
      stitch.dashLength,
      stitch.gapLength,
    );
  }
  canvas
    ..save()
    ..translate(origin.dx, origin.dy);
  final thread = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = stitch.width
    ..strokeCap = StrokeCap.round;
  final shadowColor = stitch.shadowColor;
  if (shadowColor != null) {
    canvas
      ..save()
      ..translate(stitch.shadowOffset.dx, stitch.shadowOffset.dy)
      ..drawPath(geometry.dashes, thread..color = shadowColor)
      ..restore();
  }
  final holeColor = stitch.holeColor;
  if (holeColor != null && stitch.holeRadius > 0) {
    canvas.drawPoints(
      ui.PointMode.points,
      geometry.holes,
      Paint()
        ..color = holeColor
        ..strokeWidth = stitch.holeRadius * 2
        ..strokeCap = StrokeCap.round,
    );
  }
  canvas
    ..drawPath(geometry.dashes, thread..color = stitch.color)
    ..restore();
}

/// A rounded rectangle with a running stitch a little inside its edge.
///
/// Use it as the `shape` of a Material button, card, dialog, or chip. The
/// [side] paints a solid edge, as in [RoundedRectangleBorder]. A large
/// [borderRadius] gives a stadium or a circle.
class StitchedBorder extends OutlinedBorder {
  const StitchedBorder({
    super.side,
    this.borderRadius = BorderRadius.zero,
    this.stitch = const StitchStyle(),
    this.sides = StitchSides.all,
  });

  /// The corners of the shape.
  final BorderRadiusGeometry borderRadius;

  /// The look of the stitches.
  final StitchStyle stitch;

  /// The edges that get stitches.
  final StitchSides sides;

  RoundedRectangleBorder get _base =>
      RoundedRectangleBorder(side: side, borderRadius: borderRadius);

  @override
  EdgeInsetsGeometry get dimensions => _base.dimensions;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      _base.getInnerPath(rect, textDirection: textDirection);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      _base.getOuterPath(rect, textDirection: textDirection);

  @override
  void paintInterior(
    Canvas canvas,
    Rect rect,
    Paint paint, {
    TextDirection? textDirection,
  }) => _base.paintInterior(canvas, rect, paint, textDirection: textDirection);

  @override
  bool get preferPaintInterior => true;

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    _base.paint(canvas, rect, textDirection: textDirection);
    paintRunningStitch(
      canvas,
      borderRadius.resolve(textDirection).toRRect(rect),
      stitch,
      sides: sides,
    );
  }

  @override
  StitchedBorder scale(double t) => StitchedBorder(
    side: side.scale(t),
    borderRadius: borderRadius * t,
    stitch: stitch.scale(t),
    sides: sides,
  );

  @override
  StitchedBorder copyWith({
    BorderSide? side,
    BorderRadiusGeometry? borderRadius,
    StitchStyle? stitch,
    StitchSides? sides,
  }) {
    return StitchedBorder(
      side: side ?? this.side,
      borderRadius: borderRadius ?? this.borderRadius,
      stitch: stitch ?? this.stitch,
      sides: sides ?? this.sides,
    );
  }

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) {
    if (a is StitchedBorder) {
      return StitchedBorder(
        side: BorderSide.lerp(a.side, side, t),
        borderRadius: BorderRadiusGeometry.lerp(
          a.borderRadius,
          borderRadius,
          t,
        )!,
        stitch: StitchStyle.lerp(a.stitch, stitch, t),
        sides: t < 0.5 ? a.sides : sides,
      );
    }
    return super.lerpFrom(a, t);
  }

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) {
    if (b is StitchedBorder) return b.lerpFrom(this, t);
    return super.lerpTo(b, t);
  }

  @override
  bool operator ==(Object other) =>
      other is StitchedBorder &&
      other.side == side &&
      other.borderRadius == borderRadius &&
      other.stitch == stitch &&
      other.sides == sides;

  @override
  int get hashCode => Object.hash(side, borderRadius, stitch, sides);

  @override
  String toString() => 'StitchedBorder($side, $borderRadius, $stitch)';
}

/// A stitched border for text fields ([InputDecoration.border]).
///
/// It is not an outline border ([isOutline] is false), so the label stays
/// inside the field and does not cut the stitches. The [borderSide] paints a
/// solid edge, for example a focus edge.
class StitchedInputBorder extends InputBorder {
  const StitchedInputBorder({
    super.borderSide = BorderSide.none,
    this.borderRadius = const BorderRadius.all(Radius.circular(16)),
    this.stitch = const StitchStyle(),
  });

  final BorderRadius borderRadius;
  final StitchStyle stitch;

  @override
  bool get isOutline => false;

  @override
  StitchedInputBorder copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    StitchStyle? stitch,
  }) {
    return StitchedInputBorder(
      borderSide: borderSide ?? this.borderSide,
      borderRadius: borderRadius ?? this.borderRadius,
      stitch: stitch ?? this.stitch,
    );
  }

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(borderSide.width);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => Path()
    ..addRRect(
      borderRadius
          .resolve(textDirection)
          .toRRect(rect)
          .deflate(borderSide.width),
    );

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRRect(borderRadius.resolve(textDirection).toRRect(rect));

  @override
  void paintInterior(
    Canvas canvas,
    Rect rect,
    Paint paint, {
    TextDirection? textDirection,
  }) {
    canvas.drawRRect(borderRadius.resolve(textDirection).toRRect(rect), paint);
  }

  @override
  bool get preferPaintInterior => true;

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0.0,
    double gapPercentage = 0.0,
    TextDirection? textDirection,
  }) {
    final outer = borderRadius.resolve(textDirection).toRRect(rect);
    if (borderSide.style != BorderStyle.none && borderSide.width > 0) {
      canvas.drawRRect(
        outer.deflate(borderSide.strokeInset / 2),
        borderSide.toPaint(),
      );
    }
    paintRunningStitch(canvas, outer, stitch);
  }

  @override
  StitchedInputBorder scale(double t) => StitchedInputBorder(
    borderSide: borderSide.scale(t),
    borderRadius: borderRadius * t,
    stitch: stitch.scale(t),
  );

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) {
    if (a is StitchedInputBorder) {
      return StitchedInputBorder(
        borderSide: BorderSide.lerp(a.borderSide, borderSide, t),
        borderRadius: BorderRadius.lerp(a.borderRadius, borderRadius, t)!,
        stitch: StitchStyle.lerp(a.stitch, stitch, t),
      );
    }
    return super.lerpFrom(a, t);
  }

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) {
    if (b is StitchedInputBorder) return b.lerpFrom(this, t);
    return super.lerpTo(b, t);
  }

  @override
  bool operator ==(Object other) =>
      other is StitchedInputBorder &&
      other.borderSide == borderSide &&
      other.borderRadius == borderRadius &&
      other.stitch == stitch;

  @override
  int get hashCode => Object.hash(borderSide, borderRadius, stitch);
}
