/// [ProfileCatalog] over the corpus.
library;

import '../../domain/lore/lore_entities.dart';
import '../../domain/profile/profile_catalog.dart';
import '../db/database.dart';
import '../loadout/drift_loadout_catalog.dart';

class DriftProfileCatalog extends DriftLoadoutCatalog implements ProfileCatalog {
  DriftProfileCatalog(this._db) : super(_db);

  final UniverseDatabase _db;

  @override
  Future<List<({String id, String name})>> blueprintsFor(EntityRef target) async {
    final rows = switch (target.kind) {
      EntityKind.blueprint => await _db.blueprintsByIds([target.id]),
      EntityKind.item => await _db.blueprintsMaking([target.id]),
      _ => const <BlueprintRow>[],
    };
    return [for (final b in rows) (id: b.id, name: b.name)];
  }

  @override
  Future<({double price, String where})?> bestSellPrice(String commodityId) async {
    final listings = [
      for (final l in await _db.listingsForItems([commodityId]))
        if (l.priceSell != null) l,
    ];
    if (listings.isEmpty) return null;
    final best = listings.reduce((a, b) => b.priceSell! > a.priceSell! ? b : a);
    final place = best.locationId == null
        ? null
        : (await _db.locationsByIds([best.locationId!])).firstOrNull?.name;
    return (price: best.priceSell!, where: place ?? best.shopName);
  }
}
