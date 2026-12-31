/// Stage 1 of the game database build: fetches the sources and writes their
/// rows as JSON. Pure Dart, no Flutter (`dart run` can't load path_provider).
///
///   dart run tool/lore/fetch_sources.dart --part game --out build/corpus
///       [--channel live] [--game-version 4.10.3-LIVE.13165946]
///       [--source-revision <extract commit>] [--cache <dir>]
///   dart run tool/lore/fetch_sources.dart --part online --out build/corpus
///       [--channel live] [--texts] [--cache <dir>]
///
/// The database has two halves (`docs/corpus-auto-update-plan.md`), fetched
/// and built apart:
///
/// - **game**: ships, items, commodities, blueprints, missions, places and
///   mining stats, from `api.star-citizen.wiki` pinned to one game version and
///   from the wiki team's extract of the game files at one commit (needs
///   `git`). About 620 requests, so only for a new version or a fix to its
///   data. Writes
///   `normalized-game.json`, and `online-seed.json`: what those pages also said
///   that belongs to the online half (where each terminal is, the wiki's
///   found-at places, picture links), so the daily build needn't ask again.
/// - **online**: prices from UEX's bulk feeds, mining spots from Strata, and
///   with `--texts` the Galactapedia and star system descriptions (without it
///   they carry over from the last `online.sqlite`). Eight requests. Needs a
///   built `game-<channel>.sqlite` and its seed in `--out`. Writes
///   `normalized-online.json`.
///
/// `--cache` saves every response and reuses it (work on the parsers). A game
/// cache is kept per version and extract commit, so a corrected version is
/// fetched again; never reuse an online one for a real build, prices move.
///
/// Stage 2 (`build_universe_db.dart`) embeds the text and writes the files.
/// This script touches the network; the shipped app never asks these sources.
library;

import 'dart:convert';
import 'dart:io';

import 'package:ava/game/data/db/universe_db_locator.dart';
import 'package:ava/game/data/lore/ingest/chunk_builder.dart';
import 'package:ava/game/data/lore/ingest/corpus_build.dart';
import 'package:ava/game/data/lore/ingest/corpus_integrity.dart';
import 'package:ava/game/data/lore/ingest/corpus_manifest.dart';
import 'package:ava/game/data/lore/ingest/draft_json.dart';
import 'package:ava/game/data/lore/ingest/draft_rows.dart';
import 'package:ava/game/data/lore/ingest/extract_crafting_source.dart';
import 'package:ava/game/data/lore/ingest/extract_mining_source.dart';
import 'package:ava/game/data/lore/ingest/field_log.dart';
import 'package:ava/game/data/lore/ingest/game_part_reader.dart';
import 'package:ava/game/data/lore/ingest/online_seed.dart';
import 'package:ava/game/data/lore/ingest/place_split.dart';
import 'package:ava/game/data/lore/ingest/star_citizen_wiki_source.dart';
import 'package:ava/game/data/lore/ingest/strata_mining_source.dart';
import 'package:ava/game/data/lore/ingest/uex_source.dart';
import 'package:ava/game/domain/loadout/part_quality.dart';
import 'package:ava/game/domain/lore/place_guide.dart';
import 'package:http/http.dart' as http;

import 'github.dart';

void _log(String s) => stderr.writeln('[fetch_sources] $s');

Future<void> main(List<String> args) async {
  final out = option(args, '--out') ?? 'build/corpus';
  final channel = option(args, '--channel') ?? kDefaultChannel;
  final cache = option(args, '--cache');
  switch (option(args, '--part')) {
    case 'game':
      await _fetchGame(out: out, channel: channel, version: option(args, '--game-version'),
          revision: option(args, '--source-revision'), cache: cache);
    case 'online':
      await _fetchOnline(out: out, channel: channel, texts: args.contains('--texts'), cache: cache);
    case final other:
      _log('--part must be game or online${other == null ? '' : ', not "$other"'}');
      exitCode = 2;
  }
}

/// A JSON file at [url], from [cache] when an earlier run saved it.
Future<Object?> _getJson(String url, {String? cache, String? as}) async {
  final saved = cache == null ? null : File('$cache/$as');
  if (saved != null && saved.existsSync()) return jsonDecode(saved.readAsStringSync());
  final res = await http.get(Uri.parse(url), headers: const {'User-Agent': kScWikiUserAgent});
  if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode} for $url');
  final body = utf8.decode(res.bodyBytes);
  final json = jsonDecode(body);
  if (saved != null) {
    saved.parent.createSync(recursive: true);
    saved.writeAsStringSync(body);
  }
  return json;
}

/// Names every value a source had that couldn't be read, by field.
void _logUnreadable(FieldLog fields) {
  for (final MapEntry(key: field, value: count) in fields.unreadable.entries) {
    _log('unreadable: $field, ${count.unreadable} of ${count.values}: ${count.examples.join('; ')}');
  }
}

/// A page's name in the API's addresses, which may be all digits.
String? _slugOf(Map<String, dynamic> row) => switch (row['slug']) {
      final String s when s.isNotEmpty => s,
      final int n => '$n',
      _ => null,
    };

/// The reward pools of [missions] at [revision] of the extract. Its missions
/// are one file each, so git brings the folder in one go (about 17 MB) instead
/// of a request per mission.
Future<Map<String, dynamic>> _missionPools(String revision, Set<String> missions, {String? cache}) async {
  final saved = cache == null ? null : File('$cache/extract_mission_pools.json');
  if (saved != null && saved.existsSync()) {
    return jsonDecode(saved.readAsStringSync()) as Map<String, dynamic>;
  }
  final clone = Directory.systemTemp.createTempSync('ava_extract_');
  try {
    Future<void> git(List<String> args) async {
      final r = await Process.run('git', ['-C', clone.path, ...args]);
      if (r.exitCode != 0) throw ProcessException('git', args, '${r.stderr}', r.exitCode);
    }

    await git(['init', '--quiet']);
    await git(['remote', 'add', 'origin', 'https://github.com/$kExtractRepo']);
    await git(['fetch', '--quiet', '--depth=1', '--filter=blob:none', 'origin', revision]);
    await git(['sparse-checkout', 'set', '--no-cone', '/$kExtractMissions/']);
    await git(['checkout', '--quiet', revision]);

    final pools = <String, dynamic>{};
    for (final id in missions) {
      final file = File('${clone.path}/$kExtractMissions/$id.json');
      if (!file.existsSync()) throw StateError('the extract has no mission $id, the API does');
      pools[id] = missionPools(jsonDecode(file.readAsStringSync()) as Map<String, dynamic>);
      if ((pools[id] as List).isEmpty) throw StateError('mission $id awards no blueprint in the extract, it does in the API');
    }
    if (saved != null) {
      saved.parent.createSync(recursive: true);
      saved.writeAsStringSync(jsonEncode(pools));
    }
    return pools;
  } finally {
    clone.deleteSync(recursive: true);
  }
}

Future<Map<String, dynamic>> _strata(String? cache) async =>
    await _getJson(kStrataMiningDataUrl, cache: cache, as: 'strata_mining_data.json') as Map<String, dynamic>;

void _write(String path, Map<String, dynamic> json) {
  final file = File(path)..parent.createSync(recursive: true);
  file.writeAsStringSync(jsonEncode(json));
  _log('wrote $path (${file.lengthSync()} bytes)');
}

Future<void> _fetchGame({required String out, required String channel, String? version, String? revision, String? cache}) async {
  // Which version, and which commit of the extract: both pinned for the run.
  final versions = StarCitizenWikiClient();
  final String code;
  try {
    final listed = [for (final v in await versions.fetchGameVersions(channel)) '${v['code']}'];
    if (listed.isEmpty) throw StateError('the API has no game version for the "$channel" channel');
    if (version != null && !listed.contains(version)) {
      throw StateError('"$version" is not a $channel version the API has: ${listed.join(', ')}');
    }
    code = version ?? listed.first;
  } finally {
    versions.close();
  }
  final commits = await fetchExtractCommits();
  if (revision == null) {
    revision = extractRevision(commits, code);
  } else {
    extractRevision([for (final c in commits) if (c['sha'] == revision) c], code);
  }
  _log('game version $code ($channel), extract commit ${revision.substring(0, 10)}');
  final cacheDir = cache == null ? null : '$cache/$code-${revision.substring(0, 10)}';

  if (cacheDir != null) _log('reusing cached responses in $cacheDir');
  var busy = 0;
  final fields = FieldLog();
  final client = StarCitizenWikiClient(
    fields: fields,
    cacheDir: cacheDir == null ? null : Directory(cacheDir),
    gameVersion: code,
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
  var starmap = const <Map<String, dynamic>>[];
  Map<String, dynamic>? changelog;
  final warnings = <String>[];
  final manufacturers = <String, String>{}; // id -> name
  // Outside keys, as each page gives them (`GameIds`).
  void noteIds(EntityKind kind, String id, Map<String, dynamic> row, {String? className}) {
    if (row['uuid'] case final String uuid) draft.gameIds.add(GameIdDraft(kind, id, GameIdType.uuid, uuid));
    if (className != null) draft.gameIds.add(GameIdDraft(kind, id, GameIdType.className, className));
  }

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
      final slug = _slugOf(vehicleSummaries[i]);
      final v = slug == null
          ? vehicleSummaries[i]
          : await client.fetchVehicleDetail(slug);
      expectGameVersion(code, [v], 'vehicle');
      final parsed = parseVehicle(v, fields: fields);
      draft.ships.add(parsed.ship);
      noteIds(EntityKind.ship, parsed.ship.id, v, className: v['class_name'] as String?);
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
    expectGameVersion(code, itemRows, 'item');
    var skippedStubs = 0;
    var skippedTypes = 0;
    final unmappedTypes = <String, int>{};
    // The API can list an item twice in one walk of its pages (found
    // 2026-10-25: five pilot seats, which tripped the integrity check's
    // duplicate ids); the first row stands, the repeats are named in the log.
    final seenItemIds = <String>{};
    final repeatedItemIds = <String>[];
    for (final json in itemRows) {
      // One that isn't text has no kind; parseItem counts it.
      final type = json['type'] is String ? json['type'] as String : '';
      if (kSkippedItemTypes.contains(type)) {
        skippedTypes++;
        continue;
      }
      final kind = itemKindOf(type);
      if (kind == null) unmappedTypes[type] = (unmappedTypes[type] ?? 0) + 1;
      final parsed = parseItem(json, kind: kind ?? 'other', fields: fields);
      if (parsed == null) {
        skippedStubs++;
        continue;
      }
      if (!seenItemIds.add(parsed.item.id)) {
        repeatedItemIds.add(parsed.item.id);
        continue;
      }
      draft.items.add(parsed.item);
      noteIds(EntityKind.item, parsed.item.id, json, className: json['class_name'] as String?);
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
      final slug = _slugOf(listJson) ?? listJson['uuid'] as String;
      final detail = await client.fetchCommodityPrices(slug);
      final json = {
        ...listJson,
        'uex_prices': detail['uex_prices'],
        'kind': detail['kind'] ?? listJson['kind'],
      };
      final parsed = parseCommodity(json, fields: fields);
      draft.commodities.add(parsed.commodity);
      noteIds(EntityKind.commodity, parsed.commodity.id, json, className: json['key'] as String?);
      foundAt.addAll(parseFoundAt(detail, parsed.commodity.id, fields: fields,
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
      final parsed = parseBlueprint(json, fields: fields);
      draft.blueprints.add(parsed.blueprint);
      draft.blueprintIngredients.addAll(parsed.ingredients);
    }
    final join = joinBlueprintOutputs(draft);
    _log('  ${draft.blueprints.length} blueprints (${join.joined} craft an item we know, '
        '${join.standAlone} stand alone), ${draft.blueprintIngredients.length} ingredients');

    // What crafting quality does to a ship part isn't in the API's list, only
    // on each blueprint's own page: read from the extract, for the blueprints
    // that make one (the Hangar simulates them).
    final crafting = blueprintDetails(await _getJson(extractUrl(revision, kExtractBlueprints),
        cache: cacheDir, as: 'extract_blueprints.json') as List);
    final itemType = {for (final i in draft.items) i.id: i.type};
    final shipParts = [
      for (final b in draft.blueprints)
        if (kQualityPartTypes.contains(itemType[b.outputItemId])) b,
    ];
    final unmapped = <String, int>{};
    var withQuality = 0;
    for (final blueprint in shipParts) {
      final detail = crafting[blueprint.id] ??
          (throw StateError('the extract has no blueprint ${blueprint.id} (${blueprint.name}), the API does'));
      final parsed = parseBlueprintQuality(detail, fields: fields, onProperty: (p) {
        if (!kQualityProperties.containsKey(p)) unmapped[p] = (unmapped[p] ?? 0) + 1;
      });
      if (parsed == null) continue;
      draft.attributes.add(parsed);
      withQuality++;
    }
    _log('  $withQuality of ${shipParts.length} ship-part blueprints with quality modifiers'
        '${unmapped.isEmpty ? '' : '; properties nothing simulates: $unmapped'}');

    _log('blueprint missions...');
    final missionRows = await client.fetchBlueprintMissions();
    expectGameVersion(code, missionRows, 'mission');
    // The list names the blueprints but not the odds: those are in the extract.
    final pools = await _missionPools(revision, {for (final m in missionRows) m['uuid'] as String}, cache: cacheDir);
    for (final row in missionRows) {
      final parsed = parseMissionDrops({...row, 'blueprints': pools[row['uuid']]}, fields: fields);
      draft.missions.add(parsed.mission);
      draft.blueprintDrops.addAll(parsed.drops);
    }
    _log('  ${missionRows.length} missions');
    _log('  ${draft.blueprintDrops.length} blueprint drops');

    _log('star systems...');
    final systems = await client.fetchStarSystems();
    for (final json in systems) {
      draft.locations.add(parseStarSystem(json, fields: fields));
    }
    _log('  ${draft.locations.length} systems');

    _log('places on the star map...');
    starmap = await client.fetchLocations();
    expectGameVersion(code, starmap, 'location');
    _log('  ${starmap.length} places');

    changelog = ((await client.fetchChangelog(code))['data'] as Map?)?['summary'] as Map<String, dynamic>?;

    _log('mining stats (the game files, through the extract)...');
    final ores = await _getJson(extractUrl(revision, 'resources/commodities.json'),
        cache: cacheDir, as: 'extract_commodities.json') as List;
    final rocks = await _getJson(extractUrl(revision, 'resources/resources.json'),
        cache: cacheDir, as: 'extract_resources.json') as List;
    final miningData = await _strata(cacheDir);

    final commodityIdByNormName = commodityJoinKeys(draft.commodities);
    final miningAttributes = extractMiningAttributes(
      commodities: ores.cast<Map<String, dynamic>>(),
      resources: rocks.cast<Map<String, dynamic>>(),
      commodityIdByUuid: {
        for (final g in draft.gameIds)
          if (g.entityKind == EntityKind.commodity && g.idType == GameIdType.uuid) g.value: g.entityId,
      },
      onSkip: (tag) => _log('  mining stats for $tag, which isn\'t a commodity we have'),
      onConflict: (tag) => _log('  mining: $tag'),
    );
    if (miningAttributes.isEmpty) throw StateError('the extract has no mining stats: its shape changed');
    draft.attributes.addAll(miningAttributes);
    final matchedOres = miningAttributes.map((a) => a.entityId).toSet().length;
    warnings.addAll(miningDifferences(miningAttributes, strataCommodityAttributes(miningData,
        commodityIdByNormName: commodityIdByNormName, fields: fields)));
    _log('  $matchedOres commodities have mining stats');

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
      fields: fields,
    );
    draft.locations.addAll(newLocations);
    final underBody = newLocations
        .where((l) => l.parentId != null && !systemIdByNormName.containsValue(l.parentId))
        .length;
    _log('  location tree: ${newLocations.where((l) => l.kind == 'planet').length} planets, '
        '$underBody places under a planet or moon'
        '${unresolvedParents.isEmpty ? '' : ', parent codes unresolved (system used): ${unresolvedParents.join(', ')}'}');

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

  // Every place source is in: terminals first, then the found-at places, each
  // reusing a place already known by name. This order gives the ids the
  // pilot's saved places already use.
  final placed = resolveShopLocations(draft);
  _log('terminal places: ${placed.added} new, ${placed.unplaced} terminals without one');
  final found = resolveFoundAt(draft, foundAt);
  _log('found-at (wiki): ${found.added} places to find something, ${found.places} of them new'
      '${unknownGroups.isEmpty ? '' : '; groups with no method, skipped: ${unknownGroups.entries.map((e) => '${e.key} ${e.value}').join(', ')}'}');

  // Items sharing a name: the one with prices, when it's only one.
  final priced = {for (final l in draft.shopInventory) l.itemId};
  final sameName = <String, List<String>>{};
  for (final i in draft.items) {
    (sameName[i.nameNorm] ??= []).add(i.id);
  }
  final pricedAs = {
    for (final MapEntry(key: name, value: ids) in sameName.entries)
      if (ids.length > 1)
        if (ids.where(priced.contains).toList() case [final only]) name: only,
  };

  // The online half's share of what these pages said.
  final seed = OnlineSeed(
    gameVersion: code,
    terminals: {
      for (final s in draft.shops)
        if (s.locationId != null) int.parse(s.id.substring('terminal-'.length)): s.locationId!,
    },
    foundAt: [...draft.mineableSites],
    images: [...draft.images],
    pricedAs: pricedAs,
  );
  draft.shops.clear();
  draft.shopInventory.clear();
  draft.mineableSites.clear();
  draft.images.clear();

  final placeIds = placeGameIds(draft.locations, starmap);
  final keep = gamePlaces(
    draft.locations,
    known: {for (final g in placeIds) g.entityId},
    referenced: {...seed.terminals.values, for (final f in seed.foundAt) f.locationId},
  );
  final onlineOnly = [for (final l in draft.locations) if (!keep.contains(l.id)) l.name];
  draft.locations.removeWhere((l) => !keep.contains(l.id));
  draft.gameIds.addAll(placeIds);
  _log('places: ${draft.locations.length} in the game half '
      '(${{for (final g in placeIds) g.entityId}.length} with the game\'s own id); '
      'only miners name ${onlineOnly.length}: ${onlineOnly.join(', ')}');
  // An id for a row a later rule dropped names nothing.
  final rows = {
    for (final i in draft.items) (EntityKind.item, i.id),
    for (final s in draft.ships) (EntityKind.ship, s.id),
    for (final c in draft.commodities) (EntityKind.commodity, c.id),
    for (final l in draft.locations) (EntityKind.location, l.id),
  };
  draft.gameIds.removeWhere((g) => !rows.contains((g.entityKind, g.entityId)));

  final chunks = buildGameChunks(draft);
  final integrity = enforceCorpusIntegrity(draft, chunks: chunks);
  _log('integrity: every reference resolves; dropped ${integrity.droppedLoadouts} '
      'stock-loadout rows naming ${integrity.stubItemIds.length} never-ingested stub items, '
      '${integrity.droppedDrops} blueprint drops naming '
      '${integrity.unknownBlueprintIds.length} blueprints the blueprint list lacks, '
      '${integrity.emptiedPortStock} port stock items emptied '
      '(${integrity.unknownStockItemIds.length} ids never ingested), '
      '${integrity.droppedRepeatPorts} repeated and ${integrity.idlePorts} idle ports '
      '(fixed, empty) dropped, ${draft.ports.length} ports kept');
  for (final w in warnings) {
    _log('warning: $w');
  }
  _logUnreadable(fields);

  _write('$out/normalized-game.json', {
    'corpusVersion': kCorpusVersion,
    'part': 'game',
    'channel': channel,
    'gameVersion': code,
    'sourceRevision': revision,
    'changelog': ?changelog,
    'warnings': warnings,
    'fields': fields.toJson(),
    'builtAt': DateTime.now().toUtc().toIso8601String(),
    ...gamePartJson(draft, chunks),
  });
  _write('$out/online-seed.json', seed.toJson());
}

Future<void> _fetchOnline(
    {required String out, required String channel, required bool texts, String? cache}) async {
  final gamePath = '$out/${gameDbName(channel)}';
  if (!File(gamePath).existsSync()) {
    throw StateError('$gamePath not found: build the game half first, the online one is matched to it');
  }
  final seedFile = File('$out/online-seed.json');
  if (!seedFile.existsSync()) throw StateError('${seedFile.path} not found: the game half\'s fetch writes it');
  final seed = OnlineSeed.fromJson(jsonDecode(seedFile.readAsStringSync()) as Map<String, dynamic>);
  final game = readGamePart(gamePath, pricedAs: seed.pricedAs);
  if (seed.gameVersion != game.gameVersion) {
    throw StateError('online-seed.json is for ${seed.gameVersion}, $gamePath holds ${game.gameVersion}');
  }
  final draft = game.draft;
  final gameLocationIds = {for (final l in draft.locations) l.id};
  final known = {
    for (final k in [EntityKind.item, EntityKind.ship, EntityKind.commodity]) k: game.idsOf(k),
  };

  final fields = FieldLog();

  _log('mining spots (Strata)...');
  final miningData = await _strata(cache);
  final idByNorm = <String, String>{};
  for (final l in draft.locations) {
    idByNorm.putIfAbsent(l.nameNorm, () => l.id);
  }
  draft.locations.addAll(strataNewLocations(
    miningData,
    knownIdByNormName: idByNorm,
    systemIdByNormName: {
      for (final l in draft.locations)
        if (l.kind == 'system') l.nameNorm: l.id,
    },
    onUnresolvedParent: (tag) => _log('  parent unresolved, system used: $tag'),
    fields: fields,
  ));
  for (final l in draft.locations) {
    idByNorm.putIfAbsent(l.nameNorm, () => l.id);
  }
  final skipped = <String>{};
  draft.mineableSites.addAll(strataMineableSites(
    miningData,
    commodityIdByNormName: commodityJoinKeys(draft.commodities),
    locationIdByNormName: idByNorm,
    onSkip: skipped.add,
    fields: fields,
  ));
  final strataSites = draft.mineableSites.length;
  // Strata's row wins: it has a yield.
  final have = {for (final s in draft.mineableSites) (s.commodityId, s.locationId, s.method)};
  draft.mineableSites.addAll(seed.foundAt.where((f) => have.add((f.commodityId, f.locationId, f.method))));
  _log('  $strataSites from Strata, ${draft.mineableSites.length - strataSites} more from the wiki'
      '${skipped.isEmpty ? '' : '; skipped ${(skipped.toList()..sort()).join(', ')}'}');

  _log('prices (UEX)...');
  final uex = UexClient(cacheDir: cache == null ? null : Directory(cache));
  final UexMatch prices;
  try {
    prices = matchUexPrices(
      await uex.fetchAll(),
      targets: game.uexTargets,
      terminalPlaces: seed.terminals,
      locations: draft.locations,
    );
  } finally {
    uex.close();
  }
  draft.shops.addAll(prices.shops);
  draft.shopInventory.addAll(prices.inventory);
  draft.locations.addAll(prices.newLocations);
  _log('  ${prices.inventory.length} prices at ${prices.shops.length} terminals; '
      '${prices.itemRowsMatched} of ${prices.itemRows} item rows matched');
  if (prices.unmatched.isNotEmpty) {
    _log('  no match for ${prices.unmatched.length} names: ${prices.unmatched.keys.join('; ')}');
  }
  if (prices.newLocations.isNotEmpty) {
    _log('  places only UEX names: ${prices.newLocations.map((l) => l.name).join(', ')}');
  }

  draft.images.addAll(seed.images.where((i) => known[i.entityKind]?.contains(i.entityId) ?? false));

  final onlinePath = '$out/$kOnlineDbName';
  final List<ChunkDraft> chunks;
  final DateTime textsAt;
  if (texts || !File(onlinePath).existsSync()) {
    _log('articles and star systems...');
    final client = StarCitizenWikiClient(cacheDir: cache == null ? null : Directory(cache), fields: fields);
    try {
      final systems = [for (final s in await client.fetchStarSystems()) parseStarSystem(s, fields: fields)];
      final entries = await client.fetchGalactapedia();
      chunks = buildOnlineChunks(CorpusDraft(
        locations: [for (final s in systems) if (gameLocationIds.contains(s.id)) s],
        chunks: [for (final e in entries) ?parseGalactapediaEntry(e, fields: fields)],
      ));
      _log('  ${chunks.length} texts (${entries.length} articles, ${systems.length} systems fetched)');
    } finally {
      client.close();
    }
    textsAt = DateTime.now().toUtc();
  } else {
    final last = readOnlineTexts(onlinePath);
    chunks = last.chunks;
    textsAt = last.textsAt;
    _log('texts: ${chunks.length} carried over from the last online half (fetched $textsAt)');
  }

  enforceCorpusIntegrity(draft, chunks: chunks);
  _log('integrity: every reference resolves');
  _logUnreadable(fields);
  draft.locations.removeWhere((l) => gameLocationIds.contains(l.id));
  // The hand-written place lines travel with the prices, so a fix reaches
  // installed apps without a release. A guide the app couldn't read stops
  // the build here.
  final guide = File('assets/game/data/sc_places.json').readAsStringSync();
  PlaceGuide.fromJson(guide);

  _write('$out/normalized-online.json', {
    PlaceGuide.metaKey: jsonEncode(jsonDecode(guide)),
    'corpusVersion': kCorpusVersion,
    'part': 'online',
    'gameVersion': game.gameVersion,
    'builtAt': DateTime.now().toUtc().toIso8601String(),
    'textsAt': textsAt.toIso8601String(),
    'pricesAt': ?prices.newestPrice?.toIso8601String(),
    'itemRows': prices.itemRows,
    'itemRowsMatched': prices.itemRowsMatched,
    'badPrices': prices.badPrices,
    'unmatched': prices.unmatched,
    'unplacedShops': prices.unplacedShops,
    'fields': fields.toJson(),
    ...onlinePartJson(draft, chunks),
  });
}
