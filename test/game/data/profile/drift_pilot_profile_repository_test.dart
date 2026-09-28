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

    test('a blueprint is removed, and undo gives it back', () async {
      await apply([const AddBlueprints([(id: 'bp1', name: 'Killshot Rifle')])]);
      final removed = await apply([const RemoveBlueprints(['bp1'])]);
      expect((await repo.snapshot()).blueprints, isEmpty);
      expect(await repo.undo(removed.id), UndoResult.undone);
      expect((await repo.snapshot()).hasBlueprint('bp1'), isTrue);
    });
  });

  test('a fresh pilot.sqlite is schema 1', () async {
    final row = await db.customSelect('PRAGMA user_version').getSingle();
    expect(row.read<int>('user_version'), PilotDatabase.kSchemaVersion);
  });
}
