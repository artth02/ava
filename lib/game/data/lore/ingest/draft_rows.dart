/// Plain, Drift-free row shapes the ingest sources produce and
/// `chunk_builder.dart`/the corpus-builder tool consume. Kept free of any
/// Flutter or Drift import so the parse functions are unit-testable without
/// a database.
library;

import '../../db/universe_part.dart';
import '../../../domain/lore/lore_entities.dart' show EntityKind, SiteMethod;
import '../../../domain/lore/measure.dart';

export '../../db/universe_part.dart' show GameIdType;
export '../../../domain/lore/lore_entities.dart' show EntityKind, SiteMethod;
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
    this.listed = true,
    this.baseVariant = true,
    this.uuid,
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

  /// False for a ship part with no description, kept for the loadout
  /// simulator only (`Items.listed`).
  final bool listed;

  /// False for a colour/edition variant (`is_base_variant`).
  final bool baseVariant;

  /// The API's uuid — how an item port names what it holds
  /// (`equipped_item_uuid`). Build-time only, not stored.
  final String? uuid;
}

/// What fits a port: an item `type`, narrowed to [subType] when the API
/// names one.
class PortTypeDraft {
  const PortTypeDraft(this.type, [this.subType]);

  final String type;
  final String? subType;
}

/// One port of a ship or of a ship part (`Ports` + `PortTypes`).
class PortDraft {
  const PortDraft({
    required this.ownerKind,
    required this.ownerId,
    required this.path,
    this.parentPath,
    required this.name,
    this.category,
    this.minSize,
    this.maxSize,
    required this.editable,
    this.stockItemId,
    this.stockItemUuid,
    this.types = const [],
  });

  /// [EntityKind.ship] or [EntityKind.item].
  final EntityKind ownerKind;
  final String ownerId;
  final String path;
  final String? parentPath;
  final String name;
  final String? category;
  final int? minSize;
  final int? maxSize;
  final bool editable;

  /// What it ships with, by item id.
  final String? stockItemId;

  /// What it ships with, by API uuid — an item port names its item this
  /// way; `resolvePortStock` turns it into [stockItemId].
  final String? stockItemUuid;
  final List<PortTypeDraft> types;

  PortDraft withStock(String? itemId) => PortDraft(
        ownerKind: ownerKind,
        ownerId: ownerId,
        path: path,
        parentPath: parentPath,
        name: name,
        category: category,
        minSize: minSize,
        maxSize: maxSize,
        editable: editable,
        stockItemId: itemId,
        types: types,
      );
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

  /// `mineral|gas|harvestable|remains|trade`.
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

/// Where an entity's picture lives: a link only, never the image itself,
/// and never fetched by the running app.
class ImageDraft {
  ImageDraft({
    required this.entityKind,
    required this.entityId,
    required this.url,
    this.thumbnailUrl,
    this.width,
    this.height,
    required this.source,
  }) {
    for (final (field, link) in [('url', url), ('thumbnailUrl', thumbnailUrl)]) {
      if (link != null && !isHttpsUrl(link)) {
        throw ArgumentError.value(link, field,
            'not an absolute https link, for $entityKind $entityId');
      }
    }
  }

  final EntityKind entityKind;
  final String entityId;

  /// The full-size picture.
  final String url;

  /// A smaller rendition of it, when the source has one.
  final String? thumbnailUrl;

  /// [url]'s size in pixels, when the source reports it.
  final int? width;
  final int? height;

  /// Who hosts it ("starcitizen.tools"), for the credit line.
  final String source;
}

/// A crafting blueprint: what it makes, how long crafting takes, and
/// whether a pilot has it from the start.
class BlueprintDraft {
  const BlueprintDraft({
    required this.id,
    required this.name,
    required this.nameNorm,
    required this.outputClass,
    required this.outputType,
    this.grade,
    this.craftSeconds,
    required this.defaultAvailable,
    this.outputItemId,
  });

  final String id;

  /// What it makes ("Killshot Rifle").
  final String name;
  final String nameNorm;

  /// The made item's class name, lower case ("amrs_lasercannon_s1"): how
  /// [outputItemId] is found among the ingested items.
  final String outputClass;

  /// The made item's type, as the API labels it ("Weapon Gun").
  final String outputType;
  final String? grade;
  final int? craftSeconds;
  final bool defaultAvailable;

  /// The ingested item it makes, when we have that item.
  final String? outputItemId;

  BlueprintDraft withOutputItem(String? itemId) => BlueprintDraft(
        id: id,
        name: name,
        nameNorm: nameNorm,
        outputClass: outputClass,
        outputType: outputType,
        grade: grade,
        craftSeconds: craftSeconds,
        defaultAvailable: defaultAvailable,
        outputItemId: itemId,
      );
}

/// One thing crafting a blueprint takes: SCU of a resource, or a count of
/// an item.
class BlueprintIngredientDraft {
  BlueprintIngredientDraft({
    required this.blueprintId,
    required this.name,
    required this.kind,
    this.quantity,
    this.quantityScu,
  }) {
    if ((quantity == null) == (quantityScu == null)) {
      throw ArgumentError('$name for blueprint $blueprintId needs exactly one of '
          'a count or SCU (got $quantity, $quantityScu)');
    }
  }

  final String blueprintId;
  final String name;

  /// `resource` (measured in SCU) or `item` (counted).
  final String kind;
  final int? quantity;
  final double? quantityScu;
}

/// A mission that can award blueprints.
class MissionDraft {
  const MissionDraft({
    required this.id,
    required this.title,
    this.giver,
    required this.illegal,
  });

  final String id;
  final String title;
  final String? giver;
  final bool illegal;
}

/// A blueprint in one of a mission's reward pools. The pool has one drop
/// chance for its [poolSize] blueprints; how the pick within a pool works
/// is not stated, so no per-blueprint odds are derived from it.
class BlueprintDropDraft {
  BlueprintDropDraft({
    required this.blueprintId,
    required this.missionId,
    required this.poolId,
    required this.dropChance,
    required this.poolSize,
  }) {
    if (dropChance < 0 || dropChance > 1 || poolSize < 1) {
      throw ArgumentError('pool $poolId of mission $missionId: chance $dropChance, '
          'size $poolSize');
    }
  }

  final String blueprintId;
  final String missionId;
  final String poolId;

  /// 0-1.
  final double dropChance;
  final int poolSize;
}

bool isHttpsUrl(String link) {
  final uri = Uri.tryParse(link);
  return uri != null && uri.isScheme('https') && uri.host.isNotEmpty;
}

class MineableSiteDraft {
  const MineableSiteDraft({
    required this.commodityId,
    required this.locationId,
    required this.method,
    this.yieldPercent,
    required this.note,
  });

  final String commodityId;
  final String locationId;
  final SiteMethod method;

  /// Strata's relative yield, percent; null from a source with none.
  final double? yieldPercent;
  final String note;
}

/// A place the wiki's commodity detail says a commodity is got, and how,
/// before the place has a `Locations` id (`resolveFoundAt`).
class FoundAtDraft {
  const FoundAtDraft({required this.commodityId, required this.method, required this.place});

  final String commodityId;
  final SiteMethod method;
  final StarmapPlace place;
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

  /// What the text is (`kLicenseGameData`: our lines from game data;
  /// `kLicenseCigText`: Cloud Imperium's own words, reused as fan content).
  final String license;
}

/// Everything one ingest pass produced, before chunk text is built and
/// nothing is embedded yet.
/// One outside key of one entity (`GameIds`).
class GameIdDraft {
  const GameIdDraft(this.entityKind, this.entityId, this.idType, this.value);

  final EntityKind entityKind;
  final String entityId;
  final GameIdType idType;
  final String value;
}

class CorpusDraft {
  CorpusDraft({
    List<ManufacturerDraft>? manufacturers,
    List<ItemDraft>? items,
    List<ShipDraft>? ships,
    List<ShipLoadoutDraft>? shipLoadouts,
    List<PortDraft>? ports,
    List<LocationDraft>? locations,
    List<ShopDraft>? shops,
    List<ShopInventoryDraft>? shopInventory,
    List<CommodityDraft>? commodities,
    List<AttributeDraft>? attributes,
    List<ImageDraft>? images,
    List<BlueprintDraft>? blueprints,
    List<BlueprintIngredientDraft>? blueprintIngredients,
    List<MissionDraft>? missions,
    List<BlueprintDropDraft>? blueprintDrops,
    List<MineableSiteDraft>? mineableSites,
    List<ChunkDraft>? chunks,
    List<GameIdDraft>? gameIds,
  })  : // Always its own growable copies — the integrity check and shop
        // resolution edit a draft in place.
        manufacturers = [...?manufacturers],
        items = [...?items],
        ships = [...?ships],
        shipLoadouts = [...?shipLoadouts],
        ports = [...?ports],
        locations = [...?locations],
        shops = [...?shops],
        shopInventory = [...?shopInventory],
        commodities = [...?commodities],
        attributes = [...?attributes],
        images = [...?images],
        blueprints = [...?blueprints],
        blueprintIngredients = [...?blueprintIngredients],
        missions = [...?missions],
        blueprintDrops = [...?blueprintDrops],
        mineableSites = [...?mineableSites],
        chunks = [...?chunks],
        gameIds = [...?gameIds];

  final List<ManufacturerDraft> manufacturers;
  final List<ItemDraft> items;
  final List<ShipDraft> ships;
  final List<ShipLoadoutDraft> shipLoadouts;
  final List<PortDraft> ports;
  final List<LocationDraft> locations;
  final List<ShopDraft> shops;
  final List<ShopInventoryDraft> shopInventory;
  final List<CommodityDraft> commodities;
  final List<AttributeDraft> attributes;
  final List<ImageDraft> images;
  final List<BlueprintDraft> blueprints;
  final List<BlueprintIngredientDraft> blueprintIngredients;
  final List<MissionDraft> missions;
  final List<BlueprintDropDraft> blueprintDrops;
  final List<MineableSiteDraft> mineableSites;
  final List<ChunkDraft> chunks;
  final List<GameIdDraft> gameIds;

  void addAll(CorpusDraft other) {
    manufacturers.addAll(other.manufacturers);
    items.addAll(other.items);
    ships.addAll(other.ships);
    shipLoadouts.addAll(other.shipLoadouts);
    ports.addAll(other.ports);
    locations.addAll(other.locations);
    shops.addAll(other.shops);
    shopInventory.addAll(other.shopInventory);
    commodities.addAll(other.commodities);
    attributes.addAll(other.attributes);
    images.addAll(other.images);
    blueprints.addAll(other.blueprints);
    blueprintIngredients.addAll(other.blueprintIngredients);
    missions.addAll(other.missions);
    blueprintDrops.addAll(other.blueprintDrops);
    mineableSites.addAll(other.mineableSites);
    chunks.addAll(other.chunks);
    gameIds.addAll(other.gameIds);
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
