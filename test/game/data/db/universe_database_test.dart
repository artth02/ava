import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/domain/lore/lore_entities.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late UniverseDatabase db;

  setUp(() => db = UniverseDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('round-trips a manufacturer, item and ship with a stock loadout',
      () async {
    await db.into(db.manufacturers).insert(
        ManufacturersCompanion.insert(id: 'klwe', name: 'Klaus & Werner'));
    await db.into(db.items).insert(ItemsCompanion.insert(
          id: 'klwe_laserrepeater_s3',
          name: 'CF-337 Panther Repeater',
          nameNorm: 'cf 337 panther repeater',
          family: 'KLWE:WeaponGun:LaserRepeater',
          kind: ItemKind.weaponGun.name,
          type: 'LaserRepeater',
          manufacturerId: const Value('klwe'),
          description: 'A size 3 laser repeater.',
        ));
    await db.into(db.ships).insert(ShipsCompanion.insert(
          id: 'aegs_gladius',
          name: 'Gladius',
          nameNorm: 'gladius',
          role: 'Light Fighter',
          description: 'A fast, agile fighter.',
          hardpointSummary: '2x S3 weapon',
        ));
    await db.into(db.shipLoadouts).insert(ShipLoadoutsCompanion.insert(
          shipId: 'aegs_gladius',
          itemId: 'klwe_laserrepeater_s3',
          port: 'hardpoint_weapon_left',
        ));

    final items = await db.itemsOfFamilyType('WeaponGun:LaserRepeater');
    expect(items, hasLength(1));
    expect(items.single.name, 'CF-337 Panther Repeater');
    expect(await db.itemsOfFamilyType('WeaponGun:LaserCannon'), isEmpty);

    final ships = await db.shipsByIds(['aegs_gladius']);
    expect(ships.single.name, 'Gladius');

    final loadout = await db.shipsCarrying(['klwe_laserrepeater_s3']);
    expect(loadout.single.shipId, 'aegs_gladius');

    final names = await db.allEntityNames();
    expect(names.map((e) => e.kind).toSet(), {'item', 'ship'});
  });

  test('a shop listing round-trips separate buy and sell prices', () async {
    await db.into(db.locations).insert(LocationsCompanion.insert(
          id: 'stanton-levski',
          name: 'Levski',
          nameNorm: 'levski',
          kind: 'station',
        ));
    await db.into(db.shops).insert(ShopsCompanion.insert(
          id: 'levski-trade',
          name: 'Trade & Development Division',
          locationId: const Value('stanton-levski'),
        ));
    await db.into(db.manufacturers).insert(
        ManufacturersCompanion.insert(id: 'klwe', name: 'Klaus & Werner'));
    await db.into(db.items).insert(ItemsCompanion.insert(
          id: 'klwe_laserrepeater_s3',
          name: 'CF-337 Panther Repeater',
          nameNorm: 'cf 337 panther repeater',
          family: 'KLWE:WeaponGun:LaserRepeater',
          kind: ItemKind.weaponGun.name,
          type: 'LaserRepeater',
          description: 'A size 3 laser repeater.',
        ));
    await db.into(db.shopInventory).insert(ShopInventoryCompanion.insert(
          shopId: 'levski-trade',
          itemId: 'klwe_laserrepeater_s3',
          priceBuy: const Value(8379.0),
          priceSell: const Value(0.0),
        ));

    final listings = await db.listingsForItems(['klwe_laserrepeater_s3']);
    expect(listings.single.shopName, 'Trade & Development Division');
    expect(listings.single.priceBuy, 8379.0);
    expect(listings.single.priceSell, 0.0);
  });

  test('corpusMeta round-trips as a key/value map', () async {
    await db.into(db.corpusMetaTable).insert(
        CorpusMetaTableCompanion.insert(key: 'corpusVersion', value: '1'));

    expect(await db.corpusMeta(), {'corpusVersion': '1'});
  });

  test('chunk embeddings round-trip as blobs and stream back', () async {
    final embedding = Uint8List.fromList(List.generate(384 * 4, (i) => i % 256));
    await db.into(db.loreChunks).insert(LoreChunksCompanion.insert(
          kind: 'item',
          entityRef: const Value('klwe_laserrepeater_s3'),
          title: 'Panther Repeater',
          body: 'A size 3 laser repeater from Klaus & Werner.',
          sourceRef: 'game-data',
          license: 'game-data',
          embedding: embedding,
        ));

    final vectors = await db.streamChunkVectors().toList();
    expect(vectors, hasLength(1));
    expect(vectors.single.embedding, embedding);
    expect(vectors.single.entityRef, 'klwe_laserrepeater_s3');

    final chunks = await db.chunksByIds([vectors.single.id]);
    expect(chunks.single.title, 'Panther Repeater');
  });

  test('attributesOf returns each entity\'s typed measures, numbers and text', () async {
    Future<void> put(String kind, String id, String measure, {double? n, String? t}) =>
        db.into(db.entityAttributes).insert(EntityAttributesCompanion.insert(
            entityKind: kind, entityId: id, measure: measure,
            numValue: Value(n), textValue: Value(t)));
    await put('item', 'klwe_laserrepeater_s3', 'mass', n: 200);
    await put('item', 'klwe_laserrepeater_s3', 'rarity', t: 'Rare');
    await put('item', 'other', 'mass', n: 150);
    await put('ship', 'klwe_laserrepeater_s3', 'mass', n: 9); // other kind, same id

    final out = await db.attributesOf(EntityKind.item, ['klwe_laserrepeater_s3']);

    expect(out.keys, ['klwe_laserrepeater_s3']);
    expect(out['klwe_laserrepeater_s3'], {
      Measure.mass: MeasureValue.number(200),
      Measure.rarity: MeasureValue.text('Rare'),
    });
  });

  test('an attribute row must hold exactly one of number/text (CHECK)', () async {
    Future<void> put({double? n, String? t}) =>
        db.into(db.entityAttributes).insert(EntityAttributesCompanion.insert(
            entityKind: 'item', entityId: 'x', measure: 'mass',
            numValue: Value(n), textValue: Value(t)));

    await expectLater(put(n: 1, t: 'one'), throwsA(isA<SqliteException>()));
    await expectLater(put(), throwsA(isA<SqliteException>()));
  });

  test('a corpus of another schema version is refused, never migrated', () async {
    await db.close(); // one UniverseDatabase at a time, as in the app
    final old = UniverseDatabase(
        NativeDatabase.memory(setup: (raw) => raw.execute('PRAGMA user_version = 3')));
    addTearDown(old.close);

    await expectLater(old.corpusMeta(), throwsStateError);
  });

  group('every wiki item', () {
    Future<void> item(String id, String name, String kind,
        {bool listed = true, bool base = true}) async {
      await db.into(db.items).insert(ItemsCompanion.insert(
            id: id,
            name: name,
            nameNorm: name.toLowerCase(),
            family: 'X:$kind:Generic',
            kind: kind,
            type: kind,
            description: listed ? 'Flavor.' : '',
            listed: Value(listed),
            baseVariant: Value(base),
          ));
      await db.into(db.entityAttributes).insert(EntityAttributesCompanion.insert(
          entityKind: EntityKind.item.name,
          entityId: id,
          measure: 'mass',
          numValue: Value(id.length.toDouble())));
    }

    test('an unlisted ship part is no name and never a ranking\'s answer; a colour '
        'variant of a cosmetic kind is exact-match only', () async {
      await item('blade', 'Gladius Standard Flight Blade', 'component', listed: false);
      await item('jacket', 'Adrift Shirt', 'clothing');
      await item('jacket_black', 'Adrift Shirt Black', 'clothing', base: false);
      await item('gun_variant', 'CF-337 Panther Repeater Tint', 'weaponGun', base: false);

      final names = {for (final n in await db.allEntityNames()) n.id: n};
      expect(names.keys, unorderedEquals(['jacket', 'jacket_black', 'gun_variant']));
      expect(names['jacket']!.fuzzy, isTrue);
      expect(names['jacket_black']!.fuzzy, isFalse);
      expect(names['gun_variant']!.fuzzy, isTrue); // a gun's variant is still gear

      final heaviest = await db.rankByMeasure(Measure.mass, descending: true, limit: 10);
      expect(heaviest.map((r) => r.id), isNot(contains('blade')));
      expect(await db.itemIdsOfKind('component'), isEmpty);
    });

    test('a ship\'s ports come back parents first, with what fits them', () async {
      Future<void> port(String path, {String? parent}) => db.into(db.ports).insert(
          PortsCompanion.insert(
              ownerKind: EntityKind.ship.name,
              ownerId: 'aegs_gladius',
              path: path,
              parentPath: Value(parent),
              name: path.split('/').last,
              editable: true));
      await port('hardpoint_gun/class_2', parent: 'hardpoint_gun');
      await port('hardpoint_gun');
      await db.into(db.portTypes).insert(PortTypesCompanion.insert(
          ownerKind: EntityKind.ship.name,
          ownerId: 'aegs_gladius',
          path: 'hardpoint_gun/class_2',
          type: 'WeaponGun',
          subType: 'Gun'));
      expect((await db.portsOf(EntityKind.ship, 'aegs_gladius')).map((p) => p.path),
          ['hardpoint_gun', 'hardpoint_gun/class_2']);
      expect((await db.portTypesOf(EntityKind.ship, 'aegs_gladius')).single.subType, 'Gun');
    });
  });
}
