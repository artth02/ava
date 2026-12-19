/// Stage 1 of the lore corpus builder — pure Dart, no Flutter/path_provider
/// (`dart run` can't load those; see `CLAUDE.md`'s Downloads section).
///
///   dart run tool/lore/fetch_sources.dart [--out <dir>] [--cache <dir>]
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
import 'package:ava/game/data/lore/ingest/corpus_build.dart';
import 'package:ava/game/data/lore/ingest/corpus_integrity.dart';
import 'package:ava/game/data/lore/ingest/corpus_manifest.dart';
import 'package:ava/game/data/lore/ingest/draft_rows.dart';
import 'package:ava/game/data/lore/ingest/star_citizen_wiki_source.dart';
import 'package:ava/game/data/lore/ingest/strata_mining_source.dart';
import 'package:ava/game/domain/loadout/part_quality.dart';
import 'package:http/http.dart' as http;

void _log(String s) => stderr.writeln('[fetch_sources] $s');

Future<void> main(List<String> args) async {
  var outDir = 'tool/lore/out';
  String? cacheDir;
  for (var i = 0; i < args.length - 1; i++) {
    if (args[i] == '--out') outDir = args[i + 1];
    if (args[i] == '--cache') cacheDir = args[i + 1];
  }

  // --cache <dir>: reuse responses saved by an earlier run (work on the
  // parsers, or the CI build run again on the same day).
  if (cacheDir != null) _log('reusing cached responses in $cacheDir');
  var busy = 0;
  final client = StarCitizenWikiClient(
    cacheDir: cacheDir == null ? null : Directory(cacheDir),
    onBusy: (uri, status, wait) {
      busy++;
      _log('  busy: HTTP $status for ${uri.path}, '
          '${wait == null ? 'giving up' : 'asking again in ${wait.inSeconds} s'}');
    },
  );
  final draft = CorpusDraft();
  // The wiki's hand, ROC, plant and remains places, placed once every
  // location source (systems, Strata) is in.
  final foundAt = <FoundAtDraft>[];
  final unknownGroups = <String, int>{};
  final manufacturers = <String, String>{}; // id -> name
  // Every vehicle and item record names the game build its data came from.
  final versioned = <Map<String, dynamic>>[];

  // A row whose images list had entries but no usable (https) link.
  var imagesSkipped = 0;
  void noteImage(ImageDraft? image, Object? raw) {
    if (image != null) {
      draft.images.add(image);
    } else if (raw is List && raw.isNotEmpty) {
      imagesSkipped++;
    }
  }

  void noteManufacturer(Map<String, dynamic> row) {
    final m = manufacturerOf(row);
    if (m != null) manufacturers[m.id] = m.name;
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
      versioned.add(v);
      final parsed = parseVehicle(v);
      draft.ships.add(parsed.ship);
      draft.shipLoadouts.addAll(parsed.loadout);
      draft.ports.addAll(parsed.ports);
      noteImage(parsed.image, v['images']);
      draft.attributes.addAll(parsed.attributes);
      draft.shops.addAll(parsed.shops);
      draft.shopInventory.addAll(parsed.inventory);
      noteManufacturer(v);
      if (i % 25 == 0) _log('  ...${i + 1}/${vehicleSummaries.length}');
    }
    _log('  ${draft.ships.length} ships, ${draft.shipLoadouts.length} loadout rows, '
        '${draft.shopInventory.length} ship terminal listings');
    final shipListings = draft.shopInventory.length;

    _log('items (every type)...');
    final itemRows = await client.fetchAllItems();
    versioned.addAll(itemRows);
    var skippedStubs = 0;
    var skippedTypes = 0;
    final unmappedTypes = <String, int>{};
    // The API can list an item twice in one walk of its pages (found
    // 2026-10-25: five pilot seats, which tripped the integrity check's
    // duplicate ids); the first row stands, the repeats are named in the log.
    final seenItemIds = <String>{};
    final repeatedItemIds = <String>[];
    for (final json in itemRows) {
      final type = json['type'] as String? ?? '';
      if (kSkippedItemTypes.contains(type)) {
        skippedTypes++;
        continue;
      }
      final kind = itemKindOf(type);
      if (kind == null) unmappedTypes[type] = (unmappedTypes[type] ?? 0) + 1;
      final parsed = parseItem(json, kind: kind ?? 'other');
      if (parsed == null) {
        skippedStubs++;
        continue;
      }
      if (!seenItemIds.add(parsed.item.id)) {
        repeatedItemIds.add(parsed.item.id);
        continue;
      }
      draft.items.add(parsed.item);
      noteImage(parsed.image, json['images']);
      draft.attributes.addAll(parsed.attributes);
      draft.shops.addAll(parsed.shops);
      draft.shopInventory.addAll(parsed.inventory);
      draft.ports.addAll(parsed.ports);
      noteManufacturer(json);
    }
    if (repeatedItemIds.isNotEmpty) {
      _log('  ${repeatedItemIds.length} item row(s) listed twice by the API, first kept: '
          '${repeatedItemIds.join(', ')}');
    }
    final unknownStock = resolvePortStock(draft);
    final pruned = pruneUnheldUnlistedItems(draft);
    final byKind = <String, int>{};
    for (final i in draft.items) {
      if (i.listed) byKind[i.kind] = (byKind[i.kind] ?? 0) + 1;
    }
    final unlisted = draft.items.where((i) => !i.listed).length;
    _log('  ${itemRows.length} rows: ${draft.items.length - unlisted} items, $unlisted '
        'unlisted ship parts a stock port holds ($pruned more no port holds dropped), '
        '$skippedStubs debug/stub entries and $skippedTypes crates '
        '(${kSkippedItemTypes.join(', ')}) skipped, '
        '${draft.shopInventory.length - shipListings} item terminal listings');
    _log('  by kind: ${(byKind.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).map((e) => '${e.key} ${e.value}').join(', ')}');
    if (unmappedTypes.isNotEmpty) {
      _log('  types with no kind (stored as other): '
          '${unmappedTypes.entries.map((e) => '${e.key} ${e.value}').join(', ')}');
    }
    _log('  ports: ${draft.ports.where((p) => p.ownerKind == EntityKind.ship).length} on ships, '
        '${draft.ports.where((p) => p.ownerKind == EntityKind.item).length} on items (ship parts, armor, personal weapons) '
        '($unknownStock item ports name an item the API list lacks)');

    _log('commodities...');
    final commodities = await client.fetchCommodities();
    _log('  ${commodities.length} commodities; fetching prices one by one '
        '(uex_prices is only on the single-resource endpoint)...');
    for (var i = 0; i < commodities.length; i++) {
      final listJson = commodities[i];
      final slug = listJson['slug'] as String? ?? listJson['uuid'] as String;
      final detail = await client.fetchCommodityPrices(slug);
      final json = {
        ...listJson,
        'uex_prices': detail['uex_prices'],
        'kind': detail['kind'] ?? listJson['kind'],
      };
      final parsed = parseCommodity(json);
      draft.commodities.add(parsed.commodity);
      foundAt.addAll(parseFoundAt(detail, parsed.commodity.id,
          onUnknownGroup: (g) => unknownGroups[g] = (unknownGroups[g] ?? 0) + 1));
      noteImage(parsed.image, json['images']);
      draft.shops.addAll(parsed.shops);
      draft.shopInventory.addAll(parsed.inventory);
      if (i % 25 == 0) _log('  ...${i + 1}/${commodities.length}');
    }
    _log('  ${draft.commodities.length} commodities, ${draft.shopInventory.length} '
        'terminal listings across ${draft.shops.map((s) => s.id).toSet().length} shops');
    _log('  ${dropItemsNamedLikeCommodities(draft)} carryable items dropped: a commodity '
        'has their exact name, and is what a pilot finds and sells');

    int imagesOf(EntityKind kind) => draft.images.where((i) => i.entityKind == kind).length;
    _log('images: ${imagesOf(EntityKind.item)} items, ${imagesOf(EntityKind.ship)} ships, '
        '${imagesOf(EntityKind.commodity)} commodities '
        '($imagesSkipped rows had images but no https link)');

    _log('blueprints...');
    for (final json in await client.fetchBlueprints()) {
      final parsed = parseBlueprint(json);
      draft.blueprints.add(parsed.blueprint);
      draft.blueprintIngredients.addAll(parsed.ingredients);
    }
    final join = joinBlueprintOutputs(draft);
    _log('  ${draft.blueprints.length} blueprints (${join.joined} craft an item we know, '
        '${join.standAlone} stand alone), ${draft.blueprintIngredients.length} ingredients');

    // What crafting quality does to a ship part is only on the single
    // blueprint: fetched for the blueprints that make one (the Hangar
    // simulates them).
    final itemType = {for (final i in draft.items) i.id: i.type};
    final shipParts = [
      for (final b in draft.blueprints)
        if (kQualityPartTypes.contains(itemType[b.outputItemId])) b,
    ];
    _log('  fetching quality for ${shipParts.length} ship-part blueprints...');
    final unmapped = <String, int>{};
    var withQuality = 0;
    for (var i = 0; i < shipParts.length; i++) {
      final parsed = parseBlueprintQuality(await client.fetchBlueprintDetail(shipParts[i].id),
          onProperty: (p) {
        if (!kQualityProperties.containsKey(p)) unmapped[p] = (unmapped[p] ?? 0) + 1;
      });
      if (parsed != null) {
        draft.attributes.add(parsed);
        withQuality++;
      }
      if (i % 50 == 0) _log('  ...${i + 1}/${shipParts.length}');
    }
    _log('  $withQuality with quality modifiers'
        '${unmapped.isEmpty ? '' : '; properties nothing simulates: $unmapped'}');

    _log('blueprint missions...');
    final missionRows = await client.fetchBlueprintMissions();
    _log('  ${missionRows.length} missions; fetching each one\'s reward pools '
        '(the drop chances are only on the single-mission endpoint)...');
    for (var i = 0; i < missionRows.length; i++) {
      final parsed = parseMissionDrops(
          await client.fetchMissionDetail(missionRows[i]['uuid'] as String));
      draft.missions.add(parsed.mission);
      draft.blueprintDrops.addAll(parsed.drops);
      if (i % 50 == 0) _log('  ...${i + 1}/${missionRows.length}');
    }
    _log('  ${draft.blueprintDrops.length} blueprint drops');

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
    _log('wiki: ${client.requests} requests sent, $busy answered busy');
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
  // After Strata, so a place Strata knows is reused and its yield row wins.
  final found = resolveFoundAt(draft, foundAt);
  final byMethod = <SiteMethod, int>{};
  for (final f in foundAt) {
    byMethod[f.method] = (byMethod[f.method] ?? 0) + 1;
  }
  _log('found-at (wiki): ${foundAt.length} entries '
      '(${byMethod.entries.map((e) => '${e.key.name} ${e.value}').join(', ')}): ${found.added} sites added, '
      '${found.strataHad} Strata already had, ${found.places} new places'
      '${unknownGroups.isEmpty ? '' : '; groups with no method, skipped: ${unknownGroups.entries.map((e) => '${e.key} ${e.value}').join(', ')}'}');

  final chunks = buildChunks(draft);
  _log('${chunks.length} chunks built total');

  final integrity = enforceCorpusIntegrity(draft, chunks: chunks);
  _log('integrity: every reference resolves; dropped ${integrity.droppedLoadouts} '
      'stock-loadout rows naming ${integrity.stubItemIds.length} never-ingested stub items, '
      '${integrity.droppedDrops} blueprint drops naming '
      '${integrity.unknownBlueprintIds.length} blueprints the blueprint list lacks, '
      '${integrity.emptiedPortStock} port stock items emptied '
      '(${integrity.unknownStockItemIds.length} ids never ingested), '
      '${integrity.droppedRepeatPorts} repeated and ${integrity.idlePorts} idle ports '
      '(fixed, empty) dropped, ${draft.ports.length} ports kept');

  // The build the data came from, as the API reports it: what "is the
  // corpus current?" compares (docs/corpus-refresh-plan.md).
  final gameVersion = gameVersionOf(versioned);
  if (gameVersion == null) {
    throw StateError('No vehicle or item record named its game version ("version": '
        '"4.10.1-LIVE.…"): the API changed shape. Find the field before refreshing.');
  }
  _log('game version: $gameVersion');

  final dir = Directory(outDir)..createSync(recursive: true);
  final out = File('${dir.path}/normalized.json');
  out.writeAsStringSync(jsonEncode({
    'corpusVersion': kCorpusVersion,
    'gameVersion': gameVersion,
    'attribution': kScWikiAttribution,
    'builtAt': DateTime.now().toUtc().toIso8601String(),
    'manufacturers': [for (final m in draft.manufacturers) {'id': m.id, 'name': m.name}],
    'items': [
      for (final i in draft.items)
        {
          'id': i.id, 'name': i.name, 'nameNorm': i.nameNorm, 'family': i.family,
          'kind': i.kind, 'type': i.type, 'subType': i.subType, 'size': i.size,
          'grade': i.grade, 'manufacturerId': i.manufacturerId,
          'description': i.description, 'listed': i.listed, 'baseVariant': i.baseVariant,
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
    'blueprints': [
      for (final b in draft.blueprints)
        {
          'id': b.id, 'name': b.name, 'nameNorm': b.nameNorm, 'outputClass': b.outputClass,
          'outputItemId': b.outputItemId, 'outputType': b.outputType, 'grade': b.grade,
          'craftSeconds': b.craftSeconds, 'defaultAvailable': b.defaultAvailable,
        },
    ],
    'blueprintIngredients': [
      for (final i in draft.blueprintIngredients)
        {
          'blueprintId': i.blueprintId, 'name': i.name, 'kind': i.kind,
          'quantity': i.quantity, 'quantityScu': i.quantityScu,
        },
    ],
    'missions': [
      for (final m in draft.missions)
        {'id': m.id, 'title': m.title, 'giver': m.giver, 'illegal': m.illegal},
    ],
    'blueprintDrops': [
      for (final d in draft.blueprintDrops)
        {
          'blueprintId': d.blueprintId, 'missionId': d.missionId, 'poolId': d.poolId,
          'dropChance': d.dropChance, 'poolSize': d.poolSize,
        },
    ],
    'images': [
      for (final i in draft.images)
        {
          'entityKind': i.entityKind.name, 'entityId': i.entityId, 'url': i.url,
          'thumbnailUrl': i.thumbnailUrl, 'width': i.width, 'height': i.height,
          'source': i.source,
        },
    ],
    'shipLoadouts': [
      for (final l in draft.shipLoadouts)
        {'shipId': l.shipId, 'itemId': l.itemId, 'port': l.port},
    ],
    'ports': [
      for (final p in draft.ports)
        {
          'ownerKind': p.ownerKind.name, 'ownerId': p.ownerId, 'path': p.path,
          'parentPath': p.parentPath, 'name': p.name, 'category': p.category,
          'minSize': p.minSize, 'maxSize': p.maxSize, 'editable': p.editable,
          'stockItemId': p.stockItemId,
          'types': [for (final t in p.types) [t.type, t.subType]],
        },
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
        {
          'commodityId': m.commodityId, 'locationId': m.locationId, 'method': m.method.name,
          'yieldPercent': m.yieldPercent, 'note': m.note,
        },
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
