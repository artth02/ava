/// What the pilot profile needs from the corpus: parts and ports
/// ([LoadoutCatalog]), blueprints, and what a terminal pays.
library;

import '../loadout/loadout.dart';
import '../lore/lore_entities.dart';

abstract interface class ProfileCatalog implements LoadoutCatalog {
  /// The blueprints of [target]: a blueprint by its own id, or the ones
  /// that make an item.
  Future<List<({String id, String name})>> blueprintsFor(EntityRef target);

  /// The most a terminal pays for one unit (SCU) of [commodityId], and the
  /// terminal's place; null when none buys it.
  Future<({double price, String where})?> bestSellPrice(String commodityId);
}
