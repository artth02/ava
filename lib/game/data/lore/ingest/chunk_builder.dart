/// Turns a fully-populated [CorpusDraft] into the flat list of
/// [ChunkDraft]s that get embedded and stored in `LoreChunks` — one fact
/// card (plus prose, when there is any) per item/ship/commodity/location, in
/// the shape `docs/lore-rag-plan.md` §2 specifies: a fact-card line first (so
/// retrieval matches on plain facts even with no embedding installed), then
/// prose. Galactapedia entries already arrive as chunks
/// ([parseGalactapediaEntry]) and are appended as-is.
library;

import '../../../domain/lore/lore_attribute.dart';
import 'corpus_manifest.dart';
import 'draft_rows.dart';



String _joinFacts(Iterable<String?> facts) =>
    facts.whereType<String>().where((s) => s.isNotEmpty).join(' ');

List<ChunkDraft> buildChunks(CorpusDraft draft) {
  final shipsById = {for (final s in draft.ships) s.id: s};
  final manufacturersById = {for (final m in draft.manufacturers) m.id: m.name};
  final shopsById = {for (final s in draft.shops) s.id: s};
  final measures = draft.attributesByEntity();

  final loadoutByItem = <String, List<ShipLoadoutDraft>>{};
  for (final l in draft.shipLoadouts) {
    loadoutByItem.putIfAbsent(l.itemId, () => []).add(l);
  }
  final inventoryByItem = <String, List<ShopInventoryDraft>>{};
  for (final inv in draft.shopInventory) {
    inventoryByItem.putIfAbsent(inv.itemId, () => []).add(inv);
  }

  final chunks = <ChunkDraft>[];

  for (final item in draft.items) {
    // Simulator-only parts have no name to ask about; a colour variant of a
    // jacket would be the base jacket's chunk twenty times over.
    if (!item.listed) continue;
    if (!item.baseVariant && kCosmeticItemKindNames.contains(item.kind)) continue;
    final manufacturer = item.manufacturerId == null
        ? null
        : manufacturersById[item.manufacturerId];
    final stats = measures[(EntityKind.item, item.id)] ?? const {};
    final dps = stats[Measure.dps];
    final rpm = stats[Measure.rateOfFire];
    final factCard = _joinFacts([
      '${item.name}.',
      '${item.type}${item.subType != null ? ' (${item.subType})' : ''},',
      item.size != null ? 'size ${item.size},' : null,
      item.grade != null ? 'grade ${item.grade},' : null,
      manufacturer != null ? 'by $manufacturer.' : null,
      dps != null ? 'DPS $dps${rpm != null ? ', $rpm rpm' : ''}.' : null,
    ]);

    final carriers = loadoutByItem[item.id]
        ?.map((l) => shipsById[l.shipId]?.name)
        .whereType<String>()
        .toSet()
        .toList();
    final stockLine = (carriers == null || carriers.isEmpty)
        ? 'Stock on: none.'
        : 'Stock on: ${carriers.join(', ')}.';

    final soldLine = _priceLine('Sold at', inventoryByItem[item.id], shopsById, (l) => l.priceBuy) ??
        'Sold at: no vendor data.';

    final body = [factCard, stockLine, soldLine, item.description]
        .where((s) => s.isNotEmpty)
        .join('\n');

    chunks.add(ChunkDraft(
      kind: 'item',
      entityRef: item.id,
      title: item.name,
      body: body,
      sourceRef: kLicenseGameData,
      license: kLicenseGameData,
    ));
  }

  for (final ship in draft.ships) {
    final manufacturer = ship.manufacturerId == null
        ? null
        : manufacturersById[ship.manufacturerId];
    final stats = measures[(EntityKind.ship, ship.id)] ?? const {};
    final crew = LoreAttribute.crew.format(stats);
    final cargo = LoreAttribute.cargo.format(stats);
    final factCard = _joinFacts([
      '${ship.name}.',
      manufacturer,
      ship.role.isNotEmpty ? '${ship.role}.' : null,
      crew != null ? 'Crew $crew.' : null,
      cargo != null ? 'Cargo $cargo.' : null,
      ship.hardpointSummary.isNotEmpty ? '${ship.hardpointSummary}.' : null,
    ]);

    final listings = inventoryByItem[ship.id];
    final body = [
      factCard,
      ?_priceLine('Sold at', listings, shopsById, (l) => l.priceBuy),
      ?_priceLine('Rented at', listings, shopsById, (l) => l.priceRent),
      ship.description,
    ].where((s) => s.isNotEmpty).join('\n');

    chunks.add(ChunkDraft(
      kind: 'ship',
      entityRef: ship.id,
      title: ship.name,
      body: body,
      sourceRef: kLicenseGameData,
      license: kLicenseGameData,
    ));
  }

  for (final commodity in draft.commodities) {
    final listings = inventoryByItem[commodity.id];
    final priceLine = (listings == null || listings.isEmpty)
        ? 'No terminal price data.'
        : 'Traded at: ${listings.take(5).map((l) {
            final shop = shopsById[l.shopId];
            final parts = <String>[];
            if (l.priceBuy != null) parts.add('buys ${l.priceBuy!.round()}');
            if (l.priceSell != null) parts.add('sells ${l.priceSell!.round()}');
            return '${shop?.name} (${parts.join(', ')} aUEC/unit)';
          }).join(', ')}.';

    final body = [
      '${commodity.name}. ${commodity.kind}.',
      priceLine,
      commodity.description ?? '',
    ].where((s) => s.isNotEmpty).join('\n');

    chunks.add(ChunkDraft(
      kind: 'commodity',
      entityRef: commodity.id,
      title: commodity.name,
      body: body,
      sourceRef: commodity.description != null ? 'wiki' : kLicenseGameData,
      license: commodity.description != null ? kLicenseCigText : kLicenseGameData,
    ));
  }

  for (final location in draft.locations) {
    if (location.description == null || location.description!.isEmpty) continue;
    chunks.add(ChunkDraft(
      kind: 'location',
      entityRef: location.id,
      title: location.name,
      body: '${location.name}. ${location.kind}.\n${location.description}',
      sourceRef: 'wiki',
      license: kLicenseCigText,
    ));
  }

  chunks.addAll(draft.chunks);
  return chunks;
}

/// "Sold at: Levski (42715 aUEC), … and 24 more." — the terminals with a
/// [price] for this entity, cheapest first, five named; null when none has
/// one.
String? _priceLine(String label, List<ShopInventoryDraft>? listings,
    Map<String, ShopDraft> shopsById, double? Function(ShopInventoryDraft) price) {
  final priced = [
    for (final l in listings ?? const <ShopInventoryDraft>[])
      if (price(l) != null) l,
  ]..sort((a, b) => price(a)!.compareTo(price(b)!));
  if (priced.isEmpty) return null;
  final named = [
    for (final l in priced.take(5)) '${shopsById[l.shopId]?.name ?? l.shopId} (${price(l)!.round()} aUEC)',
  ];
  final more = priced.length > named.length ? ' and ${priced.length - named.length} more' : '';
  return '$label: ${named.join(', ')}$more.';
}
