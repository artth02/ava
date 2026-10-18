/// [PilotProfileRepository] over `pilot.sqlite`. Every [apply] records each
/// row it touched as it was before and after, in the same transaction, and
/// [undo] puts the "before" back — refusing when a later change touched the
/// same row, so an undo never silently loses newer data.
library;

import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/text/uuid.dart';
import '../../domain/loadout/part_quality.dart' show kQualityMax, kQualityMin;
import '../../domain/profile/pilot_profile.dart';
import 'pilot_database.dart';

class DriftPilotProfileRepository implements PilotProfileRepository {
  DriftPilotProfileRepository(this._db, {DateTime Function()? now}) : _now = now ?? DateTime.now;

  final PilotDatabase _db;
  final DateTime Function() _now;

  @override
  Future<PilotSnapshot> snapshot() async {
    final ships = await _db.select(_db.ownedShips).get();
    final fittings = await _db.select(_db.fittings).get();
    final cargo = await _db.select(_db.cargoHolds).get();
    final items = await _db.select(_db.inventoryItems).get();
    final blueprints = await _db.select(_db.ownedBlueprints).get();
    final loadouts = await (_db.select(_db.personalLoadouts)
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt), (t) => OrderingTerm.asc(t.id)]))
        .get();
    final gear = await _db.select(_db.gearFittings).get();
    final qualities = await _db.select(_db.partQualities).get();
    final places = await _db.select(_db.storageLocations).get();
    return PilotSnapshot(
      places: [for (final p in places) StoragePlace(locationId: p.locationId, name: p.name)],
      qualities: [
        for (final q in qualities)
          PartQuality(ownedShipId: q.ownedShipId, portPath: q.portPath, itemId: q.itemId, quality: q.quality),
      ],
      loadouts: [
        for (final l in loadouts)
          PersonalLoadout(id: l.id, name: l.name, wearing: l.wearing, createdAt: l.createdAt),
      ],
      gear: [
        for (final g in gear)
          GearFitting(
            loadoutId: g.loadoutId,
            slotPath: g.slotPath,
            itemId: g.itemId,
            itemName: g.itemName,
          ),
      ],
      ships: [
        for (final s in ships)
          OwnedShip(
            id: s.id,
            shipId: s.shipId,
            name: s.name,
            nickname: s.nickname,
            addedAt: s.createdAt,
          ),
      ],
      fittings: [
        for (final f in fittings)
          Fitting(
            ownedShipId: f.ownedShipId,
            portPath: f.portPath,
            itemId: f.itemId,
            itemName: f.itemName,
          ),
      ],
      cargo: [
        for (final c in cargo)
          CargoHold(
            commodityId: c.commodityId,
            name: c.name,
            scu: c.scu,
            locationId: c.locationId,
            locationName: c.locationName,
          ),
      ],
      inventory: [
        for (final i in items)
          InventoryItem(
            itemId: i.itemId,
            name: i.name,
            quantity: i.quantity,
            locationId: i.locationId.isEmpty ? null : i.locationId,
            locationName: i.locationName,
          ),
      ],
      blueprints: [
        for (final b in blueprints) OwnedBlueprint(blueprintId: b.blueprintId, name: b.name),
      ],
    );
  }

  @override
  Stream<PilotSnapshot> watch() async* {
    yield await snapshot();
    await for (final _ in _db.tableUpdates()) {
      yield await snapshot();
    }
  }

  @override
  Stream<List<ProfileChange>> watchHistory() =>
      (_db.select(_db.profileChanges)..orderBy([(t) => OrderingTerm.desc(t.seq)])).watch().map(
        (rows) => [for (final r in rows) _change(r)],
      );

  @override
  Future<ProfileChange?> lastChange() async {
    final row =
        await (_db.select(_db.profileChanges)
              ..where((t) => t.undone.equals(false))
              ..orderBy([(t) => OrderingTerm.desc(t.seq)])
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : _change(row);
  }

  static ProfileChange _change(ProfileChangeRow r) => ProfileChange(
    id: r.id,
    source: ChangeSource.values.byName(r.source),
    utterance: r.utterance,
    summary: r.summary,
    at: r.at,
    undone: r.undone,
  );

  @override
  Future<ProfileChange> apply(
    List<ProfileEdit> edits, {
    required ChangeSource source,
    String? utterance,
    required String summary,
  }) => _db.transaction(() async {
    final touched = <({String table, Map<String, Object?> key, Object? before})>[];
    Future<void> track(String table, Map<String, Object?> key) async {
      if (touched.any((t) => t.table == table && _same(t.key, key))) return;
      touched.add((table: table, key: key, before: await _read(table, key)));
    }

    final now = _now();
    for (final edit in edits) {
      await _applyOne(edit, now, track);
    }

    final rows = [
      for (final t in touched)
        {'table': t.table, 'key': t.key, 'before': t.before, 'after': await _read(t.table, t.key)},
    ];
    final change = ProfileChange(
      id: newUuid(),
      source: source,
      utterance: utterance,
      summary: summary,
      at: now,
    );
    await _db
        .into(_db.profileChanges)
        .insert(
          ProfileChangesCompanion.insert(
            id: change.id,
            source: source.name,
            utterance: Value(utterance),
            summary: summary,
            rows: jsonEncode(rows),
            at: now,
            seq: await _nextSeq(),
          ),
        );
    return change;
  });

  Future<void> _applyOne(
    ProfileEdit edit,
    DateTime now,
    Future<void> Function(String table, Map<String, Object?> key) track,
  ) async {
    switch (edit) {
      case AddShip(:final shipId, :final name):
        final id = newUuid();
        await track(_ships, {'id': id});
        await _db
            .into(_db.ownedShips)
            .insert(
              OwnedShipsCompanion.insert(
                id: id,
                shipId: shipId,
                name: name,
                createdAt: now,
                updatedAt: now,
              ),
            );
      case RemoveShip(:final ownedShipId):
        await track(_ships, {'id': ownedShipId});
        await (_db.delete(_db.ownedShips)..where((t) => t.id.equals(ownedShipId))).go();
        final fitted = await (_db.select(
          _db.fittings,
        )..where((t) => t.ownedShipId.equals(ownedShipId))).get();
        for (final f in fitted) {
          await track(_fittings, {'ownedShipId': ownedShipId, 'portPath': f.portPath});
        }
        await (_db.delete(_db.fittings)..where((t) => t.ownedShipId.equals(ownedShipId))).go();
        await _clearQualities(ownedShipId, null, track);
      case RenameShip(:final ownedShipId, :final nickname):
        await track(_ships, {'id': ownedShipId});
        final name = nickname?.trim();
        await (_db.update(_db.ownedShips)..where((t) => t.id.equals(ownedShipId))).write(
          OwnedShipsCompanion(
            nickname: Value(name == null || name.isEmpty ? null : name),
            updatedAt: Value(now),
          ),
        );
      case ClearFittings(:final ownedShipId, :final portPaths):
        await _clearFittings(ownedShipId, portPaths, track);
        await _clearQualities(ownedShipId, portPaths, track);
      case FitParts(:final ownedShipId, :final parts):
        for (final p in parts) {
          // What the pilot fitted under the old part goes with it: the new
          // one brings its own slots.
          await _clearFittings(ownedShipId, [p.portPath], track, keepTop: true);
          // A different part there is stock quality until the pilot says.
          await _clearQualities(ownedShipId, [p.portPath], track);
          await track(_fittings, {'ownedShipId': ownedShipId, 'portPath': p.portPath});
          final old =
              await (_db.select(_db.fittings)..where(
                    (t) => t.ownedShipId.equals(ownedShipId) & t.portPath.equals(p.portPath),
                  ))
                  .getSingleOrNull();
          await _db
              .into(_db.fittings)
              .insertOnConflictUpdate(
                FittingsCompanion.insert(
                  ownedShipId: ownedShipId,
                  portPath: p.portPath,
                  itemId: p.itemId,
                  itemName: p.itemName,
                  createdAt: old?.createdAt ?? now,
                  updatedAt: now,
                ),
              );
        }
      case SetPartQuality(:final ownedShipId, :final portPath, :final itemId, :final quality):
        if (quality != null && (quality < kQualityMin || quality > kQualityMax)) {
          throw ArgumentError.value(quality, 'quality', 'must be $kQualityMin-$kQualityMax');
        }
        await track(_qualities, {'ownedShipId': ownedShipId, 'portPath': portPath});
        final old = await (_db.select(_db.partQualities)
              ..where((t) => t.ownedShipId.equals(ownedShipId) & t.portPath.equals(portPath)))
            .getSingleOrNull();
        if (quality == null) {
          await (_db.delete(_db.partQualities)
                ..where((t) => t.ownedShipId.equals(ownedShipId) & t.portPath.equals(portPath)))
              .go();
        } else {
          await _db.into(_db.partQualities).insertOnConflictUpdate(PartQualitiesCompanion.insert(
                ownedShipId: ownedShipId,
                portPath: portPath,
                itemId: itemId,
                quality: quality,
                createdAt: old?.createdAt ?? now,
                updatedAt: now,
              ));
        }
      case ChangeCargo():
        final held =
            await (_db.select(_db.cargoHolds)..where(
                  (t) =>
                      t.commodityId.equals(edit.commodityId) &
                      (edit.locationId == null
                          ? t.locationId.isNull()
                          : t.locationId.equals(edit.locationId!)),
                ))
                .getSingleOrNull();
        final id = held?.id ?? newUuid();
        await track(_cargo, {'id': id});
        final scu = edit.set ?? ((held?.scu ?? 0) + edit.add!);
        if (scu <= 0) {
          await (_db.delete(_db.cargoHolds)..where((t) => t.id.equals(id))).go();
        } else {
          await _db
              .into(_db.cargoHolds)
              .insertOnConflictUpdate(
                CargoHoldsCompanion.insert(
                  id: id,
                  commodityId: edit.commodityId,
                  name: edit.name,
                  scu: scu,
                  locationId: Value(edit.locationId),
                  locationName: Value(edit.locationName),
                  createdAt: held?.createdAt ?? now,
                  updatedAt: now,
                ),
              );
        }
      case ChangeItem(:final itemId, :final name, :final delta):
        // No place is '' in the table (a key column).
        final place = edit.locationId ?? '';
        await track(_items, {'itemId': itemId, 'locationId': place});
        final held = await (_db.select(_db.inventoryItems)
              ..where((t) => t.itemId.equals(itemId) & t.locationId.equals(place)))
            .getSingleOrNull();
        final quantity = (held?.quantity ?? 0) + delta;
        if (quantity <= 0) {
          await (_db.delete(_db.inventoryItems)
                ..where((t) => t.itemId.equals(itemId) & t.locationId.equals(place)))
              .go();
        } else {
          await _db
              .into(_db.inventoryItems)
              .insertOnConflictUpdate(
                InventoryItemsCompanion.insert(
                  itemId: itemId,
                  name: name,
                  quantity: quantity,
                  locationId: Value(place),
                  locationName: Value(edit.locationName ?? held?.locationName),
                  createdAt: held?.createdAt ?? now,
                  updatedAt: now,
                ),
              );
        }
      case AddPlace(:final locationId, :final name):
        await track(_places, {'locationId': locationId});
        final old = await (_db.select(_db.storageLocations)..where((t) => t.locationId.equals(locationId)))
            .getSingleOrNull();
        await _db.into(_db.storageLocations).insertOnConflictUpdate(StorageLocationsCompanion.insert(
              locationId: locationId,
              name: name,
              createdAt: old?.createdAt ?? now,
              updatedAt: now,
            ));
      case RemovePlace(:final locationId):
        final cargo = await (_db.select(_db.cargoHolds)..where((t) => t.locationId.equals(locationId))).get();
        final items = await (_db.select(_db.inventoryItems)..where((t) => t.locationId.equals(locationId))).get();
        if (cargo.isNotEmpty || items.isNotEmpty) {
          throw StateError('place $locationId still holds cargo or items: move or remove them first');
        }
        await track(_places, {'locationId': locationId});
        await (_db.delete(_db.storageLocations)..where((t) => t.locationId.equals(locationId))).go();
      case AddBlueprints(:final blueprints):
        for (final b in blueprints) {
          await track(_blueprints, {'blueprintId': b.id});
          await _db
              .into(_db.ownedBlueprints)
              .insertOnConflictUpdate(
                OwnedBlueprintsCompanion.insert(
                  blueprintId: b.id,
                  name: b.name,
                  createdAt: now,
                  updatedAt: now,
                ),
              );
        }
      case RemoveBlueprints(:final blueprintIds):
        for (final id in blueprintIds) {
          await track(_blueprints, {'blueprintId': id});
          await (_db.delete(_db.ownedBlueprints)..where((t) => t.blueprintId.equals(id))).go();
        }
      case AddLoadout(:final id, :final name, :final copyOf):
        await track(_loadouts, {'id': id});
        await _db.into(_db.personalLoadouts).insert(
              PersonalLoadoutsCompanion.insert(id: id, name: name.trim(), createdAt: now, updatedAt: now),
            );
        if (copyOf != null) {
          final gear = await (_db.select(_db.gearFittings)..where((t) => t.loadoutId.equals(copyOf))).get();
          for (final g in gear) {
            await track(_gear, {'loadoutId': id, 'slotPath': g.slotPath});
            await _db.into(_db.gearFittings).insert(GearFittingsCompanion.insert(
                  loadoutId: id,
                  slotPath: g.slotPath,
                  itemId: g.itemId,
                  itemName: g.itemName,
                  createdAt: now,
                  updatedAt: now,
                ));
          }
        }
      case RenameLoadout(:final loadoutId, :final name):
        await track(_loadouts, {'id': loadoutId});
        await (_db.update(_db.personalLoadouts)..where((t) => t.id.equals(loadoutId))).write(
              PersonalLoadoutsCompanion(name: Value(name.trim()), updatedAt: Value(now)),
            );
      case RemoveLoadout(:final loadoutId):
        await track(_loadouts, {'id': loadoutId});
        await (_db.delete(_db.personalLoadouts)..where((t) => t.id.equals(loadoutId))).go();
        await _clearGear(loadoutId, null, track);
      case SetWearing(:final loadoutId):
        for (final l in await _db.select(_db.personalLoadouts).get()) {
          final wearing = l.id == loadoutId;
          if (l.wearing == wearing) continue;
          await track(_loadouts, {'id': l.id});
          await (_db.update(_db.personalLoadouts)..where((t) => t.id.equals(l.id))).write(
                PersonalLoadoutsCompanion(wearing: Value(wearing), updatedAt: Value(now)),
              );
        }
      case FitGear(:final loadoutId, :final parts):
        for (final p in parts) {
          // What was fitted under the old item goes with it: a new weapon
          // brings its own attachment slots.
          await _clearGear(loadoutId, [p.slotPath], track, keepTop: true);
          await track(_gear, {'loadoutId': loadoutId, 'slotPath': p.slotPath});
          final old = await (_db.select(_db.gearFittings)
                ..where((t) => t.loadoutId.equals(loadoutId) & t.slotPath.equals(p.slotPath)))
              .getSingleOrNull();
          await _db.into(_db.gearFittings).insertOnConflictUpdate(GearFittingsCompanion.insert(
                loadoutId: loadoutId,
                slotPath: p.slotPath,
                itemId: p.itemId,
                itemName: p.itemName,
                createdAt: old?.createdAt ?? now,
                updatedAt: now,
              ));
        }
      case ClearGear(:final loadoutId, :final slotPaths):
        await _clearGear(loadoutId, slotPaths, track);
    }
  }

  /// Deletes [loadoutId]'s gear at [paths] and under them (all of it when
  /// [paths] is null); [keepTop] spares what's exactly at [paths].
  Future<void> _clearGear(
    String loadoutId,
    List<String>? paths,
    Future<void> Function(String table, Map<String, Object?> key) track, {
    bool keepTop = false,
  }) async {
    final held = await (_db.select(_db.gearFittings)..where((t) => t.loadoutId.equals(loadoutId))).get();
    for (final g in held) {
      final hit = paths == null ||
          paths.any((p) => g.slotPath.startsWith('$p/') || (!keepTop && g.slotPath == p));
      if (!hit) continue;
      await track(_gear, {'loadoutId': loadoutId, 'slotPath': g.slotPath});
      await (_db.delete(_db.gearFittings)
            ..where((t) => t.loadoutId.equals(loadoutId) & t.slotPath.equals(g.slotPath)))
          .go();
    }
  }

  /// Deletes [ownedShipId]'s part qualities at [paths] and under them (all
  /// of them when [paths] is null).
  Future<void> _clearQualities(
    String ownedShipId,
    List<String>? paths,
    Future<void> Function(String table, Map<String, Object?> key) track,
  ) async {
    final held = await (_db.select(_db.partQualities)..where((t) => t.ownedShipId.equals(ownedShipId))).get();
    for (final q in held) {
      if (paths != null && !paths.any((p) => q.portPath == p || q.portPath.startsWith('$p/'))) continue;
      await track(_qualities, {'ownedShipId': ownedShipId, 'portPath': q.portPath});
      await (_db.delete(_db.partQualities)
            ..where((t) => t.ownedShipId.equals(ownedShipId) & t.portPath.equals(q.portPath)))
          .go();
    }
  }

  /// Deletes [ownedShipId]'s fittings at [paths] and under them (all of them
  /// when [paths] is null); [keepTop] spares the ones exactly at [paths].
  Future<void> _clearFittings(
    String ownedShipId,
    List<String>? paths,
    Future<void> Function(String table, Map<String, Object?> key) track, {
    bool keepTop = false,
  }) async {
    final fitted = await (_db.select(
      _db.fittings,
    )..where((t) => t.ownedShipId.equals(ownedShipId))).get();
    for (final f in fitted) {
      final hit = paths == null ||
          paths.any((p) => f.portPath.startsWith('$p/') || (!keepTop && f.portPath == p));
      if (!hit) continue;
      final key = {'ownedShipId': ownedShipId, 'portPath': f.portPath};
      await track(_fittings, key);
      await (_db.delete(_db.fittings)..where(
            (t) => t.ownedShipId.equals(ownedShipId) & t.portPath.equals(f.portPath),
          ))
          .go();
    }
  }

  @override
  Future<UndoResult> undo(String changeId) async {
    try {
      return await _db.transaction(() async {
        final change = await (_db.select(
          _db.profileChanges,
        )..where((t) => t.id.equals(changeId))).getSingleOrNull();
        if (change == null) return UndoResult.notFound;
        if (change.undone) return UndoResult.alreadyUndone;
        final rows = (jsonDecode(change.rows) as List).cast<Map<String, dynamic>>();
        for (final r in rows.reversed) {
          final table = r['table'] as String;
          final key = (r['key'] as Map).cast<String, Object?>();
          final current = await _read(table, key);
          if (jsonEncode(current) != jsonEncode(r['after'])) throw const _ChangedSince();
          await _restore(table, key, (r['before'] as Map?)?.cast<String, dynamic>());
        }
        await (_db.update(_db.profileChanges)..where((t) => t.id.equals(changeId))).write(
          const ProfileChangesCompanion(undone: Value(true)),
        );
        return UndoResult.undone;
      });
    } on _ChangedSince {
      return UndoResult.changedSince;
    }
  }

  Future<int> _nextSeq() async {
    final row = await _db
        .customSelect('SELECT COALESCE(MAX(seq), 0) + 1 AS next FROM profile_changes')
        .getSingle();
    return row.read<int>('next');
  }

  static const _ships = 'ownedShips';
  static const _fittings = 'fittings';
  static const _cargo = 'cargoHolds';
  static const _items = 'inventoryItems';
  static const _blueprints = 'ownedBlueprints';
  static const _loadouts = 'personalLoadouts';
  static const _gear = 'gearFittings';
  static const _qualities = 'partQualities';
  static const _places = 'storageLocations';

  static bool _same(Map<String, Object?> a, Map<String, Object?> b) =>
      a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

  /// One row of [table] by its primary [key], as JSON; null when absent.
  Future<Map<String, dynamic>?> _read(String table, Map<String, Object?> key) async {
    switch (table) {
      case _ships:
        return (await (_db.select(
          _db.ownedShips,
        )..where((t) => t.id.equals(key['id']! as String))).getSingleOrNull())?.toJson();
      case _fittings:
        return (await (_db.select(_db.fittings)..where(
                  (t) =>
                      t.ownedShipId.equals(key['ownedShipId']! as String) &
                      t.portPath.equals(key['portPath']! as String),
                ))
                .getSingleOrNull())
            ?.toJson();
      case _cargo:
        return (await (_db.select(
          _db.cargoHolds,
        )..where((t) => t.id.equals(key['id']! as String))).getSingleOrNull())?.toJson();
      case _items:
        // Changes recorded before schema 4 name no place: none.
        return (await (_db.select(_db.inventoryItems)
                  ..where((t) =>
                      t.itemId.equals(key['itemId']! as String) &
                      t.locationId.equals(key['locationId'] as String? ?? '')))
                .getSingleOrNull())
            ?.toJson();
      case _places:
        return (await (_db.select(_db.storageLocations)
                  ..where((t) => t.locationId.equals(key['locationId']! as String)))
                .getSingleOrNull())
            ?.toJson();
      case _blueprints:
        return (await (_db.select(
              _db.ownedBlueprints,
            )..where((t) => t.blueprintId.equals(key['blueprintId']! as String))).getSingleOrNull())
            ?.toJson();
      case _loadouts:
        return (await (_db.select(_db.personalLoadouts)..where((t) => t.id.equals(key['id']! as String)))
                .getSingleOrNull())
            ?.toJson();
      case _qualities:
        return (await (_db.select(_db.partQualities)
                  ..where((t) =>
                      t.ownedShipId.equals(key['ownedShipId']! as String) &
                      t.portPath.equals(key['portPath']! as String)))
                .getSingleOrNull())
            ?.toJson();
      case _gear:
        return (await (_db.select(_db.gearFittings)
                  ..where((t) =>
                      t.loadoutId.equals(key['loadoutId']! as String) &
                      t.slotPath.equals(key['slotPath']! as String)))
                .getSingleOrNull())
            ?.toJson();
    }
    throw StateError('pilot.sqlite has no table "$table" (a change recorded by a newer app?)');
  }

  /// Puts one row back as [before] was: deleted when it didn't exist then.
  Future<void> _restore(
    String table,
    Map<String, Object?> key,
    Map<String, dynamic>? before,
  ) async {
    switch (table) {
      case _ships:
        await (_db.delete(_db.ownedShips)..where((t) => t.id.equals(key['id']! as String))).go();
        if (before != null) await _db.into(_db.ownedShips).insert(OwnedShipRow.fromJson(before));
      case _fittings:
        await (_db.delete(_db.fittings)..where(
              (t) =>
                  t.ownedShipId.equals(key['ownedShipId']! as String) &
                  t.portPath.equals(key['portPath']! as String),
            ))
            .go();
        if (before != null) await _db.into(_db.fittings).insert(FittingRow.fromJson(before));
      case _cargo:
        await (_db.delete(_db.cargoHolds)..where((t) => t.id.equals(key['id']! as String))).go();
        if (before != null) await _db.into(_db.cargoHolds).insert(CargoRow.fromJson(before));
      case _items:
        await (_db.delete(_db.inventoryItems)
              ..where((t) =>
                  t.itemId.equals(key['itemId']! as String) &
                  t.locationId.equals(key['locationId'] as String? ?? '')))
            .go();
        if (before != null) {
          // A row saved before schema 4 has no place: none.
          await _db.into(_db.inventoryItems).insert(InventoryRow.fromJson({'locationId': '', ...before}));
        }
      case _places:
        await (_db.delete(_db.storageLocations)
              ..where((t) => t.locationId.equals(key['locationId']! as String)))
            .go();
        if (before != null) await _db.into(_db.storageLocations).insert(StorageLocationRow.fromJson(before));
      case _blueprints:
        await (_db.delete(
          _db.ownedBlueprints,
        )..where((t) => t.blueprintId.equals(key['blueprintId']! as String))).go();
        if (before != null) {
          await _db.into(_db.ownedBlueprints).insert(OwnedBlueprintRow.fromJson(before));
        }
      case _loadouts:
        await (_db.delete(_db.personalLoadouts)..where((t) => t.id.equals(key['id']! as String))).go();
        if (before != null) {
          await _db.into(_db.personalLoadouts).insert(PersonalLoadoutRow.fromJson(before));
        }
      case _gear:
        await (_db.delete(_db.gearFittings)
              ..where((t) =>
                  t.loadoutId.equals(key['loadoutId']! as String) &
                  t.slotPath.equals(key['slotPath']! as String)))
            .go();
        if (before != null) await _db.into(_db.gearFittings).insert(GearFittingRow.fromJson(before));
      case _qualities:
        await (_db.delete(_db.partQualities)
              ..where((t) =>
                  t.ownedShipId.equals(key['ownedShipId']! as String) &
                  t.portPath.equals(key['portPath']! as String)))
            .go();
        if (before != null) await _db.into(_db.partQualities).insert(PartQualityRow.fromJson(before));
      default:
        throw StateError('pilot.sqlite has no table "$table"');
    }
  }
}

class _ChangedSince implements Exception {
  const _ChangedSince();
}
