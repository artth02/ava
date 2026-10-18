import 'dart:io';

import 'package:ava/game/data/profile/drift_pilot_profile_repository.dart';
import 'package:ava/game/data/profile/pilot_database.dart';
import 'package:ava/game/domain/profile/pilot_profile.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late PilotDatabase db;
  late DriftPilotProfileRepository repo;
  var clock = DateTime.utc(2026, 9, 28, 12);

  setUp(() {
    db = PilotDatabase(NativeDatabase.memory());
    clock = DateTime.utc(2026, 9, 28, 12);
    repo = DriftPilotProfileRepository(db, now: () => clock = clock.add(const Duration(seconds: 1)));
  });
  tearDown(() => db.close());

  Future<ProfileChange> apply(List<ProfileEdit> edits, [String summary = 'x']) =>
      repo.apply(edits, source: ChangeSource.typed, summary: summary);

  test('a change is kept and can be undone, back to exactly what was there', () async {
    await apply([const AddShip(shipId: 'AEGS_Gladius', name: 'Gladius')]);
    final cargo = await apply([
      const ChangeCargo(commodityId: 'Q', name: 'Quantainium', add: 32),
    ], '32 SCU of Quantainium added');
    expect((await repo.snapshot()).scuOf('Q'), 32);

    expect((await repo.lastChange())!.id, cargo.id);
    expect(await repo.undo(cargo.id), UndoResult.undone);
    final after = await repo.snapshot();
    expect(after.scuOf('Q'), 0);
    expect(after.ships.single.name, 'Gladius');
    expect(await repo.undo(cargo.id), UndoResult.alreadyUndone);
    expect((await repo.lastChange())!.summary, 'x'); // the ship is the newest standing change
  });

  test('an undo that would lose a later change is refused', () async {
    final first = await apply([const ChangeCargo(commodityId: 'Q', name: 'Quantainium', add: 32)]);
    await apply([const ChangeCargo(commodityId: 'Q', name: 'Quantainium', add: 10)]);
    expect(await repo.undo(first.id), UndoResult.changedSince);
    expect((await repo.snapshot()).scuOf('Q'), 42);
  });

  test('cargo never goes below zero, and a hold at zero is gone; places are kept apart',
      () async {
    await apply([
      const ChangeCargo(commodityId: 'Q', name: 'Quantainium', add: 32),
      const ChangeCargo(
          commodityId: 'Q', name: 'Quantainium', set: 10, locationId: 'lor', locationName: 'Lorville'),
    ]);
    expect((await repo.snapshot()).scuOf('Q'), 42);
    await apply([const ChangeCargo(commodityId: 'Q', name: 'Quantainium', add: -50)]);
    final s = await repo.snapshot();
    expect(s.cargo.single.locationName, 'Lorville');
    expect(s.scuOf('Q'), 10);
  });

  test('removing a ship takes its fittings; undo brings both back', () async {
    await apply([const AddShip(shipId: 'ANVL_Arrow', name: 'Arrow')]);
    final arrow = (await repo.snapshot()).ships.single;
    await apply([
      FitParts(ownedShipId: arrow.id, parts: const [
        (portPath: 'gun_left', itemId: 'KLWE_LaserRepeater_S3', itemName: 'CF-337 Panther Repeater'),
      ]),
    ]);
    final removed = await apply([RemoveShip(arrow.id)]);
    expect((await repo.snapshot()).fittings, isEmpty);
    expect(await repo.undo(removed.id), UndoResult.undone);
    final back = await repo.snapshot();
    expect(back.ships.single.id, arrow.id);
    expect(back.fittingsOf(arrow.id).single.itemId, 'KLWE_LaserRepeater_S3');
  });

  test('history lists every change newest first, undone ones marked', () async {
    final a = await apply([const AddBlueprints([(id: 'bp1', name: 'Killshot Rifle')])], 'a');
    await apply([const ChangeItem(itemId: 'rifle', name: 'P4-AR Rifle', delta: 2)], 'b');
    await repo.undo(a.id);
    final history = await repo.watchHistory().first;
    expect(history.map((c) => (c.summary, c.undone)), [('b', false), ('a', true)]);
  });

  group('Hangar edits', () {
    late OwnedShip gladius;

    setUp(() async {
      await apply([const AddShip(shipId: 'AEGS_Gladius', name: 'Gladius')]);
      gladius = (await repo.snapshot()).ships.single;
    });

    FitParts fit(String path, String item) => FitParts(
        ownedShipId: gladius.id, parts: [(portPath: path, itemId: item, itemName: item)]);

    test('a new mount takes the parts fitted under the old one with it; undo brings them back',
        () async {
      await apply([fit('gun_nose/class_2', 'Panther')]);
      await apply([fit('gun_left/class_2', 'Panther')]);
      final swap = await apply([fit('gun_nose', 'FixedMount')]);
      expect((await repo.snapshot()).fittedOn(gladius.id),
          {'gun_nose': 'FixedMount', 'gun_left/class_2': 'Panther'});
      expect(await repo.undo(swap.id), UndoResult.undone);
      expect((await repo.snapshot()).fittedOn(gladius.id),
          {'gun_nose/class_2': 'Panther', 'gun_left/class_2': 'Panther'});
    });

    test('back to stock: one port and what is under it, or the whole ship', () async {
      await apply([fit('gun_nose', 'FixedMount'), fit('gun_nose/class_2', 'Panther')]);
      await apply([fit('shield_left', 'Bulwark')]);
      await apply([ClearFittings(ownedShipId: gladius.id, portPaths: const ['gun_nose'])]);
      expect((await repo.snapshot()).fittedOn(gladius.id), {'shield_left': 'Bulwark'});
      final all = await apply([ClearFittings(ownedShipId: gladius.id)]);
      expect((await repo.snapshot()).fittings, isEmpty);
      expect(await repo.undo(all.id), UndoResult.undone);
      expect((await repo.snapshot()).fittedOn(gladius.id), {'shield_left': 'Bulwark'});
    });

    test('a nickname is set, trimmed, cleared by a blank, and undone', () async {
      final named = await apply([RenameShip(ownedShipId: gladius.id, nickname: '  Blue Two ')]);
      expect((await repo.snapshot()).ships.single.nickname, 'Blue Two');
      await apply([RenameShip(ownedShipId: gladius.id, nickname: ' ')]);
      expect((await repo.snapshot()).ships.single.nickname, isNull);
      expect(await repo.undo(named.id), UndoResult.changedSince);
    });

    test("a crafted part's quality is kept, changed, cleared, undone", () async {
      final set = await apply([
        SetPartQuality(ownedShipId: gladius.id, portPath: 'cooler_left', itemId: 'ColdSnap', quality: 820),
      ]);
      expect((await repo.snapshot()).qualitiesOn(gladius.id), {'cooler_left': (itemId: 'ColdSnap', quality: 820)});
      await apply([
        SetPartQuality(ownedShipId: gladius.id, portPath: 'cooler_left', itemId: 'ColdSnap', quality: 300),
      ]);
      expect((await repo.snapshot()).qualitiesOn(gladius.id)['cooler_left']!.quality, 300);
      expect(await repo.undo(set.id), UndoResult.changedSince);
      final cleared =
          await apply([SetPartQuality(ownedShipId: gladius.id, portPath: 'cooler_left', itemId: 'ColdSnap')]);
      expect((await repo.snapshot()).qualities, isEmpty);
      expect(await repo.undo(cleared.id), UndoResult.undone);
      expect((await repo.snapshot()).qualitiesOn(gladius.id)['cooler_left']!.quality, 300);
    });

    test('a quality outside 1-1000 is refused, nothing written', () async {
      await expectLater(
          apply([SetPartQuality(ownedShipId: gladius.id, portPath: 'c', itemId: 'C', quality: 0)]),
          throwsArgumentError);
      expect((await repo.snapshot()).qualities, isEmpty);
    });

    test('a new part in the port, back to stock or the ship removed: its quality goes too', () async {
      await apply([
        fit('gun_nose', 'FixedMount'),
        SetPartQuality(ownedShipId: gladius.id, portPath: 'gun_nose/class_2', itemId: 'Panther', quality: 900),
        SetPartQuality(ownedShipId: gladius.id, portPath: 'shield_left', itemId: 'Bulwark', quality: 700),
      ]);
      final swap = await apply([fit('gun_nose', 'OtherMount')]);
      expect((await repo.snapshot()).qualitiesOn(gladius.id).keys, ['shield_left']);
      expect(await repo.undo(swap.id), UndoResult.undone);
      expect((await repo.snapshot()).qualitiesOn(gladius.id), hasLength(2));
      await apply([ClearFittings(ownedShipId: gladius.id, portPaths: const ['shield_left'])]);
      expect((await repo.snapshot()).qualitiesOn(gladius.id).keys, ['gun_nose/class_2']);
      await apply([RemoveShip(gladius.id)]);
      expect((await repo.snapshot()).qualities, isEmpty);
    });

    test('a blueprint is removed, and undo gives it back', () async {
      await apply([const AddBlueprints([(id: 'bp1', name: 'Killshot Rifle')])]);
      final removed = await apply([const RemoveBlueprints(['bp1'])]);
      expect((await repo.snapshot()).blueprints, isEmpty);
      expect(await repo.undo(removed.id), UndoResult.undone);
      expect((await repo.snapshot()).hasBlueprint('bp1'), isTrue);
    });
  });

  group('personal loadouts', () {
    FitGear fit(String loadout, String path, String item) =>
        FitGear(loadoutId: loadout, parts: [(slotPath: path, itemId: item, itemName: item)]);

    test('created, filled, renamed; a new weapon drops the attachments of the old one', () async {
      await apply([const AddLoadout(id: 'L1', name: ' Bounty run ')]);
      await apply([fit('L1', 'core', 'heavy_core'), fit('L1', 'wep_stocked_3', 'rifle')]);
      await apply([fit('L1', 'wep_stocked_3/optics_attach', 'scope')]);
      await apply([const RenameLoadout(loadoutId: 'L1', name: 'Bunker')]);
      var s = await repo.snapshot();
      expect(s.loadouts.single.name, 'Bunker');
      expect(s.gearOf('L1'),
          {'core': 'heavy_core', 'wep_stocked_3': 'rifle', 'wep_stocked_3/optics_attach': 'scope'});

      final swap = await apply([fit('L1', 'wep_stocked_3', 'shotgun')]);
      s = await repo.snapshot();
      expect(s.gearOf('L1'), {'core': 'heavy_core', 'wep_stocked_3': 'shotgun'});
      expect(await repo.undo(swap.id), UndoResult.undone);
      expect((await repo.snapshot()).gearOf('L1')['wep_stocked_3/optics_attach'], 'scope');
    });

    test('a copy takes the gear; deleting takes it too, and undo brings it all back', () async {
      await apply([const AddLoadout(id: 'L1', name: 'A')]);
      await apply([fit('L1', 'helmet', 'helmet'), fit('L1', 'legs', 'legs')]);
      await apply([const AddLoadout(id: 'L2', name: 'B', copyOf: 'L1')]);
      expect((await repo.snapshot()).gearOf('L2'), {'helmet': 'helmet', 'legs': 'legs'});

      final removed = await apply([const RemoveLoadout('L1')]);
      var s = await repo.snapshot();
      expect(s.loadouts.map((l) => l.id), ['L2']);
      expect(s.gearOf('L1'), isEmpty);
      expect(await repo.undo(removed.id), UndoResult.undone);
      s = await repo.snapshot();
      expect(s.loadouts.map((l) => l.id), ['L1', 'L2']);
      expect(s.gearOf('L1'), {'helmet': 'helmet', 'legs': 'legs'});
    });

    test('one loadout worn at a time; emptying a slot empties what is under it', () async {
      await apply([const AddLoadout(id: 'L1', name: 'A'), const AddLoadout(id: 'L2', name: 'B')]);
      await apply([const SetWearing('L1')]);
      final second = await apply([const SetWearing('L2')]);
      expect([for (final l in (await repo.snapshot()).loadouts) (l.id, l.wearing)],
          [('L1', false), ('L2', true)]);
      expect(await repo.undo(second.id), UndoResult.undone);
      expect((await repo.snapshot()).loadouts.where((l) => l.wearing).single.id, 'L1');

      await apply([fit('L2', 'wep_sidearm', 'pistol'), fit('L2', 'wep_sidearm/optics_attach', 'dot')]);
      await apply([const ClearGear(loadoutId: 'L2', slotPaths: ['wep_sidearm'])]);
      expect((await repo.snapshot()).gearOf('L2'), isEmpty);
    });
  });

  group('places', () {
    test('a place is added empty, kept, and undone', () async {
      final added = await apply([const AddPlace(locationId: 'lor', name: 'Lorville')]);
      expect((await repo.snapshot()).places.single.name, 'Lorville');
      expect(await repo.undo(added.id), UndoResult.undone);
      expect((await repo.snapshot()).places, isEmpty);
    });

    test('the same item at two places is two counts; removing one leaves the other', () async {
      await apply([
        const ChangeItem(itemId: 'rifle', name: 'P4-AR', delta: 2, locationId: 'lor', locationName: 'Lorville'),
        const ChangeItem(itemId: 'rifle', name: 'P4-AR', delta: 1),
      ]);
      var s = await repo.snapshot();
      expect(s.countOf('rifle'), 3);
      expect(s.inventory.where((i) => i.locationId == 'lor').single.quantity, 2);
      expect(s.placesInUse.single.name, 'Lorville', reason: 'a place an item names is in use');

      final gone = await apply([const ChangeItem(itemId: 'rifle', name: 'P4-AR', delta: -1)]);
      s = await repo.snapshot();
      expect(s.inventory.single.locationId, 'lor');
      expect(await repo.undo(gone.id), UndoResult.undone);
      expect((await repo.snapshot()).countOf('rifle'), 3);
    });

    test('a place still holding cargo or items is not removed', () async {
      await apply([
        const AddPlace(locationId: 'lor', name: 'Lorville'),
        const ChangeCargo(commodityId: 'Q', name: 'Quantainium', add: 8, locationId: 'lor', locationName: 'Lorville'),
      ]);
      expect(() => apply([const RemovePlace('lor')]), throwsStateError);
      expect((await repo.snapshot()).places, hasLength(1));
    });
  });

  test('a schema 3 pilot.sqlite: its items keep their counts with no place, and places work', () async {
    final dir = Directory.systemTemp.createTempSync('ava_pilot_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}${Platform.pathSeparator}pilot.sqlite');
    final v3 = PilotDatabase(NativeDatabase(file));
    await DriftPilotProfileRepository(v3).apply([const ChangeItem(itemId: 'rifle', name: 'P4-AR', delta: 2)],
        source: ChangeSource.typed, summary: '2 added');
    // Schema 3's items table: no place, keyed by the item alone.
    await v3.customStatement('DROP TABLE storage_locations');
    await v3.customStatement('ALTER TABLE inventory_items RENAME TO old_items');
    await v3.customStatement('CREATE TABLE inventory_items (item_id TEXT NOT NULL, name TEXT NOT NULL, '
        'quantity INTEGER NOT NULL, created_at TEXT NOT NULL, updated_at TEXT NOT NULL, PRIMARY KEY (item_id))');
    await v3.customStatement('INSERT INTO inventory_items SELECT item_id, name, quantity, created_at, updated_at FROM old_items');
    await v3.customStatement('DROP TABLE old_items');
    await v3.customStatement('PRAGMA user_version = 3');
    await v3.close();

    final v4 = PilotDatabase(NativeDatabase(file));
    addTearDown(v4.close);
    final migrated = DriftPilotProfileRepository(v4);
    final item = (await migrated.snapshot()).inventory.single;
    expect((item.quantity, item.locationId), (2, null));
    await migrated.apply([const ChangeItem(itemId: 'rifle', name: 'P4-AR', delta: 1, locationId: 'lor')],
        source: ChangeSource.manual, summary: '1 at Lorville');
    expect((await migrated.snapshot()).countOf('rifle'), 3);
  });

  test('a fresh pilot.sqlite is the current schema', () async {
    final row = await db.customSelect('PRAGMA user_version').getSingle();
    expect(row.read<int>('user_version'), PilotDatabase.kSchemaVersion);
  });

  test('a schema 2 pilot.sqlite gets the part quality table and keeps its loadouts', () async {
    final dir = Directory.systemTemp.createTempSync('ava_pilot_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}${Platform.pathSeparator}pilot.sqlite');
    final v2 = PilotDatabase(NativeDatabase(file));
    await DriftPilotProfileRepository(v2)
        .apply([const AddLoadout(id: 'L1', name: 'A')], source: ChangeSource.manual, summary: 'A');
    await v2.customStatement('DROP TABLE part_qualities');
    await v2.customStatement('DROP TABLE storage_locations');
    await v2.customStatement('PRAGMA user_version = 2');
    await v2.close();

    final v3 = PilotDatabase(NativeDatabase(file));
    addTearDown(v3.close);
    final migrated = DriftPilotProfileRepository(v3);
    expect((await migrated.snapshot()).loadouts.single.name, 'A');
    await migrated.apply(
        [const SetPartQuality(ownedShipId: 's', portPath: 'p', itemId: 'i', quality: 600)],
        source: ChangeSource.manual,
        summary: 'q');
    expect((await migrated.snapshot()).qualities.single.quality, 600);
  });

  test('a schema 1 pilot.sqlite is migrated to the current schema and keeps what it held', () async {
    final dir = Directory.systemTemp.createTempSync('ava_pilot_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}${Platform.pathSeparator}pilot.sqlite');

    // Schema 1: today's tables minus the loadouts.
    final v1 = PilotDatabase(NativeDatabase(file));
    await DriftPilotProfileRepository(v1).apply([const AddShip(shipId: 'AEGS_Gladius', name: 'Gladius')],
        source: ChangeSource.typed, summary: 'a Gladius added');
    await v1.customStatement('DROP TABLE personal_loadouts');
    await v1.customStatement('DROP TABLE gear_fittings');
    await v1.customStatement('DROP TABLE part_qualities');
    await v1.customStatement('DROP TABLE storage_locations');
    await v1.customStatement('PRAGMA user_version = 1');
    await v1.close();

    final v2 = PilotDatabase(NativeDatabase(file));
    addTearDown(v2.close);
    final migrated = DriftPilotProfileRepository(v2);
    expect((await migrated.snapshot()).ships.single.name, 'Gladius');
    await migrated.apply([const AddLoadout(id: 'L1', name: 'A')], source: ChangeSource.manual, summary: 'A');
    expect((await migrated.snapshot()).loadouts.single.name, 'A');
    expect((await v2.customSelect('PRAGMA user_version').getSingle()).read<int>('user_version'), PilotDatabase.kSchemaVersion);
  });
}
