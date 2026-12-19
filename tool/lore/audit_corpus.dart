/// Where the lore corpus is missing data or can't be understood — the
/// standing answer to "why did A.V.A say it doesn't know?". Reads the stage-1
/// output (`normalized-game.json` and `normalized-online.json`, the exact rows stage 2 inserts) and prints:
///
/// - **Coverage**: per stat ([LoreAttribute] with measures) and entity kind,
///   how many entities an answer would actually have a value for — decided
///   by [LoreAttribute.format], the same call answers make.
/// - **Resolution**: every entity's spoken forms (full name, code-free name,
///   series word) run through the real [EntityIndex]; a form that doesn't
///   resolve to the entity (or a group containing it) is a pilot who can't
///   ask about it.
/// - **Aliases**: groups built, aliases dropped as ambiguous across kinds,
///   and full-name ties (one name, several ids).
/// - **Listings**: entities with no shop listing, ores with no mine site.
///
///   dart run tool/lore/audit_corpus.dart [build folder]
///
/// Report only: it never fails. Re-run after every corpus refresh and read
/// the deltas (`docs/lore-corpus-sources.md`, "Auditing the corpus").
library;

import 'dart:convert';
import 'dart:io';

import 'package:ava/game/data/db/database.dart' show EntityName;
import 'package:ava/game/data/lore/entity_index.dart';
import 'package:ava/game/data/lore/ingest/corpus_manifest.dart' show kCosmeticItemKindNames;
import 'package:ava/game/domain/lore/lore_entities.dart';

const _defaultDir = 'build/corpus';
const _kinds = ['item', 'ship', 'commodity', 'location', 'blueprint'];
const _examples = 8;
const _plural = {
  'item': 'items',
  'ship': 'ships',
  'commodity': 'commodities',
  'location': 'locations',
  'blueprint': 'blueprints with a name of their own',
};

void _out(String line) => stdout.writeln(line);

void main(List<String> args) {
  final path = args.isEmpty ? _defaultDir : args.first;
  final halves = [
    for (final part in const ['game', 'online'])
      if (File('$path/normalized-$part.json') case final f when f.existsSync())
        jsonDecode(f.readAsStringSync()) as Map<String, dynamic>,
  ];
  if (halves.length != 2) {
    stderr.writeln('$path needs both normalized-game.json and normalized-online.json: '
        'run tool/lore/refresh_corpus.ps1 first.');
    exit(2);
  }
  final corpus = halves.first;
  List<Map<String, dynamic>> rows(String key) =>
      [for (final half in halves) ...((half[key] as List?) ?? const []).cast<Map<String, dynamic>>()];

  // EntityName.weight, as UniverseDatabase.allEntityNames counts it.
  final weight = <String, int>{};
  for (final (key, field) in [
    ('shopInventory', 'itemId'),
    ('shipLoadouts', 'itemId'),
    ('attributes', 'entityId'),
  ]) {
    for (final r in rows(key)) {
      weight.update(r[field] as String, (n) => n + 1, ifAbsent: () => 1);
    }
  }
  EntityName named(Map<String, dynamic> r, String kind) => EntityName(
      id: r['id'] as String,
      name: r['name'] as String,
      nameNorm: r['nameNorm'] as String,
      kind: kind,
      family: r['family'] as String?,
      weight: weight[r['id']] ?? 0,
      // As UniverseDatabase.allEntityNames: a cosmetic colour variant is
      // exact-match only.
      fuzzy: r['baseVariant'] != false || !kCosmeticItemKindNames.contains(r['kind']));
  final entities = <EntityName>[
    for (final (key, kind) in [
      ('items', 'item'),
      ('ships', 'ship'),
      ('commodities', 'commodity'),
      ('locations', 'location'),
    ])
      for (final r in rows(key))
        // An unlisted ship part is simulator data, not a name.
        if (r['listed'] != false) named(r, kind),
    // A blueprint for an item we have is reached through that item.
    for (final r in rows('blueprints'))
      if (r['outputItemId'] == null) named(r, 'blueprint'),
  ];
  final totals = {for (final k in _kinds) k: entities.where((e) => e.kind == k).length};
  _out('Corpus: $path (corpus v${corpus['corpusVersion']}, game ${corpus['gameVersion']}, '
      'built ${corpus['builtAt']})');
  _out('Entities: ${[for (final k in _kinds) '${totals[k]} ${_plural[k]}'].join(', ')}\n');

  final unlisted = {
    for (final r in rows('items'))
      if (r['listed'] == false) r['id'],
  };
  _coverage([
    for (final a in rows('attributes'))
      if (a['entityKind'] != 'item' || !unlisted.contains(a['entityId'])) a,
  ], totals);
  final index = EntityIndex.build(entities);
  _resolution(index, entities);
  _aliases(index, entities);
  _listings(rows('shopInventory'), rows('mineableSites'), rows('attributes'), entities);
  _locationTree(rows('locations'), rows('mineableSites'), rows('shops'), index);
  _images(rows('images'), entities);
  _blueprints(rows('blueprints'), rows('blueprintIngredients'), rows('blueprintDrops'),
      rows('missions'));
  _itemsAndPorts(rows('items'), rows('ports'), rows('attributes'));
}

/// "Closest spots" answers walk each place's parents: a moon or station
/// parented straight to its system can only ever be "somewhere in Stanton".
void _locationTree(List<Map<String, dynamic>> locations, List<Map<String, dynamic>> sites,
    List<Map<String, dynamic>> shops, EntityIndex index) {
  _out('\n== Location tree (what "closest spots" answers can compare)');
  final byId = {for (final l in locations) l['id'] as String: l};
  bool isSystem(String? id) => id != null && byId[id]?['kind'] == 'system';
  final byKind = <String, List<Map<String, dynamic>>>{};
  for (final l in locations) {
    (byKind[l['kind'] as String] ??= []).add(l);
  }
  for (final kind in (byKind.keys.toList()..sort())) {
    if (kind == 'system') continue;
    final all = byKind[kind]!;
    final flat = all.where((l) => isSystem(l['parentId'] as String?)).toList();
    final orphans = all.where((l) => l['parentId'] == null).toList();
    _out('   ${kind.padRight(18)} ${all.length.toString().padLeft(4)}   under the system only: '
        '${flat.length}${orphans.isEmpty ? '' : ', no parent: ${orphans.length}'}');
  }
  // Moons and stations should hang under a body; list the ones that don't.
  final shouldNest = [
    for (final l in locations)
      if ((l['kind'] == 'moon' || l['kind'] == 'station' || l['kind'] == 'landingzone') &&
          isSystem(l['parentId'] as String?))
        l['name'] as String,
  ]..sort();
  if (shouldNest.isNotEmpty) {
    _out('   moons/stations/cities under a system, not a body (${shouldNest.length}): '
        '${shouldNest.take(_examples * 2).join(', ')}${shouldNest.length > _examples * 2 ? ', …' : ''}');
  }
  final placeIds = {
    for (final s in sites) s['locationId'] as String,
    for (final s in shops) ?s['locationId'] as String?,
  };
  final unspoken = [
    for (final id in placeIds)
      if (byId[id] case final l?)
        if (!index.resolve(l['nameNorm'] as String).any((h) => h.ref.kind == EntityKind.location && h.ref.id == id))
          l['name'] as String,
  ]..sort();
  _out('   places with sites or terminals whose name does not resolve to them: ${unspoken.length}'
      '${unspoken.isEmpty ? '' : ' (${unspoken.take(_examples).join(', ')}${unspoken.length > _examples ? ', …' : ''})'}');
}

void _coverage(List<Map<String, dynamic>> attributes, Map<String, int> totals) {
  final values = <(String, String), Map<Measure, MeasureValue>>{};
  for (final a in attributes) {
    final measure = Measure.values.byName(a['measure'] as String);
    values.putIfAbsent((a['entityKind'] as String, a['entityId'] as String), () => {})[measure] =
        MeasureValue.stored((a['number'] as num?)?.toDouble(), a['text'] as String?);
  }
  _out('== Coverage: entities an answer has a value for / entities of that kind');
  _out('   ${'stat'.padRight(24)}${[for (final k in _kinds.take(3)) k.padRight(18)].join()}');
  for (final attr in LoreAttribute.values.where((a) => a.measures.isNotEmpty)) {
    final cells = <String>[];
    var any = false;
    for (final kind in _kinds.take(3)) {
      final n = values.entries
          .where((e) => e.key.$1 == kind && attr.format(e.value) != null)
          .length;
      any |= n > 0;
      final total = totals[kind]!;
      cells.add((n == 0 ? '-' : '$n/$total ${(100 * n / total).round()}%').padRight(18));
    }
    _out('   ${attr.name.padRight(24)}${cells.join()}${any ? '' : '  <- no data at all'}');
  }
  _out('');
}

/// Whether [hit] answers for [e]: it is [e], a group containing it, or its
/// item type family ("ballistic gatling" -> every ballistic gatling).
bool _covers(EntityIndex index, EntityHit hit, EntityName e) =>
    hit.ref.id == e.id ||
    index.groupMembers(hit.ref.id).contains(e.id) ||
    (e.family != null && hit.ref.id == familyTypeKey(e.family!));

void _resolution(EntityIndex index, List<EntityName> entities) {
  _out('== Resolution: spoken forms that do not resolve to their entity');
  final firstWordShips = <String, int>{};
  for (final e in entities.where((e) => e.kind == 'ship')) {
    final core = spokenCore(e);
    if (core.isNotEmpty) firstWordShips.update(core.first, (n) => n + 1, ifAbsent: () => 1);
  }
  final byId = {for (final e in entities) (e.kind, e.id): e};
  for (final kind in _kinds) {
    final forms = <String, ({int checked, List<String> missed, List<String> named})>{};
    void check(String form, String text, EntityName e) {
      final hit = index.resolve(text).firstOrNull;
      final f = forms[form] ?? (checked: 0, missed: <String>[], named: <String>[]);
      if (hit == null || !_covers(index, hit, e)) {
        final line = '"$text" -> ${hit?.ref.name ?? 'nothing'} (${e.name})';
        // By design, not a miss: another entity's real name is exactly these
        // words ("gladius" -> the base Gladius, "centurion" -> the item, not
        // the ship), the entity shares its full name with another id, or the
        // words are stat vocabulary ("hull"), which is never a name.
        final other = hit == null ? null : byId[(hit.ref.kind.name, hit.ref.id)];
        final byDesign = (other != null && (other.nameNorm == text || other.nameNorm == e.nameNorm)) ||
            text.split(' ').every(kAttributeWords.contains);
        (byDesign ? f.named : f.missed).add(line);
      }
      forms[form] = (checked: f.checked + 1, missed: f.missed, named: f.named);
    }

    final ofKind = entities.where((e) => e.kind == kind).toList();
    final sameName = <String, int>{};
    for (final e in ofKind) {
      sameName.update(e.nameNorm, (n) => n + 1, ifAbsent: () => 1);
    }
    for (final e in ofKind) {
      // A full-name tie can only ever resolve to one of its ids — reported
      // under Aliases, not as a miss here.
      if (sameName[e.nameNorm] == 1) check('full name', e.nameNorm, e);
      if (kind != 'item' && kind != 'ship') continue;
      final core = spokenCore(e);
      if (core.isNotEmpty && core.join(' ') != e.nameNorm) check('code-free name', core.join(' '), e);
      if (kind == 'ship' && core.length > 1 && (firstWordShips[core.first] ?? 0) > 1) {
        check('series word', core.first, e);
      }
    }
    for (final entry in forms.entries) {
      final (:checked, :missed, :named) = entry.value;
      _out('   $kind ${entry.key}: ${checked - missed.length - named.length}/$checked resolve'
          '${named.isEmpty ? '' : ', ${named.length} by design'}'
          '${missed.isEmpty ? '' : ', ${missed.length} miss'}');
      for (final m in missed.take(_examples)) {
        _out('      miss: $m');
      }
      for (final m in named.take(missed.isEmpty ? _examples : 3)) {
        _out('      by design: $m');
      }
    }
  }
  _out('');
}

void _aliases(EntityIndex index, List<EntityName> entities) {
  _out('== Aliases');
  final summary = index.aliasSummary;
  _out('   groups: ${summary.groups} (e.g. ${summary.groupExamples.take(_examples).join(', ')})');
  _out('   dropped as ambiguous across kinds: ${summary.crossKind.length}'
      '${summary.crossKind.isEmpty ? '' : ' (${summary.crossKind.take(_examples).join(', ')})'}');
  final byName = <String, List<EntityName>>{};
  for (final e in entities) {
    byName.putIfAbsent(e.nameNorm, () => []).add(e);
  }
  final ties = byName.values.where((v) => v.length > 1).toList();
  _out('   full-name ties (one name, several ids — resolves to one of them): ${ties.length}'
      '${ties.isEmpty ? '' : ', e.g. ${ties.take(_examples).map((t) => '"${t.first.name}" x${t.length}').join(', ')}'}');
  _out('');
}

void _listings(List<Map<String, dynamic>> inventory, List<Map<String, dynamic>> sites,
    List<Map<String, dynamic>> attributes, List<EntityName> entities) {
  _out('== Listings');
  final listed = {for (final r in inventory) r['itemId'] as String};
  for (final kind in ['item', 'ship', 'commodity']) {
    final ofKind = entities.where((e) => e.kind == kind).toList();
    final n = ofKind.where((e) => listed.contains(e.id)).length;
    _out('   ${_plural[kind]} with a shop listing: $n/${ofKind.length}');
  }
  final withSites = {for (final s in sites) s['commodityId'] as String};
  final mined = {
    for (final a in attributes)
      if (a['entityKind'] == 'commodity' &&
          (a['measure'] == 'miningInstability' || a['measure'] == 'scannerSignal'))
        a['entityId'] as String,
  };
  final names = {for (final e in entities.where((e) => e.kind == 'commodity')) e.id: e.name};
  final noSite = mined.where((id) => !withSites.contains(id)).map((id) => names[id] ?? id).toList()
    ..sort();
  _out('   commodities with mine sites: ${withSites.length}; '
      'with mining stats but no mine site: ${noSite.length}'
      '${noSite.isEmpty ? '' : ' (${noSite.join(', ')})'}');
  // How each is got: Strata's ship/ROC/hand (with yields), the wiki's hand,
  // ROC, plants and remains.
  final byMethod = <String, ({int sites, Set<String> commodities})>{};
  for (final s in sites) {
    final m = s['method'] as String;
    final kept = byMethod[m] ?? (sites: 0, commodities: <String>{});
    byMethod[m] = (sites: kept.sites + 1, commodities: kept.commodities..add(s['commodityId'] as String));
  }
  _out('   sites by method: ${[
    for (final e in byMethod.entries) '${e.key} ${e.value.sites} (${e.value.commodities.length} commodities)',
  ].join(', ')}; with a yield: ${sites.where((s) => s['yieldPercent'] != null).length}');
  final minerals = entities
      .where((e) => e.kind == 'commodity' && RegExp(r'\((?:ore|raw)\)$', caseSensitive: false).hasMatch(e.name))
      .map((e) => e.name.replaceFirst(RegExp(r'\s*\((?:ore|raw)\)$', caseSensitive: false), ''))
      .toSet();
  final unmined = [
    for (final e in entities.where((e) => e.kind == 'commodity'))
      if (minerals.contains(e.name) && !withSites.contains(e.id) && !mined.contains(e.id)) e.name,
  ]..sort();
  _out('   ores (have an "(Ore)"/"(Raw)" form) with no mining data at all: ${unmined.length}'
      '${unmined.isEmpty ? '' : ' (${unmined.join(', ')})'}');
}

/// Which entities have a picture link (`EntityImages`): coverage per kind,
/// and the most-referenced ones without one.
void _images(List<Map<String, dynamic>> images, List<EntityName> entities) {
  _out('\n== Images (links only, never fetched by the app)');
  final linked = {for (final i in images) '${i['entityKind']}:${i['entityId']}'};
  for (final kind in const ['ship', 'item', 'commodity']) {
    final all = entities.where((e) => e.kind == kind).toList();
    final missing = all.where((e) => !linked.contains('$kind:${e.id}')).toList()
      ..sort((a, b) => b.weight.compareTo(a.weight));
    final pct = all.isEmpty ? 0 : (100 * (all.length - missing.length) / all.length).round();
    _out('   ${_plural[kind]!.padRight(12)} ${all.length - missing.length}/${all.length} ($pct%)'
        '${missing.isEmpty ? '' : '   without, most referenced: '
            '${missing.take(5).map((e) => e.name).join(', ')}'}');
  }
}

/// Blueprint coverage: how many craft an item we know (and answer through
/// it), how many a pilot starts with, and how many nothing is known to
/// award — those answers can only say "isn't known to drop".
void _blueprints(List<Map<String, dynamic>> blueprints, List<Map<String, dynamic>> ingredients,
    List<Map<String, dynamic>> drops, List<Map<String, dynamic>> missions) {
  _out('\n== Blueprints');
  final joined = blueprints.where((b) => b['outputItemId'] != null).length;
  final byDefault = {for (final b in blueprints) if (b['defaultAvailable'] == true) b['id']};
  final dropsPer = <String, int>{};
  for (final d in drops) {
    dropsPer.update(d['blueprintId'] as String, (n) => n + 1, ifAbsent: () => 1);
  }
  final unawarded = [
    for (final b in blueprints)
      if (!byDefault.contains(b['id']) && !dropsPer.containsKey(b['id'])) b['name'] as String,
  ];
  final withIngredients = {for (final i in ingredients) i['blueprintId']}.length;
  final counts = dropsPer.values.toList()..sort();
  _out('   ${blueprints.length} blueprints: $joined craft an item we know, '
      '${blueprints.length - joined} have a name of their own; ${byDefault.length} from the start');
  _out('   ${missions.length} missions award ${dropsPer.length} of them '
      '(${drops.length} drops; per blueprint median '
      '${counts.isEmpty ? 0 : counts[counts.length ~/ 2]}, max ${counts.isEmpty ? 0 : counts.last})');
  _out('   $withIngredients list ingredients');
  _out('   ${unawarded.length} neither start with a pilot nor drop from a known mission'
      '${unawarded.isEmpty ? '' : ': ${unawarded.take(_examples).join(', ')}'
          '${unawarded.length > _examples ? ', …' : ''}'}');
}

/// "12/68": items of [kind] with any of [measures].
String _shareAny(List<Map<String, dynamic>> items, Map<String, Set<String>> measuresOf, String kind,
    Set<String> measures) {
  final ofKind = [for (final i in items) if (i['kind'] == kind) i['id'] as String];
  final have = ofKind.where((id) => measuresOf[id]?.any(measures.contains) ?? false).length;
  return '$have/${ofKind.length}';
}

/// What the full item list and the ports hold: items per kind, simulator-only
/// parts, the ports a loadout editor draws (ships', ship parts', personal
/// gear's), personal gear stats, and whether the parts the simulator needs
/// are there on every ship.
void _itemsAndPorts(List<Map<String, dynamic>> items, List<Map<String, dynamic>> ports,
    List<Map<String, dynamic>> attributes) {
  _out('\n== Items and ports');
  final byKind = <String, int>{};
  var unlisted = 0;
  var variants = 0;
  for (final i in items) {
    if (i['listed'] == false) {
      unlisted++;
      continue;
    }
    byKind.update(i['kind'] as String, (n) => n + 1, ifAbsent: () => 1);
    if (i['baseVariant'] == false) variants++;
  }
  final kinds = byKind.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  _out('   ${items.length - unlisted} items ($variants colour/edition variants), '
      '$unlisted unlisted ship parts kept for the simulator');
  _out('   by kind: ${kinds.map((e) => '${e.key} ${e.value}').join(', ')}');

  final measuresOf = <String, Set<String>>{};
  for (final a in attributes) {
    if (a['entityKind'] == 'item') {
      (measuresOf[a['entityId'] as String] ??= {}).add(a['measure'] as String);
    }
  }
  String share(String kind, String measure) {
    final ofKind = [for (final i in items) if (i['kind'] == kind) i['id'] as String];
    final have = ofKind.where((id) => measuresOf[id]?.contains(measure) ?? false).length;
    return '$have/${ofKind.length}';
  }

  _out('   stats: fpsWeapon dps ${share('fpsWeapon', 'dps')}, armor temperature '
      '${share('armor', 'temperatureMin')}, power draw: coolers ${share('cooler', 'powerDraw')}, '
      'shields ${share('shield', 'powerDraw')}, quantum drives ${share('quantumDrive', 'powerDraw')}, '
      'guns ${share('weaponGun', 'powerDraw')}, other ship parts ${share('component', 'powerDraw')}');

  // Personal gear: what a loadout's stats read.
  _out('   gear: armor damage reduction ${share('armor', 'damageReduction')}, g-force '
      '${share('armor', 'gforceResistance')}, radiation ${share('armor', 'radiationCapacity')}, '
      'pockets ${share('armor', 'carryCapacity')}; fpsWeapon spread ${share('fpsWeapon', 'spreadMin')}, '
      'projectile speed ${share('fpsWeapon', 'projectileSpeed')}, falloff ${share('fpsWeapon', 'falloffStart')}; '
      'attachments with a modifier or zoom '
      '${_shareAny(items, measuresOf, 'attachment', const {'recoilMultiplier', 'spreadMinMultiplier', 'damageMultiplier', 'fireRateMultiplier', 'projectileSpeedMultiplier', 'zoom', 'ammoCapacity'})}');

  final kindOf = {for (final i in items) i['id'] as String: i['kind'] as String};
  final shipPorts = <String, List<Map<String, dynamic>>>{};
  var partPorts = 0;
  final gearPorts = <String, int>{};
  for (final p in ports) {
    if (p['ownerKind'] == 'ship') {
      (shipPorts[p['ownerId'] as String] ??= []).add(p);
    } else {
      final kind = kindOf[p['ownerId']];
      if (kind == 'armor' || kind == 'fpsWeapon') {
        gearPorts.update(kind!, (n) => n + 1, ifAbsent: () => 1);
      } else {
        partPorts++;
      }
    }
  }
  final counts = [for (final l in shipPorts.values) l.length]..sort();
  _out('   ports: ${shipPorts.values.fold(0, (n, l) => n + l.length)} on ${shipPorts.length} ships '
      '(median ${counts.isEmpty ? 0 : counts[counts.length ~/ 2]}, max ${counts.isEmpty ? 0 : counts.last}), '
      '$partPorts on ship parts, ${gearPorts['armor'] ?? 0} on armor, ${gearPorts['fpsWeapon'] ?? 0} on '
      'personal weapons');

  // What the simulator can't do without: a ship with a power plant port
  // whose stock is missing.
  const needed = ['Power Plants', 'Coolers', 'Shields', 'Quantum Drives'];
  for (final category in needed) {
    final ships = [
      for (final MapEntry(key: ship, value: list) in shipPorts.entries)
        if (list.any((p) => p['category'] == category)) ship,
    ];
    final empty = [
      for (final ship in ships)
        if (shipPorts[ship]!.any((p) => p['category'] == category && p['stockItemId'] == null)) ship,
    ];
    _out('   $category: ${ships.length} ships have the port, ${empty.length} ship with one empty'
        '${empty.isEmpty ? '' : ' (e.g. ${empty.take(_examples).join(', ')})'}');
  }
}
