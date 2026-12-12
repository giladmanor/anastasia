import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../tts/tts_scope.dart';
import '../ui/child_text.dart';
import 'peek_config.dart';
import 'peek_scheduler.dart';
import 'store_catalog.dart';
import 'store_scope.dart';

/// The time between two calls to [PeekScheduler.poll].
const Duration peekPollInterval = Duration(seconds: 1);

/// A layer over a screen where an owned character peeks in from an edge
/// from time to time (brief, section 5.13).
///
/// Put the layer in a `Stack` with `Positioned.fill`. The layer takes no
/// taps, except on the character. The character slides in partly from the
/// left, the right, or the bottom edge, tilted. It stays for some seconds
/// with a small wiggle, then it slides out. When the system asks to reduce
/// the motion, the character fades in and out in place.
///
/// The host tells the layer when it is [busy] (a hint, a star flight, a
/// celebration). The [avoid] rectangles (global positions) are the parts of
/// the screen that the character must never cover, for example the active
/// cell, the equation, and the number pad.
class PeekLayer extends StatefulWidget {
  const PeekLayer({
    super.key,
    required this.characters,
    required this.config,
    this.busy,
    this.avoid,
    this.clock,
    this.random,
  });

  /// The owned characters. Each peek selects one of them at random.
  final List<StoreItem> characters;
  final PeekConfig config;
  final bool Function()? busy;
  final List<Rect> Function()? avoid;

  /// The clock, for tests. If null, the real time.
  final DateTime Function()? clock;
  final Random? random;

  @override
  State<PeekLayer> createState() => _PeekLayerState();
}

class _PeekLayerState extends State<PeekLayer> with TickerProviderStateMixin {
  late PeekScheduler _scheduler;
  late final Random _random = widget.random ?? Random();
  Timer? _timer;
  AnimationController? _controller;
  AnimationController? _bounce;
  PeekPlan? _plan;
  Size _size = Size.zero;
  DateTime? _lastVoice;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _scheduler = PeekScheduler(
      config: widget.config,
      start: _now(),
      random: _random,
    );
    _timer = Timer.periodic(peekPollInterval, (_) => _poll());
  }

  @override
  void didUpdateWidget(PeekLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.config != widget.config) {
      _scheduler = PeekScheduler(
        config: widget.config,
        start: _now(),
        random: _random,
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller?.dispose();
    _bounce?.dispose();
    super.dispose();
  }

  bool get _reduceMotion =>
      MediaQuery.maybeDisableAnimationsOf(context) == true;

  /// The size of the character for the current screen.
  Size get _spriteSize {
    final h = _size.height * widget.config.heightPart;
    return Size(h * 0.85, h);
  }

  void _poll() {
    if (!mounted || _plan != null || _size.isEmpty) return;
    // No peek when a different route covers this screen.
    final route = ModalRoute.of(context);
    final covered = route != null && !route.isCurrent;
    final plan = _scheduler.poll(
      _now(),
      characters: [for (final c in widget.characters) c.id],
      busy: covered || (widget.busy?.call() ?? false),
      fits: _fits,
    );
    if (plan != null) _start(plan);
  }

  /// True if the character at [edge] and [along] covers no avoided part.
  bool _fits(PeekEdge edge, double along) {
    final avoid = widget.avoid?.call() ?? const [];
    if (avoid.isEmpty) return true;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return false;
    final shown = _rectAt(edge, along, 1).inflate(12);
    for (final rect in avoid) {
      final local = box.globalToLocal(rect.topLeft) & rect.size;
      if (local.overlaps(shown)) return false;
    }
    return true;
  }

  /// The rectangle of the character. [inPart] is 0 out of the screen and 1
  /// fully in (the visible part shows).
  Rect _rectAt(PeekEdge edge, double along, double inPart) {
    final s = _spriteSize;
    final visible = widget.config.visiblePart;
    switch (edge) {
      case PeekEdge.left:
        final x = -s.width + s.width * visible * inPart;
        return Offset(x, along * (_size.height - s.height)) & s;
      case PeekEdge.right:
        final x = _size.width - s.width * visible * inPart;
        return Offset(x, along * (_size.height - s.height)) & s;
      case PeekEdge.bottom:
        final y = _size.height - s.height * visible * inPart;
        return Offset(along * (_size.width - s.width), y) & s;
    }
  }

  void _start(PeekPlan plan) {
    final slide = widget.config.slide;
    _controller?.dispose();
    _controller =
        AnimationController(vsync: this, duration: slide * 2 + plan.stay)
          ..addListener(() => setState(() {}))
          ..forward().whenComplete(() {
            if (!mounted) return;
            setState(() => _plan = null);
          });
    setState(() => _plan = plan);
  }

  void _onTap() {
    _bounce ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..addListener(() => setState(() {}));
    _bounce!.forward(from: 0);
    final now = _now();
    final last = _lastVoice;
    if (last == null || now.difference(last) >= widget.config.voiceGap) {
      _lastVoice = now;
      TtsScope.of(context)
          .speak(ChildText.resolve(context, (l10n, g) => l10n.peekGiggle(g)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        _size = box.biggest;
        final plan = _plan;
        final controller = _controller;
        if (plan == null || controller == null) {
          return const SizedBox.expand();
        }
        StoreItem? item;
        for (final c in widget.characters) {
          if (c.id == plan.characterId) item = c;
        }
        if (item == null) return const SizedBox.expand();
        return Stack(children: [_character(plan, item, controller)]);
      },
    );
  }

  Widget _character(
    PeekPlan plan,
    StoreItem item,
    AnimationController controller,
  ) {
    final total = controller.duration!.inMilliseconds;
    final slide = widget.config.slide.inMilliseconds / total;
    final t = controller.value;
    final reduce = _reduceMotion;
    // The phase: in (0 to 1), stay, out (1 to 0).
    double inPart;
    if (t < slide) {
      inPart = Curves.easeOutBack.transform(t / slide);
    } else if (t > 1 - slide) {
      inPart = 1 - Curves.easeInCubic.transform((t - (1 - slide)) / slide);
    } else {
      inPart = 1;
    }
    final stayT = ((t - slide) / (1 - 2 * slide)).clamp(0.0, 1.0);
    final tilt = widget.config.tiltDegrees * pi / 180;
    var angle = switch (plan.edge) {
      PeekEdge.left => tilt,
      PeekEdge.right => -tilt,
      PeekEdge.bottom => plan.along < 0.5 ? tilt * 0.5 : -tilt * 0.5,
    };
    var dy = 0.0;
    if (!reduce) {
      // A small wiggle and bounce while the character stays.
      angle += sin(stayT * pi * 6) * 0.06 * sin(stayT * pi);
      dy = -sin(stayT * pi * 4).abs() * 6 * sin(stayT * pi);
    }
    final bounce = _bounce?.value ?? 0;
    final scale = 1 + 0.15 * sin(bounce * pi);
    final rect = _rectAt(plan.edge, plan.along, reduce ? 1 : inPart);
    final opacity = reduce ? inPart.clamp(0.0, 1.0) : 1.0;
    // The pivot is the edge of the screen, so the tilt leans into the
    // screen.
    final alignment = switch (plan.edge) {
      PeekEdge.left => Alignment.centerLeft,
      PeekEdge.right => Alignment.centerRight,
      PeekEdge.bottom => Alignment.bottomCenter,
    };
    return Positioned.fromRect(
      rect: rect.translate(0, dy),
      child: Opacity(
        opacity: opacity,
        child: Transform.rotate(
          angle: angle,
          alignment: alignment,
          child: Transform.scale(
            scale: scale,
            child: GestureDetector(
              key: const Key('peekCharacter'),
              behavior: HitTestBehavior.opaque,
              onTap: _onTap,
              child: RepaintBoundary(
                child: Image.asset(
                  item.image,
                  key: Key('peek_${item.id}'),
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A [PeekLayer] for the owned characters of the active profile.
///
/// The widget gets the catalog and the peek settings from [StoreScope].
/// While they load, or if the child owns no character, there is no layer.
class OwnedCharacterPeek extends StatelessWidget {
  const OwnedCharacterPeek({
    super.key,
    required this.owned,
    this.busy,
    this.avoid,
    this.clock,
  });

  /// The IDs of the owned items (all types). The layer uses the characters.
  final List<String> owned;
  final bool Function()? busy;
  final List<Rect> Function()? avoid;
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    final data = StoreScope.of(context);
    return FutureBuilder<(StoreCatalog, PeekConfig)>(
      future: _load(data),
      builder: (context, snapshot) {
        final loaded = snapshot.data;
        if (loaded == null) return const SizedBox.expand();
        final characters = [
          for (final item in loaded.$1.ofType(StoreItemType.character))
            if (owned.contains(item.id)) item,
        ];
        if (characters.isEmpty) return const SizedBox.expand();
        return PeekLayer(
          characters: characters,
          config: loaded.$2,
          busy: busy,
          avoid: avoid,
          clock: clock,
        );
      },
    );
  }

  static final Expando<Future<(StoreCatalog, PeekConfig)>> _cache = Expando();

  /// One future for each [StoreData], so a new build does not load again.
  static Future<(StoreCatalog, PeekConfig)> _load(StoreData data) =>
      _cache[data] ??= _both(data);

  static Future<(StoreCatalog, PeekConfig)> _both(StoreData data) async =>
      (await data.catalog, await data.peek);
}
