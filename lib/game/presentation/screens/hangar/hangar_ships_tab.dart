/// The Hangar's Ships tab: the pilot's ships, and the loadout editor for
/// the one picked (every swappable port, stock or theirs, and a picker of
/// the parts that fit).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../presentation/providers/hangar_providers.dart';
import '../../../../presentation/providers/profile_providers.dart';
import '../../../../presentation/theme/ava_theme.dart';
import '../../../domain/loadout/loadout.dart';
import '../../../domain/lore/item_glyph.dart';
import '../../../domain/lore/lore_entities.dart';
import '../../../domain/profile/hangar_catalog.dart';
import '../../../domain/profile/pilot_profile.dart';
import '../../widgets/item_glyph_icon.dart';
import 'hangar_quality.dart';
import 'hangar_stats_panel.dart';
import 'hangar_widgets.dart';

/// The part types a pilot swaps. A port is shown when it takes one of
/// them: that leaves out the screens, seats, doors, fuses and paints a
/// ship's ports also hold (a paint port takes every paint in the game).
const kSwappablePartTypes = {
  'WeaponGun', 'Turret', 'TurretBase', 'UtilityTurret', 'MissileLauncher', 'BombLauncher',
  'Missile', 'Bomb', 'Shield', 'PowerPlant', 'Cooler', 'QuantumDrive', 'JumpDrive', 'Radar',
  'WeaponDefensive', 'WeaponMining', 'MiningModifier', 'TractorBeam', 'SalvageHead',
  'SalvageModifier', 'ToolArm', 'Module', 'EMP', 'QuantumInterdictionGenerator',
};

bool isSwappable(LoadoutSlot s) => s.port.fits.any((f) => kSwappablePartTypes.contains(f.type));

/// "hardpoint_gun_left_wing" → "Gun left wing".
String portLabel(PortSpec p) {
  final words = p.name
      .replaceFirst(RegExp(r'^\$'), '')
      .replaceFirst(RegExp(r'^hardpoint_', caseSensitive: false), '')
      .replaceAll('_', ' ')
      .trim();
  return words.isEmpty ? p.name : '${words[0].toUpperCase()}${words.substring(1)}';
}

String _size(PortSpec p) {
  final lo = p.minSize, hi = p.maxSize;
  if (hi == null) return '';
  return lo == null || lo == hi ? 'S$hi' : 'S$lo-$hi';
}

class HangarShipsTab extends ConsumerWidget {
  const HangarShipsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final pilot = ref.watch(pilotSnapshotProvider).value ?? PilotSnapshot.empty;
    final chosen = ref.watch(selectedOwnedShipProvider);
    final ships = [...pilot.ships]..sort((a, b) => a.name.compareTo(b.name));
    // The one picked, or the first when none (or a removed one) is.
    final open = ships.any((s) => s.id == chosen) ? chosen : ships.firstOrNull?.id;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 240,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(l10n.hangarAddShip),
                  onPressed: () => _addShip(context, ref),
                ),
              ),
              Expanded(
                child: ships.isEmpty
                    ? HangarEmpty(l10n.hangarNoShips)
                    : ListView(
                        children: [
                          for (final s in ships)
                            _ShipTile(
                              ship: s,
                              selected: s.id == open,
                              own: pilot.fittingsOf(s.id).length,
                              onTap: () => ref.read(selectedOwnedShipProvider.notifier).state = s.id,
                            ),
                        ],
                      ),
              ),
              const PictureCredit(padding: EdgeInsets.all(12)),
            ],
          ),
        ),
        VerticalDivider(width: 1, color: AvaTheme.dividerLow),
        Expanded(
          child: open == null ? HangarEmpty(l10n.hangarPickShip) : ShipEditor(ownedShipId: open),
        ),
      ],
    );
  }

  Future<void> _addShip(BuildContext context, WidgetRef ref) async {
    final l10n = AppL10n.of(context);
    final ship = await showEntitySearch(context, kind: EntityKind.ship, title: l10n.hangarAddShip);
    if (ship == null) return;
    await ref.read(hangarEditProvider)(
      [AddShip(shipId: ship.id, name: ship.name)],
      '${_a(ship.name)} ${ship.name} added',
    );
    final repo = await ref.read(pilotProfileRepositoryProvider.future);
    final added = (await repo.snapshot()).shipsOf(ship.id).firstOrNull;
    if (added != null) ref.read(selectedOwnedShipProvider.notifier).state = added.id;
  }
}

class _ShipTile extends StatelessWidget {
  const _ShipTile({required this.ship, required this.selected, required this.own, required this.onTap});

  final OwnedShip ship;
  final bool selected;

  /// Parts the pilot fitted on it.
  final int own;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    return Material(
      color: selected ? AvaTheme.accent.withValues(alpha: 0.08) : Colors.transparent,
      child: InkWell(
        mouseCursor: AvaTheme.clickable,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              EntityPicture(kind: EntityKind.ship, id: ship.shipId, width: 56, height: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ship.nickname ?? ship.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: selected ? AvaTheme.accent : null)),
                    if (ship.nickname != null || own > 0)
                      Text(
                        [
                          if (ship.nickname != null) ship.name,
                          if (own > 0) '$own ${l10n.hangarYours.toLowerCase()}',
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: AvaTheme.textDim, fontSize: 11.5),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


/// What a top-level port is, for grouping the loadout by type.
enum PartGroup { weapons, turrets, missiles, shields, power, coolers, quantum, radar, utility, defense, other }

const _turretCategories = {'Turrets', 'Manned Turrets', 'Remote Turrets', 'PDC Turrets'};

/// [slot]'s group (a top-level port): turrets by the API's category, the
/// rest by what the port takes.
PartGroup partGroupOf(LoadoutSlot slot) {
  if (_turretCategories.contains(slot.category)) return PartGroup.turrets;
  final types = {for (final f in slot.port.fits) f.type};
  bool any(Set<String> t) => types.any(t.contains);
  if (any({'WeaponGun', 'Turret', 'TurretBase'})) return PartGroup.weapons;
  if (any({'MissileLauncher', 'BombLauncher', 'Missile', 'Bomb'})) return PartGroup.missiles;
  if (any({'Shield'})) return PartGroup.shields;
  if (any({'PowerPlant'})) return PartGroup.power;
  if (any({'Cooler'})) return PartGroup.coolers;
  if (any({'QuantumDrive', 'JumpDrive'})) return PartGroup.quantum;
  if (any({'Radar'})) return PartGroup.radar;
  if (any({'WeaponMining', 'MiningModifier', 'TractorBeam', 'SalvageHead', 'SalvageModifier', 'ToolArm', 'UtilityTurret'})) {
    return PartGroup.utility;
  }
  if (any({'WeaponDefensive', 'EMP', 'QuantumInterdictionGenerator'})) return PartGroup.defense;
  return PartGroup.other;
}

ItemGlyph _groupGlyph(PartGroup g) => switch (g) {
      PartGroup.weapons => ItemGlyph.shipWeapon,
      PartGroup.turrets => ItemGlyph.turret,
      PartGroup.missiles => ItemGlyph.missile,
      PartGroup.shields => ItemGlyph.shield,
      PartGroup.power => ItemGlyph.powerPlant,
      PartGroup.coolers => ItemGlyph.cooler,
      PartGroup.quantum => ItemGlyph.quantumDrive,
      PartGroup.radar => ItemGlyph.radar,
      PartGroup.utility => ItemGlyph.tractorBeam,
      PartGroup.defense => ItemGlyph.countermeasure,
      PartGroup.other => ItemGlyph.module,
    };

String _groupName(AppL10n l10n, PartGroup g) => switch (g) {
      PartGroup.weapons => l10n.hangarGroupWeapons,
      PartGroup.turrets => l10n.hangarGroupTurrets,
      PartGroup.missiles => l10n.hangarGroupMissiles,
      PartGroup.shields => l10n.hangarGroupShields,
      PartGroup.power => l10n.hangarGroupPower,
      PartGroup.coolers => l10n.hangarGroupCoolers,
      PartGroup.quantum => l10n.hangarGroupQuantum,
      PartGroup.radar => l10n.hangarGroupRadar,
      PartGroup.utility => l10n.hangarGroupUtility,
      PartGroup.defense => l10n.hangarGroupDefense,
      PartGroup.other => l10n.hangarGroupOther,
    };

/// The swappable slots by group, each top-level port with the slots under
/// it, groups in [PartGroup] order.
Map<PartGroup, List<LoadoutSlot>> groupSlots(List<LoadoutSlot> slots) {
  final out = <PartGroup, List<LoadoutSlot>>{};
  PartGroup? current;
  for (final s in slots) {
    if (s.depth == 0) current = isSwappable(s) ? partGroupOf(s) : null;
    if (!isSwappable(s)) continue;
    // A swappable part under a port that isn't one goes by its own type.
    (out[current ?? partGroupOf(s)] ??= []).add(s);
  }
  return {for (final g in PartGroup.values) if (out[g] != null) g: out[g]!};
}

/// The editor is this wide or more: the readout and pips stand in their
/// own column on the right; narrower, they go above the parts.
const kEditorSideBySide = 1040.0;
const _kSideWidth = 380.0;
const _kGroupWidth = 380.0;

/// One owned ship: its photo, name and nickname, its parts grouped by type
/// in as many columns as fit, and beside them (or above them, narrow) what
/// it adds up to and its power pips.
class ShipEditor extends ConsumerWidget {
  const ShipEditor({super.key, required this.ownedShipId});

  final String ownedShipId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final view = ref.watch(shipLoadoutProvider(ownedShipId));
    // Keep showing the last loadout while a change recomputes it.
    final v = view.value;
    if (v == null) {
      return view.hasError ? HangarEmpty('${view.error}') : const SizedBox.shrink();
    }
    final groups = groupSlots(v.slots);
    String labelOf(String path) {
      final slot = v.slots.where((s) => s.port.path == path).firstOrNull;
      return slot == null ? path : portLabel(slot.port);
    }

    final bottom = MediaQuery.paddingOf(context).bottom;
    final header = _ShipHeader(view: v);
    final readout = ShipReadout(ownedShipId: v.ship.id);
    final damage = DamageCard(ownedShipId: v.ship.id, parts: v.parts);
    final pips = PowerPipsCard(ownedShipId: v.ship.id, parts: v.parts, labelOf: labelOf);
    Widget parts(double width) => groups.isEmpty
        ? HangarEmpty(l10n.hangarNoLoadout)
        : _GroupColumns(
            width: width,
            groups: groups,
            view: v,
            onPick: (s) => _pick(context, ref, v, s),
          );

    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth >= kEditorSideBySide) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, main) => ListView(
                  padding: EdgeInsets.fromLTRB(20, 16, 10, 20 + bottom),
                  children: [header, const SizedBox(height: 18), parts(main.maxWidth - 30)],
                ),
              ),
            ),
            SizedBox(
              width: _kSideWidth,
              child: ListView(
                padding: EdgeInsets.fromLTRB(10, 16, 20, 20 + bottom),
                children: [readout, const SizedBox(height: 16), damage, const SizedBox(height: 16), pips],
              ),
            ),
          ],
        );
      }
      return ListView(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 20 + bottom),
        children: [
          header,
          const SizedBox(height: 16),
          readout,
          const SizedBox(height: 16),
          damage,
          const SizedBox(height: 16),
          pips,
          const SizedBox(height: 18),
          parts(box.maxWidth - 32),
        ],
      );
    });
  }

  Future<void> _pick(BuildContext context, WidgetRef ref, ShipLoadoutView v, LoadoutSlot slot) async {
    final choice = await showDialog<PartChoice>(
      context: context,
      builder: (_) => PartPickerDialog(slot: slot, stock: _stockName(v, slot)),
    );
    if (choice == null) return;
    final edit = ref.read(hangarEditProvider);
    final ship = v.ship;
    switch (choice) {
      case StockChoice():
        await edit([ClearFittings(ownedShipId: ship.id, portPaths: [slot.port.path])],
            '${portLabel(slot.port)} back to stock on the ${ship.name}');
      case PickedPart(:final part):
        await edit(
          [
            FitParts(
              ownedShipId: ship.id,
              parts: [(portPath: slot.port.path, itemId: part.spec.id, itemName: part.spec.name)],
            ),
          ],
          '${_a(part.spec.name)} ${part.spec.name} fitted to the ${ship.name}',
        );
    }
  }

  /// What the port holds out of the store, for the picker's "back to stock"
  /// line: null when it isn't the pilot's part now.
  static String? _stockName(ShipLoadoutView v, LoadoutSlot slot) {
    if (!slot.fitted) return null;
    final stock = slot.port.stockItemId;
    return stock == null ? '' : (v.parts[stock]?.spec.name ?? stock);
  }
}

/// The ship's photo, its name, the nickname, and back-to-stock / remove.
class _ShipHeader extends ConsumerWidget {
  const _ShipHeader({required this.view});

  final ShipLoadoutView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final ship = view.ship;
    final edit = ref.read(hangarEditProvider);
    final anyFitted = view.slots.any((s) => s.fitted);
    return LayoutBuilder(builder: (context, box) {
      final photoW = (box.maxWidth * 0.42).clamp(220.0, 420.0);
      final details = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(ship.name.toUpperCase(),
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: 1.4)),
          const SizedBox(height: 10),
          _NicknameField(
            key: ValueKey(ship.id),
            initial: ship.nickname,
            onSave: (name) => edit(
              [RenameShip(ownedShipId: ship.id, nickname: name)],
              name == null || name.trim().isEmpty
                  ? 'the ${ship.name} nickname cleared'
                  : 'the ${ship.name} named ${name.trim()}',
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 4,
            children: [
              TextButton.icon(
                icon: const Icon(Icons.restart_alt, size: 18),
                label: Text(l10n.hangarResetStock),
                onPressed: anyFitted
                    ? () => edit([ClearFittings(ownedShipId: ship.id)], 'the ${ship.name} back to stock')
                    : null,
              ),
              TextButton.icon(
                icon: Icon(Icons.delete_outline, size: 18, color: AvaTheme.danger),
                label: Text(l10n.hangarRemoveShip, style: TextStyle(color: AvaTheme.danger)),
                onPressed: () => edit([RemoveShip(ship.id)], '${ship.name} removed'),
              ),
            ],
          ),
        ],
      );
      final photo = EntityPicture(kind: EntityKind.ship, id: ship.shipId, width: photoW, height: photoW * 9 / 16);
      if (box.maxWidth < 560) {
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          EntityPicture(kind: EntityKind.ship, id: ship.shipId, width: box.maxWidth, height: box.maxWidth * 9 / 16),
          const SizedBox(height: 14),
          details,
        ]);
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [photo, const SizedBox(width: 20), Expanded(child: details)],
      );
    });
  }
}

/// The groups in as many columns as [width] holds, each group going to the
/// shortest column so far (a masonry: a long weapons list doesn't leave a
/// hole beside a one-line radar).
class _GroupColumns extends StatelessWidget {
  const _GroupColumns({required this.width, required this.groups, required this.view, required this.onPick});

  final double width;
  final Map<PartGroup, List<LoadoutSlot>> groups;
  final ShipLoadoutView view;
  final void Function(LoadoutSlot) onPick;

  @override
  Widget build(BuildContext context) {
    const gap = 16.0;
    final count = ((width + gap) / (_kGroupWidth + gap)).floor().clamp(1, 3);
    final columns = List.generate(count, (_) => <PartGroup>[]);
    final heights = List.filled(count, 0);
    for (final e in groups.entries) {
      var shortest = 0;
      for (var i = 1; i < count; i++) {
        if (heights[i] < heights[shortest]) shortest = i;
      }
      columns[shortest].add(e.key);
      heights[shortest] += e.value.length + 2;
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(width: gap),
          Expanded(
            child: Column(
              children: [
                for (final g in columns[i])
                  Padding(
                    padding: const EdgeInsets.only(bottom: gap),
                    child: _GroupCard(group: g, slots: groups[g]!, view: view, onPick: onPick),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// One type's parts: its icon and name, how many, then each port with what
/// it holds. A gun under a mount says the one size it takes.
class _GroupCard extends ConsumerWidget {
  const _GroupCard({required this.group, required this.slots, required this.view, required this.onPick});

  final PartGroup group;
  final List<LoadoutSlot> slots;
  final ShipLoadoutView view;
  final void Function(LoadoutSlot) onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final craft = ref.watch(simInputsProvider(view.ship.id)).value?.quality ?? const {};
    final top = slots.where((s) => s.depth == 0).length;
    final rows = _rowLooks(slots);
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
      decoration: BoxDecoration(
        color: AvaTheme.surfaceHi,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AvaTheme.textDim.withValues(alpha: 0.12)),
      ),
      // The rows' tints are Ink: they paint on the nearest Material, which
      // must sit above the card's colour or the card hides them.
      child: Material(
        type: MaterialType.transparency,
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
            child: Row(
              children: [
                ItemGlyphIcon(_groupGlyph(group), size: 18, color: AvaTheme.accent),
                const SizedBox(width: 10),
                Text(_groupName(l10n, group).toUpperCase(),
                    style: const TextStyle(fontSize: 12, letterSpacing: 1.4, fontWeight: FontWeight.w700)),
                const SizedBox(width: 8),
                Text('$top', style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
              ],
            ),
          ),
          for (final (i, s) in slots.indexed) ...[
            if (rows[i].header && i > 0) const SizedBox(height: 8),
            PortRow(
              slot: s,
              header: rows[i].header,
              fill: rows[i].header
                  ? AvaTheme.accent.withValues(alpha: 0.08)
                  : rows[i].stripe
                      ? Colors.white.withValues(alpha: 0.03)
                      : null,
              part: view.parts[s.itemId],
              label: _gunSize(l10n, s),
              trailing: switch (craft[s.itemId]) {
                final mods? when s.itemId != null => QualityChip(
                    ownedShipId: view.ship.id,
                    slot: s,
                    partName: view.parts[s.itemId]?.spec.name ?? s.itemId!,
                    modifiers: mods,
                    quality: switch (view.qualities[s.port.path]) {
                      final q? when q.itemId == s.itemId => q.quality,
                      _ => null,
                    },
                  ),
                _ => null,
              },
              onTap: s.port.editable ? () => onPick(s) : null,
            ),
          ],
        ],
      ),
      ),
    );
  }

  /// Each row's look: a part holding others (a rack, a turret) is a tinted
  /// header; under it, and down a list of plain parts, every other row is
  /// striped, counting again after each header.
  static List<({bool header, bool stripe})> _rowLooks(List<LoadoutSlot> slots) {
    final out = <({bool header, bool stripe})>[];
    var n = 0;
    for (final (i, s) in slots.indexed) {
      final holds = s.depth == 0 && i + 1 < slots.length && slots[i + 1].depth > 0;
      if (holds) {
        n = 0;
        out.add((header: true, stripe: false));
      } else {
        out.add((header: false, stripe: n.isOdd));
        n++;
      }
    }
    return out;
  }

  /// "Takes S3 guns only" for a gun port under a mount.
  static String? _gunSize(AppL10n l10n, LoadoutSlot s) {
    if (s.depth == 0) return null;
    final size = s.port.maxSize;
    if (size == null || !s.port.fits.any((f) => f.type == 'WeaponGun')) return null;
    return l10n.hangarTakesOnly(size);
  }
}

class _NicknameField extends StatefulWidget {
  const _NicknameField({super.key, this.initial, required this.onSave});

  final String? initial;
  final void Function(String?) onSave;

  @override
  State<_NicknameField> createState() => _NicknameFieldState();
}

class _NicknameFieldState extends State<_NicknameField> {
  late final _controller = TextEditingController(text: widget.initial ?? '');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final text = _controller.text.trim();
    if (text == (widget.initial ?? '')) return;
    widget.onSave(text.isEmpty ? null : text);
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 260,
        child: Focus(
          onFocusChange: (has) {
            if (!has) _save();
          },
          child: TextField(
            controller: _controller,
            decoration: InputDecoration(
              isDense: true,
              hintText: AppL10n.of(context).hangarNickname,
            ),
            onSubmitted: (_) => _save(),
          ),
        ),
      );
}

/// One port: its size, what it holds (and whether that's the pilot's), the
/// part's headline stat. Tapping an editable one opens the picker.
class PortRow extends StatelessWidget {
  const PortRow({
    super.key,
    required this.slot,
    this.part,
    this.onTap,
    this.label,
    this.badge,
    this.markYours = true,
    this.trailing,
    this.fill,
    this.header = false,
  });

  final LoadoutSlot slot;
  final PartOption? part;
  final VoidCallback? onTap;

  /// What the slot is called, for any depth (default: the port's name, on a
  /// ship's own ports only).
  final String? label;

  /// A tag after the part's name ("OWNED").
  final String? badge;

  /// After the headline stat (the Hangar's crafted-quality chip).
  final Widget? trailing;

  /// Tags the pilot's own part YOURS (a ship's port; in a personal loadout
  /// every part is the pilot's pick).
  final bool markYours;

  /// The row's tint (the Hangar's groups: a rack header, every other row).
  final Color? fill;

  /// A part that holds others (a missile rack, a turret): its size and name
  /// stand out over the rows under it.
  final bool header;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final name = part?.spec.name ?? (slot.itemId ?? l10n.hangarEmptyPort);
    final caption = label ?? (slot.depth == 0 ? portLabel(slot.port) : null);
    // Ink, so the hover still shows over the tint.
    return Ink(
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(8)),
      child: InkWell(
      mouseCursor: onTap == null ? MouseCursor.defer : AvaTheme.clickable,
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(8 + 20.0 * slot.depth, 7, 8, 7),
        child: Row(
          children: [
            if (slot.depth > 0)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Icon(Icons.subdirectory_arrow_right, size: 14, color: AvaTheme.textDim),
              ),
            SizedBox(
              width: 44,
              child: Text(_size(slot.port),
                  style: TextStyle(
                      color: header ? AvaTheme.accent : AvaTheme.textDim, fontSize: 12, fontWeight: FontWeight.w600)),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: slot.itemId == null
                  ? const SizedBox(width: 32, height: 24)
                  : EntityPicture(kind: EntityKind.item, id: slot.itemId!, width: 32, height: 24),
            ),
            // The name before the headline stat when they share a narrow row.
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: slot.itemId == null ? AvaTheme.textDim : null,
                              fontWeight: header ? FontWeight.w600 : FontWeight.w500,
                            )),
                      ),
                      // Badges give way too in a narrow card (a quality chip on the row).
                      if (markYours && slot.fitted) ...[
                        const SizedBox(width: 8),
                        Flexible(child: _Badge(l10n.hangarYours)),
                      ],
                      if (badge case final b?) ...[
                        const SizedBox(width: 8),
                        Flexible(child: _Badge(b)),
                      ],
                    ],
                  ),
                  if (caption != null)
                    Text(caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: AvaTheme.textDim, fontSize: 11)),
                ],
              ),
            ),
            if (part?.headline case final h?)
              // Gives way in a narrow card (a quality chip beside it).
              Flexible(
                flex: 2,
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Text(h,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
                ),
              ),
            if (trailing case final t?) Padding(padding: const EdgeInsets.only(left: 10), child: t),
            if (onTap != null)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Icon(Icons.swap_horiz, size: 16, color: AvaTheme.textDim),
              ),
          ],
        ),
      ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          color: AvaTheme.accent.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(text,
            maxLines: 1,
            overflow: TextOverflow.clip,
            style: TextStyle(
                color: AvaTheme.accent, fontSize: 9.5, letterSpacing: 1, fontWeight: FontWeight.w700)),
      );
}

/// What the picker returns.
sealed class PartChoice {
  const PartChoice();
}

/// Back to stock (a ship's port), or emptied (a personal loadout's slot).
class StockChoice extends PartChoice {
  const StockChoice();
}

class PickedPart extends PartChoice {
  const PickedPart(this.part);
  final PartOption part;
}

/// The parts that fit one port, searchable by name; "back to stock" first
/// when the pilot's own part is in it.
class PartPickerDialog extends ConsumerStatefulWidget {
  const PartPickerDialog({
    super.key,
    required this.slot,
    this.stock,
    this.title,
    this.clearLabel,
    this.ownedIds = const {},
  });

  final LoadoutSlot slot;

  /// The stock part's name when the port holds the pilot's own ('' for an
  /// empty stock port); null when it's stock already.
  final String? stock;

  /// The slot's name in the title (default: the port's).
  final String? title;

  /// The first line's text in place of "Back to stock: …" (a personal
  /// loadout's "Empty this slot").
  final String? clearLabel;

  /// Items the pilot owns: listed first with an OWNED tag, and an "Owned
  /// only" switch when there are any.
  final Set<String> ownedIds;

  @override
  ConsumerState<PartPickerDialog> createState() => _PartPickerDialogState();
}

class _PartPickerDialogState extends ConsumerState<PartPickerDialog> {
  late final Future<List<PartOption>> _parts = _load();

  Future<List<PartOption>> _load() async {
    final catalog = await ref.read(hangarCatalogProvider.future);
    if (catalog == null) return const [];
    final all = await catalog.partsFor(widget.slot.port);
    final craftable = (await catalog.qualityModifiers([for (final p in all) p.spec.id])).keys.toSet();
    if (mounted) setState(() => _craftable = craftable);
    if (widget.ownedIds.isEmpty) return all;
    // Owned first, each side in the catalog's order.
    return [
      ...all.where((p) => widget.ownedIds.contains(p.spec.id)),
      ...all.where((p) => !widget.ownedIds.contains(p.spec.id)),
    ];
  }

  String _query = '';
  bool _ownedOnly = false;
  bool _craftableOnly = false;

  /// The parts a blueprint makes with a quality curve: a CRAFTABLE tag, and
  /// the quality chip once fitted.
  Set<String> _craftable = const {};

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final words = _query.toLowerCase().split(' ').where((w) => w.isNotEmpty).toList();
    final where = widget.title ?? '${portLabel(widget.slot.port)} ${_size(widget.slot.port)}';
    return AlertDialog(
      title: Text('${l10n.hangarPickPart} · ${where.trim()}'),
      content: SizedBox(
        width: 560,
        height: 480,
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    autofocus: true,
                    decoration: InputDecoration(hintText: l10n.hangarSearchHint),
                    onChanged: (q) => setState(() => _query = q),
                  ),
                ),
                if (widget.ownedIds.isNotEmpty) ...[
                  const SizedBox(width: 12),
                  FilterChip(
                    label: Text(l10n.loadoutOwnedOnly),
                    selected: _ownedOnly,
                    onSelected: (on) => setState(() => _ownedOnly = on),
                  ),
                ],
                // Known once the list is in (it rebuilds then).
                if (_craftable.isNotEmpty) ...[
                  const SizedBox(width: 12),
                  FilterChip(
                    label: Text(l10n.hangarCraftableOnly),
                    selected: _craftableOnly,
                    onSelected: (on) => setState(() => _craftableOnly = on),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: FutureBuilder<List<PartOption>>(
                future: _parts,
                builder: (context, snap) {
                  final all = snap.data;
                  if (all == null) return const SizedBox.shrink();
                  final parts = [
                    for (final p in all)
                      if (words.every((w) => p.spec.name.toLowerCase().contains(w)) &&
                          (!_ownedOnly || widget.ownedIds.contains(p.spec.id)) &&
                          (!_craftableOnly || _craftable.contains(p.spec.id)))
                        p,
                  ];
                  final stock = widget.stock;
                  if (parts.isEmpty && stock == null) return HangarEmpty(l10n.hangarNoParts);
                  final first = stock == null ? 0 : 1;
                  // Built as they scroll in: a helmet slot lists hundreds.
                  return ListView.builder(
                    itemCount: first + parts.length,
                    itemBuilder: (context, i) {
                      if (i < first) {
                        return ListTile(
                          dense: true,
                          leading: const Icon(Icons.restart_alt),
                          title: Text(widget.clearLabel ??
                              l10n.hangarStockOption(stock!.isEmpty ? l10n.hangarEmptyPort : stock)),
                          onTap: () => Navigator.of(context).pop(const StockChoice()),
                        );
                      }
                      final p = parts[i - first];
                      final owned = widget.ownedIds.contains(p.spec.id);
                      return ListTile(
                        dense: true,
                        selected: p.spec.id == widget.slot.itemId,
                        leading: EntityPicture(kind: EntityKind.item, id: p.spec.id),
                        title: Row(
                          children: [
                            Flexible(child: Text(p.spec.name, overflow: TextOverflow.ellipsis)),
                            if (owned) ...[
                              const SizedBox(width: 8),
                              _Badge(l10n.loadoutOwned),
                            ],
                            if (_craftable.contains(p.spec.id)) ...[
                              const SizedBox(width: 8),
                              _Badge(l10n.hangarCraftable),
                            ],
                          ],
                        ),
                        subtitle: Text([
                          if (p.spec.size != null) 'S${p.spec.size}',
                          if (p.grade != null) 'Grade ${p.grade}',
                          if (p.maker != null) p.maker!,
                          if (p.headline != null) p.headline!,
                        ].join(' · ')),
                        trailing: p.price == null
                            ? null
                            : Text(l10n.hangarPrice(hangarNumber(p.price!)),
                                style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
                        onTap: () => Navigator.of(context).pop(PickedPart(p)),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.keybindCustomizeCancel),
        ),
      ],
    );
  }
}

String _a(String name) => 'AEIOU'.contains(name.isEmpty ? '' : name[0].toUpperCase()) ? 'an' : 'a';
