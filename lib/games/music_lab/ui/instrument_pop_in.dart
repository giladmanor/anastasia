import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/theme.dart';
import '../logic/instrument_library.dart';

/// The picture of an instrument and the color of its felt card.
@immutable
class InstrumentLook {
  const InstrumentLook({
    required this.id,
    required this.image,
    required this.color,
    required this.name,
  });

  /// The look of [instrument] (the color of its family).
  factory InstrumentLook.of(InstrumentLibrary library, Instrument instrument) =>
      InstrumentLook(
        id: instrument.id,
        image: instrument.image,
        color: library.family(instrument.familyId)?.color ?? 0xFFFFFFFF,
        name: instrument.name,
      );

  /// The look of the drum kit, or null if the data has no drums.
  static InstrumentLook? drums(InstrumentLibrary library) {
    final drums = library.drums;
    if (drums == null) return null;
    return InstrumentLook(
      id: drums.id,
      image: drums.image,
      color: drums.color,
      name: drums.name,
    );
  }

  final String id;

  /// The asset path of the picture.
  final String image;

  /// The color of the felt card (ARGB).
  final int color;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is InstrumentLook && other.id == id && other.image == image;

  @override
  int get hashCode => Object.hash(id, image);
}

/// The picture of an instrument on a felt card in the color of its family.
class InstrumentCard extends StatelessWidget {
  const InstrumentCard({super.key, required this.look, this.size = 140});

  final InstrumentLook look;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stitched(
        color: Color(look.color),
        elevation: 2.5,
        borderRadius: BorderRadius.circular(size * 0.16),
        padding: EdgeInsets.all(size * 0.1),
        child: Image.asset(
          look.image,
          fit: BoxFit.contain,
          // A missing file shows an empty card, not an error.
          errorBuilder: (_, _, _) => const SizedBox.expand(),
        ),
      ),
    );
  }
}

/// Tells the [InstrumentPopIn] layer which instrument sounds now.
///
/// Call [sound] each time a note starts. The picture comes in once and
/// stays while the notes continue. It goes back [linger] after the end of
/// the last note.
class InstrumentPopInController extends ChangeNotifier {
  InstrumentPopInController({this.linger = const Duration(milliseconds: 700)});

  final Duration linger;
  InstrumentLook? _look;
  bool _visible = false;
  Timer? _hide;
  bool _disposed = false;

  /// The picture that shows now (or that goes back now).
  InstrumentLook? get look => _look;

  /// True while the picture is in view.
  bool get visible => _visible;

  /// A note of [look] starts now and sounds for [length].
  void sound(InstrumentLook look, Duration length) {
    if (_disposed) return;
    final changed = !_visible || _look != look;
    _look = look;
    _visible = true;
    _hide?.cancel();
    _hide = Timer(length + linger, () {
      _visible = false;
      if (!_disposed) notifyListeners();
    });
    if (changed) notifyListeners();
  }

  /// Shows [look] for [time] with no sound (for example after the child
  /// changes the instrument).
  void show(
    InstrumentLook look, {
    Duration time = const Duration(seconds: 1),
  }) => sound(look, time);

  /// Hides the picture at once.
  void hide() {
    _hide?.cancel();
    if (!_visible) return;
    _visible = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _hide?.cancel();
    super.dispose();
  }
}

/// The corner of the screen where the picture of the instrument shows.
enum InstrumentPopInEdge {
  /// The top left corner, below the app bar. This corner is free on most
  /// screens of the music lab.
  top,

  /// The bottom left corner. 15% of the card is below the edge of the
  /// screen. A screen that uses it keeps this corner free.
  bottom,
}

/// A layer over a screen where the picture of the instrument that sounds
/// pops in from the left edge, a little tilted, like the peeking character
/// of the store. Then it goes back.
///
/// By default the card is in the top left corner: the controls of the music
/// lab are in the center and in the bottom row. A screen with controls in
/// that corner (the beat grid) gives [InstrumentPopInEdge.bottom].
///
/// Put the layer in a `Stack` with `Positioned.fill`. It takes no taps.
/// When the system asks to reduce the motion, the picture shows and hides
/// in place, with no movement.
class InstrumentPopIn extends StatelessWidget {
  const InstrumentPopIn({
    super.key,
    required this.controller,
    this.size = defaultSize,
    this.edge = InstrumentPopInEdge.top,
  });

  /// The side of the card: 240, two times the first size (120).
  static const double defaultSize = 240;

  /// The width of the card in view, from the left edge of the screen, with
  /// the tilt. A screen can keep this width free.
  static const double visibleWidth = defaultSize * 0.92;

  final InstrumentPopInController controller;
  final double size;
  final InstrumentPopInEdge edge;

  static const Duration slide = Duration(milliseconds: 260);

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;
    return IgnorePointer(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final look = controller.look;
          if (look == null) return const SizedBox.expand();
          final visible = controller.visible;
          return Stack(
            children: [
              AnimatedPositioned(
                key: const Key('instrumentPopIn'),
                duration: reduceMotion ? Duration.zero : slide,
                curve: visible ? Curves.easeOutBack : Curves.easeIn,
                // In view, 85% of the card shows. Out of view, none.
                left: visible ? -size * 0.15 : -size * 1.2,
                // At the top, a small gap below the app bar. At the bottom,
                // 15% of the card is below the edge, as at the left edge.
                top: edge == InstrumentPopInEdge.top ? 16 : null,
                bottom: edge == InstrumentPopInEdge.bottom
                    ? -size * 0.15
                    : null,
                child: Visibility(
                  // With reduce motion, the card only shows or hides.
                  visible: visible || !reduceMotion,
                  child: Transform.rotate(
                    angle: -0.1,
                    child: InstrumentCard(
                      key: ValueKey('instrumentPopIn_${look.id}'),
                      look: look,
                      size: size,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
