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

/// A personal loadout's slots with [fitted] (slot path → item id) in them:
/// the six body slots, then each group's carry slots (a weapon followed by
/// its attachment slots, the stock magazine in its own). A carry slot is
/// keyed by its port name, so what's in it stays when the piece that
/// offered it is swapped for one with the same slot; a fitting on a slot
/// the worn pieces don't offer is kept but not shown.
Future<List<LoadoutSlot>> resolveGear(LoadoutCatalog catalog, Map<String, String> fitted) async {
  final out = [
    for (final b in BodySlot.values)
      LoadoutSlot(
        port: b.port,
        category: GearGroup.armor.name,
        itemId: fitted[b.path],
        fitted: fitted.containsKey(b.path),
      ),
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
