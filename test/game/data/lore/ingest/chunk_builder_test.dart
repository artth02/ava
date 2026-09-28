import 'package:ava/game/data/lore/ingest/chunk_builder.dart';
import 'package:ava/game/data/lore/ingest/corpus_manifest.dart';
import 'package:ava/game/data/lore/ingest/draft_rows.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an item chunk is a fact card, stock/sold lines, then prose', () {
    final draft = CorpusDraft(
      manufacturers: const [ManufacturerDraft(id: 'KLWE', name: 'Klaus & Werner')],
      items: const [
        ItemDraft(
          id: 'KLWE_LaserRepeater_S3',
          name: 'CF-337 Panther Repeater',
          nameNorm: 'cf 337 panther repeater',
          family: 'KLWE:WeaponGun:LaserRepeater',
          kind: 'weaponGun',
          type: 'WeaponGun',
          subType: 'Gun',
          size: 3,
          grade: 'A',
          manufacturerId: 'KLWE',
          description: 'A true fire-and-forget weapon.',
        ),
      ],
      attributes: [
        AttributeDraft(
            entityKind: EntityKind.item,
            entityId: 'KLWE_LaserRepeater_S3',
            measure: Measure.dps,
            value: MeasureValue.number(545.6)),
        AttributeDraft(
            entityKind: EntityKind.item,
            entityId: 'KLWE_LaserRepeater_S3',
            measure: Measure.rateOfFire,
            value: MeasureValue.number(750)),
      ],
      ships: const [
        ShipDraft(
          id: 'AEGS_Gladius',
          name: 'Gladius',
          nameNorm: 'gladius',
          manufacturerId: 'AEGS',
          role: 'Light Fighter',
          description: 'A fast, agile fighter.',
          hardpointSummary: '3x S3 weapon',
        ),
      ],
      shipLoadouts: const [
        ShipLoadoutDraft(
            shipId: 'AEGS_Gladius', itemId: 'KLWE_LaserRepeater_S3', port: 'p'),
      ],
      shops: const [ShopDraft(id: 'terminal-778', name: 'Levski')],
      shopInventory: const [
        ShopInventoryDraft(
            shopId: 'terminal-778', itemId: 'KLWE_LaserRepeater_S3', priceBuy: 12500),
      ],
    );

    final chunks = buildChunks(draft);
    final item = chunks.singleWhere((c) => c.kind == 'item');

    expect(item.title, 'CF-337 Panther Repeater');
    expect(item.body, contains('CF-337 Panther Repeater.'));
    expect(item.body, contains('size 3,'));
    expect(item.body, contains('grade A,'));
    expect(item.body, contains('by Klaus & Werner.'));
    expect(item.body, contains('DPS 545.6, 750 rpm.'));
    expect(item.body, contains('Stock on: Gladius.'));
    expect(item.body, contains('Sold at: Levski (12500 aUEC).'));
    expect(item.body, contains('A true fire-and-forget weapon.'));
  });

  test('an item nobody stocks or sells says so plainly, not silently', () {
    final draft = CorpusDraft(items: const [
      ItemDraft(
        id: 'x',
        name: 'Widget',
        nameNorm: 'widget',
        family: 'UNK:Misc:Generic',
        kind: 'utility',
        type: 'Misc',
        description: '',
      ),
    ]);

    final chunk = buildChunks(draft).single;
    expect(chunk.body, contains('Stock on: none.'));
    expect(chunk.body, contains('Sold at: no vendor data.'));
  });

  test('a ship chunk includes crew, cargo and the hardpoint summary', () {
    AttributeDraft ship(Measure m, double v) => AttributeDraft(
        entityKind: EntityKind.ship, entityId: 'AEGS_Gladius', measure: m, value: MeasureValue.number(v));
    final draft = CorpusDraft(
      ships: const [
        ShipDraft(
          id: 'AEGS_Gladius',
          name: 'Gladius',
          nameNorm: 'gladius',
          role: 'Light Fighter',
          description: 'A fast, agile fighter.',
          hardpointSummary: '3x S3 weapon',
        ),
      ],
      attributes: [
        ship(Measure.crewMin, 1),
        ship(Measure.crewMax, 1),
        ship(Measure.cargoScu, 0),
      ],
    );

    final chunk = buildChunks(draft).single;
    expect(chunk.kind, 'ship');
    expect(chunk.body, contains('Crew 1.'));
    expect(chunk.body, isNot(contains('Cargo')), reason: '0 SCU is not worth a line');
    expect(chunk.body, contains('3x S3 weapon.'));
    expect(chunk.body, isNot(contains('Sold at')), reason: 'no listing, no line');
  });

  test('a ship chunk says where it is sold and rented, cheapest first, five named', () {
    final draft = CorpusDraft(
      ships: const [
        ShipDraft(
          id: 'AEGS_Avenger_Titan',
          name: 'Avenger Titan',
          nameNorm: 'avenger titan',
          role: 'Light Freight',
          description: '',
          hardpointSummary: '',
        ),
      ],
      shops: [for (var i = 1; i <= 7; i++) ShopDraft(id: 't$i', name: 'Terminal $i')],
      shopInventory: [
        const ShopInventoryDraft(shopId: 't1', itemId: 'AEGS_Avenger_Titan', priceBuy: 1358280),
        const ShopInventoryDraft(shopId: 't2', itemId: 'AEGS_Avenger_Titan', priceBuy: 1290370),
        for (var i = 3; i <= 7; i++)
          ShopInventoryDraft(shopId: 't$i', itemId: 'AEGS_Avenger_Titan', priceRent: 27000.0 + i),
      ],
    );

    final body = buildChunks(draft).single.body;
    expect(body, contains('Sold at: Terminal 2 (1290370 aUEC), Terminal 1 (1358280 aUEC).'));
    expect(body, contains('Rented at: Terminal 3 (27003 aUEC), Terminal 4 (27004 aUEC), '
        'Terminal 5 (27005 aUEC), Terminal 6 (27006 aUEC), Terminal 7 (27007 aUEC).'));
  });

  test('a location with no prose produces no chunk', () {
    final draft = CorpusDraft(locations: const [
      LocationDraft(id: 'x', name: 'X', nameNorm: 'x', kind: 'station'),
    ]);
    expect(buildChunks(draft), isEmpty);
  });

  test('galactapedia chunks already on the draft pass through untouched', () {
    final draft = CorpusDraft(chunks: const [
      ChunkDraft(
        kind: 'prose',
        title: 'Claw Salamanders',
        body: 'An outlaw faction.',
        sourceRef: 'galactapedia:1',
        license: kLicenseCigText,
      ),
    ]);
    expect(buildChunks(draft).single.title, 'Claw Salamanders');
  });

  test('no chunk for an unlisted ship part or a cosmetic colour variant; the base '
      'jacket and a gun variant keep theirs', () {
    ItemDraft item(String id, String kind, {bool listed = true, bool base = true}) => ItemDraft(
          id: id,
          name: id,
          nameNorm: id,
          family: 'X:$kind:Generic',
          kind: kind,
          type: kind,
          description: listed ? 'Flavor.' : '',
          listed: listed,
          baseVariant: base,
        );
    final chunks = buildChunks(CorpusDraft(items: [
      item('blade', 'component', listed: false),
      item('jacket', 'clothing'),
      item('jacket_black', 'clothing', base: false),
      item('gun_tint', 'weaponGun', base: false),
    ]));
    expect(chunks.map((c) => c.entityRef), ['jacket', 'gun_tint']);
  });
}
