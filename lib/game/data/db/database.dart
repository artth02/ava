import 'package:drift/drift.dart';

import '../../domain/lore/lore_entities.dart' show EntityKind, SiteMethod;
import '../../domain/lore/measure.dart';
import '../lore/ingest/corpus_manifest.dart' show kCosmeticItemKindNames;
import 'universe_part.dart';

export 'universe_part.dart';

part 'database.g.dart';

/// Item taxonomy for [Items.kind] (ADR-06 §1). Stored as [ItemKind.name];
/// `corpus_manifest.dart`'s `itemKindOf` maps the API's item types onto it.
enum ItemKind {
  weaponGun,
  missile,
  missileRack,
  shield,
  powerPlant,
  cooler,
  quantumDrive,
  utility,

  /// Every other ship part: flight controllers, fuel tanks, life support,
  /// mounts, bomb racks, ship armor…
  component,

  /// Mining and salvage heads, their modules, mining gadgets.
  mining,
  fpsWeapon,

  /// Scopes, magazines, barrels — what goes on a personal weapon.
  attachment,

  /// Personal armor and flight suits.
  armor,
  clothing,

  /// Food, drink, medical pens.
  consumable,
  paint,
  flair,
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
  TextColumn get description => text()();

  /// False for a ship part the API sends without a description (a flight
  /// controller, a fuel tank): kept only because a ship's stock ports hold
  /// it and the loadout simulator needs what it draws. Never a name a pilot
  /// can ask about, never a chunk.
  BoolColumn get listed => boolean().withDefault(const Constant(true))();

  /// False for a colour/edition variant of another item (the API's
  /// `is_base_variant`).
  BoolColumn get baseVariant => boolean().withDefault(const Constant(true))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Every port of a ship (vehicle detail) or of a ship part that holds other
/// parts (a gun mount, a missile rack): what fits it ([PortTypes], sizes)
/// and what it ships with. The loadout editor and simulator read these;
/// [ShipLoadouts] stays the answer-facing summary of the same walk.
@TableIndex(name: 'idx_ports_stock_item', columns: {#stockItemId})
@DataClassName('PortRow')
class Ports extends Table {
  /// `ship|item` ([EntityKind.name]).
  TextColumn get ownerKind => text()();
  TextColumn get ownerId => text()();

  /// Port names from the owner down, `/`-joined
  /// (`hardpoint_gun_left_wing/hardpoint_class_2`).
  TextColumn get path => text()();
  TextColumn get parentPath => text().nullable()();
  TextColumn get name => text()();

  /// The API's `category_label` ("Turrets", "Shield Generators"), ships only.
  TextColumn get category => text().nullable()();
  IntColumn get minSize => integer().nullable()();
  IntColumn get maxSize => integer().nullable()();
  BoolColumn get editable => boolean()();

  /// The item it holds out of the store — null when empty, or when the API
  /// names an item the corpus doesn't have (counted at build time).
  TextColumn get stockItemId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {ownerKind, ownerId, path};
}

/// What fits a [Ports] row: an item `type`, narrowed to a `sub_type` when
/// the API names one (a port that takes any sub type has one row with none).
@DataClassName('PortTypeRow')
class PortTypes extends Table {
  TextColumn get ownerKind => text()();
  TextColumn get ownerId => text()();
  TextColumn get path => text()();
  TextColumn get type => text()();

  /// `''` when any sub type fits (a primary key column can't be null).
  TextColumn get subType => text()();

  @override
  Set<Column<Object>> get primaryKey => {ownerKind, ownerId, path, type, subType};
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
  TextColumn get description => text()();
  TextColumn get hardpointSummary => text()();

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

  /// Free text from the source: `system|planet|moon|station|asteroid_belt|
  /// lagrange|cluster|…`.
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

  /// The priced entity: an item, a commodity or a ship (`corpus_integrity`
  /// requires it to name exactly one).
  TextColumn get itemId => text()();

  /// What the pilot pays ([priceBuy]), is paid ([priceSell]) or pays to rent
  /// ([priceRent], ships only). A terminal usually does one of them for a
  /// given entity — all nullable, never all null.
  RealColumn get priceBuy => real().nullable()();
  RealColumn get priceSell => real().nullable()();
  RealColumn get priceRent => real().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {shopId, itemId};
}

@TableIndex(name: 'idx_commodities_name_norm', columns: {#nameNorm})
class Commodities extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get nameNorm => text()();

  /// `mineral|gas|harvestable|remains|trade`.
  TextColumn get kind => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// A crafting blueprint: what it makes ([outputItemId] when that item is in
/// the corpus), how long crafting takes, and whether a pilot starts with it.
@DataClassName('BlueprintRow')
class Blueprints extends Table {
  TextColumn get id => text()();

  /// What it makes ("Killshot Rifle").
  TextColumn get name => text()();
  TextColumn get nameNorm => text()();
  TextColumn get outputItemId => text().nullable()();

  /// The made item's type, as the API labels it ("Weapon Gun").
  TextColumn get outputType => text()();
  TextColumn get grade => text().nullable()();
  IntColumn get craftSeconds => integer().nullable()();
  BoolColumn get defaultAvailable => boolean()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// What crafting a blueprint takes: SCU of a resource, or a count of an
/// item (exactly one).
@DataClassName('BlueprintIngredientRow')
class BlueprintIngredients extends Table {
  TextColumn get blueprintId => text()();
  TextColumn get name => text()();

  /// `resource|item`.
  TextColumn get kind => text()();
  IntColumn get quantity => integer().nullable()();
  RealColumn get quantityScu => real().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {blueprintId, name};

  @override
  List<String> get customConstraints =>
      const ['CHECK ((quantity IS NULL) <> (quantity_scu IS NULL))'];
}

/// A mission that can award blueprints.
@DataClassName('MissionRow')
class Missions extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get giver => text().nullable()();
  BoolColumn get illegal => boolean()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// A blueprint in one of a mission's reward pools: the pool's [dropChance]
/// (0-1) is shared by its [poolSize] blueprints.
@TableIndex(name: 'idx_blueprint_drops_blueprint', columns: {#blueprintId})
@DataClassName('BlueprintDropRow')
class BlueprintDrops extends Table {
  TextColumn get blueprintId => text()();
  TextColumn get missionId => text()();
  TextColumn get poolId => text()();
  RealColumn get dropChance => real()();
  IntColumn get poolSize => integer()();

  @override
  Set<Column<Object>> get primaryKey => {blueprintId, missionId, poolId};
}

/// Where an entity's picture lives, one per entity: links only (the corpus
/// never holds image bytes, and the running app never fetches them yet).
/// Credit: `CorpusMetaTable` key `imageAttribution`.
@DataClassName('EntityImage')
class EntityImages extends Table {
  /// [EntityKind.name] — `item|ship|commodity`.
  TextColumn get entityKind => text()();
  TextColumn get entityId => text()();

  /// The full-size picture (https).
  TextColumn get url => text()();

  /// A smaller rendition of it (https), when the source has one.
  TextColumn get thumbnailUrl => text().nullable()();
  IntColumn get width => integer().nullable()();
  IntColumn get height => integer().nullable()();

  /// Who hosts it ("starcitizen.tools").
  TextColumn get source => text()();

  @override
  Set<Column<Object>> get primaryKey => {entityKind, entityId};
}

/// Every numeric/text stat of every entity, one row per (entity, [Measure]) —
/// the one place stats live, so every source writes the same shape and a
/// ranking ("fastest light fighter") is a plain indexed sort. Exactly one of
/// [numValue]/[textValue] is set (CHECK below; `MeasureValue.stored` enforces
/// it again on read).
@TableIndex(
    name: 'idx_entity_attributes_rank', columns: {#measure, #entityKind, #numValue})
@DataClassName('EntityAttribute')
class EntityAttributes extends Table {
  /// [EntityKind.name] — `item|ship|commodity|location`.
  TextColumn get entityKind => text()();
  TextColumn get entityId => text()();

  /// [Measure.name].
  TextColumn get measure => text()();
  RealColumn get numValue => real().nullable()();
  TextColumn get textValue => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {entityKind, entityId, measure};

  @override
  List<String> get customConstraints =>
      const ['CHECK ((num_value IS NULL) <> (text_value IS NULL))'];
}

/// Where a commodity is got, and how: one row per (commodity, place, method)
/// — ship, ROC and hand mining from Strata (with a yield); hand, ROC,
/// harvesting and remains from the wiki's commodity detail (no yield: its
/// number is a spawn weight, not a share of the rocks).
class MineableSites extends Table {
  TextColumn get commodityId => text()();
  TextColumn get locationId => text()();

  /// [SiteMethod.name].
  TextColumn get method => text()();

  /// This ore's share of the rocks there, in percent (Strata's relative
  /// yield); null when the source gives none.
  RealColumn get yieldPercent => real().nullable()();
  TextColumn get note => text()();

  @override
  Set<Column<Object>> get primaryKey => {commodityId, locationId, method};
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

  /// What the text is (`kLicenseGameData`: our lines from game data;
  /// `kLicenseCigText`: Cloud Imperium's own words, reused as fan content).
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
/// How data from outside names our rows: the keys each source gives for one
/// entity, every one it gives ([GameIdType]). UEX prices find an item by its
/// uuid; live game data will find a ship by its class name. Places can share
/// a name, never a uuid.
@TableIndex(name: 'idx_game_ids_value', columns: {#idType, #value})
@DataClassName('GameIdRow')
class GameIds extends Table {
  /// [EntityKind] name.
  TextColumn get entityKind => text()();
  TextColumn get entityId => text()();

  /// [GameIdType] name.
  TextColumn get idType => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {entityKind, entityId, idType, value};
}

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
    this.weight = 0,
    this.fuzzy = true,
  });

  final String id;
  final String name;
  final String nameNorm;

  /// `item|ship|commodity|location`.
  final String kind;
  final String? family;

  /// How much the corpus knows about it: terminal listings + ships carrying
  /// it + stats. Picks between entities sharing one full name (the Cutlass
  /// Black over its Best In Show edition, which no terminal sells or rents).
  final int weight;

  /// False: matched by its exact name only, never a misheard one, and it
  /// adds no aliases (a cosmetic colour variant, `kCosmeticItemKindNames`).
  final bool fuzzy;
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
    this.priceRent,
  });

  final String itemId;
  final String shopId;
  final String shopName;
  final String? locationId;
  final double? priceBuy;
  final double? priceSell;
  final double? priceRent;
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
    required this.method,
    this.yieldPercent,
    required this.note,
  });

  final String commodityId;
  final String locationId;
  final SiteMethod method;
  final double? yieldPercent;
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
  Ports,
  PortTypes,
  Locations,
  Shops,
  ShopInventory,
  Commodities,
  EntityAttributes,
  EntityImages,
  Blueprints,
  BlueprintIngredients,
  Missions,
  BlueprintDrops,
  MineableSites,
  LoreChunks,
  CorpusMetaTable,
  GameIds,
])
class UniverseDatabase extends _$UniverseDatabase {
  /// No default executor — the app, the corpus-builder tool and tests each
  /// open their own (placed file, placed file, in-memory respectively).
  UniverseDatabase(super.executor, {this.part, this.onlineAttached = false, this.articlesAttached = false, this.hasOnlineData = true});

  /// Which half of the corpus this file is, or null for the whole corpus: the
  /// single `universe.sqlite`, or both halves opened together
  /// (`openUniverse`, which never creates anything).
  final UniversePart? part;

  /// The online half is attached as `online` ([corpusMeta] reads both metas).
  final bool onlineAttached;

  /// The articles are attached as `articles`, a file of their own.
  final bool articlesAttached;

  /// There are prices, shops and mining spots to answer from. False with the
  /// game half alone: their tables are there, empty, and an answer says it has
  /// none *yet* rather than that there are none.
  final bool hasOnlineData;

  /// Written into SQLite's `user_version` by Drift on create; the locator
  /// reads it back from the file header (`corpusSchemaVersion`) to tell an
  /// old corpus apart before ever opening it.
  static const int kSchemaVersion = 9;

  /// The same for each half, so a change to the online one never asks for new
  /// game files.
  static const int kGameSchemaVersion = 10;
  static const int kOnlineSchemaVersion = 1;

  @override
  int get schemaVersion => switch (part) {
        null => kSchemaVersion,
        UniversePart.game => kGameSchemaVersion,
        UniversePart.online => kOnlineSchemaVersion,
      };

  /// The tables [part] holds. Three are in both halves: places (the online
  /// one adds those only its sources name), text chunks, and each file's own
  /// meta.
  List<TableInfo<Table, Object?>> tablesOf(UniversePart part) => switch (part) {
        UniversePart.game => [
            manufacturers, items, ports, portTypes, ships, shipLoadouts, commodities, blueprints,
            blueprintIngredients, missions, blueprintDrops, entityAttributes, gameIds, locations,
            loreChunks, corpusMetaTable,
          ],
        UniversePart.online => [
            shops, shopInventory, mineableSites, entityImages, locations, loreChunks, corpusMetaTable,
          ],
      };

  /// A corpus is a build artifact, rebuilt from sources — never migrated in
  /// place. The locator already refuses a file whose header says another
  /// version; this is the guard behind it (Drift routes a downgrade here too).
  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          final half = part;
          if (half == null) return m.createAll();
          final tables = tablesOf(half);
          for (final t in tables) {
            await m.createTable(t);
          }
          final names = {for (final t in tables) t.actualTableName};
          for (final e in allSchemaEntities.whereType<Index>()) {
            final on = RegExp(r'ON "?(\w+)"?').firstMatch(e.createStatementsByDialect.values.first)!.group(1);
            if (names.contains(on)) await m.createIndex(e);
          }
        },
        onUpgrade: (m, from, to) async => throw StateError(
            '${part == null ? 'universe' : part!.name}.sqlite is schema v$from, this app reads v$to — '
            'the corpus must be rebuilt, it is never migrated in place.'),
      );

  /// The richest [limit] ores mined at a location, by name.
  Future<List<String>> oresAt(String locationId, {required int limit}) async {
    final rows = await customSelect(
      'SELECT c.name AS name FROM mineable_sites m '
      'JOIN commodities c ON c.id = m.commodity_id '
      "WHERE m.location_id = ? AND m.method IN ('ship', 'roc', 'hand') "
      'GROUP BY c.name ORDER BY MAX(m.yield_percent) DESC, c.name LIMIT ?',
      variables: [Variable<String>(locationId), Variable<int>(limit)],
    ).get();
    return [for (final r in rows) r.read<String>('name')];
  }

  /// What the terminals of a location sell: "ships", "gear", "trade goods".
  Future<List<String>> soldAt(String locationId) async {
    final out = <String>[];
    for (final (table, label) in const [
      ('ships', 'ships'),
      ('items', 'gear'),
      ('commodities', 'trade goods'),
    ]) {
      final row = await customSelect(
        'SELECT 1 AS found FROM shop_inventory i '
        'JOIN shops s ON s.id = i.shop_id '
        'JOIN $table t ON t.id = i.item_id '
        'WHERE s.location_id = ? AND i.price_buy IS NOT NULL LIMIT 1',
        variables: [Variable<String>(locationId)],
      ).getSingleOrNull();
      if (row != null) out.add(label);
    }
    return out;
  }

  /// Every stored [Measure] for [ids] of one [kind], keyed by entity id.
  /// Throws on a row naming an unknown measure or holding both/neither value
  /// — a corrupt corpus fails loud instead of printing garbage.
  Future<Map<String, Map<Measure, MeasureValue>>> attributesOf(
      EntityKind kind, Iterable<String> ids) async {
    final rows = await (select(entityAttributes)
          ..where((t) => t.entityKind.equals(kind.name) & t.entityId.isIn(ids)))
        .get();
    final out = <String, Map<Measure, MeasureValue>>{};
    for (final r in rows) {
      (out[r.entityId] ??= {})[Measure.values.byName(r.measure)] =
          MeasureValue.stored(r.numValue, r.textValue);
    }
    return out;
  }

  Future<Map<String, String>> corpusMeta() async {
    final rows = await select(corpusMetaTable).get();
    final meta = {for (final r in rows) r.key: r.value};
    if (!onlineAttached && !articlesAttached) return meta;
    Future<Map<String, String>> metaOf(String schema) async => {
          for (final r in await customSelect('SELECT key, value FROM $schema.corpus_meta_table').get())
            r.read<String>('key'): r.read<String>('value'),
        };
    final online = onlineAttached ? await metaOf('online') : const <String, String>{};
    final articles = articlesAttached ? await metaOf('articles') : const <String, String>{};
    // The game half says what the corpus is; the others add their own credits
    // and dates, and their chunks to the count.
    int chunks(Map<String, String> m) => int.tryParse(m['chunkCount'] ?? '') ?? 0;
    return {
      ...online,
      ...articles,
      ...meta,
      'chunkCount': '${chunks(meta) + chunks(online) + chunks(articles)}',
      'onlineBuiltAt': ?online['dbBuiltAt'],
    };
  }

  Future<List<EntityName>> allEntityNames() async {
    // An unlisted ship part is simulator data, not a name to answer to.
    final itemRows = await (select(items)..where((t) => t.listed.equals(true))).get();
    final shipRows = await select(ships).get();
    final commodityRows = await select(commodities).get();
    final locationRows = await select(locations).get();

    // EntityName.weight: listings + stock rows + stats per id, three grouped
    // counts rather than one query per entity.
    final weight = <String, int>{};
    Future<void> count(String sql) async {
      for (final row in await customSelect(sql).get()) {
        final id = row.read<String>('id');
        weight[id] = (weight[id] ?? 0) + row.read<int>('n');
      }
    }

    await count('SELECT item_id AS id, COUNT(*) AS n FROM shop_inventory GROUP BY item_id');
    await count('SELECT item_id AS id, COUNT(*) AS n FROM ship_loadouts GROUP BY item_id');
    await count('SELECT entity_id AS id, COUNT(*) AS n FROM entity_attributes GROUP BY entity_id');
    await count('SELECT blueprint_id AS id, COUNT(*) AS n FROM blueprint_drops GROUP BY blueprint_id');
    // A blueprint for an item the corpus has is reached through that item;
    // only the rest are names of their own ("Killshot Rifle").
    final standAlone =
        await (select(blueprints)..where((t) => t.outputItemId.isNull())).get();

    EntityName named(String id, String name, String nameNorm, String kind,
            {String? family, bool fuzzy = true}) =>
        EntityName(
            id: id,
            name: name,
            nameNorm: nameNorm,
            kind: kind,
            family: family,
            weight: weight[id] ?? 0,
            fuzzy: fuzzy);
    return [
      for (final r in itemRows)
        named(r.id, r.name, r.nameNorm, 'item',
            family: r.family, fuzzy: r.baseVariant || !kCosmeticItemKindNames.contains(r.kind)),
      for (final r in shipRows) named(r.id, r.name, r.nameNorm, 'ship'),
      for (final r in commodityRows) named(r.id, r.name, r.nameNorm, 'commodity'),
      for (final r in locationRows) named(r.id, r.name, r.nameNorm, 'location'),
      for (final r in standAlone) named(r.id, r.name, r.nameNorm, 'blueprint'),
    ];
  }

  /// Ids of every item of one [ItemKind] (`weaponGun`, `missile`, …).
  Future<List<String>> itemIdsOfKind(String kind) async => [
        for (final i in await (select(items)
              ..where((t) => t.kind.equals(kind) & t.listed.equals(true)))
            .get())
          i.id,
      ];

  /// Item id per game class name of [classNames], whatever their letter case
  /// (the game's log writes some in lower case). Keys are lower case.
  Future<Map<String, String>> itemIdsByClassName(Iterable<String> classNames) async {
    final wanted = [for (final c in classNames) c.toLowerCase()];
    final rows = await (select(gameIds)
          ..where((t) =>
              t.entityKind.equals('item') & t.idType.equals('className') & t.value.lower().isIn(wanted)))
        .get();
    return {for (final r in rows) r.value.toLowerCase(): r.entityId};
  }

  Future<List<Item>> itemsByIds(Iterable<String> ids) =>
      (select(items)..where((t) => t.id.isIn(ids))).get();

  Future<List<BlueprintRow>> blueprintsByIds(Iterable<String> ids) =>
      (select(blueprints)..where((t) => t.id.isIn(ids))).get();

  /// The blueprints that make any of [itemIds].
  Future<List<BlueprintRow>> blueprintsMaking(Iterable<String> itemIds) =>
      (select(blueprints)..where((t) => t.outputItemId.isIn(itemIds))).get();

  /// Every blueprint making something by one of [nameNorms] — two
  /// blueprints can share an output name ("Serac").
  Future<List<BlueprintRow>> blueprintsNamed(Iterable<String> nameNorms) =>
      (select(blueprints)..where((t) => t.nameNorm.isIn(nameNorms))).get();

  Future<List<BlueprintIngredientRow>> ingredientsOf(Iterable<String> blueprintIds) =>
      (select(blueprintIngredients)..where((t) => t.blueprintId.isIn(blueprintIds))).get();

  /// Each drop of [blueprintIds] with its mission, best chance first.
  Future<List<({BlueprintDropRow drop, MissionRow mission})>> dropsOf(
      Iterable<String> blueprintIds) async {
    final query = select(blueprintDrops).join([
      innerJoin(missions, missions.id.equalsExp(blueprintDrops.missionId)),
    ])
      ..where(blueprintDrops.blueprintId.isIn(blueprintIds))
      ..orderBy([OrderingTerm.desc(blueprintDrops.dropChance), OrderingTerm.asc(missions.title)]);
    return [
      for (final row in await query.get())
        (drop: row.readTable(blueprintDrops), mission: row.readTable(missions)),
    ];
  }

  /// How many blueprints there are, and how many a pilot starts with.
  Future<({int total, int defaultCount})> blueprintCounts() async {
    final row = await customSelect(
            'SELECT COUNT(*) AS total, COALESCE(SUM(default_available), 0) AS defaults '
            'FROM blueprints')
        .getSingle();
    return (total: row.read<int>('total'), defaultCount: row.read<int>('defaults'));
  }

  /// Every maker's items of one type/line — [typeKey] is a family minus its
  /// manufacturer (`WeaponGun:LaserRepeater`). The LIKE narrows in SQL; the
  /// exact suffix check drops anything its `_` wildcard over-matched.
  Future<List<Item>> itemsOfFamilyType(String typeKey) async {
    final rows = await (select(items)
          ..where((t) => t.family.like('%:$typeKey') & t.listed.equals(true)))
        .get();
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
          priceRent: row.readTable(shopInventory).priceRent,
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

  /// Every port of one ship or item, parents before children.
  Future<List<PortRow>> portsOf(EntityKind ownerKind, String ownerId) =>
      (select(ports)
            ..where((t) => t.ownerKind.equals(ownerKind.name) & t.ownerId.equals(ownerId))
            ..orderBy([(t) => OrderingTerm.asc(t.path)]))
          .get();

  /// What fits each port of one ship or item.
  Future<List<PortTypeRow>> portTypesOf(EntityKind ownerKind, String ownerId) =>
      (select(portTypes)
            ..where((t) => t.ownerKind.equals(ownerKind.name) & t.ownerId.equals(ownerId)))
          .get();

  Future<List<MineableSiteRow>> sitesFor(String commodityId) async {
    final rows = await (select(mineableSites)
          ..where((t) => t.commodityId.equals(commodityId)))
        .get();
    return [
      for (final r in rows)
        MineableSiteRow(
            commodityId: r.commodityId,
            locationId: r.locationId,
            method: SiteMethod.values.byName(r.method),
            yieldPercent: r.yieldPercent,
            note: r.note),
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

  /// The chunk of [title] at [sourceRef] (an article's piece), if there is one.
  Future<LoreChunk?> pieceOf(String title, String sourceRef) => (select(loreChunks)
        ..where((t) => t.title.equals(title) & t.sourceRef.equals(sourceRef))
        ..limit(1))
      .getSingleOrNull();
}
