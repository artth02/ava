import 'package:drift/drift.dart';

part 'pilot_database.g.dart';

/// `<app-support>/pilot/pilot.sqlite` — the pilot's own progress
/// (`lib/game/domain/profile/pilot_profile.dart`). Unlike `universe.sqlite`
/// (a build artifact, rebuilt, never migrated) this holds what only the
/// pilot knows: it is **migrated** from one schema to the next and never
/// thrown away. Every row keeps the corpus id it points at and the name it
/// had, and uuid ids + timestamps, ready to sync once there is a login.
@DataClassName('OwnedShipRow')
class OwnedShips extends Table {
  TextColumn get id => text()();
  TextColumn get shipId => text()();
  TextColumn get name => text()();
  TextColumn get nickname => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('FittingRow')
class Fittings extends Table {
  TextColumn get ownedShipId => text()();
  TextColumn get portPath => text()();
  TextColumn get itemId => text()();
  TextColumn get itemName => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {ownedShipId, portPath};
}

/// One commodity at one place (or at none): the code keeps (commodityId,
/// locationId) unique.
@DataClassName('CargoRow')
class CargoHolds extends Table {
  TextColumn get id => text()();
  TextColumn get commodityId => text()();
  TextColumn get name => text()();
  RealColumn get scu => real()();
  TextColumn get locationId => text().nullable()();
  TextColumn get locationName => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// One kind of item at one place: [locationId] is the corpus location
/// id, '' for none (a key column can't be null), so the same item can be
/// kept at several places.
@DataClassName('InventoryRow')
class InventoryItems extends Table {
  TextColumn get itemId => text()();
  TextColumn get name => text()();
  IntColumn get quantity => integer()();
  TextColumn get locationId => text().withDefault(const Constant(''))();
  TextColumn get locationName => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {itemId, locationId};
}

/// A place the pilot keeps cargo and items at (a hangar, a station, a
/// city), added before anything is stored there.
@DataClassName('StorageLocationRow')
class StorageLocations extends Table {
  TextColumn get locationId => text()();
  TextColumn get name => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {locationId};
}

@DataClassName('OwnedBlueprintRow')
class OwnedBlueprints extends Table {
  TextColumn get blueprintId => text()();
  TextColumn get name => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {blueprintId};
}

/// A named set of personal gear (schema 2); at most one is [wearing].
@DataClassName('PersonalLoadoutRow')
class PersonalLoadouts extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  BoolColumn get wearing => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// What one personal loadout holds in one slot (`resolveGear`'s paths:
/// "core", "wep_stocked_3", "wep_stocked_3/optics_attach").
@DataClassName('GearFittingRow')
class GearFittings extends Table {
  TextColumn get loadoutId => text()();
  TextColumn get slotPath => text()();
  TextColumn get itemId => text()();
  TextColumn get itemName => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {loadoutId, slotPath};
}

/// The quality (1-1000) of a crafted part the pilot has on a ship (schema
/// 3): kept with the part it was set for, so a different part in that port
/// is stock again.
@DataClassName('PartQualityRow')
class PartQualities extends Table {
  TextColumn get ownedShipId => text()();
  TextColumn get portPath => text()();
  TextColumn get itemId => text()();
  IntColumn get quality => integer()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {ownedShipId, portPath};
}

/// Every change, with each touched row as it was before and after (JSON),
/// which is what undo restores.
@DataClassName('ProfileChangeRow')
class ProfileChanges extends Table {
  TextColumn get id => text()();

  /// `ChangeSource.name`.
  TextColumn get source => text()();
  TextColumn get utterance => text().nullable()();
  TextColumn get summary => text()();

  /// `[{table, key, before, after}]`, before/after null for a row that
  /// didn't exist on that side.
  TextColumn get rows => text()();
  DateTimeColumn get at => dateTime()();

  /// 1, 2, 3… in the order changes were made: "the last change" never
  /// depends on two clocks agreeing to the millisecond.
  IntColumn get seq => integer().unique()();
  BoolColumn get undone => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DriftDatabase(tables: [
  OwnedShips,
  Fittings,
  CargoHolds,
  InventoryItems,
  OwnedBlueprints,
  ProfileChanges,
  PersonalLoadouts,
  GearFittings,
  PartQualities,
  StorageLocations,
])
class PilotDatabase extends _$PilotDatabase {
  PilotDatabase(super.executor);

  /// 2: personal loadouts (the Loadout tab). 3: crafted parts' quality. 4: places
  /// (storage locations) and items per place.
  static const int kSchemaVersion = 4;

  @override
  int get schemaVersion => kSchemaVersion;

  /// Each schema adds its steps here; the pilot's data is never dropped to
  /// make room.
  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from > to) {
            throw StateError('pilot.sqlite is schema v$from, newer than this app (v$to): '
                'update A.V.A rather than lose data.');
          }
          if (from < 2) {
            await m.createTable(personalLoadouts);
            await m.createTable(gearFittings);
          }
          if (from < 3) {
            await m.createTable(partQualities);
          }
          if (from < 4) {
            // Items gain a place (none for the ones already held) and the
            // pilot's places their own table.
            await m.alterTable(TableMigration(inventoryItems, newColumns: [
              inventoryItems.locationId,
              inventoryItems.locationName,
            ]));
            await m.createTable(storageLocations);
          }
        },
      );
}
