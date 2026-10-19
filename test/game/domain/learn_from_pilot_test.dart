import 'package:ava/game/data/profile/drift_pilot_profile_repository.dart';
import 'package:ava/game/data/profile/pilot_database.dart';
import 'package:ava/game/domain/loadout/loadout.dart';
import 'package:ava/game/domain/lore/lore_entities.dart';
import 'package:ava/game/domain/profile/pilot_profile.dart';
import 'package:ava/game/domain/profile/profile_catalog.dart';
import 'package:ava/game/domain/profile/profile_questions.dart';
import 'package:ava/game/domain/profile/profile_statement.dart';
import 'package:ava/game/domain/usecases/learn_from_pilot.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

const _panther = ItemSpec(
    id: 'KLWE_LaserRepeater_S3', name: 'CF-337 Panther Repeater', type: 'WeaponGun',
    subType: 'Gun', size: 3);
const _gatling = ItemSpec(
    id: 'BEHR_BallisticGatling_S3', name: 'Mantis GT-220 Gatling', type: 'WeaponGun',
    subType: 'Gun', size: 3);
const _mount = ItemSpec(id: 'Mount_Gimbal_S3', name: 'VariPuck S3 Gimbal Mount', type: 'Turret',
    subType: 'GunTurret', size: 3);
const _allStop =
    ItemSpec(id: 'SHLD_AllStop', name: 'AllStop', type: 'Shield', size: 1);

/// The Gladius's gun and shield ports as the corpus has them (trimmed):
/// three gimbal mounts, each holding a size 3 gun.
PortSpec _gunMount(String side, String gun) => PortSpec(
      path: 'hardpoint_gun_$side',
      name: 'hardpoint_gun_$side',
      category: 'Turrets',
      minSize: 3,
      maxSize: 3,
      editable: true,
      stockItemId: _mount.id,
      fits: const [PortFit('Turret', 'Gun'), PortFit('WeaponGun', 'Gun')],
    );
PortSpec _gunSlot(String side, String gun) => PortSpec(
      path: 'hardpoint_gun_$side/hardpoint_class_2',
      parentPath: 'hardpoint_gun_$side',
      name: 'hardpoint_class_2',
      minSize: 3,
      maxSize: 3,
      editable: true,
      stockItemId: gun,
      fits: const [PortFit('WeaponGun', 'Gun')],
    );
final _gladiusPorts = [
  _gunMount('left_wing', _panther.id),
  _gunSlot('left_wing', _panther.id),
  _gunMount('right_wing', _panther.id),
  _gunSlot('right_wing', _panther.id),
  _gunMount('nose', _gatling.id),
  _gunSlot('nose', _gatling.id),
  PortSpec(
      path: 'hardpoint_shield_left',
      name: 'hardpoint_shield_left',
      category: 'Shields',
      minSize: 1,
      maxSize: 1,
      editable: true,
      stockItemId: _allStop.id,
      fits: const [PortFit('Shield')]),
];

class _Catalog implements ProfileCatalog {
  @override
  Future<List<PortSpec>> shipPorts(String shipId) async =>
      shipId == 'AEGS_Gladius' ? _gladiusPorts : const [];
  @override
  Future<List<PortSpec>> itemPorts(String itemId) async => const [];
  @override
  Future<Map<String, ItemSpec>> items(Iterable<String> ids) async => {
        for (final s in [_panther, _gatling, _mount, _allStop])
          if (ids.contains(s.id)) s.id: s,
      };
  @override
  Future<List<({String id, String name})>> blueprintsFor(EntityRef target) async =>
      target.id == 'killshot' ? const [(id: 'bp-killshot', name: 'Killshot Rifle')] : const [];
  @override
  Future<({double price, String where})?> bestSellPrice(String commodityId) async =>
      commodityId == 'Q' ? (price: 22000.0, where: 'CRU-L1 Ambitious Dream Station') : null;
}

const _gladius = EntityRef(kind: EntityKind.ship, id: 'AEGS_Gladius', name: 'Gladius');
const _quant = EntityRef(kind: EntityKind.commodity, id: 'Q', name: 'Quantainium');

EntityHit _hit(EntityRef r) => EntityHit(ref: r, score: 1, matchedText: r.name);

void main() {
  late PilotDatabase db;
  late DriftPilotProfileRepository repo;
  late LearnFromPilot learn;

  setUp(() {
    db = PilotDatabase(NativeDatabase.memory());
    repo = DriftPilotProfileRepository(db);
    learn = LearnFromPilot(repository: repo, catalog: _Catalog());
  });
  tearDown(() => db.close());

  Future<String> say(ProfileStatement s) async =>
      (await learn.learn(s, source: ChangeSource.voice)).reply;

  test('ships: bought, another, sold', () async {
    expect(await say(const ShipBought(_gladius)), 'Noted: you own a Gladius.');
    expect(await say(const ShipBought(_gladius)), "Noted: another Gladius, that's 2 in your hangar.");
    expect(await say(const ShipSold(_gladius)), 'Noted: removed the Gladius added last, 1 left.');
    expect((await repo.snapshot()).ships, hasLength(1));
  });

  test('items lost come from wherever they are kept, those with no place first', () async {
    const rifle = EntityRef(kind: EntityKind.item, id: 'p4', name: 'P4-AR Rifle');
    await repo.apply([
      const ChangeItem(itemId: 'p4', name: 'P4-AR Rifle', delta: 2, locationId: 'lor', locationName: 'Lorville'),
      const ChangeItem(itemId: 'p4', name: 'P4-AR Rifle', delta: 1),
    ], source: ChangeSource.manual, summary: '3 rifles');
    expect(await say(const ItemLost(item: rifle, count: 2)), 'Noted: 2 P4-AR Rifles gone, 1 left.');
    final left = (await repo.snapshot()).inventory.single;
    expect((left.locationId, left.quantity), ('lor', 1));
  });

  test('cargo: added, a total, sold in part and more than held', () async {
    expect(await say(const CargoGained(commodity: _quant, scu: 32)),
        'Noted: 32 SCU of Quantainium, 32 SCU in total.');
    expect(await say(const CargoGained(commodity: _quant, scu: 32)),
        'Noted: 32 SCU of Quantainium, 64 SCU in total.');
    expect(await say(const CargoSold(commodity: _quant, scu: 16)),
        'Noted: 16 SCU of Quantainium gone, 48 SCU left.');
    expect(await say(const CargoSold(commodity: _quant, scu: 100)),
        'You only had 48 SCU of Quantainium on record, so that is all of it now.');
    expect(await say(const CargoSold(commodity: _quant)), "You don't have any Quantainium on record.");
  });

  test('a fit goes where a part of the same type is, says what it replaced, and needs the '
      'ship on record', () async {
    const item = EntityRef(kind: EntityKind.item, id: 'BEHR_BallisticGatling_S3',
        name: 'Mantis GT-220 Gatling');
    expect(await say(const PartsFitted(item: item, count: 2, ship: _gladius)),
        startsWith("You don't have a Gladius on record yet."));
    await say(const ShipBought(_gladius));
    expect(await say(const PartsFitted(item: item, count: 3, ship: _gladius)),
        'Noted: 2 Mantis GT-220 Gatlings on your Gladius, replacing 2 CF-337 Panther Repeaters.'
        ' Only 2 fit.');
    final owned = (await repo.snapshot()).ships.single;
    expect((await repo.snapshot()).fittingsOf(owned.id).map((f) => f.portPath), [
      'hardpoint_gun_left_wing/hardpoint_class_2',
      'hardpoint_gun_right_wing/hardpoint_class_2',
    ]);
  });

  test('choosePorts: like for like first, never the mount above a slot that takes it', () {
    final effective = {for (final p in _gladiusPorts) p.path: p.stockItemId!};
    final specs = {for (final s in [_panther, _gatling, _mount, _allStop]) s.id: s};
    expect(choosePorts(_gladiusPorts, effective, specs, _panther, 5).map((p) => p.path), [
      'hardpoint_gun_nose/hardpoint_class_2', // the one gun not already a Panther
    ]);
  });

  test('blueprints, undo and asking back', () async {
    const rifle = EntityRef(kind: EntityKind.item, id: 'killshot', name: 'Killshot Rifle');
    expect(await say(const BlueprintGained(rifle)), 'Noted: the Killshot Rifle blueprint.');
    expect(await say(const BlueprintGained(rifle)), 'You already have the Killshot Rifle blueprint.');
    expect(await say(const UndoLast()), 'Undone: the Killshot Rifle blueprint added.');
    expect((await repo.snapshot()).blueprints, isEmpty);
    expect(await say(const UndoLast()), 'Nothing to undo.');
    expect(await say(const Unresolved('amount')), startsWith('How much?'));
  });

  group('questions about the pilot\'s own things', () {
    final questions = ProfileQuestions(_Catalog());
    Future<String?> ask(String q, [List<EntityHit> hits = const [], String? addressed]) async =>
        questions.answer(q, hits, await repo.snapshot(), addressedShipId: addressed);

    test('ships, cargo, blueprints', () async {
      expect(await ask('What ships do I own?'), startsWith("You haven't told me about any ships"));
      await say(const ShipBought(_gladius));
      await say(const ShipBought(_gladius));
      expect(await ask('What ships do I own?'), 'You own 2 Gladius.');
      expect(await ask('How much Quantainium do I have?', [_hit(_quant)]),
          "You don't have any Quantainium on record.");
      await say(const CargoGained(commodity: _quant, scu: 64));
      expect(await ask('How much Quantainium do I have?', [_hit(_quant)]),
          'You have 64 SCU of Quantainium.');
      expect(await ask('What are my blueprints?'), isNull); // lore says it, with the counts
      expect(await ask('Where can I mine Quantainium?', [_hit(_quant)]), isNull);
    });

    test("what's on my ship: stock, with what the pilot fitted marked", () async {
      await say(const ShipBought(_gladius));
      const gatling = EntityRef(kind: EntityKind.item, id: 'BEHR_BallisticGatling_S3',
          name: 'Mantis GT-220 Gatling');
      await say(const PartsFitted(item: gatling, count: 1, ship: _gladius));
      expect(await ask("What's on my Gladius?", [_hit(_gladius)]),
          'Your Gladius has a CF-337 Panther Repeater, a Mantis GT-220 Gatling, '
          'a Mantis GT-220 Gatling (yours) and an AllStop.');
      expect(await ask("What's your loadout?", const [], 'AEGS_Gladius'),
          startsWith('Your Gladius has'));
    });

    test('what my cargo would fetch', () async {
      await say(const CargoGained(commodity: _quant, scu: 32));
      expect(await questions.sellWorth('Q', await repo.snapshot()),
          'Your 32 SCU would fetch about 704,000 aUEC at CRU-L1 Ambitious Dream Station.');
    });
  });
}
