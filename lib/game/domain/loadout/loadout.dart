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

  /// This port seen from the ship its owner is fitted to, at [prefix]:
  /// `hardpoint_class_2` of a mount fitted at `hardpoint_gun_nose` is
  /// `hardpoint_gun_nose/hardpoint_class_2`.
  PortSpec under(String prefix) => PortSpec(
        path: '$prefix/$path',
        parentPath: parentPath == null ? prefix : '$prefix/$parentPath',
        name: name,
        category: category,
        minSize: minSize,
        maxSize: maxSize,
        editable: editable,
        stockItemId: stockItemId,
        fits: fits,
      );

  /// Whether [item] can go here: a type the port takes, and a size in its
  /// range (a port or item with no size on record isn't held to one). A
  /// ship gun takes its port's own size only: a mount is built for one gun
  /// size, so an S3 gimbal never holds an S2 gun.
  bool accepts(ItemSpec item) {
    if (!fits.any((f) => f.accepts(item))) return false;
    final size = item.size;
    if (size == null) return true;
    if (item.type == 'WeaponGun' && maxSize != null) return size == maxSize;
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

/// One port of a ship as the pilot has it: what it holds now ([itemId]: the
/// pilot's own part when [fitted], else what it ships with).
/// Why a slot can't take anything as things stand.
enum SlotBlock {
  /// Nothing worn offers it (a backpack with no core to hang on).
  noHolder,

  /// What's worn covers it (a full suit has its own arms and legs).
  covered,
}

class LoadoutSlot {
  const LoadoutSlot({
    required this.port,
    this.category,
    this.itemId,
    this.fitted = false,
    this.blocked,
  });

  /// Set when the slot can't take anything now; its port is then empty.
  final SlotBlock? blocked;

  /// Path and parent path from the ship down.
  final PortSpec port;

  /// The top-level port's category, which the ports under it don't carry.
  final String? category;
  final String? itemId;
  final bool fitted;

  /// 0 for one of the ship's own top-level ports.
  int get depth => '/'.allMatches(port.path).length;
}

/// Ship [shipId]'s ports with [fitted] (port path → part id) applied, each
/// parent before its children. A fitted part replaces its port's whole
/// stock subtree: a different gun mount brings its own slots, holding what
/// the mount ships with, and the pilot's fittings apply there again. A
/// fitting on a path that isn't in the result (left behind by an older
/// mount) is ignored.
Future<List<LoadoutSlot>> resolveLoadout(
  LoadoutCatalog catalog,
  String shipId,
  Map<String, String> fitted,
) async =>
    resolvePorts(catalog, await catalog.shipPorts(shipId), fitted);

/// [ports] (parents before children) with [fitted] applied, the rule
/// [resolveLoadout] states: a fitted part replaces its port's stock subtree
/// with its own ports. [category] is given to ports that name none (a
/// personal weapon's attachment slots take their weapon's group).
Future<List<LoadoutSlot>> resolvePorts(
  LoadoutCatalog catalog,
  List<PortSpec> ports,
  Map<String, String> fitted, {
  String? category,
}) async {
  final out = <LoadoutSlot>[];
  final categoryOf = <String, String?>{};

  Future<void> walk(List<PortSpec> ports) async {
    final replaced = <String>[];
    for (final p in ports) {
      if (replaced.any((r) => p.path.startsWith('$r/'))) continue;
      final own = p.category ?? categoryOf[p.parentPath] ?? category;
      categoryOf[p.path] = own;
      final part = fitted[p.path];
      out.add(LoadoutSlot(
        port: p,
        category: own,
        itemId: part ?? p.stockItemId,
        fitted: part != null,
      ));
      if (part != null) {
        replaced.add(p.path);
        await walk([for (final c in await catalog.itemPorts(part)) c.under(p.path)]);
      }
    }
  }

  await walk(ports);
  return out;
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
