/// Plain, Drift-free row shapes the ingest sources produce and
/// `chunk_builder.dart`/the corpus-builder tool consume. Kept free of any
/// Flutter or Drift import so the parse functions are unit-testable without
/// a database.
library;

class ManufacturerDraft {
  const ManufacturerDraft({required this.id, required this.name});

  final String id;
  final String name;
}

class ItemDraft {
  const ItemDraft({
    required this.id,
    required this.name,
    required this.nameNorm,
    required this.family,
    required this.kind,
    required this.type,
    this.subType,
    this.size,
    this.grade,
    this.manufacturerId,
    this.dps,
    required this.description,
    required this.specsJson,
  });

  final String id;
  final String name;
  final String nameNorm;
  final String family;

  /// [ItemKind.name].
  final String kind;
  final String type;
  final String? subType;
  final int? size;
  final String? grade;
  final String? manufacturerId;
  final double? dps;
  final String description;
  final String specsJson;
}

class ShipDraft {
  const ShipDraft({
    required this.id,
    required this.name,
    required this.nameNorm,
    this.manufacturerId,
    required this.role,
    this.career,
    this.sizeClass,
    this.crewMin,
    this.crewMax,
    this.cargoScu,
    required this.description,
    required this.hardpointSummary,
    required this.specsJson,
  });

  final String id;
  final String name;
  final String nameNorm;
  final String? manufacturerId;
  final String role;
  final String? career;
  final String? sizeClass;
  final int? crewMin;
  final int? crewMax;
  final double? cargoScu;
  final String description;
  final String hardpointSummary;
  final String specsJson;
}

class ShipLoadoutDraft {
  const ShipLoadoutDraft(
      {required this.shipId, required this.itemId, required this.port});

  final String shipId;
  final String itemId;
  final String port;
}

class LocationDraft {
  const LocationDraft({
    required this.id,
    required this.name,
    required this.nameNorm,
    required this.kind,
    this.parentId,
    this.description,
  });

  final String id;
  final String name;
  final String nameNorm;

  /// `system|planet|moon|station|city|outpost|lagrange`.
  final String kind;
  final String? parentId;

  /// English prose, when the source has any — folded into a [ChunkDraft],
  /// not stored on the [LocationDraft] row itself.
  final String? description;
}

class ShopDraft {
  const ShopDraft(
      {required this.id, required this.name, this.locationId});

  final String id;
  final String name;
  final String? locationId;
}

class ShopInventoryDraft {
  const ShopInventoryDraft({
    required this.shopId,
    required this.itemId,
    this.priceBuy,
    this.priceSell,
  });

  final String shopId;
  final String itemId;
  final double? priceBuy;
  final double? priceSell;
}

class CommodityDraft {
  const CommodityDraft({
    required this.id,
    required this.name,
    required this.nameNorm,
    required this.kind,
    required this.specsJson,
    this.description,
  });

  final String id;
  final String name;
  final String nameNorm;

  /// `mineral|gas|harvestable|trade`.
  final String kind;
  final String specsJson;
  final String? description;
}

class MineableSiteDraft {
  const MineableSiteDraft({
    required this.commodityId,
    required this.locationId,
    required this.note,
  });

  final String commodityId;
  final String locationId;
  final String note;
}

class ChunkDraft {
  const ChunkDraft({
    required this.kind,
    this.entityRef,
    required this.title,
    required this.body,
    required this.sourceRef,
    required this.license,
  });

  /// `item|ship|location|commodity|prose`.
  final String kind;
  final String? entityRef;
  final String title;
  final String body;
  final String sourceRef;

  /// `game-data|CC-BY-SA-4.0`.
  final String license;
}

/// Everything one ingest pass produced, before chunk text is built and
/// nothing is embedded yet.
class CorpusDraft {
  CorpusDraft({
    List<ManufacturerDraft>? manufacturers,
    List<ItemDraft>? items,
    List<ShipDraft>? ships,
    List<ShipLoadoutDraft>? shipLoadouts,
    List<LocationDraft>? locations,
    List<ShopDraft>? shops,
    List<ShopInventoryDraft>? shopInventory,
    List<CommodityDraft>? commodities,
    List<MineableSiteDraft>? mineableSites,
    List<ChunkDraft>? chunks,
  })  : manufacturers = manufacturers ?? [],
        items = items ?? [],
        ships = ships ?? [],
        shipLoadouts = shipLoadouts ?? [],
        locations = locations ?? [],
        shops = shops ?? [],
        shopInventory = shopInventory ?? [],
        commodities = commodities ?? [],
        mineableSites = mineableSites ?? [],
        chunks = chunks ?? [];

  final List<ManufacturerDraft> manufacturers;
  final List<ItemDraft> items;
  final List<ShipDraft> ships;
  final List<ShipLoadoutDraft> shipLoadouts;
  final List<LocationDraft> locations;
  final List<ShopDraft> shops;
  final List<ShopInventoryDraft> shopInventory;
  final List<CommodityDraft> commodities;
  final List<MineableSiteDraft> mineableSites;
  final List<ChunkDraft> chunks;

  void addAll(CorpusDraft other) {
    manufacturers.addAll(other.manufacturers);
    items.addAll(other.items);
    ships.addAll(other.ships);
    shipLoadouts.addAll(other.shipLoadouts);
    locations.addAll(other.locations);
    shops.addAll(other.shops);
    shopInventory.addAll(other.shopInventory);
    commodities.addAll(other.commodities);
    mineableSites.addAll(other.mineableSites);
    chunks.addAll(other.chunks);
  }
}
