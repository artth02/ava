/// The Hangar's Ships tab: the pilot's ships, and the loadout editor for
/// the one picked (every swappable port, stock or theirs, and a picker of
/// the parts that fit).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../presentation/providers/hangar_providers.dart';
import '../../../../presentation/providers/lore_providers.dart';
import '../../../../presentation/providers/profile_providers.dart';
import '../../../../presentation/theme/ava_theme.dart';
import '../../../domain/loadout/loadout.dart';
import '../../../domain/lore/lore_entities.dart';
import '../../../domain/profile/hangar_catalog.dart';
import '../../../domain/profile/pilot_profile.dart';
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

/// The API's port categories in the order a loadout reads; others follow.
const _categoryOrder = [
  'Weapons', 'Turrets', 'Manned Turrets', 'Remote Turrets', 'PDC Turrets',
  'Missile & Bomb Racks', 'Shields', 'Power Plants', 'Coolers', 'Quantum Drives', 'Radars',
  'Counter Measures', 'Mining & Salvage', 'Tractor Beams', 'Modules', 'EMP', 'QED',
];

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
              const _PictureCredit(),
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

/// Where the pictures come from, while they're shown.
class _PictureCredit extends ConsumerWidget {
  const _PictureCredit();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(showPicturesProvider)) return const SizedBox.shrink();
    final credit = ref.watch(corpusMetaProvider).value?['imageAttribution'];
    if (credit == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Text(credit, style: TextStyle(color: AvaTheme.textDim, fontSize: 10.5)),
    );
  }
}

/// One owned ship: its name, nickname, and every swappable port.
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
    final ship = v.ship;
    final shown = [for (final s in v.slots) if (isSwappable(s)) s];
    final byCategory = <String, List<LoadoutSlot>>{};
    for (final s in shown) {
      (byCategory[s.category ?? 'Other'] ??= []).add(s);
    }
    int rank(String c) {
      final i = _categoryOrder.indexOf(c);
      return i < 0 ? _categoryOrder.length : i;
    }

    final categories = byCategory.keys.toList()
      ..sort((a, b) {
        final r = rank(a).compareTo(rank(b));
        return r != 0 ? r : a.compareTo(b);
      });
    final edit = ref.read(hangarEditProvider);
    final anyFitted = v.slots.any((s) => s.fitted);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            EntityPicture(kind: EntityKind.ship, id: ship.shipId, width: 132, height: 76),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(ship.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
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
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.restart_alt, size: 18),
                  label: Text(l10n.hangarResetStock),
                  onPressed: anyFitted
                      ? () => edit([ClearFittings(ownedShipId: ship.id)],
                          'the ${ship.name} back to stock')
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
        ),
        const SizedBox(height: 12),
        LoadoutStatsPanel(
          ownedShipId: ship.id,
          parts: v.parts,
          labelOf: (path) {
            final slot = v.slots.where((s) => s.port.path == path).firstOrNull;
            return slot == null ? path : portLabel(slot.port);
          },
        ),
        const SizedBox(height: 4),
        if (shown.isEmpty) HangarEmpty(l10n.hangarNoLoadout),
        for (final c in categories) ...[
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 4),
            child: Text(c.toUpperCase(),
                style: TextStyle(color: AvaTheme.textDim, fontSize: 11, letterSpacing: 1.5)),
          ),
          for (final s in byCategory[c]!)
            PortRow(
              slot: s,
              part: v.parts[s.itemId],
              onTap: s.port.editable ? () => _pick(context, ref, v, s) : null,
            ),
        ],
      ],
    );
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
  });

  final LoadoutSlot slot;
  final PartOption? part;
  final VoidCallback? onTap;

  /// What the slot is called, for any depth (default: the port's name, on a
  /// ship's own ports only).
  final String? label;

  /// A tag after the part's name ("OWNED").
  final String? badge;

  /// Tags the pilot's own part YOURS (a ship's port; in a personal loadout
  /// every part is the pilot's pick).
  final bool markYours;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final name = part?.spec.name ?? (slot.itemId ?? l10n.hangarEmptyPort);
    final caption = label ?? (slot.depth == 0 ? portLabel(slot.port) : null);
    return InkWell(
      mouseCursor: onTap == null ? MouseCursor.defer : AvaTheme.clickable,
      borderRadius: BorderRadius.circular(6),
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
                  style: TextStyle(color: AvaTheme.textDim, fontSize: 12, fontWeight: FontWeight.w600)),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: slot.itemId == null
                  ? const SizedBox(width: 32, height: 24)
                  : EntityPicture(kind: EntityKind.item, id: slot.itemId!, width: 32, height: 24),
            ),
            Expanded(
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
                              fontWeight: FontWeight.w500,
                            )),
                      ),
                      if (markYours && slot.fitted) ...[
                        const SizedBox(width: 8),
                        _Badge(l10n.hangarYours),
                      ],
                      if (badge case final b?) ...[
                        const SizedBox(width: 8),
                        _Badge(b),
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
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Text(h, style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
              ),
            if (onTap != null)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Icon(Icons.swap_horiz, size: 16, color: AvaTheme.textDim),
              ),
          ],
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
    if (widget.ownedIds.isEmpty) return all;
    // Owned first, each side in the catalog's order.
    return [
      ...all.where((p) => widget.ownedIds.contains(p.spec.id)),
      ...all.where((p) => !widget.ownedIds.contains(p.spec.id)),
    ];
  }

  String _query = '';
  bool _ownedOnly = false;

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
                          (!_ownedOnly || widget.ownedIds.contains(p.spec.id)))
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
