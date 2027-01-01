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
import 'prose_split.dart';

String _joinFacts(Iterable<String?> facts) =>
    facts.whereType<String>().where((s) => s.isNotEmpty).join(' ');

/// The game half's text: a card per item, ship and commodity. No prices: they
/// change daily, and a price in here would mean embedding the text again for
/// each one. Price answers read `ShopInventory`.
List<ChunkDraft> buildGameChunks(CorpusDraft draft) {
  final shipsById = {for (final s in draft.ships) s.id: s};
  final manufacturersById = {for (final m in draft.manufacturers) m.id: m.name};
  final measures = draft.attributesByEntity();

  final loadoutByItem = <String, List<ShipLoadoutDraft>>{};
  for (final l in draft.shipLoadouts) {
    loadoutByItem.putIfAbsent(l.itemId, () => []).add(l);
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

    final body = [factCard, stockLine, item.description]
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

    final body = [
      factCard,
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
    final body = [
      '${commodity.name}. ${commodity.kind}.',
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

  return chunks;
}

/// The online half's text: star systems' descriptions and the articles.
List<ChunkDraft> buildOnlineChunks(CorpusDraft draft) {
  final chunks = <ChunkDraft>[];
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

  chunks.addAll(splitLongProse(draft.chunks));
  return chunks;
}
