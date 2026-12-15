import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'debug_labels.dart';
import 'debug_labels_scan.dart';

export 'debug_labels_scan.dart';

/// Shows the UI debug labels over the app.
///
/// Put this widget in `MaterialApp.builder`, above the `Navigator`. When the
/// mode of [DebugLabelsScope] is on, the overlay finds each visible text
/// after each frame (see [scanDebugLabels]). It paints a small magenta dot
/// (radius 3) at a corner of each text. The dot has a white ring (1 px) and
/// a black ring (1 px) around the white ring. A dark tag in the bottom-left
/// corner gives the class name of the screen.
///
/// The center of a dot is always on a corner of the outline rect of its text
/// (see [_Dot.outline]). The dot is at the top-start corner (top-left for a
/// left-to-right text, top-right for a right-to-left text). If the tap area
/// of the dot is on a control of the app or on an other dot, the layout
/// tries the top-end corner, then the bottom-start and the bottom-end
/// corners. See [_Layout.of].
///
/// When a mouse is on a text (or on its dot), the overlay draws a thin black
/// outline around the text, makes its dot larger (radius 6, on the same
/// corner), and shows the ID near the dot. If the areas of two texts overlap, only the smallest
/// text gets the outline. The hover tracking takes no pointer event from
/// the app (see `DebugLabelsOverlayState.build`).
///
/// Only the dots and the screen tag take taps. A tap on a dot copies its ID
/// to the clipboard, and the dot is green for about 1 second. All other taps
/// go to the app. When the mode is off, the overlay paints nothing and does
/// not look at the tree.
///
/// A dot never blocks a control of the app (a button, a chip, a cell). If
/// the dot is on a control, a tap there goes to the control. Option+click
/// (Alt+click) there copies the ID.
///
/// The overlay also toggles the mode with Cmd+Shift+D or Ctrl+Shift+D.
class DebugLabelsOverlay extends StatefulWidget {
  const DebugLabelsOverlay({super.key, required this.child});

  /// The app (usually the `Navigator`).
  final Widget child;

  @override
  State<DebugLabelsOverlay> createState() => DebugLabelsOverlayState();
}

/// The state of [DebugLabelsOverlay].
class DebugLabelsOverlayState extends State<DebugLabelsOverlay> {
  final GlobalKey _rootKey = GlobalKey();
  final ValueNotifier<_Layout> _layout = ValueNotifier(_Layout.empty);
  final ValueNotifier<_Marks> _marks = ValueNotifier(const _Marks());
  DebugLabelsSnapshot _snapshot = DebugLabelsSnapshot.empty;
  Size _size = Size.zero;
  TextStyle _font = const TextStyle();
  DebugLabelsController? _controller;
  bool _scanScheduled = false;
  Timer? _copiedTimer;

  /// The last position of the mouse, or null if the mouse is not on the app.
  Offset? _pointer;

  /// The result of the last scan. Tests and the screenshot tool read it.
  DebugLabelsSnapshot get snapshot => _snapshot;

  /// True if the overlay paints the labels. Tests read it.
  @visibleForTesting
  bool get active => _active;

  /// The center of the dot of the text with [id], or null. Tests read it.
  @visibleForTesting
  Offset? dotCenter(String id) => _layout.value.dotOf(id)?.center;

  /// The tap area of the dot with [id] now, or null. Tests read it.
  @visibleForTesting
  Rect? dotRect(String id) {
    final dot = _layout.value.dotOf(id);
    if (dot == null) return null;
    return dot.hitRect(hovered: dot.id == _marks.value.hovered);
  }

  /// The rect of the hover outline of the text with [id], or null. The
  /// center of its dot is on a corner of this rect. Tests read it.
  @visibleForTesting
  Rect? outlineRect(String id) => _layout.value.dotOf(id)?.outline;

  /// The radius of the dot with [id] now, or null. Tests read it.
  @visibleForTesting
  double? dotRadius(String id) {
    if (_layout.value.dotOf(id) == null) return null;
    return id == _marks.value.hovered ? _Dot.hoverRadius : _Dot.radius;
  }

  /// The color of the dot with [id] now, or null. Tests read it.
  @visibleForTesting
  Color? dotColor(String id) {
    if (_layout.value.dotOf(id) == null) return null;
    return id == _marks.value.copied
        ? _DebugLabelsPainter.copiedDot
        : _DebugLabelsPainter.dot;
  }

  /// The ID that the last tap copied, while the dot is green.
  @visibleForTesting
  String? get copiedId => _marks.value.copied;

  /// The ID of the text with the outline (below the mouse), or null.
  @visibleForTesting
  String? get hoveredId => _marks.value.hovered;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _copiedTimer?.cancel();
    _layout.value.dispose();
    _layout.dispose();
    _marks.dispose();
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.keyD) {
      return false;
    }
    final keyboard = HardwareKeyboard.instance;
    if (!keyboard.isShiftPressed) return false;
    if (!keyboard.isMetaPressed && !keyboard.isControlPressed) return false;
    final controller = _controller;
    if (controller == null) return false;
    controller.toggle();
    return true;
  }

  bool get _active {
    final controller = _controller;
    return controller != null && controller.enabled && controller.map != null;
  }

  void _scheduleScan() {
    if (_scanScheduled) return;
    _scanScheduled = true;
    // A post-frame callback does not ask for a new frame. Thus, when the
    // screen does not change, the overlay does no work.
    SchedulerBinding.instance.addPostFrameCallback((_) => _scan());
  }

  void _scan() {
    _scanScheduled = false;
    if (!mounted) return;
    if (!_active) {
      _snapshot = DebugLabelsSnapshot.empty;
      _setLayout(_Layout.empty);
      return;
    }
    final element = _rootKey.currentContext as Element?;
    final box = element?.findRenderObject();
    if (element != null && box is RenderBox && box.hasSize) {
      final next = scanDebugLabels(element, box, _controller!.map!);
      // A new layout repaints the overlay. The repaint is a new frame.
      if (next != _snapshot || box.size != _size) {
        _snapshot = next;
        _size = box.size;
        _setLayout(_Layout.of(next, _size, _font));
      }
    }
    _scheduleScan();
  }

  void _setLayout(_Layout layout) {
    final old = _layout.value;
    _layout.value = layout;
    if (!identical(old, layout)) old.dispose();
    // The texts moved, so the text below the mouse can be a different one.
    _updateHover();
  }

  void _setMarks({required String? hovered, required String? copied}) {
    final marks = _marks.value;
    if (marks.hovered == hovered && marks.copied == copied) return;
    _marks.value = _Marks(hovered: hovered, copied: copied);
  }

  void _updateHover() {
    final pointer = _pointer;
    final hovered = pointer == null
        ? null
        : _layout.value.hoverAt(pointer, _marks.value.hovered)?.id;
    _setMarks(hovered: hovered, copied: _marks.value.copied);
  }

  void _onHover(PointerHoverEvent event) {
    _pointer = event.localPosition;
    _updateHover();
  }

  void _onExit(PointerExitEvent event) {
    _pointer = null;
    _updateHover();
  }

  void _onTapUp(TapUpDetails details) {
    // The hit test already let this tap through (see
    // _DebugLabelsPainter.hitTest), also on a control with Option or Alt.
    final id = _layout.value.idAt(
      details.localPosition,
      hovered: _marks.value.hovered,
      overControls: true,
    );
    if (id == null) return;
    Clipboard.setData(ClipboardData(text: id));
    _setMarks(hovered: _marks.value.hovered, copied: id);
    _copiedTimer?.cancel();
    _copiedTimer = Timer(const Duration(seconds: 1), () {
      if (mounted) _setMarks(hovered: _marks.value.hovered, copied: null);
    });
  }

  @override
  Widget build(BuildContext context) {
    _controller = DebugLabelsScope.maybeOf(context);
    // The font of the app, so that the tags use a loaded font.
    _font = Theme.of(context).textTheme.bodySmall ?? const TextStyle();
    final active = _active;
    // The build is part of a frame, so the scan runs after this frame.
    if (active) _scheduleScan();
    if (!active) _pointer = null;
    return Stack(
      fit: StackFit.expand,
      alignment: Alignment.topLeft,
      children: [
        KeyedSubtree(key: _rootKey, child: widget.child),
        if (active)
          // Only a dot is a hit (see _DebugLabelsPainter.hitTest). A tap at
          // any other point goes to the app below.
          GestureDetector(
            key: const Key('debugLabelsLayer'),
            behavior: HitTestBehavior.deferToChild,
            onTapUp: _onTapUp,
            child: CustomPaint(painter: _DebugLabelsPainter(_layout, _marks)),
          ),
        if (active)
          // The hover tracking. A mouse region that is not opaque adds itself
          // to the hit test result, but its hit test is always false. Thus
          // the Stack continues the hit test to the dots and to the app, and
          // the region takes no tap, drag, or scroll. It is on top, so that
          // it gets the hover also on a dot.
          MouseRegion(
            key: const Key('debugLabelsHover'),
            opaque: false,
            onHover: _onHover,
            onExit: _onExit,
          ),
      ],
    );
  }
}

/// The hover and the copy marks. They change without a new layout.
@immutable
class _Marks {
  const _Marks({this.hovered, this.copied});

  /// The ID of the text below the mouse, or null.
  final String? hovered;

  /// The ID that the last tap copied, while its dot is green, or null.
  final String? copied;
}

/// The dot of one text.
class _Dot {
  _Dot(this.id, this.text, this.center);

  /// The radius of the fill of a dot, and of a dot below the mouse.
  static const double radius = 3;
  static const double hoverRadius = 6;

  /// The width of the white ring, and of the black ring outside it.
  static const double ringWidth = 1;

  /// The radius of all of a dot with its two rings, and of a dot below the
  /// mouse.
  static const double outerRadius = radius + 2 * ringWidth;
  static const double hoverOuterRadius = hoverRadius + 2 * ringWidth;

  /// Half the side of the square tap area of a dot, and of a dot below the
  /// mouse. The tap area is larger than the dot with its rings, so that a
  /// click is easy.
  static const double half = 7;
  static const double hoverHalf = 10;

  /// The width of the stroke of the hover outline.
  static const double outlineWidth = 1;

  /// The rect that the hover outline draws for [text]. The stroke is on the
  /// edge of this rect, so the stroke stays in the area of the text.
  static Rect outlineOf(Rect text) => text.deflate(outlineWidth / 2);

  /// The ID that a tap copies.
  final String id;

  /// The visible area of the text.
  final Rect text;

  /// The center of the dot. It is on a corner of [outline].
  final Offset center;

  /// The rect that the hover outline draws. See [outlineOf].
  Rect get outline => outlineOf(text);

  Rect hitRect({bool hovered = false}) {
    // The tap area is never smaller than the dot with its rings.
    assert(half >= outerRadius && hoverHalf >= hoverOuterRadius);
    return Rect.fromCenter(
      center: center,
      width: 2 * (hovered ? hoverHalf : half),
      height: 2 * (hovered ? hoverHalf : half),
    );
  }
}

/// The tag of the screen class in the bottom-left corner.
class _ScreenTag {
  _ScreenTag(this.id, this.rect, this.painter);

  final String id;
  final Rect rect;
  final TextPainter painter;
}

/// The places of the dots and the screen tag.
class _Layout {
  _Layout(this.dots, this.screen, this.font, {this.controls = const []});

  /// The maximum number of overlap checks of one layout (see [_Layout.of]).
  static const int _maxChecks = 200000;

  static final _Layout empty = _Layout(const [], null, const TextStyle());

  final List<_Dot> dots;
  final _ScreenTag? screen;
  final TextStyle font;

  /// The controls of the app that take a tap. A dot does not take a tap on
  /// them (see [idAt]).
  final List<Rect> controls;

  bool _disposed = false;

  /// Places a dot for each text of [snapshot].
  ///
  /// The center of the dot is always on a corner of the outline rect of the
  /// text ([_Dot.outlineOf]), with no clamp to the screen. The dot starts at
  /// the top-start corner. If the tap area of the dot is on an other dot or
  /// on a control of the app, the layout tries the top-end corner, then the
  /// bottom-start and the bottom-end corners. If no corner is free, the dot
  /// goes to the first corner with no other dot, else to the top-start
  /// corner. A dot on a control does not block it (see [idAt]).
  ///
  /// The work of the search has a limit ([_maxChecks] overlap checks for
  /// all the dots). After the limit, each dot goes to the top-start corner
  /// with no search. Thus a screen with very many texts and controls stays
  /// fast.
  factory _Layout.of(DebugLabelsSnapshot snapshot, Size size, TextStyle font) {
    final dots = <_Dot>[];
    final placed = <Rect>[];
    final controls = snapshot.controls;
    var checks = 0;
    Rect hit(Offset center) => Rect.fromCenter(
      center: center,
      width: 2 * _Dot.half,
      height: 2 * _Dot.half,
    );

    for (final tag in snapshot.tags) {
      final r = _Dot.outlineOf(tag.rect);
      final xs = tag.rtl ? [r.right, r.left] : [r.left, r.right];
      final candidates = [
        for (final y in [r.top, r.bottom])
          for (final x in xs) Offset(x, y),
      ];
      bool free(Offset center) {
        checks += placed.length;
        final rect = hit(center);
        return !placed.any(rect.overlaps);
      }

      bool clear(Offset center) {
        if (!free(center)) return false;
        checks += controls.length;
        final rect = hit(center);
        return !controls.any(rect.overlaps);
      }

      final chosen = checks > _maxChecks
          ? candidates.first
          : candidates.where(clear).firstOrNull ??
                candidates.where(free).firstOrNull ??
                candidates.first;
      placed.add(hit(chosen));
      dots.add(_Dot(tag.id, tag.rect, chosen));
    }

    _ScreenTag? screenTag;
    final screen = snapshot.screen;
    if (screen != null) {
      final painter = _text(screen, 11, font);
      final rect = Rect.fromLTWH(
        4,
        size.height - painter.height - 8,
        painter.width + 8,
        painter.height + 4,
      );
      screenTag = _ScreenTag(screen, rect, painter);
    }
    return _Layout(dots, screenTag, font, controls: controls);
  }

  _Dot? dotOf(String id) {
    for (final dot in dots) {
      if (dot.id == id) return dot;
    }
    return null;
  }

  /// The dot whose tap area holds [position], or null. If there are two or
  /// more, the result is the dot with the nearest center.
  _Dot? _dotAt(Offset position, String? hovered) {
    _Dot? best;
    var distance = double.infinity;
    for (final dot in dots) {
      if (!dot.hitRect(hovered: dot.id == hovered).contains(position)) {
        continue;
      }
      final d = (dot.center - position).distanceSquared;
      if (d < distance) {
        best = dot;
        distance = d;
      }
    }
    return best;
  }

  /// The ID of the dot or the screen tag at [position], or null.
  ///
  /// On a control of the app, the result is null: the tap goes to the
  /// control. Give [overControls] true to find the dot there too.
  String? idAt(Offset position, {String? hovered, bool overControls = false}) {
    if (!overControls && controls.any((c) => c.contains(position))) {
      return null;
    }
    final tag = screen;
    if (tag != null && tag.rect.contains(position)) return tag.id;
    return _dotAt(position, hovered)?.id;
  }

  /// The text that gets the hover marks for a mouse at [position], or null.
  ///
  /// A dot below the mouse comes first. Else the result is the smallest
  /// text whose area holds [position].
  _Dot? hoverAt(Offset position, String? hovered) {
    final onDot = _dotAt(position, hovered);
    if (onDot != null) return onDot;
    _Dot? best;
    var area = double.infinity;
    for (final dot in dots) {
      if (!dot.text.contains(position)) continue;
      final a = dot.text.width * dot.text.height;
      if (a < area) {
        best = dot;
        area = a;
      }
    }
    return best;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    screen?.painter.dispose();
  }

  static TextPainter _text(String text, double fontSize, TextStyle font) =>
      TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: font.fontFamily,
            fontFamilyFallback: font.fontFamilyFallback,
            color: const Color(0xFFFFFFFF),
            fontSize: fontSize,
            fontWeight: FontWeight.w600,
            height: 1.15,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
}

class _DebugLabelsPainter extends CustomPainter {
  _DebugLabelsPainter(this.layout, this.marks)
    : super(repaint: Listenable.merge([layout, marks]));

  final ValueListenable<_Layout> layout;
  final ValueListenable<_Marks> marks;

  /// The colors of a dot, and of a dot after a tap copied its ID.
  static const Color dot = Color(0xFFFF00FF);
  static const Color copiedDot = Color(0xFF00C853);

  static const Color _ring = Color(0xFFFFFFFF);
  static const Color _outline = Color(0xFF000000);
  static const Color _tag = Color(0xEE263238);
  static const Color _screenTag = Color(0xDD263238);

  @override
  void paint(Canvas canvas, Size size) {
    final value = layout.value;
    final mark = marks.value;
    _Dot? hovered;
    for (final d in value.dots) {
      if (d.id == mark.hovered) hovered = d;
    }
    if (hovered != null) {
      // The same rect as the corners of the dot (see _Dot.outline).
      canvas.drawRect(
        hovered.outline,
        Paint()
          ..color = _outline
          ..style = PaintingStyle.stroke
          ..strokeWidth = _Dot.outlineWidth,
      );
    }
    final fill = Paint();
    // A thin white ring keeps a dot visible on a magenta or green surface.
    // A black ring of the same width outside it keeps the dot visible on a
    // white surface.
    final ring = Paint()
      ..color = _ring
      ..style = PaintingStyle.stroke
      ..strokeWidth = _Dot.ringWidth;
    final outerRing = Paint()
      ..color = _outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = _Dot.ringWidth;
    for (final d in value.dots) {
      if (identical(d, hovered)) continue;
      _paintDot(canvas, d, _Dot.radius, mark, fill, ring, outerRing);
    }
    // The dot below the mouse paints last, so that it is on top. It has the
    // same center, so it stays on the same corner.
    if (hovered != null) {
      _paintDot(canvas, hovered, _Dot.hoverRadius, mark, fill, ring, outerRing);
      _paintId(canvas, size, hovered, value.font);
    }
    final screen = value.screen;
    if (screen != null) {
      final color = screen.id == mark.copied ? copiedDot : _screenTag;
      canvas.drawRRect(
        RRect.fromRectAndRadius(screen.rect, const Radius.circular(3)),
        Paint()..color = color,
      );
      screen.painter.paint(canvas, screen.rect.topLeft + const Offset(4, 2));
    }
  }

  void _paintDot(
    Canvas canvas,
    _Dot d,
    double radius,
    _Marks mark,
    Paint fill,
    Paint ring,
    Paint outerRing,
  ) {
    const w = _Dot.ringWidth;
    fill.color = d.id == mark.copied ? copiedDot : dot;
    canvas.drawCircle(d.center, radius, fill);
    canvas.drawCircle(d.center, radius + w / 2, ring);
    canvas.drawCircle(d.center, radius + w * 1.5, outerRing);
  }

  /// Shows the ID of [d] near its dot. The ID takes no tap.
  void _paintId(Canvas canvas, Size size, _Dot d, TextStyle font) {
    final painter = _Layout._text(d.id, 10, font);
    final width = painter.width + 6;
    final height = painter.height + 2;
    var left = d.center.dx + _Dot.hoverOuterRadius + 3;
    if (left + width > size.width) {
      left = d.center.dx - _Dot.hoverRadius - 3 - width;
    }
    var top = d.center.dy - _Dot.hoverRadius - 2 - height;
    if (top < 0) top = d.center.dy + _Dot.hoverOuterRadius + 2;
    left = left.clamp(0.0, math.max(0.0, size.width - width));
    top = top.clamp(0.0, math.max(0.0, size.height - height));
    final rect = Rect.fromLTWH(left, top, width, height);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(3)),
      Paint()..color = _tag,
    );
    painter.paint(canvas, rect.topLeft + const Offset(3, 1));
    painter.dispose();
  }

  /// Only a dot (and the screen tag) takes a tap. On a control of the app, a
  /// dot takes a tap only with Option or Alt. Thus a dot never blocks a
  /// control.
  @override
  bool hitTest(Offset position) =>
      layout.value.idAt(
        position,
        hovered: marks.value.hovered,
        overControls: HardwareKeyboard.instance.isAltPressed,
      ) !=
      null;

  @override
  bool shouldRepaint(_DebugLabelsPainter oldDelegate) =>
      oldDelegate.layout != layout || oldDelegate.marks != marks;
}
