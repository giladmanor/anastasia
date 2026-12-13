import 'dart:async';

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
/// after each frame (see [scanDebugLabels]). It paints a light blue tint over
/// each text and a small tag with a unique ID at the top edge. A dark tag in
/// the bottom-left corner gives the class name of the screen.
///
/// Only the tags take taps. A tap on a tag copies its ID to the clipboard,
/// and the tag shows a check mark for about 1 second. All other taps go to
/// the app. When the mode is off, the overlay paints nothing and does not
/// look at the tree.
///
/// A tag never blocks a control of the app (a button, a chip, a cell). The
/// layout puts each tag out of the controls when it can. If a part of a tag
/// is on a control, a tap on that part goes to the control. Option+click
/// (Alt+click) on that part copies the ID.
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
  DebugLabelsSnapshot _snapshot = DebugLabelsSnapshot.empty;
  Size _size = Size.zero;
  TextStyle _font = const TextStyle();
  DebugLabelsController? _controller;
  bool _scanScheduled = false;
  Timer? _copiedTimer;

  /// The result of the last scan. Tests and the screenshot tool read it.
  DebugLabelsSnapshot get snapshot => _snapshot;

  /// True if the overlay paints the labels. Tests read it.
  @visibleForTesting
  bool get active => _active;

  /// The area of the tag with [id] on screen, or null. Tests read it.
  @visibleForTesting
  Rect? chipRect(String id) {
    for (final chip in _layout.value.chips) {
      if (chip.id == id) return chip.rect;
    }
    return null;
  }

  /// The ID that the last tap copied, while the tag shows the check mark.
  @visibleForTesting
  String? get copiedId => _layout.value.copied;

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
        _setLayout(
          _Layout.of(next, _size, _font, copied: _layout.value.copied),
        );
      }
    }
    _scheduleScan();
  }

  void _setLayout(_Layout layout) {
    final old = _layout.value;
    _layout.value = layout;
    if (!identical(old, layout)) old.dispose();
  }

  void _onTapUp(TapUpDetails details) {
    // The hit test already let this tap through (see
    // _DebugLabelsPainter.hitTest), also on a control with Option or Alt.
    final chip = _layout.value.chipAt(
      details.localPosition,
      overControls: true,
    );
    if (chip == null) return;
    Clipboard.setData(ClipboardData(text: chip.id));
    _setLayout(_layout.value.withCopied(chip.id));
    _copiedTimer?.cancel();
    _copiedTimer = Timer(const Duration(seconds: 1), () {
      if (mounted) _setLayout(_layout.value.withCopied(null));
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
    return Stack(
      fit: StackFit.expand,
      alignment: Alignment.topLeft,
      children: [
        KeyedSubtree(key: _rootKey, child: widget.child),
        if (active)
          // Only a tag is a hit (see _DebugLabelsPainter.hitTest). A tap at
          // any other point goes to the app below.
          GestureDetector(
            key: const Key('debugLabelsLayer'),
            behavior: HitTestBehavior.deferToChild,
            onTapUp: _onTapUp,
            child: CustomPaint(painter: _DebugLabelsPainter(_layout)),
          ),
      ],
    );
  }
}

/// One tag on screen.
class _Chip {
  _Chip(this.id, this.rect, this.painter, {this.screen = false});

  /// The ID that a tap copies.
  final String id;
  final Rect rect;

  /// Paints the text of the tag.
  final TextPainter painter;

  /// True for the tag of the screen class.
  final bool screen;
}

/// The places of the tints and the tags.
class _Layout {
  _Layout(
    this.tints,
    this.chips,
    this.font, {
    this.controls = const [],
    this.copied,
  });

  /// The maximum number of overlap checks of one layout (see [_Layout.of]).
  static const int _maxChecks = 200000;

  static final _Layout empty = _Layout(const [], const [], const TextStyle());

  /// The font size of a tag. A neutral tag (numbers, math, names) is a
  /// little smaller, because a grid has many of them.
  static double _fontSize(DebugTag tag) =>
      tag.kind == DebugTagKind.other ? 9 : 10;

  final List<Rect> tints;
  final List<_Chip> chips;
  final TextStyle font;

  /// The controls of the app that take a tap. A tag does not take a tap on
  /// them (see [chipAt]).
  final List<Rect> controls;

  /// The ID of the tag that shows the check mark, or null.
  final String? copied;

  bool _disposed = false;

  /// Places a tag for each text of [snapshot].
  ///
  /// The tag starts at the start edge of the text, above it. If an other tag
  /// or a control of the app is already there, the layout tries the other
  /// edge, then below the text, then farther away. A text in a control (for
  /// example the label of a button) then tries above and below the control.
  /// If no place is free, the tag goes to the first place with no other tag.
  ///
  /// The work of the search has a limit ([_maxChecks] overlap checks for
  /// all the tags). After the limit, each tag goes to its first place with
  /// no search. Thus a screen with very many texts and controls stays fast.
  factory _Layout.of(
    DebugLabelsSnapshot snapshot,
    Size size,
    TextStyle font, {
    String? copied,
  }) {
    final chips = <_Chip>[];
    final placed = <Rect>[];
    final controls = snapshot.controls;
    var checks = 0;
    for (final tag in snapshot.tags) {
      final fontSize = _fontSize(tag);
      var painter = _text(tag.id, fontSize, font);
      final english = tag.english;
      if (english != null && english.isNotEmpty) {
        // The English text shows only if the tag stays as wide as the text.
        final full = _text('${tag.id} · $english', fontSize, font);
        if (full.width <= tag.rect.width) {
          painter.dispose();
          painter = full;
        } else {
          full.dispose();
        }
      }
      final width = painter.width + 6;
      final height = painter.height + 2;
      final r = tag.rect;
      final xs = tag.rtl
          ? [r.right - width, r.left]
          : [r.left, r.right - width];
      final ys = [
        r.top - height + 2,
        r.bottom - 2,
        r.top - 2 * height + 2,
        r.bottom + height - 2,
        r.top - 3 * height + 2,
        r.bottom + 2 * height - 2,
      ];
      final candidates = [
        for (final y in ys)
          for (final x in xs) _clamp(Rect.fromLTWH(x, y, width, height), size),
      ];
      // The smallest control that holds the text, for example its button.
      Rect? host;
      for (final control in controls) {
        if (!control.contains(r.center)) continue;
        if (host == null ||
            control.width * control.height < host.width * host.height) {
          host = control;
        }
      }
      final hostCandidates = host == null
          ? const <Rect>[]
          : [
              for (final y in [host.top - height, host.bottom])
                for (final x in xs)
                  _clamp(Rect.fromLTWH(x, y, width, height), size),
            ];
      bool free(Rect rect) {
        checks += placed.length;
        return !placed.any(rect.overlaps);
      }

      bool clear(Rect rect) {
        if (!free(rect)) return false;
        checks += controls.length;
        return !controls.any(rect.overlaps);
      }

      final chosen = checks > _maxChecks
          ? candidates.first
          : candidates.where(clear).firstOrNull ??
                hostCandidates.where(clear).firstOrNull ??
                candidates.where(free).firstOrNull ??
                candidates.first;
      placed.add(chosen);
      chips.add(_Chip(tag.id, chosen, painter));
    }

    final screen = snapshot.screen;
    if (screen != null) {
      final painter = _text(screen, 11, font);
      final rect = Rect.fromLTWH(
        4,
        size.height - painter.height - 8,
        painter.width + 8,
        painter.height + 4,
      );
      chips.add(_Chip(screen, rect, painter, screen: true));
    }
    return _Layout(
      [for (final tag in snapshot.tags) tag.rect],
      chips,
      font,
      controls: controls,
      copied: copied,
    );
  }

  static Rect _clamp(Rect rect, Size size) {
    final dx = rect.left.clamp(0.0, (size.width - rect.width).clamp(0, 1e9));
    final dy = rect.top.clamp(0.0, (size.height - rect.height).clamp(0, 1e9));
    return Rect.fromLTWH(dx.toDouble(), dy.toDouble(), rect.width, rect.height);
  }

  /// The same layout, with the check mark on the tag [id] (or no check mark).
  _Layout withCopied(String? id) {
    final copy = _Layout(tints, chips, font, controls: controls, copied: id);
    // The new layout owns the text painters now.
    _disposed = true;
    return copy;
  }

  /// The top tag at [position], or null.
  ///
  /// On a control of the app, the result is null: the tap goes to the
  /// control. Give [overControls] true to find the tag there too.
  _Chip? chipAt(Offset position, {bool overControls = false}) {
    if (!overControls && controls.any((c) => c.contains(position))) {
      return null;
    }
    for (final chip in chips.reversed) {
      if (chip.rect.contains(position)) return chip;
    }
    return null;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final chip in chips) {
      chip.painter.dispose();
    }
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
  _DebugLabelsPainter(this.layout) : super(repaint: layout);

  final ValueListenable<_Layout> layout;

  static const Color _tint = Color(0x332196F3);
  static const Color _border = Color(0xAA1E88E5);
  static const Color _chip = Color(0xEE1565C0);
  static const Color _screenChip = Color(0xDD263238);
  static const Color _copiedChip = Color(0xEE2E7D32);

  @override
  void paint(Canvas canvas, Size size) {
    final value = layout.value;
    final fill = Paint()..color = _tint;
    final stroke = Paint()
      ..color = _border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final rect in value.tints) {
      canvas.drawRect(rect, fill);
      canvas.drawRect(rect.deflate(0.5), stroke);
    }
    for (final chip in value.chips) {
      final copied = chip.id == value.copied;
      final color = copied
          ? _copiedChip
          : chip.screen
          ? _screenChip
          : _chip;
      var rect = chip.rect;
      TextPainter? mark;
      if (copied) {
        // The check mark comes before the ID.
        mark = _Layout._text('✓ ', chip.painter.height / 1.15, value.font);
        rect = Rect.fromLTWH(
          rect.left,
          rect.top,
          rect.width + mark.width,
          rect.height,
        );
      }
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(3)),
        Paint()..color = color,
      );
      final inset = chip.screen ? const Offset(4, 2) : const Offset(3, 1);
      var at = rect.topLeft + inset;
      if (mark != null) {
        mark.paint(canvas, at);
        at += Offset(mark.width, 0);
        mark.dispose();
      }
      chip.painter.paint(canvas, at);
    }
  }

  /// Only a tag takes a tap. On a control of the app, a tag takes a tap only
  /// with Option or Alt. Thus a tag never blocks a control.
  @override
  bool hitTest(Offset position) =>
      layout.value.chipAt(
        position,
        overControls: HardwareKeyboard.instance.isAltPressed,
      ) !=
      null;

  @override
  bool shouldRepaint(_DebugLabelsPainter oldDelegate) =>
      oldDelegate.layout != layout;
}
