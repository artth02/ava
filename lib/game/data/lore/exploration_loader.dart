/// Builds the [ExplorationIndex] from the corpus: every listable thing
/// (items, ships, commodities, blueprints, places, missions, terminals,
/// manufacturers) with its facets and sort values, and the phrases a list
/// question can filter them by. Loaded once, on the first list question.
library;

import 'dart:math' as math;

import '../../../core/text/normalize.dart';
import '../../domain/lore/exploration.dart';
import '../../domain/lore/lore_entities.dart';
import '../db/database.dart';
import 'template_lore_synthesizer.dart' show itemTypeNoun;

/// The stat each item API type is listed by, strongest first.
const kItemKeyMeasure = {
  'WeaponGun': 'dps',
  'WeaponPersonal': 'dps',
  'Missile': 'missileDamage',
  'Shield': 'shieldHp',
  'PowerPlant': 'powerOutput',
  'Cooler': 'coolingRate',
  'QuantumDrive': 'quantumSpeed',
};

/// The same for a blueprint's output type.
const kBlueprintKeyMeasure = {
  'Weapon Gun': 'dps',
  'FPS Weapon': 'dps',
  'Shield': 'shieldHp',
  'Power Plant': 'powerOutput',
  'Cooler': 'coolingRate',
  'Quantum Drive': 'quantumSpeed',
};

/// A blueprint output type as an answer says it (singular).
String blueprintTypeNoun(String outputType) => switch (outputType) {
      'Helmet (Armor)' => 'helmet',
      'Torso (Armor)' => 'torso armor',
      'Legs (Armor)' => 'leg armor',
      'Arms (Armor)' => 'arm armor',
      'Backpack (Armor)' => 'backpack',
      'Undersuit (Armor)' => 'undersuit',
      'FPS Weapon' => 'FPS weapon',
      'Weapon Gun' => 'ship weapon',
      'Weapon Mining' => 'mining laser',
      'Weapon Attachment' => 'weapon attachment',
      'Mining Modifier' => 'mining module',
      'Salvage Modifier' => 'salvage module',
      _ => outputType.toLowerCase(),
    };

/// A location kind as an answer says it (singular).
String locationKindNoun(String kind) => switch (kind) {
      'lagrange' || 'lagrange_field' => 'Lagrange point',
      'asteroid_belt' || 'asteroid_cluster' || 'cluster' || 'ring' => 'asteroid field',
      'landingzone' => 'landing zone',
      'system' => 'star system',
      'hathor' => 'cave',
      _ => kind.replaceAll('_', ' '),
    };

/// Phrases that name a mining or gathering method.
const _methodPhrases = {
  'by hand': SiteMethod.hand, 'hand mining': SiteMethod.hand, 'hand': SiteMethod.hand,
  'roc': SiteMethod.roc, 'ground vehicle': SiteMethod.roc, 'by roc': SiteMethod.roc,
  'by ship': SiteMethod.ship, 'ship mining': SiteMethod.ship,
  'harvest': SiteMethod.harvest, 'harvesting': SiteMethod.harvest,
};

/// Phrases that mean the blueprints a pilot starts with.
const _startPhrases = [
  'start with', 'starting', 'start', 'default', 'by default', 'from the start', 'begin with',
  'beginning', 'free', 'unlocked',
];

/// Item types whose family sub type is a line pilots name ("laser
/// repeater", "sniper rifle", "mining laser").
const _familyTypes = {
  'WeaponGun', 'WeaponPersonal', 'Missile', 'WeaponMining', 'MiningModifier', 'MissileLauncher',
  'WeaponAttachment', 'Turret',
};

/// "LaserRepeater" -> "laser repeater".
String _camelWords(String s) => s
    .replaceAllMapped(RegExp(r'(?<=[a-z])(?=[A-Z])'), (_) => ' ')
    .replaceAll('_', ' ')
    .toLowerCase();

/// Item kinds whose non-base variants are colours of one thing.
const _colourVariantKinds = {'flair', 'clothing', 'armor'};

/// Makers whose names aren't a brand anyone says.
const _notMakers = {'unknown', 'consumable', '987'};

/// Everyday names for ship roles ("freighter" means the "freight" roles).
const _roleSynonyms = {
  'freighter': 'freight', 'hauler': 'freight', 'miner': 'mining', 'racer': 'racing',
  'salvager': 'salvage', 'explorer': 'exploration',
  'cargo ship': 'freight', 'cargo hauler': 'freight',
};

Future<ExplorationIndex> loadExplorationIndex(UniverseDatabase db) async {
  final labels = <(ListFacet, String), String>{};
  final terms = <ListTerm>[];
  void term(ListKind kind, String phrase, ListFacet facet, Set<String> values, String label) {
    final p = singularWords(normalizeName(phrase));
    if (p.isEmpty || values.isEmpty) return;
    terms.add(ListTerm(kind, p, FacetValue(facet, values, label)));
  }

  // ---- places: every place a thing is at, and the ones it's under --------
  final locations = await db.allLocations();
  final locationById = {for (final l in locations) l.id: l};
  final placesCache = <String, Set<String>>{};
  Set<String> placesOf(String? id) {
    if (id == null) return const {};
    return placesCache[id] ??= () {
      final out = <String>{};
      String? at = id;
      while (at != null && out.add(at)) {
        at = locationById[at]?.parentId;
      }
      return out;
    }();
  }

  for (final l in locations) {
    labels[(ListFacet.place, l.id)] = l.name;
    labels[(ListFacet.soldAt, l.id)] = l.name;
    labels[(ListFacet.boughtAt, l.id)] = l.name;
  }

  // ---- stats ----------------------------------------------------------------
  final numbers = <(String, String), Map<String, double>>{};
  for (final a in await db.select(db.entityAttributes).get()) {
    var key = a.measure;
    var v = a.numValue;
    if (key == Measure.rarity.name) {
      final rank = kRarityOrder.indexOf((a.textValue ?? '').toLowerCase());
      (key, v) = (kSortRarity, rank < 0 ? null : rank + 1.0);
    }
    if (v != null) (numbers[(a.entityKind, a.entityId)] ??= {})[key] = v;
  }

  // ---- makers -----------------------------------------------------------------
  final makers = {for (final m in await db.select(db.manufacturers).get()) m.id: m.name};
  makers.forEach((id, name) => labels[(ListFacet.maker, id)] = name);
  final firstWords = <String, int>{};
  for (final name in makers.values) {
    final first = normalizeName(name).split(' ').first;
    firstWords[first] = (firstWords[first] ?? 0) + 1;
  }
  /// Every way a pilot names a maker: its full name, its first word when no
  /// other maker shares it, its code ("RSI", "MISC", "DRAK").
  List<String> makerPhrases(String id) {
    final name = makers[id]!;
    final norm = normalizeName(name);
    if (_notMakers.contains(norm)) return const [];
    final words = norm.split(' ');
    return [
      norm,
      if (words.length > 1 && words.first.length >= 4 && firstWords[words.first] == 1) words.first,
      if (RegExp(r'^[A-Za-z]{3,5}$').hasMatch(id)) id.toLowerCase(),
    ];
  }

  // ---- terminals: where each thing is sold and bought ------------------------
  final shops = await db.select(db.shops).get();
  final shopPlaces = {for (final s in shops) s.id: placesOf(s.locationId)};
  final soldAt = <String, Set<String>>{};
  final boughtAt = <String, Set<String>>{};
  final bestSell = <String, double>{};
  final bestBuy = <String, double>{};
  final bestRent = <String, double>{};
  for (final i in await db.select(db.shopInventory).get()) {
    for (final (price, best) in [(i.priceBuy, bestBuy), (i.priceRent, bestRent)]) {
      if (price != null && price > 0) best[i.itemId] = math.min(best[i.itemId] ?? price, price);
    }
    final places = shopPlaces[i.shopId] ?? const {};
    if (i.priceBuy != null || i.priceRent != null) (soldAt[i.itemId] ??= {}).addAll(places);
    final sell = i.priceSell;
    if (sell != null && sell > 0) {
      (boughtAt[i.itemId] ??= {}).addAll(places);
      bestSell[i.itemId] = math.max(bestSell[i.itemId] ?? 0, sell);
    }
  }

  Map<String, double> pricesOf(String id) => {
        kSortBuyPrice: ?bestBuy[id],
        kSortRentPrice: ?bestRent[id],
        kSortSellPrice: ?bestSell[id],
      };

  // ---- items ------------------------------------------------------------------
  final allItems = await db.select(db.items).get();
  final itemById = {for (final i in allItems) i.id: i};
  final items = <Explorable>[];
  final itemMakers = <String>{};
  final itemTypes = <String>{};
  for (final i in allItems) {
    // Named things only, and one colour of a piece of armor or clothing,
    // one edition of a weapon (Scalpel "Permafrost"). The API also calls a
    // weapon's other sizes "variants": those stay, and so does every paint.
    final edition = RegExp('["“”]').hasMatch(i.name);
    if (!i.listed || (!i.baseVariant && (_colourVariantKinds.contains(i.kind) || edition))) continue;
    itemTypes.add(i.type);
    labels[(ListFacet.type, i.type)] = itemTypeNoun(i.type);
    if (i.size != null) labels[(ListFacet.size, '${i.size}')] = 'size ${i.size}';
    if (i.grade != null) labels[(ListFacet.grade, i.grade!)] = 'grade ${i.grade}';
    if (i.manufacturerId != null) itemMakers.add(i.manufacturerId!);
    items.add(Explorable(
      kind: ListKind.item,
      id: i.id,
      name: i.name,
      grade: i.grade,
      facets: {
        ListFacet.type: {i.type},
        ListFacet.member: {i.id},
        ListFacet.family: {i.family},
        if (i.size != null) ListFacet.size: {'${i.size}'},
        if (i.grade != null) ListFacet.grade: {i.grade!},
        if (i.manufacturerId != null) ListFacet.maker: {i.manufacturerId!},
        ListFacet.soldAt: ?soldAt[i.id],
      },
      sort: {...?numbers[(EntityKind.item.name, i.id)], ...pricesOf(i.id)},
    ));
  }
  for (final c in kListCategories) {
    final types = {for (final t in itemTypes) if (c.takesItemType(t)) t};
    for (final n in c.nouns) {
      term(ListKind.item, n, ListFacet.type, types, c.label);
    }
  }
  for (final id in itemMakers) {
    for (final p in makerPhrases(id)) {
      term(ListKind.item, p, ListFacet.maker, {id}, makers[id]!);
    }
  }
  // A weapon's line by what it is ("laser repeaters", "ballistic cannons"):
  // every maker's family of that sub type.
  final familiesBySubType = <String, Set<String>>{};
  for (final i in items) {
    final family = i.facets[ListFacet.family]!.single;
    final parts = family.split(':');
    if (parts.length != 3 || !_familyTypes.contains(parts[1]) || parts[2] == 'UNDEFINED') continue;
    (familiesBySubType[_camelWords(parts[2])] ??= {}).add(family);
  }
  familiesBySubType.forEach((phrase, families) {
    final label = phrase.endsWith('s') ? phrase : '${phrase}s';
    term(ListKind.item, phrase, ListFacet.family, families, label);
    term(ListKind.blueprint, phrase, ListFacet.family, families, phrase);
  });

  // ---- ships ------------------------------------------------------------------
  final ships = <Explorable>[];
  final shipMakers = <String>{};
  final roles = <String, Set<String>>{}; // normalized role part -> itself
  for (final s in await db.select(db.ships).get()) {
    final parts = {
      for (final p in s.role.split('/'))
        if (normalizeName(p).isNotEmpty) normalizeName(p),
    };
    for (final p in parts) {
      roles[p] = {p};
      labels[(ListFacet.role, p)] = p;
    }
    if (s.manufacturerId != null) shipMakers.add(s.manufacturerId!);
    ships.add(Explorable(
      kind: ListKind.ship,
      id: s.id,
      name: s.name,
      facets: {
        ListFacet.member: {s.id},
        if (parts.isNotEmpty) ListFacet.role: parts,
        if (s.manufacturerId != null) ListFacet.maker: {s.manufacturerId!},
        ListFacet.soldAt: ?soldAt[s.id],
      },
      sort: {...?numbers[(EntityKind.ship.name, s.id)], ...pricesOf(s.id)},
    ));
  }
  // A kind noun is never a role: "Gun Ship" ends in "ship", and "Drake
  // ships" must mean every ship Drake makes.
  bool kindNoun(String phrase) => kListKindNouns.containsKey(singularWords(phrase));
  for (final role in roles.keys) {
    if (!kindNoun(role)) term(ListKind.ship, role, ListFacet.role, {role}, role);
  }
  // A role's last word covers every role ending in it ("fighter": light,
  // medium, heavy…), and its everyday names too.
  final byHead = <String, Set<String>>{};
  for (final role in roles.keys) {
    (byHead[role.split(' ').last] ??= {}).add(role);
  }
  byHead.forEach((head, set) {
    if (!kindNoun(head)) term(ListKind.ship, head, ListFacet.role, set, head);
  });
  _roleSynonyms.forEach((word, head) {
    if (byHead[head] case final set?) term(ListKind.ship, word, ListFacet.role, set, head);
  });
  for (final id in shipMakers) {
    for (final p in makerPhrases(id)) {
      term(ListKind.ship, p, ListFacet.maker, {id}, makers[id]!);
    }
  }

  // ---- commodities -------------------------------------------------------------
  final sites = await db.select(db.mineableSites).get();
  final sitePlaces = <String, Set<String>>{};
  final siteMethods = <String, Set<String>>{};
  final yieldIn = <String, Map<String, double>>{};
  for (final s in sites) {
    final places = placesOf(s.locationId);
    (sitePlaces[s.commodityId] ??= {}).addAll(places);
    (siteMethods[s.commodityId] ??= {}).add(s.method);
    final y = s.yieldPercent;
    if (y != null) {
      final best = yieldIn[s.commodityId] ??= {};
      for (final p in places) {
        best[yieldKey(p)] = math.max(best[yieldKey(p)] ?? 0, y);
      }
    }
  }
  final commodities = <Explorable>[];
  final commodityKinds = <String>{};
  for (final c in await db.select(db.commodities).get()) {
    commodityKinds.add(c.kind);
    labels[(ListFacet.type, c.kind)] = switch (c.kind) {
      'mineral' => 'ore',
      'harvestable' => 'plant',
      'trade' => 'trade good',
      _ => c.kind,
    };
    commodities.add(Explorable(
      kind: ListKind.commodity,
      id: c.id,
      name: c.name,
      facets: {
        ListFacet.type: {c.kind},
        ListFacet.member: {c.id},
        ListFacet.place: ?sitePlaces[c.id],
        ListFacet.method: ?siteMethods[c.id],
        ListFacet.soldAt: ?soldAt[c.id],
        ListFacet.boughtAt: ?boughtAt[c.id],
      },
      sort: {
        ...?numbers[(EntityKind.commodity.name, c.id)],
        ...?yieldIn[c.id],
        ...pricesOf(c.id),
      },
    ));
  }
  for (final c in kListCategories) {
    final kinds = {for (final k in c.commodityKinds) if (commodityKinds.contains(k)) k};
    for (final n in c.nouns) {
      term(ListKind.commodity, n, ListFacet.type, kinds, c.label);
    }
  }
  for (final m in SiteMethod.values) {
    labels[(ListFacet.method, m.name)] = switch (m) {
      SiteMethod.ship => 'by ship',
      SiteMethod.roc => 'by ROC',
      SiteMethod.hand => 'by hand',
      SiteMethod.harvest => 'harvested',
      SiteMethod.remains => 'from remains',
    };
  }
  _methodPhrases.forEach((p, m) =>
      term(ListKind.commodity, p, ListFacet.method, {m.name}, labels[(ListFacet.method, m.name)]!));

  // ---- missions and blueprints -----------------------------------------------
  final missions = await db.select(db.missions).get();
  final missionById = {for (final m in missions) m.id: m};
  final drops = await db.select(db.blueprintDrops).get();
  final dropsByBlueprint = <String, Set<String>>{};
  final blueprintsByMission = <String, Set<String>>{};
  for (final d in drops) {
    (dropsByBlueprint[d.blueprintId] ??= {}).add(d.missionId);
    (blueprintsByMission[d.missionId] ??= {}).add(d.blueprintId);
  }
  final ingredients = <String, Set<String>>{};
  for (final i in await db.select(db.blueprintIngredients).get()) {
    (ingredients[i.blueprintId] ??= {}).add(normalizeName(i.name));
  }
  final givers = <String>{};
  final blueprintTypes = <String>{};
  final blueprintMakers = <String>{};
  final blueprints = <Explorable>[];
  final blueprintRows = await db.select(db.blueprints).get();
  final blueprintType = {for (final b in blueprintRows) b.id: b.outputType};
  for (final b in blueprintRows) {
    final out = b.outputItemId == null ? null : itemById[b.outputItemId];
    final missionGivers = {
      for (final m in dropsByBlueprint[b.id] ?? const <String>{})
        ?missionById[m]?.giver,
    };
    givers.addAll(missionGivers);
    blueprintTypes.add(b.outputType);
    labels[(ListFacet.type, b.outputType)] = blueprintTypeNoun(b.outputType);
    if (out?.manufacturerId != null) blueprintMakers.add(out!.manufacturerId!);
    final grade = b.grade ?? out?.grade;
    blueprints.add(Explorable(
      kind: ListKind.blueprint,
      id: b.id,
      name: b.name,
      grade: grade,
      facets: {
        ListFacet.type: {b.outputType},
        if (out != null) ListFacet.member: {out.id},
        if (out != null) ListFacet.family: {out.family},
        if (out?.size != null) ListFacet.size: {'${out!.size}'},
        if (grade != null) ListFacet.grade: {grade},
        if (out?.manufacturerId != null) ListFacet.maker: {out!.manufacturerId!},
        if (missionGivers.isNotEmpty) ListFacet.giver: missionGivers,
        ListFacet.ingredient: ?ingredients[b.id],
        if (b.defaultAvailable) ListFacet.start: {'start'},
      },
      sort: out == null ? const {} : numbers[(EntityKind.item.name, out.id)] ?? const {},
    ));
  }
  labels[(ListFacet.start, 'start')] = 'you start with';
  for (final c in kListCategories) {
    final types = {for (final t in c.blueprintTypes) if (blueprintTypes.contains(t)) t};
    // "helmet blueprints", "FPS weapon blueprints": the category, singular.
    final label = c.blueprintTypes.length == 1
        ? blueprintTypeNoun(c.blueprintTypes.single)
        : c.label == 'clothes'
            ? 'clothing'
            : c.label.endsWith('s')
                ? c.label.substring(0, c.label.length - 1)
                : c.label;
    for (final n in c.nouns) {
      term(ListKind.blueprint, n, ListFacet.type, types, label);
      term(ListKind.mission, n, ListFacet.type, types, label);
    }
  }
  for (final p in _startPhrases) {
    term(ListKind.blueprint, p, ListFacet.start, {'start'}, 'you start with');
  }
  for (final id in blueprintMakers) {
    for (final p in makerPhrases(id)) {
      term(ListKind.blueprint, p, ListFacet.maker, {id}, makers[id]!);
    }
  }
  final giverFirstWords = <String, int>{};
  for (final g in givers) {
    final first = normalizeName(g).split(' ').first;
    giverFirstWords[first] = (giverFirstWords[first] ?? 0) + 1;
  }
  for (final g in givers) {
    labels[(ListFacet.giver, g)] = g;
    final norm = normalizeName(g);
    final first = norm.split(' ').first;
    for (final p in [norm, if (first != norm && first.length >= 4 && giverFirstWords[first] == 1) first]) {
      term(ListKind.blueprint, p, ListFacet.giver, {g}, g);
      term(ListKind.mission, p, ListFacet.giver, {g}, g);
    }
  }

  final missionList = [
    for (final m in missions)
      Explorable(
        kind: ListKind.mission,
        id: m.id,
        name: m.title,
        facets: {
          if (m.giver != null) ListFacet.giver: {m.giver!},
          ListFacet.illegal: {m.illegal ? 'illegal' : 'legal'},
          ListFacet.type: {
            for (final b in blueprintsByMission[m.id] ?? const <String>{})
              ?blueprintType[b],
          },
        },
        sort: {kSortBlueprints: (blueprintsByMission[m.id]?.length ?? 0).toDouble()},
      ),
  ];
  labels[(ListFacet.illegal, 'illegal')] = 'illegal';
  labels[(ListFacet.illegal, 'legal')] = 'legal';
  for (final p in ['illegal', 'unlawful', 'criminal']) {
    term(ListKind.mission, p, ListFacet.illegal, {'illegal'}, 'illegal');
  }
  for (final p in ['legal', 'lawful']) {
    term(ListKind.mission, p, ListFacet.illegal, {'legal'}, 'legal');
  }

  // ---- places -------------------------------------------------------------------
  final locationKinds = <String>{};
  final places = <Explorable>[];
  for (final l in locations) {
    locationKinds.add(l.kind);
    labels[(ListFacet.type, l.kind)] = locationKindNoun(l.kind);
    places.add(Explorable(
      kind: ListKind.location,
      id: l.id,
      name: l.name,
      facets: {
        ListFacet.type: {l.kind},
        ListFacet.member: {l.id},
        ListFacet.place: placesOf(l.parentId),
      },
    ));
  }
  for (final c in kListCategories) {
    final kinds = {for (final k in c.locationKinds) if (locationKinds.contains(k)) k};
    for (final n in c.nouns) {
      term(ListKind.location, n, ListFacet.type, kinds, c.label);
    }
  }

  // ---- terminals ------------------------------------------------------------------
  final terminals = [
    for (final s in shops)
      Explorable(
        kind: ListKind.terminal,
        id: s.id,
        // Named after its place unless the name already says it.
        name: switch (locationById[s.locationId]) {
          final place? when !normalizeName(s.name).contains(normalizeName(place.name)) =>
            '${s.name} (${place.name})',
          _ => s.name,
        },
        facets: {ListFacet.place: placesOf(s.locationId)},
      ),
  ];

  // ---- manufacturers --------------------------------------------------------------
  final products = <String, Set<String>>{};
  final productCount = <String, int>{};
  for (final s in ships) {
    for (final m in s.facets[ListFacet.maker] ?? const <String>{}) {
      (products[m] ??= {}).add('ship');
      productCount[m] = (productCount[m] ?? 0) + 1;
    }
  }
  for (final i in items) {
    for (final m in i.facets[ListFacet.maker] ?? const <String>{}) {
      (products[m] ??= {}).addAll(i.facets[ListFacet.type]!);
      productCount[m] = (productCount[m] ?? 0) + 1;
    }
  }
  final manufacturers = [
    for (final e in makers.entries)
      if (!_notMakers.contains(normalizeName(e.value)) && products[e.key] != null)
        Explorable(
          kind: ListKind.manufacturer,
          id: e.key,
          name: e.value,
          facets: {ListFacet.makes: products[e.key]!, ListFacet.member: {e.key}},
          sort: {kSortProducts: (productCount[e.key] ?? 0).toDouble()},
        ),
  ];
  labels[(ListFacet.makes, 'ship')] = 'ships';
  for (final p in ['ship', 'spaceship', 'vehicle']) {
    term(ListKind.manufacturer, p, ListFacet.makes, {'ship'}, 'ships');
  }
  for (final c in kListCategories) {
    final types = {for (final t in itemTypes) if (c.takesItemType(t)) t};
    for (final n in c.nouns) {
      term(ListKind.manufacturer, n, ListFacet.makes, types, c.label);
    }
  }
  for (final t in itemTypes) {
    labels[(ListFacet.makes, t)] = itemTypeNoun(t);
  }

  return ExplorationIndex(
    byKind: {
      ListKind.item: items,
      ListKind.ship: ships,
      ListKind.commodity: commodities,
      ListKind.blueprint: blueprints,
      ListKind.location: places,
      ListKind.mission: missionList,
      ListKind.terminal: terminals,
      ListKind.manufacturer: manufacturers,
    },
    labels: labels,
    terms: terms,
  );
}

/// A list entry's value on [key] as an answer prints it ("545.6 DPS",
/// "~44%", "22,000 aUEC").
String? listKeyText(String key, double? value) {
  if (value == null) return null;
  String n(double v) => formatMeasureNumber(double.parse(v.toStringAsFixed(1)));
  if (key.startsWith('yield@')) return '~${value.round()}%';
  return switch (key) {
    'dps' => '${n(value)} DPS',
    'dpsSustained' => '${n(value)} sustained DPS',
    'missileDamage' => '${n(value)} damage',
    'shieldHp' => '${n(value)} HP',
    'powerOutput' => '${n(value)} power',
    'coolingRate' => '${n(value)} cooling',
    'quantumSpeed' => '${formatMeasureNumber((value / 1000).roundToDouble())} km/s',
    'speedMax' || 'speedScm' || 'speedBoost' => '${n(value)} m/s',
    'cargoScu' => '${n(value)} SCU',
    kSortSellPrice => '${formatMeasureNumber(value.roundToDouble())} aUEC',
    kSortBlueprints => '${value.round()} blueprint${value.round() == 1 ? '' : 's'}',
    kSortProducts => '${value.round()} products',
    _ => () {
        final unit = Measure.values.where((m) => m.name == key).firstOrNull?.unit;
        return unit == null ? n(value) : '${n(value)} $unit';
      }(),
  };
}

/// The words an answer heads the examples with, by sort key.
String listSortHeading(String key) {
  if (key.startsWith('yield@')) return 'Richest';
  return switch (key) {
    'dps' || 'alphaDamage' => 'Hardest hitting',
    'missileDamage' => 'Most damage',
    'shieldHp' => 'Strongest',
    'powerOutput' => 'Most power',
    'coolingRate' => 'Best cooling',
    'quantumSpeed' || 'speedMax' || 'speedScm' || 'speedBoost' => 'Fastest',
    'cargoScu' => 'Most cargo',
    kSortSellPrice => 'Best paying',
    kSortBlueprints => 'Most blueprints',
    kSortProducts => 'Most products',
    'mass' => 'Heaviest',
    'hullHp' => 'Toughest',
    _ => 'Top',
  };
}
