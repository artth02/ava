import 'package:drift/drift.dart';

part 'database.g.dart';

/// Item taxonomy for [Items.kind] (ADR-06 §1). Stored as [ItemKind.name].
enum ItemKind {
  weaponGun,
  missile,
  missileRack,
  shield,
  powerPlant,
  cooler,
  quantumDrive,
  fpsWeapon,
  armor,
  utility,
  other,
}

class Manufacturers extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@TableIndex(name: 'idx_items_name_norm', columns: {#nameNorm})
@TableIndex(name: 'idx_items_family', columns: {#family})
@DataClassName('Item')
class Items extends Table {
  /// scunpacked `className`.
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get nameNorm => text()();

  /// e.g. `'KLWE:WeaponGun:LaserRepeater'`.
  TextColumn get family => text()();

  /// [ItemKind.name].
  TextColumn get kind => text()();
  TextColumn get type => text()();
  TextColumn get subType => text().nullable()();
  IntColumn get size => integer().nullable()();
  TextColumn get grade => text().nullable()();
  TextColumn get manufacturerId => text().nullable()();
  RealColumn get dps => real().nullable()();
  TextColumn get description => text()();
  TextColumn get specsJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@TableIndex(name: 'idx_ships_name_norm', columns: {#nameNorm})
@DataClassName('Ship')
class Ships extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get nameNorm => text()();
  TextColumn get manufacturerId => text().nullable()();
  TextColumn get role => text()();
  TextColumn get career => text().nullable()();
  TextColumn get sizeClass => text().nullable()();
  IntColumn get crewMin => integer().nullable()();
  IntColumn get crewMax => integer().nullable()();
  RealColumn get cargoScu => real().nullable()();
  TextColumn get description => text()();
  TextColumn get hardpointSummary => text()();
  TextColumn get specsJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Stock loadout: which [Items] ship on which [Ships], at which port.
class ShipLoadouts extends Table {
  TextColumn get shipId => text()();
  TextColumn get itemId => text()();
  TextColumn get port => text()();

  @override
  Set<Column<Object>> get primaryKey => {shipId, itemId, port};
}

@TableIndex(name: 'idx_locations_name_norm', columns: {#nameNorm})
@DataClassName('Location')
class Locations extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get nameNorm => text()();

  /// `system|planet|moon|station|city|outpost|lagrange`.
  TextColumn get kind => text()();
  TextColumn get parentId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Shops extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get locationId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@TableIndex(name: 'idx_shop_inventory_item', columns: {#itemId})
class ShopInventory extends Table {
  TextColumn get shopId => text()();
  TextColumn get itemId => text()();

  /// A terminal usually only buys or only sells a given item, not both —
  /// both are nullable, never both null.
  RealColumn get priceBuy => real().nullable()();
  RealColumn get priceSell => real().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {shopId, itemId};
}

@TableIndex(name: 'idx_commodities_name_norm', columns: {#nameNorm})
class Commodities extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get nameNorm => text()();

  /// `mineral|gas|harvestable|trade`.
  TextColumn get kind => text()();
  TextColumn get specsJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class MineableSites extends Table {
  TextColumn get commodityId => text()();
  TextColumn get locationId => text()();
  TextColumn get note => text()();

  @override
  Set<Column<Object>> get primaryKey => {commodityId, locationId};
}

@TableIndex(name: 'idx_lore_chunks_entity_ref', columns: {#entityRef})
@DataClassName('LoreChunk')
class LoreChunks extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// `item|ship|location|commodity|prose`.
  TextColumn get kind => text()();
  TextColumn get entityRef => text().nullable()();
  TextColumn get title => text()();
  TextColumn get body => text()();
  TextColumn get sourceRef => text()();

  /// `game-data|CC-BY-SA-4.0`.
  TextColumn get license => text()();

  /// 384 × float32, little-endian.
  BlobColumn get embedding => blob()();
}

/// `corpusVersion, gameVersion, scunpackedCommit, wikiSnapshotDate, builtAt,
/// embeddingModel, byteOrder, licenseNotice, shopsSource`.
///
/// Named `CorpusMetaTable` (not `CorpusMeta`, per the plan) purely to dodge
/// the collision with [UniverseDatabase.corpusMeta] — Drift derives the
/// generated table-accessor field from the class name.
@DataClassName('CorpusMetaEntry')
class CorpusMetaTable extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// (id, name, nameNorm, kind, family) across items/ships/commodities/locations
/// — the flat index [UniverseDatabase.allEntityNames] resolves call words
/// against.
class EntityName {
  const EntityName({
    required this.id,
    required this.name,
    required this.nameNorm,
    required this.kind,
    this.family,
  });

  final String id;
  final String name;
  final String nameNorm;

  /// `item|ship|commodity|location`.
  final String kind;
  final String? family;
}

/// One shop's listing for an item, joined with the shop's location id.
class ShopListingRow {
  const ShopListingRow({
    required this.itemId,
    required this.shopId,
    required this.shopName,
    this.locationId,
    this.priceBuy,
    this.priceSell,
  });

  final String itemId;
  final String shopId;
  final String shopName;
  final String? locationId;
  final double? priceBuy;
  final double? priceSell;
}

class ShipLoadoutRow {
  const ShipLoadoutRow({
    required this.shipId,
    required this.itemId,
    required this.port,
  });

  final String shipId;
  final String itemId;
  final String port;
}

class MineableSiteRow {
  const MineableSiteRow({
    required this.commodityId,
    required this.locationId,
    required this.note,
  });

  final String commodityId;
  final String locationId;
  final String note;
}

/// One [LoreChunks] row's id/embedding, for building the in-memory cosine
/// matrix ([UniverseDatabase.streamChunkVectors]).
class ChunkVectorRow {
  const ChunkVectorRow({
    required this.id,
    required this.kind,
    this.entityRef,
    required this.embedding,
  });

  final int id;
  final String kind;
  final String? entityRef;
  final Uint8List embedding;
}

@DriftDatabase(tables: [
  Manufacturers,
  Items,
  Ships,
  ShipLoadouts,
  Locations,
  Shops,
  ShopInventory,
  Commodities,
  MineableSites,
  LoreChunks,
  CorpusMetaTable,
])
class UniverseDatabase extends _$UniverseDatabase {
  /// No default executor — the app, the corpus-builder tool and tests each
  /// open their own (placed file, placed file, in-memory respectively).
  UniverseDatabase(super.executor);

  @override
  int get schemaVersion => 3;

  Future<Map<String, String>> corpusMeta() async {
    final rows = await select(corpusMetaTable).get();
    return {for (final r in rows) r.key: r.value};
  }

  Future<List<EntityName>> allEntityNames() async {
    final itemRows = await select(items).get();
    final shipRows = await select(ships).get();
    final commodityRows = await select(commodities).get();
    final locationRows = await select(locations).get();
    return [
      for (final r in itemRows)
        EntityName(
            id: r.id,
            name: r.name,
            nameNorm: r.nameNorm,
            kind: 'item',
            family: r.family),
      for (final r in shipRows)
        EntityName(id: r.id, name: r.name, nameNorm: r.nameNorm, kind: 'ship'),
      for (final r in commodityRows)
        EntityName(
            id: r.id, name: r.name, nameNorm: r.nameNorm, kind: 'commodity'),
      for (final r in locationRows)
        EntityName(
            id: r.id, name: r.name, nameNorm: r.nameNorm, kind: 'location'),
    ];
  }

  Future<List<Item>> itemsByIds(Iterable<String> ids) =>
      (select(items)..where((t) => t.id.isIn(ids))).get();

  /// Every maker's items of one type/line — [typeKey] is a family minus its
  /// manufacturer (`WeaponGun:LaserRepeater`). The LIKE narrows in SQL; the
  /// exact suffix check drops anything its `_` wildcard over-matched.
  Future<List<Item>> itemsOfFamilyType(String typeKey) async {
    final rows = await (select(items)..where((t) => t.family.like('%:$typeKey'))).get();
    return rows.where((i) => i.family.endsWith(':$typeKey')).toList();
  }

  Future<List<Ship>> shipsByIds(Iterable<String> ids) =>
      (select(ships)..where((t) => t.id.isIn(ids))).get();

  Future<List<Commodity>> commoditiesByIds(Iterable<String> ids) =>
      (select(commodities)..where((t) => t.id.isIn(ids))).get();

  Future<List<Location>> locationsByIds(Iterable<String> ids) =>
      (select(locations)..where((t) => t.id.isIn(ids))).get();

  Future<List<Manufacturer>> manufacturersByIds(Iterable<String> ids) =>
      (select(manufacturers)..where((t) => t.id.isIn(ids))).get();

  Future<List<Location>> allLocations() => select(locations).get();

  Future<List<ShopListingRow>> listingsForItems(
      Iterable<String> itemIds) async {
    final query = select(shopInventory).join(
      [innerJoin(shops, shops.id.equalsExp(shopInventory.shopId))],
    )..where(shopInventory.itemId.isIn(itemIds));
    final rows = await query.get();
    return [
      for (final row in rows)
        ShopListingRow(
          itemId: row.readTable(shopInventory).itemId,
          shopId: row.readTable(shops).id,
          shopName: row.readTable(shops).name,
          locationId: row.readTable(shops).locationId,
          priceBuy: row.readTable(shopInventory).priceBuy,
          priceSell: row.readTable(shopInventory).priceSell,
        ),
    ];
  }

  Future<List<ShipLoadoutRow>> shipsCarrying(Iterable<String> itemIds) async {
    final rows =
        await (select(shipLoadouts)..where((t) => t.itemId.isIn(itemIds)))
            .get();
    return [
      for (final r in rows)
        ShipLoadoutRow(shipId: r.shipId, itemId: r.itemId, port: r.port),
    ];
  }

  Future<List<ShipLoadoutRow>> loadoutOf(String shipId) async {
    final rows =
        await (select(shipLoadouts)..where((t) => t.shipId.equals(shipId)))
            .get();
    return [
      for (final r in rows)
        ShipLoadoutRow(shipId: r.shipId, itemId: r.itemId, port: r.port),
    ];
  }

  Future<List<MineableSiteRow>> sitesFor(String commodityId) async {
    final rows = await (select(mineableSites)
          ..where((t) => t.commodityId.equals(commodityId)))
        .get();
    return [
      for (final r in rows)
        MineableSiteRow(
            commodityId: r.commodityId, locationId: r.locationId, note: r.note),
    ];
  }

  /// One-shot load of every chunk's id/embedding — used to build the
  /// in-memory cosine matrix once at warm-up, not a reactive query.
  Stream<ChunkVectorRow> streamChunkVectors() async* {
    final rows = await select(loreChunks).get();
    for (final r in rows) {
      yield ChunkVectorRow(
        id: r.id,
        kind: r.kind,
        entityRef: r.entityRef,
        embedding: Uint8List.fromList(r.embedding),
      );
    }
  }

  Future<List<LoreChunk>> chunksByIds(Iterable<int> ids) =>
      (select(loreChunks)..where((t) => t.id.isIn(ids))).get();
}
