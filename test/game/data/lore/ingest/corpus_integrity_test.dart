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
        MineableSiteDraft(commodityId: 'Agricium', locationId: 'NYX', note: 'Ship mining.'),
      ],
    );

void main() {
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

    test('a location parent, a mine site, an inventory row and a manufacturer', () {
      expectFails(
          (d) => d.locations.add(const LocationDraft(
              id: 'x', name: 'X', nameNorm: 'x', kind: 'station', parentId: 'GONE')),
          'locations.parentId');
      expectFails(
          (d) => d.mineableSites.add(const MineableSiteDraft(
              commodityId: 'Agricium', locationId: 'GONE', note: '')),
          'mineableSites.locationId');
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
