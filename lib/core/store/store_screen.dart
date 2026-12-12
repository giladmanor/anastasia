import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../audio/audio_scope.dart';
import '../audio/sound_effects.dart';
import '../events/game_event_scope.dart';
import '../events/game_events.dart';
import '../profiles/profile.dart';
import '../progress/profile_progress.dart';
import '../progress/progress_scope.dart';
import '../theme/theme.dart';
import '../tts/tts_scope.dart';
import '../ui/child_text.dart';
import '../ui/chubby_star.dart';
import '../ui/star_flight.dart';
import 'store_catalog.dart';
import 'store_rules.dart';
import 'store_scope.dart';

/// The types of the store events (brief, section 8.4).
abstract final class StoreEventType {
  static const String storeOpen = 'store_open';
  static const String itemBought = 'item_bought';
}

/// The game ID of the store events.
const String storeEventSource = 'store';

/// The most stars that fly from the counter to an item after a purchase.
const int _maxFlyingStars = 6;

/// The star store ("חנות הכוכבים", brief, section 5.12).
///
/// The child spends stars on the items of the catalog. The screen shows a
/// grid of item cards. Each card has one of the states of [StoreItemState].
/// A tap on an item that the child can buy opens a confirm dialog. After
/// the purchase, stars fly from the balance into the item, the card bounces,
/// and the voice speaks a line.
///
/// The game gives its own [progress] and [onSave], so the game and the store
/// change the same progress object. If [progress] is null, the screen loads
/// the progress of the active profile and saves it in the repository.
class StoreScreen extends StatefulWidget {
  const StoreScreen({
    super.key,
    this.progress,
    this.onSave,
    required this.source,
  });

  final ProfileProgress? progress;
  final void Function(ProfileProgress progress)? onSave;

  /// The screen that opened the store (`home` or the game ID), for the
  /// `store_open` event.
  final String source;

  @override
  State<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends State<StoreScreen>
    with TickerProviderStateMixin {
  Future<(StoreCatalog, ProfileProgress)>? _loading;
  late final StarFlights _flights = StarFlights(this);
  final GlobalKey _balanceStarKey = GlobalKey(debugLabel: 'balanceStar');
  final Map<String, GlobalKey> _cardKeys = {};

  /// The stars in the air. The balance shows the new value at once, and the
  /// stars fly from it into the item.
  int _inFlight = 0;

  /// A new value bumps the card of [_celebrated].
  int _celebrationTick = 0;
  String? _celebrated;
  bool _opened = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loading ??= _load();
  }

  Future<(StoreCatalog, ProfileProgress)> _load() async {
    final store = StoreScope.of(context);
    final repository = ProgressScope.of(context);
    final profileId = ProfileScope.of(context).id;
    final catalog = await store.catalog;
    final progress = widget.progress ?? await repository.load(profileId);
    return (catalog, progress);
  }

  @override
  void dispose() {
    _flights.dispose();
    super.dispose();
  }

  void _save(ProfileProgress progress) {
    final onSave = widget.onSave;
    if (onSave != null) {
      onSave(progress);
    } else {
      ProgressScope.of(context).save(progress);
    }
  }

  void _emit(String type, Map<String, Object?> data) {
    GameEventScope.maybeOf(context)?.emit(
      GameEvent(
        type: type,
        gameId: storeEventSource,
        profileId: ProfileScope.of(context).id,
        data: data,
      ),
    );
  }

  void _speak(GenderedString line) =>
      TtsScope.of(context).speak(ChildText.resolve(context, line));

  void _onOpened(ProfileProgress progress) {
    if (_opened) return;
    _opened = true;
    _emit(StoreEventType.storeOpen, {
      'source': widget.source,
      'balance': progress.starBalance,
      'owned': progress.owned.length,
    });
    _speak((l10n, g) => l10n.storeIntro(g));
  }

  Future<void> _onTap(StoreItem item, ProfileProgress progress) async {
    final rules = StoreRules(progress);
    switch (rules.stateOf(item)) {
      case StoreItemState.owned:
        _speak((l10n, g) => l10n.storeOwnedLine(g, item.name));
      case StoreItemState.needMoreStars:
        _speak(
          (l10n, g) =>
              l10n.storeNeedMoreLine(g, rules.missingStars(item), item.name),
        );
      case StoreItemState.affordable:
        await _confirmAndBuy(item, progress);
    }
  }

  Future<void> _confirmAndBuy(StoreItem item, ProfileProgress progress) async {
    _speak((l10n, g) => l10n.storeBuyQuestion(g, item.name, item.price));
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => _BuyDialog(item: item),
    );
    if (yes != true || !mounted) return;
    final rules = StoreRules(progress);
    if (rules.buy(item) != PurchaseResult.bought) return;
    _save(progress);
    _emit(StoreEventType.itemBought, {
      'item': item.id,
      'type': item.type.name,
      'price': item.price,
      'balance': progress.starBalance,
    });
    setState(() {});
    _flyStars(item);
  }

  /// Flies some stars from the balance into the card of [item]. When the
  /// last star arrives, the card celebrates and the voice speaks. When the
  /// system asks to reduce the motion, there is no flight.
  void _flyStars(StoreItem item) {
    RenderBox? boxOf(GlobalKey? key) {
      final box = key?.currentContext?.findRenderObject();
      return box is RenderBox && box.attached && box.hasSize ? box : null;
    }

    final from = boxOf(_balanceStarKey);
    final to = boxOf(_cardKeys[item.id]);
    final overlay = Overlay.maybeOf(context);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;
    if (reduceMotion || from == null || to == null || overlay == null) {
      _celebrate(item);
      return;
    }
    Rect rectOf(RenderBox box) => box.localToGlobal(Offset.zero) & box.size;
    final target = Rect.fromCenter(
      center: rectOf(to).center,
      width: 64,
      height: 64,
    );
    final count = min(item.price, _maxFlyingStars);
    for (var i = 0; i < count; i++) {
      Future.delayed(Duration(milliseconds: 90 * i), () {
        if (!mounted) return;
        setState(() => _inFlight++);
        _flights.launch(
          overlay: overlay,
          // The stars fly from the counter into the item: the reverse of
          // the flight in the game.
          from: rectOf(from),
          to: target,
          onArrive: () {
            if (!mounted) return;
            setState(() => _inFlight--);
            if (_inFlight == 0) _celebrate(item);
          },
        );
      });
    }
  }

  void _celebrate(StoreItem item) {
    if (!mounted) return;
    AudioScope.of(context).play(SoundEffect.gridComplete);
    setState(() {
      _celebrated = item.id;
      _celebrationTick++;
    });
    _speak((l10n, g) => l10n.storeBoughtLine(g, item.name));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<(StoreCatalog, ProfileProgress)>(
      future: _loading,
      builder: (context, snapshot) {
        final data = snapshot.data;
        if (data != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _onOpened(data.$2);
          });
        }
        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.storeTitle, key: const Key('storeTitle')),
            actions: [
              if (data != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 16),
                  child: StoreBalanceChip(
                    balance: data.$2.starBalance,
                    starKey: _balanceStarKey,
                  ),
                ),
            ],
          ),
          body: data != null
              ? _grid(data.$1, data.$2)
              : Center(
                  child: snapshot.hasError
                      ? Text(l10n.storeError)
                      : const CircularProgressIndicator(),
                ),
        );
      },
    );
  }

  Widget _grid(StoreCatalog catalog, ProfileProgress progress) {
    final rules = StoreRules(progress);
    final items = catalog.items;
    return LayoutBuilder(
      builder: (context, box) {
        // About 4 cards in a row on the tablet, at least 2 in a small window.
        // The cards of two rows fit on the screen, so the child sees most
        // items with no scroll.
        const spacing = 24.0;
        const pad = EdgeInsets.fromLTRB(32, 16, 32, 24);
        final columns = (box.maxWidth / 300).floor().clamp(2, 5);
        final rows = min(2, (items.length / columns).ceil());
        final width =
            (box.maxWidth - pad.horizontal - spacing * (columns - 1)) / columns;
        final height =
            (box.maxHeight - pad.vertical - spacing * (rows - 1)) / rows;
        final ratio = (width / height).clamp(0.62, 1.1);
        return GridView.builder(
          padding: pad,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: spacing,
            crossAxisSpacing: spacing,
            childAspectRatio: ratio,
          ),
          itemCount: items.length,
          itemBuilder: (context, i) {
            final item = items[i];
            return StoreItemCard(
              key: _cardKeys.putIfAbsent(item.id, GlobalKey.new),
              item: item,
              state: rules.stateOf(item),
              missingStars: rules.missingStars(item),
              celebrationTick: _celebrated == item.id ? _celebrationTick : 0,
              onTap: () => _onTap(item, progress),
            );
          },
        );
      },
    );
  }
}

/// The star balance in the app bar of the store.
class StoreBalanceChip extends StatelessWidget {
  const StoreBalanceChip({super.key, required this.balance, this.starKey});

  final int balance;
  final GlobalKey? starKey;

  @override
  Widget build(BuildContext context) {
    return Stitched(
      key: const Key('storeBalanceChip'),
      color: Theme.of(context).colorScheme.surface,
      surface: StitchSurface.small,
      borderRadius: BorderRadius.circular(20),
      elevation: 1.5,
      padding: const EdgeInsetsDirectional.fromSTEB(8, 2, 16, 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ChubbyStar(key: starKey, size: 44),
          const SizedBox(width: 6),
          Text(
            '$balance',
            key: const Key('storeBalance'),
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

/// One card of the store: the sprite, the name, and the price or the state.
class StoreItemCard extends StatelessWidget {
  const StoreItemCard({
    super.key,
    required this.item,
    required this.state,
    required this.missingStars,
    required this.onTap,
    this.celebrationTick = 0,
  });

  final StoreItem item;
  final StoreItemState state;
  final int missingStars;
  final VoidCallback onTap;

  /// A new value (not 0) bumps the card and shows sparkles.
  final int celebrationTick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final owned = state == StoreItemState.owned;
    final dim = state == StoreItemState.needMoreStars;
    final textStyle = theme.textTheme.titleLarge?.copyWith(
      fontWeight: FontWeight.w700,
    );
    final card = Stitched(
      color: owned ? scheme.primaryContainer : scheme.surface,
      surface: owned ? StitchSurface.light : StitchSurface.small,
      elevation: dim ? 0.5 : 2,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      child: Column(
        children: [
          Expanded(
            child: Opacity(
              // Gently dimmed: the child can still see the character well.
              opacity: dim ? 0.55 : 1,
              child: Image.asset(
                item.image,
                key: Key('storeImage_${item.id}'),
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
                errorBuilder: (context, error, stack) =>
                    const Icon(Icons.image_not_supported, size: 64),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(item.name, style: textStyle, textAlign: TextAlign.center),
          const SizedBox(height: 4),
          SizedBox(height: 44, child: Center(child: _label(context))),
        ],
      ),
    );
    return Semantics(
      button: true,
      label: item.name,
      child: GestureDetector(
        key: Key('storeItem_${item.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: _Celebrating(tick: celebrationTick, child: card),
      ),
    );
  }

  Widget _label(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
    );
    switch (state) {
      case StoreItemState.owned:
        return Row(
          key: Key('storeOwned_${item.id}'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.favorite_rounded, color: theme.colorScheme.primary),
            const SizedBox(width: 6),
            ChildText((l10n, g) => l10n.storeOwned(g), style: style),
          ],
        );
      case StoreItemState.needMoreStars:
        return Row(
          key: Key('storeNeedMore_${item.id}'),
          mainAxisSize: MainAxisSize.min,
          children: [
            const ChubbyStar(size: 30),
            const SizedBox(width: 4),
            Flexible(
              child: ChildText(
                (l10n, g) => l10n.storeNeedMore(g, missingStars),
                style: style?.copyWith(color: theme.colorScheme.onSurface),
              ),
            ),
          ],
        );
      case StoreItemState.affordable:
        return Row(
          key: Key('storePrice_${item.id}'),
          mainAxisSize: MainAxisSize.min,
          children: [
            const ChubbyStar(size: 38),
            const SizedBox(width: 6),
            Text('${item.price}', style: theme.textTheme.headlineSmall),
          ],
        );
    }
  }
}

/// A short bounce with sparkles (about 0.9 seconds) when [tick] changes.
/// When the system asks to reduce the motion, the card does not move.
class _Celebrating extends StatelessWidget {
  const _Celebrating({required this.tick, required this.child});

  final int tick;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (tick == 0 || MediaQuery.maybeDisableAnimationsOf(context) == true) {
      return child;
    }
    return TweenAnimationBuilder<double>(
      key: ValueKey(tick),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 900),
      child: child,
      builder: (context, t, child) => Stack(
        clipBehavior: Clip.none,
        children: [
          Transform.scale(
            scale: 1 + 0.12 * sin(t * pi * 2) * (1 - t),
            child: child,
          ),
          if (t < 1)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _SparklePainter(t)),
              ),
            ),
        ],
      ),
    );
  }
}

/// Small golden sparkles that fly out of the card and fade.
class _SparklePainter extends CustomPainter {
  _SparklePainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final paint = Paint()
      ..color = const Color(0xFFF6C453).withValues(alpha: 1 - t);
    for (var i = 0; i < 10; i++) {
      final angle = i * pi / 5;
      final r = size.shortestSide * (0.25 + 0.45 * t);
      final p = center + Offset(cos(angle), sin(angle)) * r;
      canvas.drawCircle(p, 7 * (1 - t) + 2, paint);
    }
  }

  @override
  bool shouldRepaint(_SparklePainter oldDelegate) => oldDelegate.t != t;
}

/// The in-app confirm dialog of a purchase.
class _BuyDialog extends StatelessWidget {
  const _BuyDialog({required this.item});

  final StoreItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Stitched(
          key: const Key('storeBuyDialog'),
          color: theme.colorScheme.surface,
          elevation: 3,
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 220,
                child: Image.asset(item.image, fit: BoxFit.contain),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: ChildText(
                      (l10n, g) =>
                          l10n.storeBuyQuestion(g, item.name, item.price),
                      style: theme.textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const ChubbyStar(size: 40),
                ],
              ),
              const SizedBox(height: 24),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 24,
                runSpacing: 16,
                children: [
                  SizedBox(
                    height: 72,
                    child: FilledButton(
                      key: const Key('storeBuyYes'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        textStyle: theme.textTheme.titleLarge,
                      ),
                      onPressed: () => Navigator.of(context).pop(true),
                      child: ChildText((l10n, g) => l10n.storeBuyYes(g)),
                    ),
                  ),
                  SizedBox(
                    height: 72,
                    child: OutlinedButton(
                      key: const Key('storeBuyNo'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        textStyle: theme.textTheme.titleLarge,
                      ),
                      onPressed: () => Navigator.of(context).pop(false),
                      child: ChildText((l10n, g) => l10n.storeBuyNo(g)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
