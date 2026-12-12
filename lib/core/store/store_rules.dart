/// The rules of the star store: the balance and the purchase. Pure Dart.
library;

import '../progress/profile_progress.dart';
import 'store_catalog.dart';

/// The state of one item for one profile.
enum StoreItemState {
  /// The child has enough stars to buy the item.
  affordable,

  /// The child needs more stars. The store shows how many more.
  needMoreStars,

  /// The child owns the item.
  owned,
}

/// The result of [StoreRules.buy].
enum PurchaseResult { bought, alreadyOwned, notEnoughStars }

/// The rules of the store for the progress of one profile.
class StoreRules {
  const StoreRules(this.progress);

  final ProfileProgress progress;

  /// The stars that the child can spend.
  int get balance => progress.starBalance;

  bool owns(StoreItem item) => progress.owned.contains(item.id);

  /// The stars that the child still needs to buy [item]. 0 if the child can
  /// buy it now.
  int missingStars(StoreItem item) =>
      (item.price - balance).clamp(0, item.price);

  StoreItemState stateOf(StoreItem item) {
    if (owns(item)) return StoreItemState.owned;
    return balance >= item.price
        ? StoreItemState.affordable
        : StoreItemState.needMoreStars;
  }

  /// Buys [item]: the spent stars go up by the price, and the item goes into
  /// the owned list. The earned stars do not change. The caller saves the
  /// progress.
  PurchaseResult buy(StoreItem item) {
    if (owns(item)) return PurchaseResult.alreadyOwned;
    if (balance < item.price) return PurchaseResult.notEnoughStars;
    progress.starsSpent += item.price;
    progress.owned.add(item.id);
    return PurchaseResult.bought;
  }

  /// The owned items of [catalog] with [type], in the store order. An owned
  /// ID that is not in the catalog (an item that the data removed) is not in
  /// the list.
  List<StoreItem> ownedItems(StoreCatalog catalog, StoreItemType type) => [
    for (final item in catalog.ofType(type))
      if (owns(item)) item,
  ];
}
