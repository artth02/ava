import 'package:ava/game/data/lore/ingest/corpus_integrity.dart';
import 'package:ava/game/data/lore/ingest/draft_rows.dart';
import 'package:flutter_test/flutter_test.dart';

/// A small corpus where every reference resolves.
CorpusDraft _valid() => CorpusDraft(
      manufacturers: const [ManufacturerDraft(id: 'AEGS', name: 'Aegis Dynamics')],
      items: const [
        ItemDraft(
          id: 'KLWE_LaserRepeater_S3',
          name: 'CF-337 Panther Repeater',
          nameNorm: 'cf 337 panther repeater',
          family: 'KLWE:WeaponGun:LaserRepeater',
          kind: 'weaponGun',
          type: 'WeaponGun',
          description: 'A laser repeater.',
        ),
      ],
      ships: const [
        ShipDraft(
          id: 'AEGS_Gladius',
          name: 'Gladius',
          nameNorm: 'gladius',
          manufacturerId: 'AEGS',
          role: 'Light Fighter',
          description: '',
          hardpointSummary: '',
        ),
      ],
      shipLoadouts: const [
        ShipLoadoutDraft(shipId: 'AEGS_Gladius', itemId: 'KLWE_LaserRepeater_S3', port: 'gun'),
      ],
      locations: const [
        LocationDraft(id: 'NYX', name: 'Nyx', nameNorm: 'nyx', kind: 'system'),
        LocationDraft(
            id: 'starmap_levski', name: 'Levski', nameNorm: 'levski', kind: 'station',
            parentId: 'NYX'),
      ],
      shops: const [ShopDraft(id: 'terminal-778', name: 'Levski', locationId: 'starmap_levski')],
      shopInventory: const [ShopInventoryDraft(shopId: 'terminal-778', itemId: 'Agricium', priceBuy: 8379)],
      commodities: const [
        CommodityDraft(id: 'Agricium', name: 'Agricium', nameNorm: 'agricium', kind: 'trade'),
      ],
      attributes: [
        AttributeDraft(
            entityKind: EntityKind.ship,
            entityId: 'AEGS_Gladius',
            measure: Measure.speedMax,
            value: MeasureValue.number(1193)),
      ],
      mineableSites: const [
        MineableSiteDraft(
            commodityId: 'Agricium', locationId: 'NYX', method: SiteMethod.ship, note: 'Ship mining.'),
      ],
    );

void main() {
  _portTests();

  test('a fully resolving corpus passes untouched', () {
    final draft = _valid();
    final report = enforceCorpusIntegrity(draft, chunks: const [
      ChunkDraft(
          kind: 'ship', entityRef: 'AEGS_Gladius', title: 'Gladius', body: '',
          sourceRef: 'game-data', license: 'game-data'),
    ]);

    expect(report.droppedLoadouts, 0);
    expect(draft.shipLoadouts, hasLength(1));
  });

  test('stock-loadout rows naming a never-ingested stub item are dropped and '
      'counted, not fatal', () {
    final draft = _valid()
      ..shipLoadouts.addAll(const [
        ShipLoadoutDraft(shipId: 'AEGS_Gladius', itemId: 'QDRV_WETK_S04_Idris_TEMP', port: 'qd'),
        ShipLoadoutDraft(shipId: 'AEGS_Gladius', itemId: 'QDRV_WETK_S04_Idris_TEMP', port: 'qd2'),
      ]);

    final report = enforceCorpusIntegrity(draft);

    expect(report.droppedLoadouts, 2);
    expect(report.stubItemIds, {'QDRV_WETK_S04_Idris_TEMP'});
    expect(draft.shipLoadouts.map((l) => l.itemId), ['KLWE_LaserRepeater_S3']);
  });

  group('any other dangling reference fails the build', () {
    void expectFails(void Function(CorpusDraft d) breakIt, String mentions) {
      final draft = _valid();
      breakIt(draft);
      expect(
        () => enforceCorpusIntegrity(draft),
        throwsA(isA<StateError>().having((e) => e.message, 'message', contains(mentions))),
      );
    }

    test('a shop at a starmap id no location has (the old UUID bug)', () {
      expectFails(
          (d) => d.shops[0] = const ShopDraft(
              id: 'terminal-778', name: 'Levski',
              locationId: '468d4102-a210-47b5-8bc3-084f791a173c'),
          'shops.locationId');
    });

    test('a loadout on an unknown ship', () {
      expectFails(
          (d) => d.shipLoadouts.add(const ShipLoadoutDraft(
              shipId: 'NOPE', itemId: 'KLWE_LaserRepeater_S3', port: 'gun')),
          'shipLoadouts.shipId');
    });

    test('an attribute of an entity that does not exist', () {
      expectFails(
          (d) => d.attributes.add(AttributeDraft(
              entityKind: EntityKind.item,
              entityId: 'AEGS_Gladius', // a ship id, not an item
              measure: Measure.mass,
              value: MeasureValue.number(1))),
          'attributes.item');
    });

    test('the same measure twice for one entity', () {
      expectFails(
          (d) => d.attributes.add(AttributeDraft(
              entityKind: EntityKind.ship,
              entityId: 'AEGS_Gladius',
              measure: Measure.speedMax,
              value: MeasureValue.number(1200))),
          'duplicate speedMax');
    });

    ImageDraft picture(EntityKind kind, String id) => ImageDraft(
        entityKind: kind,
        entityId: id,
        url: 'https://media.starcitizen.tools/a/ac/$id.png',
        source: 'starcitizen.tools');

    test("an image of an entity that doesn't exist", () {
      expectFails(
          (d) => d.images.add(picture(EntityKind.item, 'AEGS_Gladius')), // a ship id
          'images: item -> AEGS_Gladius');
    });

    test('a second image for one entity', () {
      expectFails(
          (d) => d.images
            ..add(picture(EntityKind.ship, 'AEGS_Gladius'))
            ..add(picture(EntityKind.ship, 'AEGS_Gladius')),
          'a second image for ship AEGS_Gladius');
    });

    CorpusDraft withBlueprint(CorpusDraft d) => d
      ..blueprints.add(const BlueprintDraft(
          id: 'bp1', name: 'Killshot Rifle', nameNorm: 'killshot rifle',
          outputClass: 'none_rifle_multi_01', outputType: 'FPS Weapon', defaultAvailable: false))
      ..missions.add(const MissionDraft(id: 'm1', title: 'A Challenging Contract', illegal: true));

    test('a drop in an unknown mission, an ingredient of an unknown blueprint', () {
      expectFails(
          (d) => withBlueprint(d).blueprintDrops.add(BlueprintDropDraft(
              blueprintId: 'bp1', missionId: 'NOPE', poolId: 'p', dropChance: 1, poolSize: 1)),
          'blueprintDrops.missionId');
      expectFails(
          (d) => withBlueprint(d).blueprintIngredients.add(BlueprintIngredientDraft(
              blueprintId: 'NOPE', name: 'Iron', kind: 'resource', quantityScu: 0.1)),
          'blueprintIngredients.blueprintId');
    });

    test('the same blueprint twice in one pool, or a blueprint making an unknown item', () {
      final drop = BlueprintDropDraft(
          blueprintId: 'bp1', missionId: 'm1', poolId: 'p', dropChance: 1, poolSize: 2);
      expectFails((d) => withBlueprint(d).blueprintDrops.addAll([drop, drop]), 'twice in pool');
      expectFails(
          (d) => withBlueprint(d).blueprints[0] = d.blueprints[0].withOutputItem('NOPE'),
          'blueprints.outputItemId');
    });

    test('a drop naming a blueprint the list lacks is dropped and counted', () {
      final draft = withBlueprint(_valid())
        ..blueprintDrops.addAll([
          BlueprintDropDraft(
              blueprintId: 'bp1', missionId: 'm1', poolId: 'p', dropChance: 1, poolSize: 2),
          BlueprintDropDraft(
              blueprintId: 'GONE', missionId: 'm1', poolId: 'p', dropChance: 1, poolSize: 2),
        ]);
      final report = enforceCorpusIntegrity(draft);
      expect(report.droppedDrops, 1);
      expect(report.unknownBlueprintIds, {'GONE'});
      expect(draft.blueprintDrops.map((d) => d.blueprintId), ['bp1']);
    });

    test('one image per entity passes', () {
      final draft = _valid()
        ..images.add(picture(EntityKind.ship, 'AEGS_Gladius'))
        ..images.add(picture(EntityKind.item, 'KLWE_LaserRepeater_S3'));
      expect(() => enforceCorpusIntegrity(draft), returnsNormally);
    });

    test('a location parent, a mine site, an inventory row and a manufacturer', () {
      expectFails(
          (d) => d.locations.add(const LocationDraft(
              id: 'x', name: 'X', nameNorm: 'x', kind: 'station', parentId: 'GONE')),
          'locations.parentId');
      expectFails(
          (d) => d.mineableSites.add(const MineableSiteDraft(
              commodityId: 'Agricium', locationId: 'GONE', method: SiteMethod.ship, note: '')),
          'mineableSites.locationId');
      expectFails(
          (d) => d.mineableSites.add(const MineableSiteDraft(
              commodityId: 'Agricium', locationId: 'NYX', method: SiteMethod.ship, note: '')),
          'mineableSites: Agricium at NYX by ship twice');
      expectFails(
          (d) => d.shopInventory.add(const ShopInventoryDraft(
              shopId: 'terminal-778', itemId: 'GONE', priceBuy: 1)),
          'shopInventory.itemId');
      expectFails(
          (d) => d.ships[0] = const ShipDraft(
              id: 'AEGS_Gladius', name: 'Gladius', nameNorm: 'gladius', manufacturerId: 'GONE',
              role: '', description: '', hardpointSummary: ''),
          'ships.manufacturerId');
    });

    test('a parent loop in the location tree', () {
      expectFails((d) {
        d.locations
          ..add(const LocationDraft(id: 'a', name: 'A', nameNorm: 'a', kind: 'moon', parentId: 'b'))
          ..add(const LocationDraft(id: 'b', name: 'B', nameNorm: 'b', kind: 'planet', parentId: 'a'));
      }, 'cycle through');
    });
  });

  group('listings price an item, a commodity or a ship', () {
    test('a ship listing (sold and rented) and an item listing pass', () {
      final draft = _valid()
        ..shopInventory.addAll(const [
          ShopInventoryDraft(
              shopId: 'terminal-778', itemId: 'AEGS_Gladius', priceBuy: 1000000, priceRent: 27166),
          ShopInventoryDraft(shopId: 'terminal-778', itemId: 'KLWE_LaserRepeater_S3', priceBuy: 42715),
        ]);
      expect(() => enforceCorpusIntegrity(draft), returnsNormally);
    });

    test('an id two tables share is ambiguous, and fails', () {
      final draft = _valid()
        ..commodities.add(const CommodityDraft(
            id: 'AEGS_Gladius', name: 'Gladius', nameNorm: 'gladius', kind: 'trade'))
        ..shopInventory.add(const ShopInventoryDraft(
            shopId: 'terminal-778', itemId: 'AEGS_Gladius', priceBuy: 1));
      expect(
          () => enforceCorpusIntegrity(draft),
          throwsA(isA<StateError>().having(
              (e) => e.message, 'message', contains('ambiguous: commodity/ship'))));
    });

    test('the same terminal listing an entity twice fails', () {
      final draft = _valid()
        ..shopInventory.add(const ShopInventoryDraft(
            shopId: 'terminal-778', itemId: 'Agricium', priceSell: 9000));
      expect(
          () => enforceCorpusIntegrity(draft),
          throwsA(isA<StateError>()
              .having((e) => e.message, 'message', contains('duplicate terminal-778/Agricium'))));
    });
  });

  test('a chunk pointing at a missing entity fails the build', () {
    expect(
      () => enforceCorpusIntegrity(_valid(), chunks: const [
        ChunkDraft(
            kind: 'item', entityRef: 'GONE', title: 'Gone', body: '',
            sourceRef: 'game-data', license: 'game-data'),
      ]),
      throwsStateError,
    );
  });
}

void _portTests() {
  PortDraft port(String path,
          {String owner = 'AEGS_Gladius',
          EntityKind kind = EntityKind.ship,
          bool editable = false,
          String? stock}) =>
      PortDraft(
        ownerKind: kind,
        ownerId: owner,
        path: path,
        parentPath: path.contains('/') ? path.substring(0, path.lastIndexOf('/')) : null,
        name: path.split('/').last,
        editable: editable,
        stockItemId: stock,
      );

  group('ports', () {
    test('a port holding an ingested item keeps its parent chain; a fixed empty one '
        'with nothing kept under it is dropped as idle', () {
      final draft = _valid()
        ..ports.addAll([
          port('hardpoint_gun'),
          port('hardpoint_gun/class_2', stock: 'KLWE_LaserRepeater_S3'),
          port('hardpoint_light'),
          port('hardpoint_paint', editable: true),
        ]);
      final report = enforceCorpusIntegrity(draft);
      expect(draft.ports.map((p) => p.path),
          ['hardpoint_gun', 'hardpoint_gun/class_2', 'hardpoint_paint']);
      expect(report.idlePorts, 1);
    });

    test('a stock item never ingested empties the port, which is kept when editable', () {
      final draft = _valid()..ports.add(port('hardpoint_seat', editable: true, stock: 'SEAT_Stub'));
      final report = enforceCorpusIntegrity(draft);
      expect(draft.ports.single.stockItemId, isNull);
      expect(report.emptiedPortStock, 1);
      expect(report.unknownStockItemIds, {'SEAT_Stub'});
    });

    test('a path listed twice keeps its first row (the Javelin\'s dashboards)', () {
      final draft = _valid()
        ..ports.addAll([
          port('display', editable: true),
          port('display', editable: true),
        ]);
      expect(enforceCorpusIntegrity(draft).droppedRepeatPorts, 1);
      expect(draft.ports, hasLength(1));
    });

    test('a port of an owner that was never ingested fails the build', () {
      final draft = _valid()..ports.add(port('gun', owner: 'NOPE', editable: true));
      expect(() => enforceCorpusIntegrity(draft), throwsStateError);
    });
  });

  group('unlisted ship parts', () {
    const blade = ItemDraft(
      id: 'Controller_Flight_Gladius',
      name: 'Gladius Standard Flight Blade',
      nameNorm: 'gladius standard flight blade',
      family: 'UNK:FlightController:Generic',
      kind: 'component',
      type: 'FlightController',
      description: '',
      listed: false,
    );

    test('one no port holds is dropped with its stats; one a port holds stays', () {
      final held = _valid()
        ..items.add(blade)
        ..attributes.add(AttributeDraft(
            entityKind: EntityKind.item,
            entityId: blade.id,
            measure: Measure.powerDraw,
            value: MeasureValue.number(6)))
        ..ports.add(port('hardpoint_controller_flight', stock: blade.id));
      expect(pruneUnheldUnlistedItems(held), 0);

      final unheld = _valid()
        ..items.add(blade)
        ..attributes.add(AttributeDraft(
            entityKind: EntityKind.item,
            entityId: blade.id,
            measure: Measure.powerDraw,
            value: MeasureValue.number(6)));
      expect(pruneUnheldUnlistedItems(unheld), 1);
      expect(unheld.items.map((i) => i.id), isNot(contains(blade.id)));
      expect(unheld.attributes.where((a) => a.entityId == blade.id), isEmpty);
    });

    test('a stock loadout drops an unlisted part like a stub: no answer names it', () {
      final draft = _valid()
        ..items.add(blade)
        ..shipLoadouts.add(const ShipLoadoutDraft(
            shipId: 'AEGS_Gladius', itemId: 'Controller_Flight_Gladius', port: 'blade'));
      final report = enforceCorpusIntegrity(draft);
      expect(report.stubItemIds, {'Controller_Flight_Gladius'});
      expect(draft.shipLoadouts.map((l) => l.itemId), ['KLWE_LaserRepeater_S3']);
    });

    test('two items with one id fail the build', () {
      final draft = _valid()..items.add(_valid().items.single);
      expect(() => enforceCorpusIntegrity(draft), throwsStateError);
    });
  });
}
