import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'debug_label_map.dart';
import 'repo_widget_names.dart';

/// The kind of the source of a text on screen.
enum DebugTagKind {
  /// A text from the ARB files. The source is the ARB key.
  arb,

  /// A text from a YAML data file. The source is `<file>:<path>`.
  data,

  /// Other text (numbers, math, names). The source is `text` or `input`.
  other,
}

/// A text on screen with its tag ID.
@immutable
class DebugTag {
  const DebugTag({
    required this.id,
    required this.rect,
    required this.kind,
    this.text = '',
    this.english,
    this.rtl = false,
  });

  /// The text on screen.
  final String text;

  /// The ID of the tag, unique on the screen. See [scanDebugLabels].
  final String id;

  /// The visible area of the text, in the coordinates of the overlay.
  final Rect rect;

  final DebugTagKind kind;

  /// A short English form of an ARB text, or null.
  final String? english;

  /// True if the text is right-to-left.
  final bool rtl;

  @override
  bool operator ==(Object other) =>
      other is DebugTag &&
      other.id == id &&
      other.rect == rect &&
      other.kind == kind &&
      other.text == text &&
      other.english == english &&
      other.rtl == rtl;

  @override
  int get hashCode => Object.hash(id, rect, kind, text, english, rtl);
}

/// The result of one scan of the tree.
@immutable
class DebugLabelsSnapshot {
  const DebugLabelsSnapshot(this.tags, this.screen, [this.controls = const []]);

  static const DebugLabelsSnapshot empty = DebugLabelsSnapshot([], null);

  /// The tags of the visible texts.
  final List<DebugTag> tags;

  /// The class name of the top screen, or null.
  final String? screen;

  /// The visible areas of the controls of the app that take a tap (buttons,
  /// chips, cells, keys). A tag must not block them.
  final List<Rect> controls;

  @override
  bool operator ==(Object other) =>
      other is DebugLabelsSnapshot &&
      other.screen == screen &&
      listEquals(other.tags, tags) &&
      listEquals(other.controls, controls);

  @override
  int get hashCode =>
      Object.hash(screen, Object.hashAll(tags), Object.hashAll(controls));
}

/// The part of a tag ID that comes from the ancestors of a text.
class _Context {
  const _Context(this.scope, {this.anchor, this.key, this.fixed = false});

  /// The screen class (a name that ends in `Screen`), a dialog class, the
  /// first widget class of this repository in a route, or `App`.
  final String scope;

  /// True if the scope is a screen class or a dialog class. A deeper widget
  /// class then does not replace it.
  final bool fixed;

  /// The nearest widget class of this repository below the scope.
  final String? anchor;

  /// The nearest `ValueKey<String>` below the scope.
  final String? key;

  String prefix() {
    final parts = [scope];
    if (anchor != null || key != null) {
      parts.add('${anchor ?? ''}${key == null ? '' : '[$key]'}');
    }
    return parts.join('/');
  }
}

/// Finds the visible texts below [root] and gives each one a unique ID.
///
/// [rootBox] is the render object of [root]. The rectangles are in its
/// coordinates. The scan skips a part of the tree that does not paint: an
/// offstage route of a `Navigator`, an `Offstage`, an opacity of zero, and
/// the area out of a clip. A text behind a modal barrier (for example
/// behind a dialog) or behind a colored layer over the full screen gets no
/// tag.
///
/// The ID is `<scope>/<anchor>/<source>`:
///
/// - `<scope>`: the nearest screen class (a name that ends in `Screen`), or
///   a dialog class (for example `AlertDialog`). In a route with no screen
///   class, the first widget class of this repository (for example
///   `InstrumentPicker`). Else `App`.
/// - `<anchor>`: the nearest widget class of this repository below the
///   scope, then the nearest `ValueKey<String>` in brackets, for example
///   `ModuleTile[musicModule_pitch]`. If there is neither, the ID has no
///   anchor.
/// - `<source>`: the ARB key, the YAML file and path
///   (`modules.yaml:pitch.name`), `text` for other text, or `input` for the
///   text in a text field.
///
/// If two texts get the same ID, each gets an index in the reading order,
/// for example `#2`.
///
/// The scan also finds the visible controls that take a tap (see
/// [DebugLabelsSnapshot.controls]).
DebugLabelsSnapshot scanDebugLabels(
  Element root,
  RenderBox rootBox,
  DebugLabelMap map,
) {
  final found = <_Found>[];
  final screens = <String>[];
  final controls = <Rect>[];
  var coverIndex = 0;
  var coverControls = 0;
  // A control that covers a large part of the screen (for example the
  // pointer listener of the Navigator) is not a button.
  final maxControlArea = 0.25 * rootBox.size.width * rootBox.size.height;

  void visit(
    Element element,
    RenderObject? renderParent,
    Rect clip,
    _Context context,
    bool inControl,
  ) {
    var parent = renderParent;
    var visibleClip = clip;
    var here = context;
    // True until the scan finds the render box of a control widget.
    var control = inControl || _isControl(element.widget);

    final widget = element.widget;
    final scope = _scopeName(widget);
    final name = _className(widget);
    if (scope != null) {
      if (scope.endsWith('Screen') && !context.fixed) screens.add(scope);
      here = _Context(scope, fixed: true);
    } else if (context.scope == 'App' &&
        repoWidgetNames.contains(name) &&
        !name.startsWith('_') &&
        !_notScopes.contains(name)) {
      // A route with no screen class (for example the instrument picker):
      // its first widget class of this repository is the scope.
      screens.add(name);
      here = _Context(name);
    } else {
      final key = widget.key;
      final anchor =
          repoWidgetNames.contains(name) && !_notAnchors.contains(name);
      if (anchor || key is ValueKey<String>) {
        here = _Context(
          here.scope,
          anchor: anchor ? name : here.anchor,
          key: key is ValueKey<String> ? key.value : here.key,
          fixed: here.fixed,
        );
      }
    }

    if (element is RenderObjectElement) {
      final object = element.renderObject;
      if (!object.attached) return;
      if (renderParent != null) {
        RenderObject child = object;
        while (!identical(child, renderParent) && !identical(child, rootBox)) {
          final up = child.parent;
          if (up == null) break;
          if (!_paintsChild(up, child)) return;
          final paintClip = up.describeApproximatePaintClip(child);
          if (paintClip != null) {
            visibleClip = visibleClip.intersect(
              MatrixUtils.transformRect(up.getTransformTo(rootBox), paintClip),
            );
            if (visibleClip.isEmpty) return;
          }
          child = up;
        }
      }
      parent = object;
      if (control && object is RenderBox) {
        control = false;
        if (object.hasSize) {
          final rect = MatrixUtils.transformRect(
            object.getTransformTo(rootBox),
            Offset.zero & object.size,
          ).intersect(visibleClip);
          if (!rect.isEmpty && rect.width * rect.height <= maxControlArea) {
            controls.add(rect);
          }
        }
      }
      final text = _textOf(object);
      if (text != null && object is RenderBox && object.hasSize) {
        final rect = MatrixUtils.transformRect(
          object.getTransformTo(rootBox),
          object is RenderParagraph
              ? _textRect(object)
              : Offset.zero & object.size,
        ).intersect(visibleClip);
        if (!rect.isEmpty) {
          final label = map.lookup(text);
          final DebugTagKind kind;
          final String source;
          if (label == null) {
            kind = DebugTagKind.other;
            source = object is RenderEditable ? 'input' : 'text';
          } else {
            kind = label.source.contains(':')
                ? DebugTagKind.data
                : DebugTagKind.arb;
            source = label.source;
          }
          found.add(
            _Found(
              '${here.prefix()}/$source',
              text,
              rect,
              kind,
              label?.english,
              _isRtl(object),
            ),
          );
        }
      }
    }

    // The scan visits the tree in paint order. A cover paints over each text
    // that the scan found before it.
    if (_isCover(widget, element.renderObject, rootBox)) {
      coverIndex = found.length;
      coverControls = controls.length;
    }

    element.visitChildren(
      (child) => visit(child, parent, visibleClip, here, control),
    );
  }

  visit(root, null, Offset.zero & rootBox.size, const _Context('App'), false);

  // The texts and the controls behind the last cover (a modal barrier, or a
  // colored layer over the full screen) are hidden. They get no tag.
  found.removeRange(0, coverIndex);
  controls.removeRange(0, coverControls);

  // Give an index to each ID that shows more than one time.
  final groups = <String, List<_Found>>{};
  for (final item in found) {
    groups.putIfAbsent(item.id, () => []).add(item);
  }
  final ids = <_Found, String>{};
  groups.forEach((id, items) {
    if (items.length == 1) {
      ids[items.single] = id;
      return;
    }
    final sorted = [...items]..sort(_readingOrder);
    for (var i = 0; i < sorted.length; i++) {
      ids[sorted[i]] = '$id#${i + 1}';
    }
  });
  final tags = [
    for (final item in found)
      DebugTag(
        id: ids[item]!,
        rect: item.rect,
        kind: item.kind,
        text: item.text,
        english: item.english,
        rtl: item.rtl,
      ),
  ];
  // The top route is the last in the overlay of the Navigator.
  return DebugLabelsSnapshot(
    tags,
    screens.isEmpty ? null : screens.last,
    controls,
  );
}

/// True if [widget] makes its child a control that takes a tap: a gesture
/// detector with a tap, a double tap, or a long press (for example a
/// `GestureDetector`, an `InkWell`, or an `IconButton`), or a `Listener`
/// that acts on the pointer down or up. A detector with only a drag (for
/// example a list that scrolls) is not a control.
bool _isControl(Widget widget) {
  if (widget is RawGestureDetector) {
    return widget.gestures.keys.any(
      (type) =>
          type == TapGestureRecognizer ||
          type == DoubleTapGestureRecognizer ||
          type == LongPressGestureRecognizer,
    );
  }
  if (widget is Listener) {
    return widget.onPointerDown != null || widget.onPointerUp != null;
  }
  return false;
}

class _Found {
  _Found(this.id, this.text, this.rect, this.kind, this.english, this.rtl);

  final String id;
  final String text;
  final Rect rect;
  final DebugTagKind kind;
  final String? english;
  final bool rtl;
}

/// The widget classes of this repository that wrap each route. They are not
/// the scope of a route.
const Set<String> _notScopes = {'FeltBackground'};

/// The widget classes of this repository that are not an anchor. They show
/// a text or a decoration in many places, so a nearer class (for example
/// `ModuleTile`) is a better anchor.
const Set<String> _notAnchors = {
  'ChildText',
  'FeltBackground',
  'FeltButton',
  'Stitched',
  'TickAnimation',
};

/// The reading order: from the top, then from the start of the line.
int _readingOrder(_Found a, _Found b) {
  final row = (a.rect.top / 8).round().compareTo((b.rect.top / 8).round());
  if (row != 0) return row;
  return a.rtl
      ? b.rect.right.compareTo(a.rect.right)
      : a.rect.left.compareTo(b.rect.left);
}

/// The text of a render object, or null if it shows no text to tag.
String? _textOf(RenderObject object) {
  final String text;
  if (object is RenderParagraph) {
    text = object.text.toPlainText(includeSemanticsLabels: false);
  } else if (object is RenderEditable) {
    text = object.text?.toPlainText(includeSemanticsLabels: false) ?? '';
  } else {
    return null;
  }
  final clean = text.replaceAll('￼', '').trim();
  if (clean.isEmpty) return null;
  // An icon is a glyph in a Private Use Area. It is not a text.
  bool icon(int r) => (r >= 0xE000 && r <= 0xF8FF) || r >= 0xF0000;
  if (clean.runes.every(icon)) return null;
  return clean;
}

bool _isRtl(RenderObject object) => switch (object) {
  RenderParagraph() => object.textDirection == TextDirection.rtl,
  RenderEditable() => object.textDirection == TextDirection.rtl,
  _ => false,
};

/// True if [widget] covers the full screen: a modal barrier (for example
/// the barrier of a dialog), or a colored layer (for example the dim layer
/// of the hint intro).
bool _isCover(Widget widget, RenderObject? object, RenderBox rootBox) {
  if (widget is! ModalBarrier && widget is! ColoredBox) return false;
  if (widget is ColoredBox && widget.color.a == 0) return false;
  if (object is! RenderBox || !object.hasSize) return false;
  final area = object.size.width * object.size.height;
  return area >= 0.9 * rootBox.size.width * rootBox.size.height;
}

/// The name of a screen or a dialog class, or null.
String? _scopeName(Widget widget) {
  if (widget is AlertDialog ||
      widget is Dialog ||
      widget is SimpleDialog ||
      widget is BottomSheet) {
    return _className(widget);
  }
  final name = _className(widget);
  // Only a screen of this repository. The framework has classes that end in
  // `Screen` too (for example `DisplayFeatureSubScreen`).
  if (!name.endsWith('Screen') || !repoWidgetNames.contains(name)) {
    return null;
  }
  return name;
}

/// The class name of a widget, with no type arguments.
String _className(Widget widget) {
  final name = widget.runtimeType.toString();
  final generic = name.indexOf('<');
  return generic >= 0 ? name.substring(0, generic) : name;
}

/// True if [parent] paints [child].
///
/// The `Overlay` of a `Navigator` does not paint its offstage children (the
/// routes below an opaque route), but its `paintsChild` is always true. Its
/// semantics visit only the onstage children, so the scan uses them.
bool _paintsChild(RenderObject parent, RenderObject child) {
  if (!parent.paintsChild(child)) return false;
  if (parent.runtimeType.toString() == '_RenderTheater') {
    var onstage = false;
    parent.visitChildrenForSemantics((c) {
      if (identical(c, child)) onstage = true;
    });
    return onstage;
  }
  return true;
}

/// The area of the glyphs of [paragraph], in its own coordinates.
Rect _textRect(RenderParagraph paragraph) {
  final length = paragraph.text.toPlainText().length;
  final boxes = paragraph.getBoxesForSelection(
    TextSelection(baseOffset: 0, extentOffset: length),
  );
  if (boxes.isEmpty) return Offset.zero & paragraph.size;
  return boxes
      .map((box) => box.toRect())
      .reduce((a, b) => a.expandToInclude(b))
      .intersect(Offset.zero & paragraph.size);
}
