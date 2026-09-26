/// Build-time referential integrity for a [CorpusDraft] — every cross-table
/// id is checked before `normalized.json` is written, so a broken reference
/// fails the build instead of surfacing later as a raw id in an answer.
///
/// Policy, explicit:
/// - a stock-loadout row naming an item that was never ingested is
///   **dropped and counted** — the item parser filters unreleased/debug stubs
///   (`QDRV_WETK_S04_Idris_TEMP`), and a ship's loadout legitimately still
///   names them;
/// - **anything else** dangling throws [StateError] listing the offenders.
library;

import 'draft_rows.dart';

/// What [enforceCorpusIntegrity] repaired.
class CorpusIntegrityReport {
  const CorpusIntegrityReport({required this.droppedLoadouts, required this.stubItemIds});

  final int droppedLoadouts;

  /// Distinct never-ingested item ids the dropped rows named.
  final Set<String> stubItemIds;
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
  };
  final shops = {for (final s in draft.shops) s.id};
  final problems = <String>[];

  void check(String what, String from, String? to, Set<String> known) {
    if (to != null && !known.contains(to)) problems.add('$what: $from -> $to');
  }

  for (final i in draft.items) {
    check('items.manufacturerId', i.id, i.manufacturerId, manufacturers);
  }
  for (final s in draft.ships) {
    check('ships.manufacturerId', s.id, s.manufacturerId, manufacturers);
  }

  final stubItemIds = <String>{};
  final keptLoadouts = <ShipLoadoutDraft>[];
  for (final l in draft.shipLoadouts) {
    check('shipLoadouts.shipId', '${l.shipId}/${l.port}', l.shipId, ids[EntityKind.ship]!);
    if (ids[EntityKind.item]!.contains(l.itemId)) {
      keptLoadouts.add(l);
    } else {
      stubItemIds.add(l.itemId);
    }
  }
  final dropped = draft.shipLoadouts.length - keptLoadouts.length;
  draft.shipLoadouts
    ..clear()
    ..addAll(keptLoadouts);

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
  for (final m in draft.mineableSites) {
    check('mineableSites.commodityId', m.locationId, m.commodityId, ids[EntityKind.commodity]!);
    check('mineableSites.locationId', m.commodityId, m.locationId, ids[EntityKind.location]!);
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

  if (problems.isNotEmpty) {
    const shown = 20;
    throw StateError('Corpus integrity: ${problems.length} dangling or duplicate '
        'reference(s):\n  ${problems.take(shown).join('\n  ')}'
        '${problems.length > shown ? '\n  … ${problems.length - shown} more' : ''}');
  }
  return CorpusIntegrityReport(droppedLoadouts: dropped, stubItemIds: stubItemIds);
}
