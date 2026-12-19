/// The Hangar's Cargo, Items, Blueprints and History tabs.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../presentation/providers/hangar_providers.dart';
import '../../../../presentation/providers/profile_providers.dart';
import '../../../../presentation/theme/ava_theme.dart';
import '../../../../presentation/widgets/smooth_scroll.dart';
import '../../../domain/lore/lore_entities.dart';
import '../../../domain/profile/pilot_profile.dart';
import 'hangar_places.dart';
import 'hangar_widgets.dart';

// ---- cargo ------------------------------------------------------------------

/// The most a terminal pays per SCU of a commodity, and where.
final _bestSaleProvider = FutureProvider.family<({double price, String where})?, String>((
  ref,
  commodityId,
) async {
  final catalog = await ref.watch(hangarCatalogProvider.future);
  return catalog?.bestSellPrice(commodityId);
});

class HangarCargoTab extends ConsumerWidget {
  const HangarCargoTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final pilot = ref.watch(pilotSnapshotProvider).value ?? PilotSnapshot.empty;
    // The place the top bar picked: new cargo goes there.
    final place = openPlace(pilot, ref.watch(hangarPlaceProvider));
    final placeName = _placeName(pilot, place);
    final cargo = [
      for (final c in pilot.cargo)
        if (inPlace(place, c.locationId)) c,
    ]..sort((a, b) => a.name.compareTo(b.name));
    final edit = ref.read(hangarEditProvider);

    return _TabBody(
      action: OutlinedButton.icon(
        icon: const Icon(Icons.add, size: 18),
        label: Text(l10n.hangarAddCargo),
        onPressed: () async {
          final c = await showEntitySearch(context,
              kind: EntityKind.commodity, title: l10n.hangarAddCargo);
          if (c == null || !context.mounted) return;
          final scu = await showAmountDialog(context, title: c.name, label: l10n.hangarAmountScu);
          if (scu == null) return;
          await edit([
            ChangeCargo(
              commodityId: c.id,
              name: c.name,
              add: scu,
              locationId: place == null || place.isEmpty ? null : place,
              locationName: placeName,
            ),
          ], '${hangarNumber(scu)} SCU of ${c.name} added${placeName == null ? '' : ' at $placeName'}');
        },
      ),
      empty: cargo.isEmpty ? (placeName == null ? l10n.hangarNoCargo : l10n.hangarNothingHere(placeName)) : null,
      children: [
        for (final h in cargo)
          _Row(
            key: ValueKey('${h.commodityId}@${h.locationId}'),
            leading: EntityPicture(kind: EntityKind.commodity, id: h.commodityId),
            title: h.name,
            subtitle: [
              l10n.hangarScu(hangarNumber(h.scu)),
              if (place == null && h.locationName != null) h.locationName!,
              _sale(l10n, ref.watch(_bestSaleProvider(h.commodityId)).value, h.scu,
                  loaded: ref.watch(_bestSaleProvider(h.commodityId)).hasValue),
            ].where((s) => s.isNotEmpty).join(' · '),
            actions: [
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 18),
                color: AvaTheme.textDim,
                onPressed: () async {
                  final scu = await showAmountDialog(context,
                      title: h.name, label: l10n.hangarAmountScu, initial: h.scu);
                  if (scu == null) return;
                  await edit([
                    ChangeCargo(
                      commodityId: h.commodityId,
                      name: h.name,
                      set: scu,
                      locationId: h.locationId,
                      locationName: h.locationName,
                    ),
                  ], '${h.name} set to ${hangarNumber(scu)} SCU');
                },
              ),
              _RemoveButton(
                onPressed: () => edit([
                  ChangeCargo(
                    commodityId: h.commodityId,
                    name: h.name,
                    set: 0,
                    locationId: h.locationId,
                    locationName: h.locationName,
                  ),
                ], '${hangarNumber(h.scu)} SCU of ${h.name} removed'),
              ),
            ],
          ),
      ],
    );
  }

  static String _sale(AppL10n l10n, ({double price, String where})? best, double scu,
      {required bool loaded}) {
    if (!loaded) return '';
    if (best == null) return l10n.hangarNoBuyer;
    return l10n.hangarSellFor(hangarNumber((best.price * scu).roundToDouble()), best.where);
  }
}

// ---- items ------------------------------------------------------------------

class HangarItemsTab extends ConsumerStatefulWidget {
  const HangarItemsTab({super.key});

  @override
  ConsumerState<HangarItemsTab> createState() => _HangarItemsTabState();
}

class _HangarItemsTabState extends ConsumerState<HangarItemsTab> {
  /// `ItemKind` name shown, null for all.
  String? _kind;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final pilot = ref.watch(pilotSnapshotProvider).value ?? PilotSnapshot.empty;
    // The place the top bar picked: new items go there.
    final place = openPlace(pilot, ref.watch(hangarPlaceProvider));
    final placeName = _placeName(pilot, place);
    final items = [
      for (final i in pilot.inventory)
        if (inPlace(place, i.locationId)) i,
    ]..sort((a, b) => a.name.compareTo(b.name));
    final ids = (items.map((i) => i.itemId).toSet().toList()..sort()).join('\n');
    final specs = ref.watch(_itemSpecsProvider(ids)).value ?? const {};
    final kinds = {for (final s in specs.values) ?s}.toList()..sort();
    final shown = [
      for (final i in items)
        if (_kind == null || specs[i.itemId] == _kind) i,
    ];
    final edit = ref.read(hangarEditProvider);

    return _TabBody(
      action: OutlinedButton.icon(
        icon: const Icon(Icons.add, size: 18),
        label: Text(l10n.hangarAddItem),
        onPressed: () async {
          final item =
              await showEntitySearch(context, kind: EntityKind.item, title: l10n.hangarAddItem);
          if (item == null) return;
          await edit([
            ChangeItem(
              itemId: item.id,
              name: item.name,
              delta: 1,
              locationId: place == null || place.isEmpty ? null : place,
              locationName: placeName,
            ),
          ], '1 ${item.name} added${placeName == null ? '' : ' at $placeName'}');
        },
      ),
      filters: kinds.length < 2
          ? null
          : Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: Text(l10n.hangarAllKinds),
                  selected: _kind == null,
                  onSelected: (_) => setState(() => _kind = null),
                ),
                for (final k in kinds)
                  ChoiceChip(
                    label: Text(_kindLabel(k)),
                    selected: _kind == k,
                    onSelected: (_) => setState(() => _kind = k),
                  ),
              ],
            ),
      empty: items.isEmpty ? (placeName == null ? l10n.hangarNoItems : l10n.hangarNothingHere(placeName)) : null,
      children: [
        for (final i in shown)
          _Row(
            key: ValueKey('${i.itemId}@${i.locationId}'),
            leading: EntityPicture(kind: EntityKind.item, id: i.itemId),
            title: i.name,
            subtitle: [
              if (specs[i.itemId] case final k?) _kindLabel(k),
              // Every place shown: say which.
              if (place == null && i.locationName != null) i.locationName!,
            ].join(' · '),
            actions: [
              IconButton(
                icon: const Icon(Icons.remove, size: 18),
                color: AvaTheme.textDim,
                onPressed: () =>
                    edit([_item(i, -1)], '1 ${i.name} removed'),
              ),
              SizedBox(
                width: 36,
                child: Text('${i.quantity}',
                    textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              IconButton(
                icon: const Icon(Icons.add, size: 18),
                color: AvaTheme.textDim,
                onPressed: () =>
                    edit([_item(i, 1)], '1 ${i.name} added'),
              ),
              _RemoveButton(
                onPressed: () => edit(
                  [_item(i, -i.quantity)],
                  '${i.quantity} ${i.name} removed',
                ),
              ),
            ],
          ),
      ],
    );
  }

  /// "fpsWeapon" → "Fps weapon".
  static String _kindLabel(String kind) {
    final spaced = kind.replaceAllMapped(RegExp('[A-Z]'), (m) => ' ${m[0]!.toLowerCase()}');
    return '${spaced[0].toUpperCase()}${spaced.substring(1)}';
  }
}

/// Each item's `ItemKind` name (null when the corpus doesn't have it), for
/// the ids in [key] (sorted, one per line: a family key must compare by
/// value, which a Set doesn't).
final _itemSpecsProvider = FutureProvider.family<Map<String, String?>, String>((ref, key) async {
  final catalog = await ref.watch(hangarCatalogProvider.future);
  final ids = key.isEmpty ? const <String>[] : key.split('\n');
  if (catalog == null || ids.isEmpty) return const {};
  final specs = await catalog.items(ids);
  return {for (final id in ids) id: specs[id]?.kind};
});

// ---- blueprints ---------------------------------------------------------------

class HangarBlueprintsTab extends ConsumerStatefulWidget {
  const HangarBlueprintsTab({super.key});

  @override
  ConsumerState<HangarBlueprintsTab> createState() => _HangarBlueprintsTabState();
}

class _HangarBlueprintsTabState extends ConsumerState<HangarBlueprintsTab> {
  String _query = '';
  Future<List<EntityRef>>? _found;
  String? _open;

  void _search(String q) => setState(() {
        _query = q;
        _found = q.trim().isEmpty
            ? null
            : ref.read(hangarCatalogProvider.future).then(
                  (c) => c == null ? const <EntityRef>[] : c.search(EntityKind.blueprint, q),
                );
      });

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final owned = [...(ref.watch(pilotSnapshotProvider).value ?? PilotSnapshot.empty).blueprints]
      ..sort((a, b) => a.name.compareTo(b.name));
    final ownedIds = {for (final b in owned) b.blueprintId};

    Widget list(List<EntityRef> refs) => SmoothScroll(child: ListView(
          children: [
            for (final r in refs)
              ListTile(
                dense: true,
                selected: r.id == _open,
                title: Text(r.name),
                trailing: ownedIds.contains(r.id) ? _OwnedBadge(l10n.hangarOwned) : null,
                onTap: () => setState(() => _open = r.id),
              ),
          ],
        ));

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 300,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: TextField(
                  decoration: InputDecoration(
                    hintText: l10n.hangarAddBlueprint,
                    prefixIcon: const Icon(Icons.search, size: 18),
                  ),
                  onChanged: _search,
                ),
              ),
              Expanded(
                child: _query.trim().isEmpty
                    ? (owned.isEmpty
                        ? HangarEmpty(l10n.hangarNoBlueprints)
                        : list([
                            for (final b in owned)
                              EntityRef(kind: EntityKind.blueprint, id: b.blueprintId, name: b.name),
                          ]))
                    : FutureBuilder<List<EntityRef>>(
                        key: ValueKey(_query),
                        future: _found,
                        builder: (_, snap) => list(snap.data ?? const []),
                      ),
              ),
            ],
          ),
        ),
        VerticalDivider(width: 1, color: AvaTheme.dividerLow),
        Expanded(
          child: _open == null
              ? const SizedBox.shrink()
              : _BlueprintDetail(id: _open!, owned: ownedIds.contains(_open)),
        ),
      ],
    );
  }
}

final _blueprintProvider = FutureProvider.family<BlueprintInfo?, String>((ref, id) async {
  final catalog = await ref.watch(hangarCatalogProvider.future);
  return catalog?.blueprint(id);
});

class _BlueprintDetail extends ConsumerWidget {
  const _BlueprintDetail({required this.id, required this.owned});

  final String id;
  final bool owned;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final b = ref.watch(_blueprintProvider(id)).value;
    if (b == null) return const SizedBox.shrink();
    final edit = ref.read(hangarEditProvider);
    final dim = TextStyle(color: AvaTheme.textDim, fontSize: 12.5);
    return SmoothScroll(child: ListView(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.paddingOf(context).bottom),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(b.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
            owned
                ? TextButton.icon(
                    icon: Icon(Icons.delete_outline, size: 18, color: AvaTheme.danger),
                    label: Text(l10n.hangarRemove, style: TextStyle(color: AvaTheme.danger)),
                    onPressed: () =>
                        edit([RemoveBlueprints([b.id])], 'the ${b.name} blueprint removed'),
                  )
                : FilledButton.icon(
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(l10n.hangarAdd),
                    onPressed: () => edit([
                      AddBlueprints([(id: b.id, name: b.name)]),
                    ], 'the ${b.name} blueprint added'),
                  ),
          ],
        ),
        Text([b.outputType, if (b.grade != null) 'Grade ${b.grade}'].join(' · '), style: dim),
        const SizedBox(height: 16),
        if (b.defaultAvailable) Text(l10n.hangarDefaultBlueprint),
        if (!b.defaultAvailable) ...[
          Text(l10n.hangarDropsFrom.toUpperCase(),
              style: TextStyle(color: AvaTheme.textDim, fontSize: 11, letterSpacing: 1.5)),
          const SizedBox(height: 6),
          if (b.drops.isEmpty) Text(l10n.hangarNoDrops, style: dim),
          for (final d in b.drops)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text([
                d.missionTitle,
                if (d.giver != null) d.giver!,
                if (d.illegal) 'illegal',
                if (d.dropChance < 1) '${(d.dropChance * 100).round()}%',
              ].join(' · ')),
            ),
        ],
        if (b.ingredients.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(l10n.hangarNeeds.toUpperCase(),
              style: TextStyle(color: AvaTheme.textDim, fontSize: 11, letterSpacing: 1.5)),
          const SizedBox(height: 6),
          for (final i in b.ingredients)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text(i.quantityScu != null
                  ? '${hangarNumber(i.quantityScu!)} SCU of ${i.name}'
                  : '${i.quantity} ${i.name}'),
            ),
        ],
      ],
    ));
  }
}

class _OwnedBadge extends StatelessWidget {
  const _OwnedBadge(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(text,
      style: TextStyle(color: AvaTheme.ok, fontSize: 10, letterSpacing: 1, fontWeight: FontWeight.w700));
}

// ---- history ----------------------------------------------------------------

class HangarHistoryTab extends ConsumerWidget {
  const HangarHistoryTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final history = ref.watch(profileHistoryProvider).value ?? const <ProfileChange>[];
    if (history.isEmpty) return HangarEmpty(l10n.hangarNoHistory);
    final loc = MaterialLocalizations.of(context);

    return SmoothScroll(child: ListView(
      padding: EdgeInsets.only(top: 8, bottom: 8 + MediaQuery.paddingOf(context).bottom),
      children: [
        for (final c in history)
          _Row(
            key: ValueKey(c.id),
            leading: Icon(
              switch (c.source) {
                ChangeSource.voice => Icons.mic_none,
                ChangeSource.typed => Icons.keyboard_outlined,
                ChangeSource.manual => Icons.warehouse_outlined,
              },
              size: 18,
              color: AvaTheme.textDim,
            ),
            title: c.summary,
            dimTitle: c.undone,
            subtitle: [
              '${loc.formatShortDate(c.at)} ${loc.formatTimeOfDay(TimeOfDay.fromDateTime(c.at))}',
              switch (c.source) {
                ChangeSource.voice => l10n.hangarSourceVoice,
                ChangeSource.typed => l10n.hangarSourceTyped,
                ChangeSource.manual => l10n.hangarSourceManual,
              },
              if (c.utterance != null) '"${c.utterance}"',
            ].join(' · '),
            actions: [
              c.undone
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(l10n.chatUndone, style: TextStyle(color: AvaTheme.textDim)),
                    )
                  : TextButton(
                      onPressed: () async {
                        final repo = await ref.read(pilotProfileRepositoryProvider.future);
                        final result = await repo.undo(c.id);
                        if (result == UndoResult.changedSince && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(l10n.hangarUndoRefused)),
                          );
                        }
                      },
                      child: Text(l10n.chatUndo),
                    ),
            ],
          ),
      ],
    ));
  }
}

// ---- shared -----------------------------------------------------------------

/// A tab's add button, optional filters, and its rows (or its empty line).
class _TabBody extends StatelessWidget {
  const _TabBody({required this.action, this.filters, this.empty, required this.children});

  final Widget action;
  final Widget? filters;

  /// Shown instead of [children] when set.
  final String? empty;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: Row(children: [action]),
          ),
          if (filters != null)
            Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 4), child: filters),
          Expanded(
            child: empty != null
                ? HangarEmpty(empty!)
                : SmoothScroll(child: ListView(
                    padding: EdgeInsets.only(
                        top: 4, bottom: 4 + MediaQuery.paddingOf(context).bottom),
                    children: children)),
          ),
        ],
      );
}

class _Row extends StatelessWidget {
  const _Row({
    super.key,
    required this.leading,
    required this.title,
    this.subtitle = '',
    this.dimTitle = false,
    this.actions = const [],
  });

  final Widget leading;
  final String title;
  final String subtitle;
  final bool dimTitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: dimTitle ? AvaTheme.textDim : null,
                        decoration: dimTitle ? TextDecoration.lineThrough : null,
                      )),
                  if (subtitle.isNotEmpty)
                    Text(subtitle, style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
                ],
              ),
            ),
            ...actions,
          ],
        ),
      );
}

class _RemoveButton extends StatelessWidget {
  const _RemoveButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        icon: const Icon(Icons.delete_outline, size: 18),
        color: AvaTheme.textDim,
        onPressed: onPressed,
      );
}

/// [delta] more of [i], where [i] is kept.
ChangeItem _item(InventoryItem i, int delta) => ChangeItem(
      itemId: i.itemId,
      name: i.name,
      delta: delta,
      locationId: i.locationId,
      locationName: i.locationName,
    );

/// The picked place's name; null for every place or for nowhere said
/// (new cargo or items then go nowhere in particular).
String? _placeName(PilotSnapshot pilot, String? place) => place == null || place.isEmpty
    ? null
    : pilot.placesInUse.where((p) => p.locationId == place).firstOrNull?.name;
