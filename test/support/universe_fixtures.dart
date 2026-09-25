import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/domain/lore/lore_entities.dart';
import 'package:drift/drift.dart';

/// Writes `EntityAttributes` rows for one entity — [values] maps a measure to
/// a `num` (or a `String` for a text measure such as [Measure.rarity]).
Future<void> putMeasures(UniverseDatabase db, EntityKind kind, String id,
    Map<Measure, Object> values) async {
  for (final e in values.entries) {
    final v = e.value;
    await db.into(db.entityAttributes).insert(EntityAttributesCompanion.insert(
          entityKind: kind.name,
          entityId: id,
          measure: e.key.name,
          numValue: Value(v is num ? v.toDouble() : null),
          textValue: Value(v is String ? v : null),
        ));
  }
}
