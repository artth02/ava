/// A ship's ports and the parts that fit them, as the loadout features see
/// them (learning "I put two Panther Repeaters on my Arrow", the Hangar
/// editor, the loadout simulator). Read from the corpus by a
/// [LoadoutCatalog]; nothing here knows about Drift.
library;

/// What fits a port: an item `type`, narrowed to a [subType] when the port
/// names one (null: any sub type of [type]).
class PortFit {
  const PortFit(this.type, [this.subType]);

  final String type;
  final String? subType;

  bool accepts(ItemSpec item) =>
      item.type == type && (subType == null || subType == item.subType);

  @override
  bool operator ==(Object other) =>
      other is PortFit && other.type == type && other.subType == subType;

  @override
  int get hashCode => Object.hash(type, subType);
}

/// One port of a ship or of a part (a gun mount's gun slot).
class PortSpec {
  const PortSpec({
    required this.path,
    this.parentPath,
    required this.name,
    this.category,
    this.minSize,
    this.maxSize,
    required this.editable,
    this.stockItemId,
    this.fits = const [],
  });

  /// Port names from the owner down, `/`-joined.
  final String path;
  final String? parentPath;
  final String name;

  /// The API's grouping ("Turrets", "Shields"), top-level ship ports only.
  final String? category;
  final int? minSize;
  final int? maxSize;
  final bool editable;

  /// What it ships with; null when empty.
  final String? stockItemId;
  final List<PortFit> fits;

  /// Whether [item] can go here: a type the port takes, and a size in its
  /// range (a port or item with no size on record isn't held to one).
  bool accepts(ItemSpec item) {
    if (!fits.any((f) => f.accepts(item))) return false;
    final size = item.size;
    if (size == null) return true;
    if (minSize != null && size < minSize!) return false;
    if (maxSize != null && size > maxSize!) return false;
    return true;
  }
}

/// What the loadout features need to know about a part.
class ItemSpec {
  const ItemSpec({
    required this.id,
    required this.name,
    required this.type,
    this.subType,
    this.size,
    this.kind,
  });

  final String id;
  final String name;

  /// The API's item type ("WeaponGun"), what [PortFit] matches on.
  final String type;
  final String? subType;
  final int? size;

  /// The `ItemKind` name ("weaponGun").
  final String? kind;
}

/// The corpus's ports and parts.
abstract interface class LoadoutCatalog {
  /// Every port of ship [shipId], parents before children.
  Future<List<PortSpec>> shipPorts(String shipId);

  /// Every port of part [itemId] (a gun mount's gun slot), parents first.
  Future<List<PortSpec>> itemPorts(String itemId);

  /// The parts among [ids] the corpus has.
  Future<Map<String, ItemSpec>> items(Iterable<String> ids);
}
