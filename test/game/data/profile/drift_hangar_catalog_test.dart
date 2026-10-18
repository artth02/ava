import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/profile/drift_hangar_catalog.dart';
import 'package:ava/game/domain/loadout/loadout.dart';
import 'package:ava/game/domain/lore/lore_entities.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/universe_fixtures.dart';

void main() {
  late UniverseDatabase db;
  late DriftHangarCatalog catalog;

  Future<void> item(String id, String name, String type,
          {String? subType, int? size, bool listed = true, String? maker, String? grade}) =>
      db.into(db.items).insert(ItemsCompanion.insert(
            id: id,
            name: name,
            nameNorm: name.toLowerCase(),
            family: 'X:$type',
            kind: ItemKind.weaponGun.name,
            type: type,
            subType: Value(subType),
            size: Value(size),
            grade: Value(grade),
            manufacturerId: Value(maker),
            description: listed ? 'A part.' : '',
            listed: Value(listed),
          ));

  setUp(() async {
    db = UniverseDatabase(NativeDatabase.memory());
    catalog = DriftHangarCatalog(db);
    await db.into(db.manufacturers).insert(ManufacturersCompanion.insert(id: 'klwe', name: 'Klaus & Werner'));
    await item('panther', 'CF-337 Panther Repeater', 'WeaponGun',
        subType: 'Gun', size: 3, maker: 'klwe', grade: 'A');
    await item('badger', 'CF-227 Badger Repeater', 'WeaponGun', subType: 'Gun', size: 2);
    await item('attrition', 'Attrition-4 Repeater', 'WeaponGun', subType: 'Gun', size: 4);
    await item('hidden_gun', 'Internal Gun', 'WeaponGun', subType: 'Gun', size: 3, listed: false);
    // A ship-specific copy of the Panther under the same name.
    await item('panther_gladius', 'CF-337 Panther Repeater', 'WeaponGun',
        subType: 'Gun', size: 3, maker: 'klwe', grade: 'A');
    await item('badger_arrow', 'CF-227 Badger Repeater', 'WeaponGun', subType: 'Gun', size: 2);
    await item('gimbal', 'VariPuck S3 Gimbal Mount', 'Turret', subType: 'GunTurret', size: 3);
    await item('allstop', 'AllStop', 'Shield', size: 1);
    await putMeasures(db, EntityKind.item, 'panther', {Measure.dps: 1193});
    await putMeasures(db, EntityKind.item, 'badger', {Measure.dps: 400, Measure.dpsSustained: 210});
    await db.into(db.shops).insert(ShopsCompanion.insert(id: 'shop', name: 'Centermass'));
    await db.into(db.shopInventory).insert(ShopInventoryCompanion.insert(
        shopId: 'shop', itemId: 'panther', priceBuy: const Value(8379.0)));
    await db.into(db.shops).insert(ShopsCompanion.insert(id: 'shop2', name: 'Dumper'));
    await db.into(db.shopInventory).insert(ShopInventoryCompanion.insert(
        shopId: 'shop2', itemId: 'panther', priceBuy: const Value(7900.0)));
  });
  tearDown(() => db.close());

  test('the picker offers only listed parts of a type and size the port takes, largest first',
      () async {
    const port = PortSpec(
      path: 'gun_nose',
      name: 'hardpoint_gun_nose',
      minSize: 2,
      maxSize: 3,
      editable: true,
      fits: [PortFit('WeaponGun', 'Gun'), PortFit('Turret', 'Gun')],
    );
    final parts = await catalog.partsFor(port);
    // No Attrition (size 4), no Badger (size 2: a gun takes its port's own
    // size only), no internal gun (unlisted), no gimbal (a GunTurret, the
    // port takes Gun turrets), no shield; each name once: the copy a
    // terminal sells, else the generic (shortest) id.
    expect([for (final p in parts) p.spec.id], ['panther']);
    final panther = parts.first;
    expect(panther.maker, 'Klaus & Werner');
    expect(panther.grade, 'A');
    expect(panther.headline, 'DPS 1,193');
    expect(panther.price, 7900.0, reason: 'the cheapest terminal');
    final s2 = await catalog.partsFor(const PortSpec(
        path: 'gun_wing', name: 'hardpoint_gun_wing', maxSize: 2, editable: true, fits: [PortFit('WeaponGun', 'Gun')]));
    expect([for (final p in s2) p.spec.id], ['badger']);
    expect(s2.single.price, isNull);
    expect(s2.single.headline, '400 DPS (210 sustained)', reason: 'DPS said once');
  });

  test('a port with no type takes nothing', () async {
    const port = PortSpec(path: 'x', name: 'x', editable: true);
    expect(await catalog.partsFor(port), isEmpty);
  });

  test('search: every word, names starting with the query first, unlisted items never', () async {
    expect([for (final r in await catalog.search(EntityKind.item, 'repeater')) r.id],
        ['attrition', 'badger', 'panther']);
    expect([for (final r in await catalog.search(EntityKind.item, 'cf repeater')) r.id],
        ['badger', 'panther']);
    expect(await catalog.search(EntityKind.item, 'internal'), isEmpty);
    expect([for (final r in await catalog.search(EntityKind.item, 'allstop')) r.name], ['AllStop']);
  });

  test('pictures: the thumbnail when there is one, else the full picture', () async {
    for (final (id, thumb) in [('panther', 'https://x.test/p-thumb.webp'), ('badger', null)]) {
      await db.into(db.entityImages).insert(EntityImagesCompanion.insert(
            entityKind: EntityKind.item.name,
            entityId: id,
            url: 'https://x.test/$id.png',
            thumbnailUrl: Value(thumb),
            source: 'starcitizen.tools',
          ));
    }
    expect(await catalog.pictures(EntityKind.item, ['panther', 'badger', 'allstop']), {
      'panther': 'https://x.test/p-thumb.webp',
      'badger': 'https://x.test/badger.png',
    });
  });
}
