import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'database.g.dart';

/// Minimal slice of the universe DB (ADR-06). The full Erkul-derived schema
/// (commodities, POIs, reward tables) is layered on in later increments; this
/// table exists to prove the Drift codegen + query path end-to-end.
class ShipItems extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  /// Free text: `PowerPlant`, `Shield`, `WeaponGun`, `QuantumDrive`, …
  TextColumn get itemType => text()();
  IntColumn get size => integer().withDefault(const Constant(0))();

  /// Damage per second for weapons; null otherwise.
  RealColumn get dps => real().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DriftDatabase(tables: [ShipItems])
class UniverseDatabase extends _$UniverseDatabase {
  UniverseDatabase([QueryExecutor? executor])
      : super(executor ?? _open());

  static QueryExecutor _open() => driftDatabase(name: 'star_citizen_universe');

  @override
  int get schemaVersion => 1;

  /// Real-time `LIKE %text%` lookup used by the Tactical Panel search field.
  Future<List<ShipItem>> searchItems(String query) {
    final term = '%${query.trim().toLowerCase()}%';
    return (select(shipItems)
          ..where((t) => t.name.lower().like(term))
          ..limit(50))
        .get();
  }

  Future<ShipItem?> itemById(String id) =>
      (select(shipItems)..where((t) => t.id.equals(id))).getSingleOrNull();
}
