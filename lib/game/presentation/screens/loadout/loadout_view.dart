/// The main page's fourth tab: the pilot's personal loadouts, as many as
/// they like, each the armor they wear and what it lets them carry, with
/// what it adds up to (protection per body area, g-force tolerance,
/// temperature, weapons as their attachments change them). Shown as the
/// body with its slots around it ([BodyLayout]) or as a grouped list. Any
/// item in the game can go in; the ones in the Hangar's inventory are
/// listed first.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/text/uuid.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../presentation/providers/hangar_providers.dart';
import '../../../../presentation/providers/loadout_providers.dart';
import '../../../../presentation/providers/profile_providers.dart';
import '../../../../presentation/theme/ava_theme.dart';
import '../../../domain/loadout/loadout.dart';
import '../../../domain/loadout/personal_loadout.dart';
import '../../../domain/profile/pilot_profile.dart';
import '../hangar/hangar_ships_tab.dart';
import '../hangar/hangar_widgets.dart';
import 'body_layout.dart';
import 'gear_stats_panel.dart';

class LoadoutView extends ConsumerWidget {
  const LoadoutView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final pilot = ref.watch(pilotSnapshotProvider).value ?? PilotSnapshot.empty;
    final catalog = ref.watch(hangarCatalogProvider);
    final chosen = ref.watch(selectedLoadoutProvider);
    final loadouts = pilot.loadouts;
    // The one picked, or the first when none (or a deleted one) is.
    final open = loadouts.any((l) => l.id == chosen) ? chosen : loadouts.firstOrNull?.id;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final l in loadouts)
                _LoadoutPill(
                  loadout: l,
                  selected: l.id == open,
                  onTap: () => ref.read(selectedLoadoutProvider.notifier).state = l.id,
                ),
              TextButton.icon(
                icon: const Icon(Icons.add, size: 18),
                label: Text(l10n.loadoutNew),
                onPressed: () => _create(context, ref, pilot),
              ),
            ],
          ),
        ),
        Expanded(
          child: catalog.when(
            loading: () => const SizedBox.shrink(),
            error: (e, _) => HangarEmpty('$e'),
            data: (c) => c == null
                ? HangarEmpty(l10n.hangarNoCorpus)
                : open == null
                    ? HangarEmpty(l10n.loadoutEmpty)
                    : GearEditor(key: ValueKey(open), loadoutId: open),
          ),
        ),
      ],
    );
  }

  Future<void> _create(BuildContext context, WidgetRef ref, PilotSnapshot pilot) async {
    final l10n = AppL10n.of(context);
    final taken = {for (final l in pilot.loadouts) l.name};
    var n = pilot.loadouts.length + 1;
    while (taken.contains(l10n.loadoutDefaultName(n))) {
      n++;
    }
    final id = newUuid();
    final name = l10n.loadoutDefaultName(n);
    await ref.read(hangarEditProvider)([AddLoadout(id: id, name: name)], '$name created');
    ref.read(selectedLoadoutProvider.notifier).state = id;
  }
}

class _LoadoutPill extends StatelessWidget {
  const _LoadoutPill({required this.loadout, required this.selected, required this.onTap});

  final PersonalLoadout loadout;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? AvaTheme.accent.withValues(alpha: 0.14) : AvaTheme.surfaceHi,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          mouseCursor: AvaTheme.clickable,
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (loadout.wearing) ...[
                  Icon(Icons.check_circle, size: 13, color: AvaTheme.ok),
                  const SizedBox(width: 5),
                ],
                Text(
                  loadout.name,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: selected ? AvaTheme.accent : AvaTheme.textDim,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

/// What a slot is called in the tab ("Primary weapon", "Spare magazine 3").
String gearSlotLabel(AppL10n l10n, PortSpec p) {
  if (BodySlot.ofPath(p.path) case final body?) {
    return switch (body) {
      BodySlot.undersuit => l10n.loadoutSlotUndersuit,
      BodySlot.helmet => l10n.loadoutSlotHelmet,
      BodySlot.core => l10n.loadoutSlotCore,
      BodySlot.arms => l10n.loadoutSlotArms,
      BodySlot.legs => l10n.loadoutSlotLegs,
      BodySlot.backpack => l10n.loadoutSlotBackpack,
    };
  }
  final n = p.name.toLowerCase();
  final number = int.tryParse(RegExp(r'(\d+)$').firstMatch(n)?.group(1) ?? '') ?? 1;
  if (n == 'wep_stocked_3') return l10n.loadoutSlotPrimary;
  if (n == 'wep_stocked_2') return l10n.loadoutSlotSecondary;
  if (n == 'wep_sidearm') return l10n.loadoutSlotSidearm;
  if (n.startsWith('optics')) return l10n.loadoutSlotOptic;
  if (n.startsWith('barrel')) return l10n.loadoutSlotBarrel;
  if (n.startsWith('underbarrel')) return l10n.loadoutSlotUnderbarrel;
  if (n == 'magazine_attach') return l10n.loadoutSlotMagazine;
  if (n.startsWith('magazine_')) return l10n.loadoutSlotSpareMagazine(number);
  if (n.startsWith('grenade_')) return l10n.loadoutSlotThrowable(number);
  if (n.startsWith('medpen_')) return l10n.loadoutSlotMedPen(number);
  if (n.startsWith('oxypen_')) return l10n.loadoutSlotOxyPen(number);
  if (n.startsWith('utility_') || n.startsWith('gadget_')) return l10n.loadoutSlotUtility(number);
  return portLabel(p);
}

String gearGroupLabel(AppL10n l10n, GearGroup g) => switch (g) {
      GearGroup.armor => l10n.loadoutGroupArmor,
      GearGroup.weapons => l10n.loadoutGroupWeapons,
      GearGroup.utility => l10n.loadoutGroupUtility,
      GearGroup.throwables => l10n.loadoutGroupThrowables,
      GearGroup.consumables => l10n.loadoutGroupConsumables,
      GearGroup.magazines => l10n.loadoutGroupMagazines,
    };

/// One loadout: its name, whether it's worn, its slots and its stats.
class GearEditor extends ConsumerWidget {
  const GearEditor({super.key, required this.loadoutId});

  final String loadoutId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final view = ref.watch(gearViewProvider(loadoutId));
    // Keep showing the last one while a change recomputes it.
    final v = view.value;
    if (v == null) return view.hasError ? HangarEmpty('${view.error}') : const SizedBox.shrink();
    final owned = {
      for (final i in (ref.watch(pilotSnapshotProvider).value ?? PilotSnapshot.empty).inventory) i.itemId,
    };
    final edit = ref.read(hangarEditProvider);
    final loadout = v.loadout;

    final header = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _NameField(
          key: ValueKey(loadout.id),
          initial: loadout.name,
          onSave: (name) =>
              edit([RenameLoadout(loadoutId: loadout.id, name: name)], '${loadout.name} renamed $name'),
        ),
        FilterChip(
          avatar: Icon(Icons.check_circle_outline, size: 16, color: AvaTheme.ok),
          label: Text(l10n.loadoutWearThis),
          selected: loadout.wearing,
          onSelected: (on) => edit(
            [SetWearing(on ? loadout.id : null)],
            on ? 'wearing ${loadout.name}' : 'not wearing ${loadout.name}',
          ),
        ),
        TextButton.icon(
          icon: const Icon(Icons.copy_outlined, size: 18),
          label: Text(l10n.loadoutDuplicate),
          onPressed: () async {
            final id = newUuid();
            final name = '${loadout.name} (2)';
            await edit([AddLoadout(id: id, name: name, copyOf: loadout.id)], '$name created');
            ref.read(selectedLoadoutProvider.notifier).state = id;
          },
        ),
        TextButton.icon(
          icon: Icon(Icons.delete_outline, size: 18, color: AvaTheme.danger),
          label: Text(l10n.loadoutDelete, style: TextStyle(color: AvaTheme.danger)),
          onPressed: () => edit([RemoveLoadout(loadout.id)], '${loadout.name} deleted'),
        ),
      ],
    );

    final slots = [
      for (final g in GearGroup.values)
        if (v.slots.any((s) => s.category == g.name)) ...[
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 4),
            child: Text(gearGroupLabel(l10n, g).toUpperCase(),
                style: TextStyle(color: AvaTheme.textDim, fontSize: 11, letterSpacing: 1.5)),
          ),
          for (final s in v.slots.where((s) => s.category == g.name))
            PortRow(
              slot: s,
              part: v.parts[s.itemId],
              label: gearSlotLabel(l10n, s.port),
              markYours: false,
              badge: s.itemId != null && owned.contains(s.itemId) ? l10n.loadoutOwned : null,
              onTap: () => pickGear(context, ref, v, s, owned),
            ),
        ],
    ];
    final stats = GearStatsPanel(loadoutId: loadoutId, parts: v.parts);
    final mode = ref.watch(loadoutViewModeProvider);

    return LayoutBuilder(
      builder: (context, box) {
        // The scaled body would be unreadable this narrow: the list instead.
        final narrow = box.maxWidth < kBodyLayoutMinWidth;
        final top = Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: header),
            if (!narrow) _ModeSwitch(mode: mode),
          ],
        );
        Widget twoColumns(List<Widget> left) => Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 12, 20), children: left),
                ),
                VerticalDivider(width: 1, color: AvaTheme.dividerLow),
                SizedBox(
                  width: 360,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                    children: [stats],
                  ),
                ),
              ],
            );
        if (narrow || mode == LoadoutViewMode.list) {
          if (box.maxWidth < 900) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              children: [top, const SizedBox(height: 12), stats, ...slots],
            );
          }
          return twoColumns([top, ...slots]);
        }
        // The layout carries its own stats (protection along the bottom, each
        // weapon's numbers in its row); the full panel is the list's.
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          children: [
            top,
            const SizedBox(height: 16),
            BodyLayout(view: v, owned: owned),
            const PictureCredit(padding: EdgeInsets.only(top: 8)),
          ],
        );
      },
    );
  }
}

/// LAYOUT | LIST: the body with its slots around it, or the grouped list.
class _ModeSwitch extends ConsumerWidget {
  const _ModeSwitch({required this.mode});

  final LoadoutViewMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    return SegmentedButton<LoadoutViewMode>(
      showSelectedIcon: false,
      style: const ButtonStyle(visualDensity: VisualDensity.compact),
      segments: [
        ButtonSegment(value: LoadoutViewMode.layout, label: Text(l10n.loadoutLayout)),
        ButtonSegment(value: LoadoutViewMode.list, label: Text(l10n.loadoutList)),
      ],
      selected: {mode},
      onSelectionChanged: (s) => ref.read(loadoutViewModeProvider.notifier).state = s.single,
    );
  }
}

/// The picker for one of loadout [v]'s slots, and the edit it makes: the
/// item picked into the slot, or the slot emptied (a weapon's own magazine
/// back to it). Both views call it.
Future<void> pickGear(
  BuildContext context,
  WidgetRef ref,
  GearView v,
  LoadoutSlot slot,
  Set<String> owned,
) async {
  final l10n = AppL10n.of(context);
  final label = gearSlotLabel(l10n, slot.port);
  final stock = slot.port.stockItemId;
  final choice = await showDialog<PartChoice>(
    context: context,
    builder: (_) => PartPickerDialog(
      slot: slot,
      title: label,
      stock: slot.fitted ? (stock == null ? '' : (v.parts[stock]?.spec.name ?? stock)) : null,
      clearLabel: stock == null ? l10n.loadoutClearSlot : null,
      ownedIds: owned,
    ),
  );
  if (choice == null) return;
  final edit = ref.read(hangarEditProvider);
  final name = v.loadout.name;
  switch (choice) {
    case StockChoice():
      await edit([ClearGear(loadoutId: v.loadout.id, slotPaths: [slot.port.path])],
          '$label emptied in $name');
    case PickedPart(:final part):
      await edit(
        [
          FitGear(
            loadoutId: v.loadout.id,
            parts: [(slotPath: slot.port.path, itemId: part.spec.id, itemName: part.spec.name)],
          ),
        ],
        '${part.spec.name} as $name\'s ${label.toLowerCase()}',
      );
  }
}

class _NameField extends StatefulWidget {
  const _NameField({super.key, required this.initial, required this.onSave});

  final String initial;
  final void Function(String) onSave;

  @override
  State<_NameField> createState() => _NameFieldState();
}

class _NameFieldState extends State<_NameField> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final text = _controller.text.trim();
    // A loadout always has a name: a blank one puts the old one back.
    if (text.isEmpty) {
      _controller.text = widget.initial;
      return;
    }
    if (text != widget.initial) widget.onSave(text);
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 240,
        child: Focus(
          onFocusChange: (has) {
            if (!has) _save();
          },
          child: TextField(
            controller: _controller,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            decoration: InputDecoration(isDense: true, hintText: AppL10n.of(context).loadoutNameHint),
            onSubmitted: (_) => _save(),
          ),
        ),
      );
}
