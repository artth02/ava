/// Turns a fully-populated [CorpusDraft] into the flat list of
/// [ChunkDraft]s that get embedded and stored in `LoreChunks` — one fact
/// card (plus prose, when there is any) per item/ship/commodity/location, in
/// the shape `docs/lore-rag-plan.md` §2 specifies: a fact-card line first (so
/// retrieval matches on plain facts even with no embedding installed), then
/// prose. Galactapedia entries already arrive as chunks
/// ([parseGalactapediaEntry]) and are appended as-is.
library;

import 'dart:convert';

import 'draft_rows.dart';

const String _kGameDataLicense = 'game-data';

String _joinFacts(Iterable<String?> facts) =>
    facts.whereType<String>().where((s) => s.isNotEmpty).join(' ');

List<ChunkDraft> buildChunks(CorpusDraft draft) {
  final shipsById = {for (final s in draft.ships) s.id: s};
  final manufacturersById = {for (final m in draft.manufacturers) m.id: m.name};
  final shopsById = {for (final s in draft.shops) s.id: s};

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
    final manufacturer = item.manufacturerId == null
        ? null
        : manufacturersById[item.manufacturerId];
    final rpm = (jsonDecode(item.specsJson) as Map)['rpm'];
    final factCard = _joinFacts([
      '${item.name}.',
      '${item.type}${item.subType != null ? ' (${item.subType})' : ''},',
      item.size != null ? 'size ${item.size},' : null,
      item.grade != null ? 'grade ${item.grade},' : null,
      manufacturer != null ? 'by $manufacturer.' : null,
      item.dps != null ? 'DPS ${item.dps}${rpm != null ? ', $rpm rpm' : ''}.' : null,
    ]);

    final carriers = loadoutByItem[item.id]
        ?.map((l) => shipsById[l.shipId]?.name)
        .whereType<String>()
        .toSet()
        .toList();
    final stockLine = (carriers == null || carriers.isEmpty)
        ? 'Stock on: none.'
        : 'Stock on: ${carriers.join(', ')}.';

    final listings = inventoryByItem[item.id];
    final soldLine = (listings == null || listings.isEmpty)
        ? 'Sold at: no vendor data.'
        : 'Sold at: ${listings.map((l) {
            final shop = shopsById[l.shopId];
            final price = l.priceBuy != null ? '${l.priceBuy!.round()} aUEC' : null;
            return price == null ? shop?.name : '${shop?.name} ($price)';
          }).whereType<String>().join(', ')}.';

    final body = [factCard, stockLine, soldLine, item.description]
        .where((s) => s.isNotEmpty)
        .join('\n');

    chunks.add(ChunkDraft(
      kind: 'item',
      entityRef: item.id,
      title: item.name,
      body: body,
      sourceRef: _kGameDataLicense,
      license: _kGameDataLicense,
    ));
  }

  for (final ship in draft.ships) {
    final manufacturer = ship.manufacturerId == null
        ? null
        : manufacturersById[ship.manufacturerId];
    final factCard = _joinFacts([
      '${ship.name}.',
      manufacturer,
      ship.role.isNotEmpty ? '${ship.role}.' : null,
      ship.crewMin != null
          ? 'Crew ${ship.crewMin}${ship.crewMax != null && ship.crewMax != ship.crewMin ? '-${ship.crewMax}' : ''}.'
          : null,
      ship.cargoScu != null && ship.cargoScu! > 0
          ? 'Cargo ${ship.cargoScu!.toStringAsFixed(0)} SCU.'
          : null,
      ship.hardpointSummary.isNotEmpty ? '${ship.hardpointSummary}.' : null,
    ]);

    final body =
        [factCard, ship.description].where((s) => s.isNotEmpty).join('\n');

    chunks.add(ChunkDraft(
      kind: 'ship',
      entityRef: ship.id,
      title: ship.name,
      body: body,
      sourceRef: _kGameDataLicense,
      license: _kGameDataLicense,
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
      sourceRef: commodity.description != null ? 'wiki' : _kGameDataLicense,
      license: commodity.description != null ? 'CC-BY-SA-4.0' : _kGameDataLicense,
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
      license: 'CC-BY-SA-4.0',
    ));
  }

  chunks.addAll(draft.chunks);
  return chunks;
}
