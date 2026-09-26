/// Stage 1 of the lore corpus builder — pure Dart, no Flutter/path_provider
/// (`dart run` can't load those; see `CLAUDE.md`'s Downloads section).
///
///   dart run tool/lore/fetch_sources.dart [--out <dir>]
///
/// Fetches every source `lib/game/data/lore/ingest/` knows about
/// (`api.star-citizen.wiki` for ships/items/commodities/locations/prose),
/// parses them into the draft rows, builds chunk text, and writes
/// `tool/lore/out/normalized.json` — a plain JSON dump of the whole
/// [CorpusDraft] plus its built chunks. Stage 2
/// (`tool/lore/build_universe_db.dart`, a Flutter entrypoint — it needs the
/// ONNX embedder) reads that file, embeds the chunks and writes
/// `universe.sqlite`. This script touches the network; the shipped app never
/// does (see `docs/lore-rag-plan.md` and this session's corpus-sources note).
library;

import 'dart:convert';
import 'dart:io';

import 'package:ava/game/data/lore/ingest/chunk_builder.dart';
import 'package:ava/game/data/lore/ingest/corpus_integrity.dart';
import 'package:ava/game/data/lore/ingest/corpus_manifest.dart';
import 'package:ava/game/data/lore/ingest/draft_rows.dart';
import 'package:ava/game/data/lore/ingest/star_citizen_wiki_source.dart';
import 'package:ava/game/data/lore/ingest/strata_mining_source.dart';
import 'package:http/http.dart' as http;

void _log(String s) => stderr.writeln('[fetch_sources] $s');

Map<String, dynamic> _manufacturerJson(dynamic v) =>
    v is Map ? v.cast<String, dynamic>() : const {};

Future<void> main(List<String> args) async {
  var outDir = 'tool/lore/out';
  for (var i = 0; i < args.length - 1; i++) {
    if (args[i] == '--out') outDir = args[i + 1];
  }

  final client = StarCitizenWikiClient();
  final draft = CorpusDraft();
  final manufacturers = <String, String>{}; // id -> name

  void noteManufacturer(dynamic json) {
    final m = _manufacturerJson(json);
    final code = m['code'] as String?;
    final name = m['name'] as String?;
    if (code != null && name != null) manufacturers[code] = name;
  }

  try {
    _log('vehicles...');
    final vehicleSummaries = await client.fetchVehicles();
    _log('  ${vehicleSummaries.length} vehicles; fetching each one\'s detail '
        '(the list endpoint is missing guns nested in a gimbal mount)...');
    for (var i = 0; i < vehicleSummaries.length; i++) {
      final slug = vehicleSummaries[i]['slug'] as String?;
      final v = slug == null
          ? vehicleSummaries[i]
          : await client.fetchVehicleDetail(slug);
      final parsed = parseVehicle(v);
      draft.ships.add(parsed.ship);
      draft.shipLoadouts.addAll(parsed.loadout);
      draft.attributes.addAll(parsed.attributes);
      draft.shops.addAll(parsed.shops);
      draft.shopInventory.addAll(parsed.inventory);
      noteManufacturer(v['manufacturer']);
      if (i % 25 == 0) _log('  ...${i + 1}/${vehicleSummaries.length}');
      await Future<void>.delayed(client.pacing);
    }
    _log('  ${draft.ships.length} ships, ${draft.shipLoadouts.length} loadout rows, '
        '${draft.shopInventory.length} ship terminal listings');
    final shipListings = draft.shopInventory.length;

    var skippedStubs = 0;
    for (final entry in kItemKindApiTypes.entries) {
      for (final apiType in entry.value) {
        _log('items: filter[type]=$apiType (kind=${entry.key})...');
        final items = await client.fetchItemsOfType(apiType);
        for (final json in items) {
          final parsed = parseItem(json, kind: entry.key);
          if (parsed == null) {
            skippedStubs++;
            continue;
          }
          draft.items.add(parsed.item);
          draft.attributes.addAll(parsed.attributes);
          draft.shops.addAll(parsed.shops);
          draft.shopInventory.addAll(parsed.inventory);
          noteManufacturer(json['manufacturer']);
        }
      }
    }
    _log('  ${draft.items.length} items total ($skippedStubs debug/stub entries skipped), '
        '${draft.shopInventory.length - shipListings} item terminal listings');

    _log('commodities...');
    final commodities = await client.fetchCommodities();
    _log('  ${commodities.length} commodities; fetching prices one by one '
        '(uex_prices is only on the single-resource endpoint)...');
    for (var i = 0; i < commodities.length; i++) {
      final listJson = commodities[i];
      final slug = listJson['slug'] as String? ?? listJson['uuid'] as String;
      final detail = await client.fetchCommodityPrices(slug);
      final json = {...listJson, 'uex_prices': detail['uex_prices']};
      final parsed = parseCommodity(json);
      draft.commodities.add(parsed.commodity);
      draft.shops.addAll(parsed.shops);
      draft.shopInventory.addAll(parsed.inventory);
      if (i % 25 == 0) _log('  ...${i + 1}/${commodities.length}');
      await Future<void>.delayed(client.pacing);
    }
    _log('  ${draft.commodities.length} commodities, ${draft.shopInventory.length} '
        'terminal listings across ${draft.shops.map((s) => s.id).toSet().length} shops');

    _log('star systems...');
    final systems = await client.fetchStarSystems();
    for (final json in systems) {
      draft.locations.add(parseStarSystem(json));
    }
    _log('  ${draft.locations.length} systems');

    _log('galactapedia...');
    final entries = await client.fetchGalactapedia();
    for (final json in entries) {
      final chunk = parseGalactapediaEntry(json);
      if (chunk != null) draft.chunks.add(chunk);
    }
    _log('  ${draft.chunks.length} usable prose entries '
        '(of ${entries.length} fetched)');

    _log('strata mining data ($kStrataMiningDataUrl)...');
    final miningResp = await http.get(Uri.parse(kStrataMiningDataUrl));
    if (miningResp.statusCode != 200) {
      throw StateError(
          'Strata mining_data.json fetch failed: HTTP ${miningResp.statusCode}');
    }
    final miningData = jsonDecode(miningResp.body) as Map<String, dynamic>;

    final commodityIdByNormName = commodityJoinKeys(draft.commodities);
    final miningAttributes = strataCommodityAttributes(miningData,
        commodityIdByNormName: commodityIdByNormName,
        onConflict: (tag) => _log('  strata: conflicting duplicate ore entry, $tag'));
    draft.attributes.addAll(miningAttributes);
    final matchedOres = miningAttributes.map((a) => a.entityId).toSet().length;

    final knownLocationIds = <String, String>{};
    for (final l in draft.locations) {
      knownLocationIds.putIfAbsent(l.nameNorm, () => l.id);
    }
    final systemIdByNormName = {
      for (final l in draft.locations)
        if (l.kind == 'system') l.nameNorm: l.id,
    };
    final unresolvedParents = <String>[];
    final newLocations = strataNewLocations(
      miningData,
      knownIdByNormName: knownLocationIds,
      systemIdByNormName: systemIdByNormName,
      onUnresolvedParent: unresolvedParents.add,
    );
    draft.locations.addAll(newLocations);
    final underBody = newLocations
        .where((l) => l.parentId != null && !systemIdByNormName.containsValue(l.parentId))
        .length;
    _log('  location tree: ${newLocations.where((l) => l.kind == 'planet').length} planets, '
        '$underBody places under a planet or moon'
        '${unresolvedParents.isEmpty ? '' : ', parent codes unresolved (system used): ${unresolvedParents.join(', ')}'}');

    final locationIdByNormName = {for (final l in draft.locations) l.nameNorm: l.id};
    final skippedMiningRefs = <String>{};
    draft.mineableSites.addAll(strataMineableSites(
      miningData,
      commodityIdByNormName: commodityIdByNormName,
      locationIdByNormName: locationIdByNormName,
      onSkip: skippedMiningRefs.add,
    ));
    _log('  $matchedOres commodities matched, ${newLocations.length} new locations, '
        '${draft.mineableSites.length} mine sites (${skippedMiningRefs.length} ore/location refs '
        'skipped${skippedMiningRefs.isEmpty ? '' : ': ${(skippedMiningRefs.toList()..sort()).join(', ')}'})');
  } finally {
    client.close();
  }

  for (final e in manufacturers.entries) {
    draft.manufacturers.add(ManufacturerDraft(id: e.key, name: e.value));
  }
  // De-duplicate shops discovered from multiple commodities at the same
  // terminal.
  final dedupedShops = {for (final s in draft.shops) s.id: s}.values.toList();
  draft.shops
    ..clear()
    ..addAll(dedupedShops);

  // After every location source (systems, Strata sites), so a terminal at a
  // place Strata already knows reuses that row.
  final placed = resolveShopLocations(draft);
  _log('shop locations: ${placed.added} new, ${placed.unplaced} shops without a place');

  final chunks = buildChunks(draft);
  _log('${chunks.length} chunks built total');

  final integrity = enforceCorpusIntegrity(draft, chunks: chunks);
  _log('integrity: every reference resolves; dropped ${integrity.droppedLoadouts} '
      'stock-loadout rows naming ${integrity.stubItemIds.length} never-ingested stub items');

  final dir = Directory(outDir)..createSync(recursive: true);
  final out = File('${dir.path}/normalized.json');
  out.writeAsStringSync(jsonEncode({
    'corpusVersion': kCorpusVersion,
    'gameVersion': kGameVersion,
    'attribution': kScWikiAttribution,
    'builtAt': DateTime.now().toUtc().toIso8601String(),
    'manufacturers': [for (final m in draft.manufacturers) {'id': m.id, 'name': m.name}],
    'items': [
      for (final i in draft.items)
        {
          'id': i.id, 'name': i.name, 'nameNorm': i.nameNorm, 'family': i.family,
          'kind': i.kind, 'type': i.type, 'subType': i.subType, 'size': i.size,
          'grade': i.grade, 'manufacturerId': i.manufacturerId,
          'description': i.description,
        },
    ],
    'ships': [
      for (final s in draft.ships)
        {
          'id': s.id, 'name': s.name, 'nameNorm': s.nameNorm,
          'manufacturerId': s.manufacturerId, 'role': s.role, 'career': s.career,
          'sizeClass': s.sizeClass, 'description': s.description,
          'hardpointSummary': s.hardpointSummary,
        },
    ],
    'attributes': [
      for (final a in draft.attributes)
        {
          'entityKind': a.entityKind.name, 'entityId': a.entityId,
          'measure': a.measure.name, 'number': a.value.number, 'text': a.value.text,
        },
    ],
    'shipLoadouts': [
      for (final l in draft.shipLoadouts)
        {'shipId': l.shipId, 'itemId': l.itemId, 'port': l.port},
    ],
    'locations': [
      for (final l in draft.locations)
        {
          'id': l.id, 'name': l.name, 'nameNorm': l.nameNorm, 'kind': l.kind,
          'parentId': l.parentId,
        },
    ],
    'shops': [
      for (final s in draft.shops)
        {'id': s.id, 'name': s.name, 'locationId': s.locationId},
    ],
    'shopInventory': [
      for (final i in draft.shopInventory)
        {
          'shopId': i.shopId, 'itemId': i.itemId, 'priceBuy': i.priceBuy,
          'priceSell': i.priceSell,
          'priceRent': i.priceRent,
        },
    ],
    'commodities': [
      for (final c in draft.commodities)
        {
          'id': c.id, 'name': c.name, 'nameNorm': c.nameNorm, 'kind': c.kind,
        },
    ],
    'mineableSites': [
      for (final m in draft.mineableSites)
        {'commodityId': m.commodityId, 'locationId': m.locationId, 'note': m.note},
    ],
    'chunks': [
      for (final c in chunks)
        {
          'kind': c.kind, 'entityRef': c.entityRef, 'title': c.title, 'body': c.body,
          'sourceRef': c.sourceRef, 'license': c.license,
        },
    ],
  }));
  _log('wrote ${out.path} (${out.lengthSync()} bytes)');
}
