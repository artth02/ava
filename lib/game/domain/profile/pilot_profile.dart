/// What A.V.A knows about the pilot's own progress — the ships they own and
/// what's fitted on them, their cargo, items and blueprints — learned from
/// what they say ("I bought a Gladius") and kept across app sessions, unlike
/// where they are (`LoreSession.pilotLocation`, session memory only). Every
/// change is recorded ([ProfileChange]) so it can be undone.
library;

/// Who made a change.
enum ChangeSource { voice, typed, manual }

class OwnedShip {
  const OwnedShip({
    required this.id,
    required this.shipId,
    required this.name,
    this.nickname,
    required this.addedAt,
  });

  /// This ship's own id (a pilot can own two Gladiuses).
  final String id;

  /// The corpus ship it is.
  final String shipId;

  /// Its name when it was added — shown even if a corpus refresh drops the
  /// ship ("unknown (Gladius)"), never deleted silently.
  final String name;
  final String? nickname;
  final DateTime addedAt;
}

/// A part the pilot fitted in place of (or into an empty) stock port.
class Fitting {
  const Fitting({
    required this.ownedShipId,
    required this.portPath,
    required this.itemId,
    required this.itemName,
  });

  final String ownedShipId;
  final String portPath;
  final String itemId;
  final String itemName;
}

/// The quality (1-1000) of a crafted part the pilot has in one port; it
/// counts only while that port holds [itemId].
class PartQuality {
  const PartQuality({
    required this.ownedShipId,
    required this.portPath,
    required this.itemId,
    required this.quality,
  });

  final String ownedShipId;
  final String portPath;
  final String itemId;
  final int quality;
}

/// SCU of one commodity, at one place when the pilot said where.
class CargoHold {
  const CargoHold({
    required this.commodityId,
    required this.name,
    required this.scu,
    this.locationId,
    this.locationName,
  });

  final String commodityId;
  final String name;
  final double scu;
  final String? locationId;
  final String? locationName;
}

/// Items of one kind, at one place when the pilot said where.
class InventoryItem {
  const InventoryItem({
    required this.itemId,
    required this.name,
    required this.quantity,
    this.locationId,
    this.locationName,
  });

  final String itemId;
  final String name;
  final int quantity;
  final String? locationId;
  final String? locationName;
}

/// A place the pilot keeps cargo and items at (a corpus location: a
/// station, a city, an outpost).
class StoragePlace {
  const StoragePlace({required this.locationId, required this.name});

  final String locationId;
  final String name;
}

class OwnedBlueprint {
  const OwnedBlueprint({required this.blueprintId, required this.name});

  final String blueprintId;
  final String name;
}

/// A named set of personal gear the pilot put together (the Loadout tab);
/// at most one is what they're [wearing].
class PersonalLoadout {
  const PersonalLoadout({
    required this.id,
    required this.name,
    this.wearing = false,
    required this.createdAt,
  });

  final String id;
  final String name;
  final bool wearing;
  final DateTime createdAt;
}

/// What a personal loadout holds in one slot (`resolveGear`'s paths).
class GearFitting {
  const GearFitting({
    required this.loadoutId,
    required this.slotPath,
    required this.itemId,
    required this.itemName,
  });

  final String loadoutId;
  final String slotPath;
  final String itemId;
  final String itemName;
}

/// Everything known about the pilot at one moment.
class PilotSnapshot {
  const PilotSnapshot({
    this.ships = const [],
    this.fittings = const [],
    this.cargo = const [],
    this.inventory = const [],
    this.blueprints = const [],
    this.loadouts = const [],
    this.gear = const [],
    this.qualities = const [],
    this.places = const [],
  });

  static const empty = PilotSnapshot();

  final List<OwnedShip> ships;
  final List<Fitting> fittings;
  final List<CargoHold> cargo;
  final List<InventoryItem> inventory;
  final List<OwnedBlueprint> blueprints;

  /// Oldest first.
  final List<PersonalLoadout> loadouts;
  final List<GearFitting> gear;
  final List<PartQuality> qualities;

  /// The places the pilot added (`AddPlace`), empty or not.
  final List<StoragePlace> places;

  /// Every place cargo or items are kept at, the added ones and any a
  /// statement named, by name.
  List<StoragePlace> get placesInUse {
    final byId = <String, String>{for (final p in places) p.locationId: p.name};
    for (final c in cargo) {
      if (c.locationId case final id?) byId.putIfAbsent(id, () => c.locationName ?? id);
    }
    for (final i in inventory) {
      if (i.locationId case final id?) byId.putIfAbsent(id, () => i.locationName ?? id);
    }
    return [for (final e in byId.entries) StoragePlace(locationId: e.key, name: e.value)]
      ..sort((a, b) => a.name.compareTo(b.name));
  }

  bool get isEmpty => ships.isEmpty && cargo.isEmpty && inventory.isEmpty && blueprints.isEmpty;

  /// Slot path → item id of what loadout [loadoutId] holds, what
  /// `resolveGear` takes.
  Map<String, String> gearOf(String loadoutId) => {
    for (final g in gear)
      if (g.loadoutId == loadoutId) g.slotPath: g.itemId,
  };

  /// The pilot's ships of corpus ship [shipId], most recently added first.
  List<OwnedShip> shipsOf(String shipId) => [
    for (final s in ships)
      if (s.shipId == shipId) s,
  ]..sort((a, b) => b.addedAt.compareTo(a.addedAt));

  List<Fitting> fittingsOf(String ownedShipId) => [
    for (final f in fittings)
      if (f.ownedShipId == ownedShipId) f,
  ];

  /// Port path → part id of what the pilot fitted on [ownedShipId], what
  /// `resolveLoadout` takes.
  Map<String, String> fittedOn(String ownedShipId) => {
    for (final f in fittingsOf(ownedShipId)) f.portPath: f.itemId,
  };

  /// Port path → (part, quality) of the crafted parts on [ownedShipId].
  Map<String, ({String itemId, int quality})> qualitiesOn(String ownedShipId) => {
    for (final q in qualities)
      if (q.ownedShipId == ownedShipId) q.portPath: (itemId: q.itemId, quality: q.quality),
  };

  /// SCU of [commodityId] across every place.
  double scuOf(String commodityId) =>
      cargo.where((c) => c.commodityId == commodityId).fold(0, (a, c) => a + c.scu);

  int countOf(String itemId) =>
      inventory.where((i) => i.itemId == itemId).fold(0, (a, i) => a + i.quantity);

  bool hasBlueprint(String blueprintId) => blueprints.any((b) => b.blueprintId == blueprintId);
}

/// One change to the profile, before it's made.
sealed class ProfileEdit {
  const ProfileEdit();
}

class AddShip extends ProfileEdit {
  const AddShip({required this.shipId, required this.name});
  final String shipId;
  final String name;
}

/// Removes one owned ship and what was fitted on it.
class RemoveShip extends ProfileEdit {
  const RemoveShip(this.ownedShipId);
  final String ownedShipId;
}

/// [nickname] null (or blank) clears it.
class RenameShip extends ProfileEdit {
  const RenameShip({required this.ownedShipId, this.nickname});
  final String ownedShipId;
  final String? nickname;
}

/// Parts into ports of one owned ship, replacing what a port held and what
/// the pilot had fitted under it (a new mount brings its own slots).
class FitParts extends ProfileEdit {
  const FitParts({required this.ownedShipId, required this.parts});
  final String ownedShipId;
  final List<({String portPath, String itemId, String itemName})> parts;
}

/// Back to stock: the fittings at [portPaths] and every one under them, or
/// all of the ship's fittings when [portPaths] is null.
class ClearFittings extends ProfileEdit {
  const ClearFittings({required this.ownedShipId, this.portPaths});
  final String ownedShipId;
  final List<String>? portPaths;
}

/// The quality a crafted part in one port was made at; [quality] null makes
/// it a store-bought (stock-quality) part again.
class SetPartQuality extends ProfileEdit {
  const SetPartQuality({required this.ownedShipId, required this.portPath, required this.itemId, this.quality});
  final String ownedShipId;
  final String portPath;
  final String itemId;
  final int? quality;
}

/// Cargo of one commodity at one place (or none): [add] (negative to sell)
/// or [set]. Never below zero; a hold at zero is removed.
class ChangeCargo extends ProfileEdit {
  const ChangeCargo({
    required this.commodityId,
    required this.name,
    this.add,
    this.set,
    this.locationId,
    this.locationName,
  }) : assert((add == null) != (set == null), 'exactly one of add/set');

  final String commodityId;
  final String name;
  final double? add;
  final double? set;
  final String? locationId;
  final String? locationName;
}

/// Items of one kind at one place (or none): [delta] more (or fewer).
/// Never below zero; a count at zero is removed.
class ChangeItem extends ProfileEdit {
  const ChangeItem({
    required this.itemId,
    required this.name,
    required this.delta,
    this.locationId,
    this.locationName,
  });
  final String itemId;
  final String name;
  final int delta;
  final String? locationId;
  final String? locationName;
}

/// A place to keep cargo and items at, added before anything is there.
class AddPlace extends ProfileEdit {
  const AddPlace({required this.locationId, required this.name});
  final String locationId;
  final String name;
}

/// Forgets a place; refused while cargo or items are kept there.
class RemovePlace extends ProfileEdit {
  const RemovePlace(this.locationId);
  final String locationId;
}

class AddBlueprints extends ProfileEdit {
  const AddBlueprints(this.blueprints);
  final List<({String id, String name})> blueprints;
}

class RemoveBlueprints extends ProfileEdit {
  const RemoveBlueprints(this.blueprintIds);
  final List<String> blueprintIds;
}

/// A new personal loadout [id] (the caller's uuid, so it can open it),
/// empty or a copy of [copyOf]'s gear.
class AddLoadout extends ProfileEdit {
  const AddLoadout({required this.id, required this.name, this.copyOf});
  final String id;
  final String name;
  final String? copyOf;
}

class RenameLoadout extends ProfileEdit {
  const RenameLoadout({required this.loadoutId, required this.name});
  final String loadoutId;
  final String name;
}

/// Removes a personal loadout and its gear.
class RemoveLoadout extends ProfileEdit {
  const RemoveLoadout(this.loadoutId);
  final String loadoutId;
}

/// Marks [loadoutId] as what the pilot wears (every other one not), or
/// none when null.
class SetWearing extends ProfileEdit {
  const SetWearing(this.loadoutId);
  final String? loadoutId;
}

/// Gear into slots of one personal loadout, replacing what a slot held and
/// what was fitted under it (a new weapon brings its own attachment slots).
class FitGear extends ProfileEdit {
  const FitGear({required this.loadoutId, required this.parts});
  final String loadoutId;
  final List<({String slotPath, String itemId, String itemName})> parts;
}

/// Empties the slots at [slotPaths] and every one under them.
class ClearGear extends ProfileEdit {
  const ClearGear({required this.loadoutId, required this.slotPaths});
  final String loadoutId;
  final List<String> slotPaths;
}

/// A recorded change: what was said, what it did, and whether it's undone.
class ProfileChange {
  const ProfileChange({
    required this.id,
    required this.source,
    this.utterance,
    required this.summary,
    required this.at,
    this.undone = false,
  });

  final String id;
  final ChangeSource source;
  final String? utterance;

  /// What it did, as said back to the pilot ("32 SCU of Quantainium added").
  final String summary;
  final DateTime at;
  final bool undone;
}

enum UndoResult {
  undone,
  alreadyUndone,

  /// Something changed the same data since: undoing would lose that change.
  changedSince,
  notFound,
}

/// Where the profile is kept. The local implementation is a SQLite file;
/// a synced one (after login) implements the same interface.
abstract interface class PilotProfileRepository {
  Future<PilotSnapshot> snapshot();
  Stream<PilotSnapshot> watch();

  /// Makes [edits] and records them as one change, all or nothing.
  Future<ProfileChange> apply(
    List<ProfileEdit> edits, {
    required ChangeSource source,
    String? utterance,
    required String summary,
  });

  /// The newest change not undone yet, if any.
  Future<ProfileChange?> lastChange();
  Future<UndoResult> undo(String changeId);
  Stream<List<ProfileChange>> watchHistory();
}
