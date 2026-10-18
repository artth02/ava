/// What the Hangar screen needs from the corpus on top of the pilot
/// profile's own needs: finding things by name to add them, the parts that
/// fit a port (the loadout editor's picker), a blueprint's drops and
/// ingredients, and picture links.
library;

import '../loadout/loadout.dart';
import '../loadout/part_quality.dart';
import '../lore/item_glyph.dart';
import '../lore/lore_entities.dart';
import 'profile_catalog.dart';

/// A part as the Hangar lists it.
class PartOption {
  const PartOption({required this.spec, this.grade, this.maker, this.headline, this.price});

  final ItemSpec spec;
  final String? grade;
  final String? maker;

  /// The stat pilots compare this kind of part on ("DPS 1,193"), when the
  /// corpus has it.
  final String? headline;

  /// The cheapest terminal price, aUEC; null when no terminal sells it.
  final double? price;
}

/// A ship's maker and role, as the banner names it.
class ShipInfo {
  const ShipInfo({this.maker, required this.role});

  final String? maker;
  final String role;
}

/// The location kinds with storage (hangars, item banks): where a pilot keeps
/// cargo and items, so the only places the Hangar offers.
const kStorageLocationKinds = {'landingzone', 'station', 'outpost'};

abstract interface class HangarCatalog implements ProfileCatalog {
  /// Things of [kind] whose name contains every word of [query] (all of
  /// them for a blank query), names starting with it first, at most
  /// [limit]. Items are the ones a pilot can name (listed). Places are
  /// those with storage ([kStorageLocationKinds]).
  Future<List<EntityRef>> search(EntityKind kind, String query, {int limit = 40});

  /// Every listed part that fits [port], by size (largest first) then name.
  Future<List<PartOption>> partsFor(PortSpec port);

  /// [ids] with the Hangar's details; ids the corpus doesn't have are left
  /// out.
  Future<Map<String, PartOption>> partOptions(Iterable<String> ids);

  /// A blueprint's drops (best chance first) and ingredients.
  Future<BlueprintInfo?> blueprint(String id);

  /// Picture link per id of [kind]: the thumbnail, else the full picture.
  Future<Map<String, String>> pictures(EntityKind kind, Iterable<String> ids);

  /// The icon of every item (listed or not), for when it has no picture.
  Future<Map<String, ItemGlyph>> itemGlyphs();

  /// Every stored measure of the parts [ids] (unlisted ones too: the
  /// simulator needs what a flight controller draws).
  Future<Map<String, Map<Measure, MeasureValue>>> partStats(Iterable<String> ids);

  /// A ship's own measures: its power pools, armor multipliers, the turrets
  /// its pilot can slave, and its published stock totals.
  Future<Map<Measure, MeasureValue>> shipStats(String shipId);

  /// Who makes the ship and what it's for ("Gatac", "Light fighter"), for
  /// the Hangar's banner; null for a ship the corpus doesn't have.
  Future<ShipInfo?> shipInfo(String shipId);

  /// What crafting quality does to each of [itemIds] (its blueprint's
  /// [Measure.qualityModifiers]); an item no blueprint makes, or one whose
  /// blueprint has none, is absent.
  Future<Map<String, List<QualityModifier>>> qualityModifiers(Iterable<String> itemIds);
}
