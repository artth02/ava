/// Plain, Drift-free row shapes the ingest sources produce and
/// `chunk_builder.dart`/the corpus-builder tool consume. Kept free of any
/// Flutter or Drift import so the parse functions are unit-testable without
/// a database.
library;

import '../../../domain/lore/lore_entities.dart' show EntityKind;
import '../../../domain/lore/measure.dart';

export '../../../domain/lore/lore_entities.dart' show EntityKind;
export '../../../domain/lore/measure.dart';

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
    required this.description,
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
  final String description;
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
    required this.description,
    required this.hardpointSummary,
  });

  final String id;
  final String name;
  final String nameNorm;
  final String? manufacturerId;
  final String role;
  final String? career;
  final String? sizeClass;
  final String description;
  final String hardpointSummary;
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

/// Where the source API says a terminal is (`uex_prices[].starmap_location`)
/// — raw names, resolved to a `Locations` id by `resolveShopLocations`
/// once every location source has been ingested.
class StarmapPlace {
  const StarmapPlace({
    required this.key,
    required this.name,
    this.typeName,
    this.parentName,
    this.systemName,
  });

  /// Stable per place (the API's slug, else its uuid).
  final String key;
  final String name;

  /// `Manmade`, `Manmade_VisibleOnInteraction`, … as the API reports it.
  final String? typeName;
  final String? parentName;
  final String? systemName;
}

class ShopDraft {
  const ShopDraft(
      {required this.id, required this.name, this.locationId, this.place});

  final String id;
  final String name;
  final String? locationId;

  /// Unresolved API location, until `resolveShopLocations` sets [locationId].
  final StarmapPlace? place;
}

/// One terminal price for an item, commodity or ship ([itemId]).
class ShopInventoryDraft {
  const ShopInventoryDraft({
    required this.shopId,
    required this.itemId,
    this.priceBuy,
    this.priceSell,
    this.priceRent,
  });

  final String shopId;
  final String itemId;
  final double? priceBuy;
  final double? priceSell;

  /// A ship rental, per the terminal's own rental period.
  final double? priceRent;
}

class CommodityDraft {
  const CommodityDraft({
    required this.id,
    required this.name,
    required this.nameNorm,
    required this.kind,
    this.description,
  });

  final String id;
  final String name;
  final String nameNorm;

  /// `mineral|gas|harvestable|trade`.
  final String kind;
  final String? description;
}

/// One `EntityAttributes` row: a [Measure] of one entity.
class AttributeDraft {
  AttributeDraft({
    required this.entityKind,
    required this.entityId,
    required this.measure,
    required this.value,
  }) {
    if (measure.isText != value.isText) {
      throw ArgumentError('${measure.name} holds ${measure.isText ? 'text' : 'a number'}, '
          'got $value for $entityKind $entityId');
    }
  }

  /// A number-valued measure from a raw JSON field, or null when the source
  /// didn't report one (absent, null, or not a number).
  static AttributeDraft? number(
      EntityKind kind, String id, Measure measure, Object? raw) {
    if (raw is! num) return null;
    return AttributeDraft(
        entityKind: kind, entityId: id, measure: measure, value: MeasureValue.number(raw.toDouble()));
  }

  /// A text-valued measure from a raw JSON field, or null when absent/empty.
  static AttributeDraft? text(EntityKind kind, String id, Measure measure, Object? raw) {
    if (raw is! String || raw.isEmpty) return null;
    return AttributeDraft(
        entityKind: kind, entityId: id, measure: measure, value: MeasureValue.text(raw));
  }

  final EntityKind entityKind;
  final String entityId;
  final Measure measure;
  final MeasureValue value;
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
    List<AttributeDraft>? attributes,
    List<MineableSiteDraft>? mineableSites,
    List<ChunkDraft>? chunks,
  })  : // Always its own growable copies — the integrity check and shop
        // resolution edit a draft in place.
        manufacturers = [...?manufacturers],
        items = [...?items],
        ships = [...?ships],
        shipLoadouts = [...?shipLoadouts],
        locations = [...?locations],
        shops = [...?shops],
        shopInventory = [...?shopInventory],
        commodities = [...?commodities],
        attributes = [...?attributes],
        mineableSites = [...?mineableSites],
        chunks = [...?chunks];

  final List<ManufacturerDraft> manufacturers;
  final List<ItemDraft> items;
  final List<ShipDraft> ships;
  final List<ShipLoadoutDraft> shipLoadouts;
  final List<LocationDraft> locations;
  final List<ShopDraft> shops;
  final List<ShopInventoryDraft> shopInventory;
  final List<CommodityDraft> commodities;
  final List<AttributeDraft> attributes;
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
    attributes.addAll(other.attributes);
    mineableSites.addAll(other.mineableSites);
    chunks.addAll(other.chunks);
  }

  /// Every stored measure, grouped per entity — for code that reads the
  /// draft back (chunk text), mirroring `UniverseDatabase.attributesOf`.
  Map<(EntityKind, String), Map<Measure, MeasureValue>> attributesByEntity() {
    final out = <(EntityKind, String), Map<Measure, MeasureValue>>{};
    for (final a in attributes) {
      (out[(a.entityKind, a.entityId)] ??= {})[a.measure] = a.value;
    }
    return out;
  }
}
