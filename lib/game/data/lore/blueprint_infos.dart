/// [BlueprintInfo]s from `Blueprints` rows: ingredients and the missions
/// that can award each (best chance first). Shared by the lore answers and
/// the Hangar.
library;

import '../../domain/lore/lore_entities.dart';
import '../db/database.dart';

Future<List<BlueprintInfo>> loadBlueprintInfos(
  UniverseDatabase db,
  Iterable<BlueprintRow> blueprints,
) async {
  final rows = {for (final b in blueprints) b.id: b};
  if (rows.isEmpty) return const [];
  final ingredients = <String, List<BlueprintIngredient>>{};
  for (final i in await db.ingredientsOf(rows.keys)) {
    (ingredients[i.blueprintId] ??= []).add(
        BlueprintIngredient(name: i.name, quantity: i.quantity, quantityScu: i.quantityScu));
  }
  final drops = <String, List<BlueprintDrop>>{};
  for (final (:drop, :mission) in await db.dropsOf(rows.keys)) {
    (drops[drop.blueprintId] ??= []).add(BlueprintDrop(
      missionTitle: mission.title,
      giver: mission.giver,
      illegal: mission.illegal,
      dropChance: drop.dropChance,
      poolSize: drop.poolSize,
    ));
  }
  return [
    for (final b in rows.values)
      BlueprintInfo(
        id: b.id,
        name: b.name,
        outputType: b.outputType,
        grade: b.grade,
        outputItemId: b.outputItemId,
        craftSeconds: b.craftSeconds,
        defaultAvailable: b.defaultAvailable,
        ingredients: ingredients[b.id] ?? const [],
        drops: drops[b.id] ?? const [],
      ),
  ];
}
