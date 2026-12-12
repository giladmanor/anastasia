import 'package:anastasia/core/progress/profile_progress.dart';
import 'package:anastasia/core/store/store_catalog.dart';
import 'package:anastasia/core/store/store_rules.dart';
import 'package:flutter_test/flutter_test.dart';

const StoreItem cheap = StoreItem(
  id: 'cheap',
  type: StoreItemType.character,
  name: 'זול',
  image: 'a.png',
  price: 17,
  order: 1,
);

const StoreItem dear = StoreItem(
  id: 'dear',
  type: StoreItemType.character,
  name: 'יקר',
  image: 'b.png',
  price: 23,
  order: 2,
);

void main() {
  test('the balance is the earned stars minus the spent stars', () {
    final progress = ProfileProgress(profileId: 'p', stars: 30, starsSpent: 12);
    expect(progress.starBalance, 18);
    expect(StoreRules(progress).balance, 18);
  });

  test('the states and the missing stars', () {
    final rules = StoreRules(ProfileProgress(profileId: 'p', stars: 20));
    expect(rules.stateOf(cheap), StoreItemState.affordable);
    expect(rules.missingStars(cheap), 0);
    expect(rules.stateOf(dear), StoreItemState.needMoreStars);
    expect(rules.missingStars(dear), 3);
  });

  test('a purchase spends the price and keeps the earned stars', () {
    final progress = ProfileProgress(profileId: 'p', stars: 40);
    final rules = StoreRules(progress);
    expect(rules.buy(cheap), PurchaseResult.bought);
    expect(progress.stars, 40);
    expect(progress.starsSpent, 17);
    expect(progress.starBalance, 23);
    expect(progress.owned, ['cheap']);
    expect(rules.stateOf(cheap), StoreItemState.owned);
    // The balance is now exactly the price of the next item.
    expect(rules.stateOf(dear), StoreItemState.affordable);
    expect(rules.buy(dear), PurchaseResult.bought);
    expect(progress.starBalance, 0);
  });

  test('no purchase without enough stars', () {
    final progress = ProfileProgress(profileId: 'p', stars: 16);
    expect(StoreRules(progress).buy(cheap), PurchaseResult.notEnoughStars);
    expect(progress.starsSpent, 0);
    expect(progress.owned, isEmpty);
  });

  test('no second purchase of an owned item', () {
    final progress = ProfileProgress(
      profileId: 'p',
      stars: 100,
      owned: ['cheap'],
    );
    expect(StoreRules(progress).buy(cheap), PurchaseResult.alreadyOwned);
    expect(progress.starsSpent, 0);
  });

  test('the owned items keep the store order and skip removed items', () {
    final progress = ProfileProgress(
      profileId: 'p',
      owned: ['dear', 'gone', 'cheap'],
    );
    final catalog = StoreCatalog([dear, cheap]);
    expect(
      StoreRules(progress)
          .ownedItems(catalog, StoreItemType.character)
          .map((i) => i.id),
      ['cheap', 'dear'],
    );
  });
}
