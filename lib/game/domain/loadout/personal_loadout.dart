/// A pilot's own gear, as the Loadout tab builds it: the armor they wear
/// and what it lets them carry. Six body slots every character has; the
/// carry slots (weapons, magazines, med pens, gadgets) come from the ports
/// of the pieces worn, and a weapon brings its own attachment slots. Read
/// through the same [LoadoutCatalog] as a ship; nothing here knows Drift.
library;

import 'loadout.dart';

/// What every character wears, each taking one kind of armor.
enum BodySlot {
  undersuit('undersuit', 'Char_Armor_Undersuit'),
  helmet('helmet', 'Char_Armor_Helmet'),
  core('core', 'Char_Armor_Torso'),
  arms('arms', 'Char_Armor_Arms'),
  legs('legs', 'Char_Armor_Legs'),
  backpack('backpack', 'Char_Armor_Backpack');

  const BodySlot(this.path, this.type);

  /// The slot's path in a loadout, and its port name.
  final String path;

  /// The API item type it takes.
  final String type;

  PortSpec get port => PortSpec(
        path: path,
        name: path,
        category: GearGroup.armor.name,
        editable: true,
        fits: [PortFit(type)],
      );

  static BodySlot? ofPath(String path) {
    for (final s in values) {
      if (s.path == path) return s;
    }
    return null;
  }
}

/// A body area and the piece that armors it (the undersuit covers all four).
enum BodyArea {
  head(BodySlot.helmet),
  torso(BodySlot.core),
  arms(BodySlot.arms),
  legs(BodySlot.legs);

  const BodyArea(this.piece);
  final BodySlot piece;
}

/// How the tab groups a loadout's slots, in the order it shows them.
enum GearGroup { armor, weapons, utility, throwables, consumables, magazines }

/// Where a worn piece's ports stand when two pieces have one of the same
/// name: a later piece's replaces an earlier one's (a heavy core's primary
/// weapon slot takes over the undersuit's).
const kWearOrder = [
  BodySlot.undersuit,
  BodySlot.legs,
  BodySlot.arms,
  BodySlot.core,
  BodySlot.helmet,
  BodySlot.backpack,
];

/// The item types a pilot carries in a worn piece's ports.
const _carried = {
  'WeaponPersonal',
  'WeaponAttachment',
  'FPS_Consumable',
  'FPS_Deployable',
  'Gadget',
  'RemovableChip',
};

/// Which group a worn piece's port [p] belongs to, from its name (the API's
/// names are the same on every piece: `wep_stocked_3`, `magazine_attach_1`,
/// `grenade_attach_1`, `medPen_attach_1`…), else from what it takes; null
/// for what a pilot doesn't carry there (a visor, a radar, the hooks the
/// armor itself hangs on).
GearGroup? gearGroupOf(PortSpec p) {
  if (!p.fits.any((f) => _carried.contains(f.type))) return null;
  final n = p.name.toLowerCase();
  if (n.startsWith('wep_')) return GearGroup.weapons;
  // A few pieces name their magazine pouches `magAttach_N`.
  if (n.startsWith('magazine_') || n.startsWith('magattach')) return GearGroup.magazines;
  if (n.startsWith('grenade_')) return GearGroup.throwables;
  if (n.startsWith('medpen_') || n.startsWith('oxypen_')) return GearGroup.consumables;
  if (n.startsWith('utility_') || n.startsWith('gadget_')) return GearGroup.utility;
  final types = {for (final f in p.fits) f.type};
  if (types.contains('FPS_Consumable')) return GearGroup.consumables;
  if (types.contains('WeaponPersonal')) return GearGroup.weapons;
  return GearGroup.utility;
}

/// Primary, secondary, sidearm, then the rest by name with numbers in
/// order ("magazine_attach_2" before "magazine_attach_10").
int _slotOrder(PortSpec a, PortSpec b) {
  int rank(String n) => switch (n.toLowerCase()) {
        'wep_stocked_3' => 0,
        'wep_stocked_2' => 1,
        'wep_sidearm' => 2,
        _ => 3,
      };
  final byRank = rank(a.name).compareTo(rank(b.name));
  if (byRank != 0) return byRank;
  final an = RegExp(r'^(.*?)(\d+)$').firstMatch(a.name);
  final bn = RegExp(r'^(.*?)(\d+)$').firstMatch(b.name);
  if (an != null && bn != null && an[1] == bn[1]) {
    return int.parse(an[2]!).compareTo(int.parse(bn[2]!));
  }
  return a.name.compareTo(b.name);
}

/// The worn piece's port that holds [b]'s armor: one that takes its type
/// (a helmet hook, which only stows one, doesn't count). Null when [ports]
/// has none.
PortSpec? _holderOf(BodySlot b, List<PortSpec> ports) => ports
    .where((p) => p.parentPath == null && !p.name.toLowerCase().contains('hook') && p.fits.any((f) => f.type == b.type))
    .firstOrNull;

/// Body slot [b] as the worn pieces allow it, the game's rule from their
/// ports: the undersuit holds the helmet, core, arms and legs (a light-only
/// core port, or none at all: a full suit covers them), and the backpack
/// hangs on the core, whose port sets its size (a light core takes size 1,
/// a heavy one up to 3), or on the suit when there's no core. With no
/// undersuit the armor pieces are open; the undersuit always is.
Future<LoadoutSlot> _bodySlot(LoadoutCatalog catalog, BodySlot b, Map<String, String> fitted) async {
  LoadoutSlot slot(PortSpec port, {SlotBlock? blocked}) => LoadoutSlot(
        port: port,
        category: GearGroup.armor.name,
        itemId: fitted[b.path],
        fitted: fitted.containsKey(b.path),
        blocked: blocked,
      );
  LoadoutSlot held(PortSpec holder) => slot(PortSpec(
        path: b.path,
        name: b.path,
        category: GearGroup.armor.name,
        editable: true,
        minSize: holder.minSize,
        maxSize: holder.maxSize,
        fits: [for (final f in holder.fits) if (f.type == b.type) f],
      ));
  LoadoutSlot closed(SlotBlock why) =>
      slot(PortSpec(path: b.path, name: b.path, category: GearGroup.armor.name, editable: true), blocked: why);

  if (b == BodySlot.undersuit) return slot(b.port);
  final suit = fitted[BodySlot.undersuit.path];
  final suitPorts = suit == null ? null : await catalog.itemPorts(suit);
  if (b == BodySlot.backpack) {
    final core = fitted[BodySlot.core.path];
    final holder = core != null
        ? _holderOf(b, await catalog.itemPorts(core))
        : suitPorts == null
            ? null
            : _holderOf(b, suitPorts);
    return holder == null ? closed(SlotBlock.noHolder) : held(holder);
  }
  if (suitPorts == null) return slot(b.port);
  final holder = _holderOf(b, suitPorts);
  return holder == null ? closed(SlotBlock.covered) : held(holder);
}

/// The slots of [fitted] whose item no longer fits: its slot is blocked, or
/// the item's type or size is outside what the slot takes now (a size 3
/// backpack once the core is a light one). Fitting a piece clears these in
/// the same edit, as the game takes them off.
Future<List<String>> gearMisfits(LoadoutCatalog catalog, Map<String, String> fitted) async {
  final body = [
    for (final b in BodySlot.values)
      if (fitted.containsKey(b.path)) await _bodySlot(catalog, b, fitted),
  ];
  final specs = await catalog.items({for (final s in body) ?s.itemId});
  bool misfit(LoadoutSlot s) {
    if (s.blocked != null) return true;
    final spec = specs[s.itemId];
    return spec != null && !s.port.accepts(spec);
  }

  return [
    for (final s in body)
      if (s.itemId != null && misfit(s)) s.port.path,
  ];
}

/// A personal loadout's slots with [fitted] (slot path → item id) in them:
/// the six body slots, then each group's carry slots (a weapon followed by
/// its attachment slots, the stock magazine in its own). A carry slot is
/// keyed by its port name, so what's in it stays when the piece that
/// offered it is swapped for one with the same slot; a fitting on a slot
/// the worn pieces don't offer is kept but not shown.
Future<List<LoadoutSlot>> resolveGear(LoadoutCatalog catalog, Map<String, String> fitted) async {
  final out = [
    for (final b in BodySlot.values)
      await _bodySlot(catalog, b, fitted),
  ];

  final carry = <String, ({PortSpec port, GearGroup group})>{};
  for (final b in kWearOrder) {
    final worn = fitted[b.path];
    if (worn == null) continue;
    for (final p in await catalog.itemPorts(worn)) {
      if (p.parentPath != null) continue;
      final group = gearGroupOf(p);
      if (group == null) continue;
      carry[p.name] = (
        port: PortSpec(
          path: p.name,
          name: p.name,
          category: group.name,
          minSize: p.minSize,
          maxSize: p.maxSize,
          editable: true,
          fits: p.fits,
        ),
        group: group,
      );
    }
  }

  for (final group in GearGroup.values.skip(1)) {
    final ports = [
      for (final c in carry.values)
        if (c.group == group) c.port,
    ]..sort(_slotOrder);
    for (final p in ports) {
      final item = fitted[p.path];
      out.add(LoadoutSlot(port: p, category: group.name, itemId: item, fitted: item != null));
      if (group == GearGroup.weapons && item != null) {
        final attachments = [
          for (final a in await catalog.itemPorts(item))
            if (a.fits.isNotEmpty) a.under(p.path),
        ];
        out.addAll(await resolvePorts(catalog, attachments, fitted, category: group.name));
      }
    }
  }
  return out;
}
