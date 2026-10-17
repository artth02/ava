/// Build-time referential integrity for a [CorpusDraft] — every cross-table
/// id is checked before `normalized.json` is written, so a broken reference
/// fails the build instead of surfacing later as a raw id in an answer.
///
/// Policy, explicit:
/// - a stock-loadout row naming an item that was never ingested is
///   **dropped and counted** — the item parser filters unreleased/debug stubs
///   (`QDRV_WETK_S04_Idris_TEMP`), and a ship's loadout legitimately still
///   names them;
/// - a blueprint drop naming a blueprint the blueprint list doesn't have is
///   **dropped and counted** the same way: a mission's reward pool can
///   outlive, or run ahead of, the published blueprint list;
/// - a port whose stock item was never ingested **keeps the port** (the
///   loadout editor still needs the empty slot) with its stock **emptied and
///   counted**;
/// - a port listed twice under one path keeps its first row, the repeat
///   **dropped and counted**;
/// - a port that is fixed, empty and has no kept port under it (a light, a
///   door panel) is **dropped and counted**;
/// - **anything else** dangling throws [StateError] listing the offenders.
library;

import 'draft_rows.dart';

/// What [enforceCorpusIntegrity] repaired.
class CorpusIntegrityReport {
  const CorpusIntegrityReport({
    required this.droppedLoadouts,
    required this.stubItemIds,
    this.droppedDrops = 0,
    this.unknownBlueprintIds = const {},
    this.emptiedPortStock = 0,
    this.unknownStockItemIds = const {},
    this.droppedRepeatPorts = 0,
    this.idlePorts = 0,
  });

  final int droppedLoadouts;

  /// Distinct never-ingested item ids the dropped rows named.
  final Set<String> stubItemIds;

  final int droppedDrops;

  /// Distinct blueprint ids the dropped drop rows named.
  final Set<String> unknownBlueprintIds;

  /// Ports whose stock item wasn't ingested, now empty.
  final int emptiedPortStock;
  final Set<String> unknownStockItemIds;

  /// Ports dropped for repeating a sibling's path.
  final int droppedRepeatPorts;

  /// Ports dropped as idle: fixed, empty, nothing kept under them.
  final int idlePorts;
}

/// Drops every port nothing can use: not editable, holding no ingested item,
/// with no kept port under it (a ship's lights, door panels and seat
/// hooks — most of the ~180 ports a ship lists). Returns how many.
int _dropIdlePorts(CorpusDraft draft, Set<String> itemIds) {
  bool used(PortDraft p) =>
      p.editable || (p.stockItemId != null && itemIds.contains(p.stockItemId));
  final keep = <(EntityKind, String, String)>{};
  for (final p in draft.ports) {
    if (!used(p)) continue;
    // A kept port keeps its whole parent chain: the editor draws a tree.
    String? path = p.path;
    while (path != null && keep.add((p.ownerKind, p.ownerId, path))) {
      final cut = path.lastIndexOf('/');
      path = cut < 0 ? null : path.substring(0, cut);
    }
  }
  final before = draft.ports.length;
  draft.ports.removeWhere((p) => !keep.contains((p.ownerKind, p.ownerId, p.path)));
  return before - draft.ports.length;
}

/// Drops every unlisted item (a ship part with no description) that no
/// ship's or item's port holds: it was kept only for the simulator, and
/// nothing would ever read it. Its stats, prices and own ports go with it.
/// Returns how many were dropped.
int pruneUnheldUnlistedItems(CorpusDraft draft) {
  final held = {
    for (final p in draft.ports)
      if (p.stockItemId != null) p.stockItemId!,
  };
  final dropped = {
    for (final i in draft.items)
      if (!i.listed && !held.contains(i.id)) i.id,
  };
  _dropItems(draft, dropped);
  return dropped.length;
}

/// The item kinds that are a commodity carried by hand when one shares a
/// commodity's exact name ("Aphorite", "Blue Bilva", "SLAM").
const _kCarryableKinds = {'other', 'consumable'};

/// Drops every carryable item ([_kCarryableKinds]) named exactly like a
/// commodity: the commodity is what a pilot finds, buys and sells, and an
/// item beats a commodity on a tied name, so "where can I find Aphorite?"
/// would have answered about the pocket-sized one. Returns how many.
int dropItemsNamedLikeCommodities(CorpusDraft draft) {
  final commodityNames = {for (final c in draft.commodities) c.nameNorm};
  final dropped = {
    for (final i in draft.items)
      if (_kCarryableKinds.contains(i.kind) && commodityNames.contains(i.nameNorm)) i.id,
  };
  _dropItems(draft, dropped);
  return dropped.length;
}

void _dropItems(CorpusDraft draft, Set<String> dropped) {
  if (dropped.isEmpty) return;
  draft.items.removeWhere((i) => dropped.contains(i.id));
  draft.attributes
      .removeWhere((a) => a.entityKind == EntityKind.item && dropped.contains(a.entityId));
  // A listing names its entity by id alone: never drop one a commodity or
  // ship answers to.
  final others = {...draft.commodities.map((c) => c.id), ...draft.ships.map((s) => s.id)};
  draft.shopInventory.removeWhere((l) => dropped.contains(l.itemId) && !others.contains(l.itemId));
  draft.images.removeWhere((i) => i.entityKind == EntityKind.item && dropped.contains(i.entityId));
  draft.ports.removeWhere((p) => p.ownerKind == EntityKind.item && dropped.contains(p.ownerId));
}

/// Validates every reference in [draft] (and the built [chunks]), dropping
/// dangling stub loadout rows from `draft.shipLoadouts` in place. Throws
/// [StateError] on any other dangling reference or a duplicate attribute.
CorpusIntegrityReport enforceCorpusIntegrity(CorpusDraft draft,
    {List<ChunkDraft> chunks = const []}) {
  final manufacturers = {for (final m in draft.manufacturers) m.id};
  final ids = <EntityKind, Set<String>>{
    EntityKind.item: {for (final i in draft.items) i.id},
    EntityKind.ship: {for (final s in draft.ships) s.id},
    EntityKind.commodity: {for (final c in draft.commodities) c.id},
    EntityKind.location: {for (final l in draft.locations) l.id},
    EntityKind.blueprint: {for (final b in draft.blueprints) b.id},
  };
  final shops = {for (final s in draft.shops) s.id};
  final problems = <String>[];

  void check(String what, String from, String? to, Set<String> known) {
    if (to != null && !known.contains(to)) problems.add('$what: $from -> $to');
  }

  if (ids[EntityKind.item]!.length != draft.items.length) {
    final seen = <String>{};
    problems.add('items: duplicate id(s) '
        '${[for (final i in draft.items) if (!seen.add(i.id)) i.id].take(5).join(', ')}');
  }
  if (ids[EntityKind.ship]!.length != draft.ships.length) {
    problems.add('ships: ${draft.ships.length - ids[EntityKind.ship]!.length} duplicate id(s)');
  }
  for (final i in draft.items) {
    check('items.manufacturerId', i.id, i.manufacturerId, manufacturers);
  }
  for (final s in draft.ships) {
    check('ships.manufacturerId', s.id, s.manufacturerId, manufacturers);
  }

  // A stock loadout lists what an answer can name: an unlisted part (no
  // description) is dropped from it like a stub.
  final listedItems = {
    for (final i in draft.items)
      if (i.listed) i.id,
  };
  final stubItemIds = <String>{};
  final keptLoadouts = <ShipLoadoutDraft>[];
  for (final l in draft.shipLoadouts) {
    check('shipLoadouts.shipId', '${l.shipId}/${l.port}', l.shipId, ids[EntityKind.ship]!);
    if (listedItems.contains(l.itemId)) {
      keptLoadouts.add(l);
    } else {
      stubItemIds.add(l.itemId);
    }
  }
  final dropped = draft.shipLoadouts.length - keptLoadouts.length;
  draft.shipLoadouts
    ..clear()
    ..addAll(keptLoadouts);

  // Ports: an owner that exists, one row per path, a parent that exists. A
  // port the API lists twice under one name (the Javelin's dashboard
  // displays) keeps its first row: the second can't be told apart by path.
  final portPaths = <(EntityKind, String, String)>{};
  final keptPorts = <PortDraft>[];
  for (final p in draft.ports) {
    if (p.ownerKind != EntityKind.ship && p.ownerKind != EntityKind.item) {
      problems.add('ports: ${p.ownerKind.name} ${p.ownerId} can not own a port');
      continue;
    }
    check('ports.ownerId', p.path, p.ownerId, ids[p.ownerKind]!);
    if (portPaths.add((p.ownerKind, p.ownerId, p.path))) keptPorts.add(p);
  }
  final droppedRepeatPorts = draft.ports.length - keptPorts.length;
  draft.ports
    ..clear()
    ..addAll(keptPorts);
  final idlePorts = _dropIdlePorts(draft, ids[EntityKind.item]!);
  final unknownStockItemIds = <String>{};
  var emptiedPortStock = 0;
  for (var k = 0; k < draft.ports.length; k++) {
    final p = draft.ports[k];
    if (p.parentPath != null && !portPaths.contains((p.ownerKind, p.ownerId, p.parentPath!))) {
      problems.add('ports.parentPath: ${p.ownerId}/${p.path} -> ${p.parentPath}');
    }
    final stock = p.stockItemId;
    if (stock != null && !ids[EntityKind.item]!.contains(stock)) {
      unknownStockItemIds.add(stock);
      emptiedPortStock++;
      draft.ports[k] = p.withStock(null);
    }
  }

  // A listing prices an item, a commodity or a ship — exactly one of them,
  // or the answer wouldn't know what it quotes.
  const priced = [EntityKind.item, EntityKind.commodity, EntityKind.ship];
  final seenListings = <(String, String)>{};
  for (final inv in draft.shopInventory) {
    check('shopInventory.shopId', inv.itemId, inv.shopId, shops);
    final kinds = [
      for (final k in priced)
        if (ids[k]!.contains(inv.itemId)) k.name,
    ];
    if (kinds.length != 1) {
      problems.add('shopInventory.itemId: ${inv.shopId} -> ${inv.itemId} '
          '(${kinds.isEmpty ? 'no such item, commodity or ship' : 'ambiguous: ${kinds.join('/')}'})');
    }
    if (!seenListings.add((inv.shopId, inv.itemId))) {
      problems.add('shopInventory: duplicate ${inv.shopId}/${inv.itemId}');
    }
  }
  for (final s in draft.shops) {
    check('shops.locationId', s.id, s.locationId, ids[EntityKind.location]!);
  }
  final seenSites = <(String, String, SiteMethod)>{};
  for (final m in draft.mineableSites) {
    check('mineableSites.commodityId', m.locationId, m.commodityId, ids[EntityKind.commodity]!);
    check('mineableSites.locationId', m.commodityId, m.locationId, ids[EntityKind.location]!);
    if (!seenSites.add((m.commodityId, m.locationId, m.method))) {
      problems.add('mineableSites: ${m.commodityId} at ${m.locationId} by ${m.method.name} twice');
    }
  }
  for (final l in draft.locations) {
    check('locations.parentId', l.id, l.parentId, ids[EntityKind.location]!);
  }
  // Answers walk the tree up to the system ("closest spots"): a loop would
  // make every place in it its own ancestor.
  final parentOf = {for (final l in draft.locations) l.id: l.parentId};
  final reported = <String>{};
  for (final start in parentOf.keys) {
    final seen = <String>{start};
    var id = parentOf[start];
    while (id != null) {
      if (!seen.add(id)) {
        if (reported.add(id)) problems.add('locations.parentId: cycle through $id');
        break;
      }
      id = parentOf[id];
    }
  }

  final seenAttributes = <(EntityKind, String, Measure)>{};
  for (final a in draft.attributes) {
    check('attributes.${a.entityKind.name}', a.measure.name, a.entityId, ids[a.entityKind]!);
    if (!seenAttributes.add((a.entityKind, a.entityId, a.measure))) {
      problems.add('attributes: duplicate ${a.measure.name} for ${a.entityKind.name} ${a.entityId}');
    }
  }

  final seenImages = <(EntityKind, String)>{};
  for (final i in draft.images) {
    check('images', i.entityKind.name, i.entityId, ids[i.entityKind]!);
    if (!seenImages.add((i.entityKind, i.entityId))) {
      problems.add('images: a second image for ${i.entityKind.name} ${i.entityId}');
    }
  }

  for (final c in [...draft.chunks, ...chunks]) {
    final ref = c.entityRef;
    if (ref == null) continue;
    final kind = EntityKind.values.where((k) => k.name == c.kind).firstOrNull;
    if (kind == null) {
      problems.add('chunks.entityRef: "${c.title}" (${c.kind}) has a ref but no entity kind');
    } else {
      check('chunks.entityRef', c.title, ref, ids[kind]!);
    }
  }

  // Blueprints: one row per id and mission, ingredients and drops pointing
  // at them, one drop per (blueprint, mission, pool).
  final missions = <String>{};
  for (final m in draft.missions) {
    if (!missions.add(m.id)) problems.add('missions: ${m.id} twice');
  }
  final blueprintIds = ids[EntityKind.blueprint]!;
  if (blueprintIds.length != draft.blueprints.length) {
    problems.add('blueprints: ${draft.blueprints.length - blueprintIds.length} duplicate id(s)');
  }
  for (final b in draft.blueprints) {
    check('blueprints.outputItemId', b.id, b.outputItemId, ids[EntityKind.item]!);
  }
  final seenIngredients = <(String, String)>{};
  for (final i in draft.blueprintIngredients) {
    check('blueprintIngredients.blueprintId', i.name, i.blueprintId, blueprintIds);
    if (!seenIngredients.add((i.blueprintId, i.name))) {
      problems.add('blueprintIngredients: ${i.name} twice in blueprint ${i.blueprintId}');
    }
  }
  final unknownBlueprintIds = <String>{};
  final keptDrops = <BlueprintDropDraft>[];
  final seenDrops = <(String, String, String)>{};
  for (final d in draft.blueprintDrops) {
    check('blueprintDrops.missionId', d.blueprintId, d.missionId, missions);
    if (!blueprintIds.contains(d.blueprintId)) {
      unknownBlueprintIds.add(d.blueprintId);
      continue;
    }
    if (!seenDrops.add((d.blueprintId, d.missionId, d.poolId))) {
      problems.add('blueprintDrops: ${d.blueprintId} twice in pool ${d.poolId} of ${d.missionId}');
    }
    keptDrops.add(d);
  }
  final droppedDrops = draft.blueprintDrops.length - keptDrops.length;
  draft.blueprintDrops
    ..clear()
    ..addAll(keptDrops);

  if (problems.isNotEmpty) {
    const shown = 20;
    throw StateError('Corpus integrity: ${problems.length} dangling or duplicate '
        'reference(s):\n  ${problems.take(shown).join('\n  ')}'
        '${problems.length > shown ? '\n  … ${problems.length - shown} more' : ''}');
  }
  return CorpusIntegrityReport(
    droppedLoadouts: dropped,
    stubItemIds: stubItemIds,
    droppedDrops: droppedDrops,
    unknownBlueprintIds: unknownBlueprintIds,
    emptiedPortStock: emptiedPortStock,
    unknownStockItemIds: unknownStockItemIds,
    droppedRepeatPorts: droppedRepeatPorts,
    idlePorts: idlePorts,
  );
}
