/// Exploring the corpus by talking: "list me some blueprints", "what ships
/// does Drake make?", "what can I mine in Pyro?". A [ListQuery] (what kind of
/// thing, facet filters, a sort key) runs over an [ExplorationIndex] of
/// every listable thing, held in memory; the answer is an overview that
/// narrows (see "Exploration" in CLAUDE.md).
library;

import '../../../core/text/normalize.dart';

/// What a list question lists.
enum ListKind { item, ship, commodity, blueprint, location, mission, terminal, manufacturer }

/// What a set is filtered and broken down by. A thing carries a set of
/// values per facet (ids or labels); a filter keeps what has one of the
/// filter's values.
enum ListFacet {
  /// Item API type, blueprint output type, commodity kind, location kind.
  type,

  /// Named members (a group hit: "the Hornets").
  member,

  /// Item family (`Items.family`, a family hit: "laser repeaters").
  family,
  size,
  grade,
  maker,

  /// A ship's role parts, normalized ("light fighter").
  role,

  /// Where it is: a place and every place it's under (a commodity's mine
  /// sites, a location's parents, a terminal's place).
  place,

  /// How a commodity is got (`SiteMethod.name`).
  method,

  /// Where a terminal sells it (the pilot buys it there).
  soldAt,

  /// Where a terminal buys it (the pilot sells it there).
  boughtAt,

  /// Who gives the missions that award it.
  giver,

  /// What crafting it takes (normalized ingredient names).
  ingredient,

  /// A blueprint a pilot starts with.
  start,

  /// A mission that's against the law.
  illegal,

  /// What a manufacturer makes (`ship`, or an item API type).
  makes,
}

/// Sort keys besides a [Measure] name: a commodity's best terminal price,
/// how many blueprints a mission awards, how many products a maker has, and
/// a commodity's best yield under a place ([yieldKey]).
const kSortSellPrice = 'sellPrice';

/// The cheapest terminal price to buy or rent a thing, and its rarity's
/// place in `kRarityOrder`: what a ranking sorts on.
const kSortBuyPrice = 'buyPrice';
const kSortRentPrice = 'rentPrice';
const kSortRarity = 'rarityRank';
const kSortBlueprints = 'blueprints';
const kSortProducts = 'products';
String yieldKey(String placeId) => 'yield@$placeId';

/// One thing a list question can list.
class Explorable {
  const Explorable({
    required this.kind,
    required this.id,
    required this.name,
    this.facets = const {},
    this.sort = const {},
    this.keyText = const {},
    this.grade,
  });

  final ListKind kind;
  final String id;
  final String name;
  final Map<ListFacet, Set<String>> facets;

  /// Sort key -> value, strongest highest ("dps" -> 545.6).
  final Map<String, double> sort;

  /// Sort key -> the value as an answer prints it ("545.6 DPS").
  final Map<String, String> keyText;

  /// The tie-break after the sort key (A before D).
  final String? grade;

  bool matches(Map<ListFacet, Set<String>> filters) {
    for (final f in filters.entries) {
      final have = facets[f.key];
      if (have == null || !have.any(f.value.contains)) return false;
    }
    return true;
  }
}

/// Values of one facet, as a phrase named them ("helmets" is two API
/// types' worth of `Char_Armor_Helmet`; "Drake" is `DRAK`).
class FacetValue {
  const FacetValue(this.facet, this.values, this.label);

  final ListFacet facet;
  final Set<String> values;

  /// How an answer names it ("helmets", "Drake", "size 3").
  final String label;
}

/// What to list.
class ListQuery {
  const ListQuery(this.kind, {this.filters = const {}, this.labels = const {}, this.sortKey});

  final ListKind kind;

  /// Every facet must match one of its values.
  final Map<ListFacet, Set<String>> filters;

  /// How each filter reads in the answer ("FPS weapons", "Vaughn").
  final Map<ListFacet, String> labels;

  /// What it's ordered by, strongest first; null for grade, then name.
  final String? sortKey;

  /// This query with [value] as its only filter on that facet.
  ListQuery narrowed(FacetValue value) => ListQuery(
        kind,
        filters: {...filters, value.facet: value.values},
        labels: {...labels, value.facet: value.label},
        sortKey: sortKey,
      );

  /// This query without [facet]'s filter.
  ListQuery without(ListFacet facet) => ListQuery(
        kind,
        filters: {...filters}..remove(facet),
        labels: {...labels}..remove(facet),
        sortKey: sortKey,
      );

  ListQuery sortedBy(String? key) => ListQuery(kind, filters: filters, labels: labels, sortKey: key);
}

/// What a list question's verb says about the set: "what can I *mine*
/// in Pyro" lists what's found there, "what can I *buy* at Lorville" what's
/// sold there, "what can I *sell*" what's bought there, "what can I
/// *craft*" blueprints, "what does Drake *make*" a maker's products.
enum ListVerb { mine, buy, sell, craft, make }

/// A list question as the parser read it; the repository resolves it
/// against the corpus into a [ListQuery].
class ListRequest {
  const ListRequest({
    this.words = '',
    this.kind,
    this.sortKey,
    this.verb,
    this.query,
    this.kinds = false,
  });

  /// "What *kinds* of ships are there?": the answer is how the set breaks
  /// down, not examples.
  final bool kinds;

  /// The question's words left to name the set and its filters (entity
  /// names, list cues and filler gone), normalized.
  final String words;

  /// The kind the first list noun names ("blueprints", "helmets"), if any.
  final ListKind? kind;

  /// "… by speed": the measure (a `Measure` name) the question sorts on.
  final String? sortKey;
  final ListVerb? verb;

  /// Already resolved: a follow-up that narrowed the last list.
  final ListQuery? query;
}

/// One listed thing, as an answer shows it.
class ListEntry {
  const ListEntry({required this.id, required this.name, this.keyText});

  final String id;
  final String name;

  /// Its value on the sort key ("545.6 DPS"), when it has one.
  final String? keyText;
}

/// How many answers name per page.
const int kMaxListed = 5;

/// How many of a breakdown's values an overview names before "N others".
const int kBreakdownShown = 4;

/// A list question's answer, before wording: everything that matched, in
/// order, how it breaks down, and what a follow-up can narrow it by.
class ListResult {
  const ListResult({
    required this.query,
    required this.label,
    required this.entries,
    this.sortHeading,
    this.breakdownFacet,
    this.breakdown = const [],
    this.nextFacets = const [],
    this.narrowers = const {},
    this.startCount,
    this.unmatched = const [],
    this.broader,
    this.from = 0,
    this.paging = false,
    this.overview = false,
    this.placeFacet,
    this.namesNothing = false,
  });

  final ListQuery query;

  /// What a place named in a follow-up narrows by ([placeFacetFor]).
  final ListFacet? placeFacet;

  /// The question asked for a list but named nothing to list ("list me
  /// some"): the answer asks what.
  final bool namesNothing;

  /// What's listed, plural and lower case ("FPS weapon blueprints", "Drake
  /// ships", "ores in Pyro").
  final String label;

  /// Every match, strongest first.
  final List<ListEntry> entries;
  int get total => entries.length;

  /// "Hardest hitting", "Richest"…: heads the examples; null when the list
  /// has no common key stat.
  final String? sortHeading;

  /// The facet the overview breaks the list down by, and its biggest values
  /// (count first).
  final ListFacet? breakdownFacet;
  final List<({String label, int count})> breakdown;

  /// What the offer suggests narrowing by.
  final List<ListFacet> nextFacets;

  /// Phrase (normalized, singular) -> the facet value a follow-up naming it
  /// narrows to ("helmet", "vaughn", "start with").
  final Map<String, FacetValue> narrowers;

  /// Blueprints a pilot starts with among [entries] — the offer names them.
  final int? startCount;

  /// Words of the question that named nothing listable.
  final List<String> unmatched;

  /// For an empty list: the same without its last filter, and how many that has.
  final ({String label, int total})? broader;

  /// The first entry this page shows ("more" moves it on).
  final int from;

  /// This page answers "more" (it shows entries even after an overview).
  final bool paging;

  /// The question asked what kinds there are: a breakdown, when there is
  /// one, beats examples.
  final bool overview;

  /// An overview of a big mixed list shows its breakdown instead of
  /// examples; anything else shows a page of entries.
  bool get showsEntries =>
      paging ||
      total <= kMaxListed ||
      breakdown.isEmpty ||
      (!overview && sortHeading != null);

  /// Entries this page shows.
  List<ListEntry> get page =>
      showsEntries ? entries.skip(from).take(kMaxListed).toList(growable: false) : const [];

  /// The first entry the next "more" shows.
  int get nextFrom => from + page.length;

  ListResult atPage(int from) => ListResult(
        query: query,
        label: label,
        entries: entries,
        sortHeading: sortHeading,
        breakdownFacet: breakdownFacet,
        breakdown: breakdown,
        nextFacets: nextFacets,
        narrowers: narrowers,
        startCount: startCount,
        unmatched: unmatched,
        broader: broader,
        from: from,
        paging: true,
        placeFacet: placeFacet,
        namesNothing: namesNothing,
      );
}

/// A phrase a list question can use for a facet value of one kind.
class ListTerm {
  const ListTerm(this.kind, this.phrase, this.value);

  final ListKind kind;

  /// Normalized and singular ([singularWords]).
  final String phrase;
  final FacetValue value;
}

/// Every listable thing, and the phrases that filter them. Built once from
/// the corpus (`exploration_loader.dart`), then queried in memory.
class ExplorationIndex {
  ExplorationIndex({
    required Map<ListKind, List<Explorable>> byKind,
    required Map<(ListFacet, String), String> labels,
    required List<ListTerm> terms,
  })  : _byKind = byKind,
        _labels = labels,
        _terms = {
          for (final k in ListKind.values)
            k: [for (final t in terms) if (t.kind == k) t]
              ..sort((a, b) => b.phrase.split(' ').length.compareTo(a.phrase.split(' ').length)),
        };

  final Map<ListKind, List<Explorable>> _byKind;
  final Map<(ListFacet, String), String> _labels;
  final Map<ListKind, List<ListTerm>> _terms;

  List<Explorable> all(ListKind kind) => _byKind[kind] ?? const [];

  /// Everything [query] keeps, strongest first on its sort key (things
  /// without one last), then by grade, then by name.
  List<Explorable> run(ListQuery query) {
    final key = query.sortKey;
    final out = [for (final e in all(query.kind)) if (e.matches(query.filters)) e];
    int byGrade(Explorable a, Explorable b) => (a.grade ?? '~').compareTo(b.grade ?? '~');
    out.sort((a, b) {
      if (key != null) {
        final va = a.sort[key], vb = b.sort[key];
        if (va != null || vb != null) {
          if (va == null) return 1;
          if (vb == null) return -1;
          final c = vb.compareTo(va);
          if (c != 0) return c;
        }
      }
      final g = byGrade(a, b);
      return g != 0 ? g : a.name.compareTo(b.name);
    });
    return out;
  }

  /// How [set] splits on [facet], biggest value first; values nothing in
  /// the set has aren't counted.
  List<({String value, String label, int count})> breakdown(List<Explorable> set, ListFacet facet) {
    final counts = <String, int>{};
    for (final e in set) {
      for (final v in e.facets[facet] ?? const <String>{}) {
        counts[v] = (counts[v] ?? 0) + 1;
      }
    }
    final rows = [
      for (final e in counts.entries) (value: e.key, label: labelOf(facet, e.key), count: e.value),
    ]..sort((a, b) => b.count != a.count ? b.count.compareTo(a.count) : a.label.compareTo(b.label));
    return rows;
  }

  String labelOf(ListFacet facet, String value) => _labels[(facet, value)] ?? value;

  /// Every value [kind]'s things have on [facet].
  Set<String> valuesOf(ListKind kind, ListFacet facet) =>
      {for (final e in all(kind)) ...?e.facets[facet]};

  /// The facet values [words] (normalized) name for [kind], longest phrase
  /// first; two of one facet are either ("helmets and backpacks"). [rest]
  /// is every word no phrase took.
  ({List<FacetValue> values, List<String> rest}) resolve(ListKind kind, String words) {
    var text = ' ${singularWords(words)} ';
    final found = <ListFacet, FacetValue>{};
    for (final t in _terms[kind] ?? const <ListTerm>[]) {
      final p = ' ${t.phrase} ';
      if (!text.contains(p)) continue;
      text = text.replaceAll(p, ' ');
      final had = found[t.value.facet];
      found[t.value.facet] = had == null
          ? t.value
          : FacetValue(t.value.facet, {...had.values, ...t.value.values}, '${had.label} and ${t.value.label}');
    }
    return (
      values: found.values.toList(growable: false),
      rest: text.split(' ').where((w) => w.isNotEmpty).toList(growable: false),
    );
  }

  /// Whether any phrase of [kind] is in [words].
  bool names(ListKind kind, String words) {
    final text = ' ${singularWords(words)} ';
    return (_terms[kind] ?? const <ListTerm>[]).any((t) => text.contains(' ${t.phrase} '));
  }

  /// The phrases a follow-up can narrow [set] by, on [facets]: only values
  /// something in the set has, and never one that would keep all of it.
  Map<String, FacetValue> narrowersFor(ListKind kind, List<Explorable> set, Set<ListFacet> facets) {
    final present = <ListFacet, Map<String, int>>{};
    for (final e in set) {
      for (final f in facets) {
        for (final v in e.facets[f] ?? const <String>{}) {
          (present[f] ??= {})[v] = ((present[f] ?? const {})[v] ?? 0) + 1;
        }
      }
    }
    final out = <String, FacetValue>{};
    for (final t in _terms[kind] ?? const <ListTerm>[]) {
      if (!facets.contains(t.value.facet)) continue;
      final counts = present[t.value.facet];
      if (counts == null) continue;
      final kept = {for (final v in t.value.values) if (counts.containsKey(v)) v};
      if (kept.isEmpty) continue;
      // Fewer hits than things: it narrows. Only when the counts could add up
      // to all of them is the set walked to be sure.
      final hits = kept.fold<int>(0, (a, v) => a + counts[v]!);
      if (hits >= set.length &&
          set.every((e) => (e.facets[t.value.facet] ?? const {}).any(kept.contains))) {
        continue;
      }
      out[t.phrase] = FacetValue(t.value.facet, kept, t.value.label);
    }
    return out;
  }
}

/// [normalized] with each word made singular ("blueprints" -> "blueprint",
/// "ores" -> "ore", "gases" -> "gas", "batteries" -> "battery"), so a phrase
/// matches either number.
String singularWords(String normalized) => normalized.split(' ').map(singularWord).join(' ');

/// Words ending in "s" that aren't plurals.
const _notPlural = {
  'does', 'this', 'plus', 'always', 'perhaps', 'whereas', 'series', 'species', 'news', 'lens',
  'remains',
};

String singularWord(String w) {
  if (_notPlural.contains(w)) return w;
  if (w.length <= 3 || w.endsWith('ss') || w.endsWith('us') || w.endsWith('is')) return w;
  if (w.endsWith('ies')) return '${w.substring(0, w.length - 3)}y';
  if (RegExp(r'(?:sh|ch|x|z|ss)es$').hasMatch(w) || w.endsWith('gases')) {
    return w.substring(0, w.length - 2);
  }
  if (w.endsWith('s')) return w.substring(0, w.length - 1);
  return w;
}

/// A category a list question names by a common noun, and what it is in
/// each kind's data: item API types (or type prefixes), blueprint output
/// types, commodity kinds, location kinds.
class ListCategory {
  const ListCategory(
    this.nouns,
    this.label, {
    this.kind = ListKind.item,
    this.itemTypes = const {},
    this.itemTypePrefixes = const {},
    this.blueprintTypes = const {},
    this.commodityKinds = const {},
    this.locationKinds = const {},
  });

  /// Normalized, singular.
  final List<String> nouns;

  /// Plural, lower case ("helmets").
  final String label;

  /// The kind it lists unless the question names another ("helmet
  /// blueprints" lists blueprints).
  final ListKind kind;
  final Set<String> itemTypes;
  final Set<String> itemTypePrefixes;
  final Set<String> blueprintTypes;
  final Set<String> commodityKinds;
  final Set<String> locationKinds;

  bool takesItemType(String type) =>
      itemTypes.contains(type) || itemTypePrefixes.any(type.startsWith);
}

const _armorTypes = {
  'Char_Armor_Helmet', 'Char_Armor_Torso', 'Char_Armor_Legs', 'Char_Armor_Arms',
  'Char_Armor_Backpack', 'Char_Armor_Undersuit',
};
const _armorBlueprints = {
  'Helmet (Armor)', 'Torso (Armor)', 'Legs (Armor)', 'Arms (Armor)', 'Backpack (Armor)',
  'Undersuit (Armor)',
};

const kListCategories = [
  ListCategory(['helmet'], 'helmets',
      itemTypes: {'Char_Armor_Helmet'}, blueprintTypes: {'Helmet (Armor)'}),
  ListCategory(['torso armor', 'chest armor', 'chest piece', 'torso'], 'torso armor',
      itemTypes: {'Char_Armor_Torso'}, blueprintTypes: {'Torso (Armor)'}),
  ListCategory(['leg armor', 'leg'], 'leg armor',
      itemTypes: {'Char_Armor_Legs'}, blueprintTypes: {'Legs (Armor)'}),
  ListCategory(['arm armor', 'arm'], 'arm armor',
      itemTypes: {'Char_Armor_Arms'}, blueprintTypes: {'Arms (Armor)'}),
  ListCategory(['backpack'], 'backpacks',
      itemTypes: {'Char_Armor_Backpack', 'Char_Clothing_Backpack'}, blueprintTypes: {'Backpack (Armor)'}),
  ListCategory(['undersuit'], 'undersuits',
      itemTypes: {'Char_Armor_Undersuit'}, blueprintTypes: {'Undersuit (Armor)'}),
  ListCategory(['armor', 'armour', 'body armor'], 'armor',
      itemTypes: _armorTypes, blueprintTypes: _armorBlueprints),
  ListCategory(['fps weapon', 'personal weapon', 'hand weapon', 'small arm', 'handheld weapon'],
      'FPS weapons', itemTypes: {'WeaponPersonal'}, blueprintTypes: {'FPS Weapon'}),
  ListCategory(['ship weapon', 'ship gun', 'vehicle weapon', 'gun'], 'ship weapons',
      itemTypes: {'WeaponGun'}, blueprintTypes: {'Weapon Gun'}),
  ListCategory(['weapon'], 'weapons',
      itemTypes: {'WeaponGun', 'WeaponPersonal'}, blueprintTypes: {'Weapon Gun', 'FPS Weapon'}),
  ListCategory(['missile', 'torpedo'], 'missiles', itemTypes: {'Missile'}),
  ListCategory(['missile rack', 'bomb rack'], 'missile racks',
      itemTypes: {'MissileLauncher', 'BombLauncher'}),
  ListCategory(['shield', 'shield generator'], 'shield generators',
      itemTypes: {'Shield'}, blueprintTypes: {'Shield'}),
  ListCategory(['power plant', 'powerplant', 'reactor'], 'power plants',
      itemTypes: {'PowerPlant'}, blueprintTypes: {'Power Plant'}),
  ListCategory(['cooler'], 'coolers', itemTypes: {'Cooler'}, blueprintTypes: {'Cooler'}),
  ListCategory(['quantum drive'], 'quantum drives',
      itemTypes: {'QuantumDrive'}, blueprintTypes: {'Quantum Drive'}),
  ListCategory(['radar'], 'radars', itemTypes: {'Radar'}, blueprintTypes: {'Radar'}),
  ListCategory(['component', 'ship component', 'ship part'], 'ship components',
      itemTypes: {'PowerPlant', 'Cooler', 'Shield', 'QuantumDrive', 'Radar'},
      blueprintTypes: {'Power Plant', 'Cooler', 'Shield', 'Quantum Drive', 'Radar'}),
  ListCategory(['mining laser', 'mining head'], 'mining lasers',
      itemTypes: {'WeaponMining'}, blueprintTypes: {'Weapon Mining'}),
  ListCategory(['mining module', 'mining modifier'], 'mining modules',
      itemTypes: {'MiningModifier'}, blueprintTypes: {'Mining Modifier'}),
  ListCategory(['tractor beam'], 'tractor beams',
      itemTypes: {'TractorBeam'}, blueprintTypes: {'Tractor Beam'}),
  ListCategory(['salvage head'], 'salvage heads',
      itemTypes: {'SalvageHead'}, blueprintTypes: {'Salvage Head'}),
  ListCategory(['salvage module', 'salvage modifier'], 'salvage modules',
      itemTypes: {'SalvageModifier'}, blueprintTypes: {'Salvage Modifier'}),
  ListCategory(['attachment', 'weapon attachment', 'scope', 'sight'], 'weapon attachments',
      itemTypes: {'WeaponAttachment'}, blueprintTypes: {'Weapon Attachment'}),
  ListCategory(['paint', 'livery', 'skin'], 'paints', itemTypes: {'Paints'}),
  ListCategory(['food'], 'food', itemTypes: {'Food'}),
  ListCategory(['drink'], 'drinks', itemTypes: {'Drink'}),
  ListCategory(['medical item', 'medpen', 'med pen', 'consumable'], 'medical items',
      itemTypes: {'FPS_Consumable'}),
  ListCategory(['clothing', 'clothes', 'outfit', 'garment'], 'clothes',
      itemTypePrefixes: {'Char_Clothing_', 'Char_Accessory_'},
      blueprintTypes: {'Shoes', 'Shirt', 'Legs', 'Jacket'}),
  ListCategory(['decoration', 'flair'], 'decorations', itemTypePrefixes: {'Flair_'}),
  // Commodities.
  ListCategory(['ore', 'mineral', 'rock', 'metal'], 'ores',
      kind: ListKind.commodity, commodityKinds: {'mineral'}),
  ListCategory(['gas'], 'gases', kind: ListKind.commodity, commodityKinds: {'gas'}),
  ListCategory(['plant', 'harvestable', 'crop'], 'plants',
      kind: ListKind.commodity, commodityKinds: {'harvestable'}),
  ListCategory(['remains', 'animal part', 'creature part'], 'remains',
      kind: ListKind.commodity, commodityKinds: {'remains'}),
  ListCategory(['trade good', 'trade commodity'], 'trade goods',
      kind: ListKind.commodity, commodityKinds: {'trade'}),
  // Places.
  ListCategory(['planet'], 'planets', kind: ListKind.location, locationKinds: {'planet'}),
  ListCategory(['moon'], 'moons', kind: ListKind.location, locationKinds: {'moon'}),
  ListCategory(['station', 'space station'], 'stations',
      kind: ListKind.location, locationKinds: {'station'}),
  ListCategory(['outpost'], 'outposts', kind: ListKind.location, locationKinds: {'outpost'}),
  ListCategory(['lagrange point', 'l point'], 'Lagrange points',
      kind: ListKind.location, locationKinds: {'lagrange', 'lagrange_field'}),
  ListCategory(['asteroid belt', 'asteroid field', 'asteroid cluster', 'belt'], 'asteroid fields',
      kind: ListKind.location, locationKinds: {'asteroid_belt', 'asteroid_cluster', 'cluster', 'ring'}),
  ListCategory(['city', 'landing zone'], 'landing zones',
      kind: ListKind.location, locationKinds: {'landingzone'}),
  ListCategory(['star system'], 'star systems', kind: ListKind.location, locationKinds: {'system'}),
];

/// Nouns naming a whole kind (normalized, singular).
const kListKindNouns = {
  'blueprint': ListKind.blueprint, 'recipe': ListKind.blueprint, 'schematic': ListKind.blueprint,
  'ship': ListKind.ship, 'vehicle': ListKind.ship, 'spaceship': ListKind.ship,
  'item': ListKind.item, 'part': ListKind.item, 'gear': ListKind.item, 'equipment': ListKind.item,
  'commodity': ListKind.commodity, 'material': ListKind.commodity, 'resource': ListKind.commodity,
  'place': ListKind.location, 'location': ListKind.location, 'destination': ListKind.location,
  'mission': ListKind.mission, 'contract': ListKind.mission, 'job': ListKind.mission,
  'terminal': ListKind.terminal, 'shop': ListKind.terminal, 'store': ListKind.terminal,
  'kiosk': ListKind.terminal,
  'manufacturer': ListKind.manufacturer, 'maker': ListKind.manufacturer, 'brand': ListKind.manufacturer,
  'company': ListKind.manufacturer,
};

/// Words naming ships by what they do: a role's last word, or an everyday
/// name for one ("freighter" means the "freight" roles).
const kShipRoleHeads = {
  'fighter', 'bomber', 'gunship', 'dropship', 'interceptor', 'corvette', 'frigate', 'destroyer',
  'carrier', 'pathfinder', 'freighter', 'hauler', 'miner', 'racer', 'salvager', 'explorer',
  'tanker', 'refueler', 'transport', 'starter', 'tank',
};

/// The kind [normalized] names: its first kind noun ("helmet *blueprints*"
/// lists blueprints, "which *missions* give blueprints" missions), else its
/// first category or ship role word ("helmets", "light fighters"); null when
/// it names none. A kind noun inside a longer category phrase doesn't count
/// ("ship weapons" are weapons, not ships).
({ListKind kind, int at})? firstListNoun(String normalized) {
  final text = ' ${singularWords(normalized)} ';
  final phrases = <({String phrase, ListKind kind, bool isKind})>[
    for (final e in kListKindNouns.entries) (phrase: e.key, kind: e.value, isKind: true),
    for (final c in kListCategories)
      for (final n in c.nouns) (phrase: singularWords(n), kind: c.kind, isKind: false),
    for (final h in kShipRoleHeads) (phrase: h, kind: ListKind.ship, isKind: false),
  ];
  // Every match, then drop one covered by a longer match over the same words.
  final matches = <({int at, int end, ListKind kind, bool isKind})>[];
  for (final p in phrases) {
    var from = 0;
    while (true) {
      final at = text.indexOf(' ${p.phrase} ', from);
      if (at < 0) break;
      matches.add((at: at, end: at + p.phrase.length + 1, kind: p.kind, isKind: p.isKind));
      from = at + 1;
    }
  }
  bool covered(({int at, int end, ListKind kind, bool isKind}) m) => matches.any((o) =>
      o != m && o.at <= m.at && o.end >= m.end && (o.end - o.at) > (m.end - m.at));
  final kept = [for (final m in matches) if (!covered(m)) m]..sort((a, b) => a.at.compareTo(b.at));
  final kind = kept.where((m) => m.isKind).firstOrNull ?? kept.firstOrNull;
  return kind == null ? null : (kind: kind.kind, at: kind.at);
}

/// Words that only frame a list question — never a filter: cue words,
/// question words, verbs of having and getting, quantity words.
const kListFillerWords = {
  'a', 'an', 'the', 'and', 'or', 'of', 'for', 'to', 'in', 'on', 'at', 'by', 'with', 'from', 'that',
  'which', 'what', 'whats', 's', 'who', 'where', 'how', 'is', 'are', 'there', 'do', 'does', 'did',
  'can', 'could', 'would', 'will', 'you', 'me', 'i', 'we', 'my', 'it', 'its', 'they', 'them',
  'list', 'show', 'give', 'name', 'find', 'search', 'look', 'browse', 'tell', 'let', 'see', 'want',
  'like', 'please', 'some', 'any', 'all', 'every', 'few', 'couple', 'several', 'many', 'more',
  'other', 'else', 'kind', 'type', 'sort', 'example', 'exist', 'available', 'currently', 'now',
  'game', 'verse', 'thing', 'stuff', 'one', 'ones', 'get', 'got', 'have', 'has', 'make', 'build',
  'ever', 'overall', 'actually', 'exactly', 'today', 'say', 'think', 'recommend', 'suggest',
  'pick', 'choose', 'called', 'own', 'fly', 'flying', 'hold', 'money',
  'produce', 'manufacture', 'mine', 'harvest', 'collect', 'gather', 'buy', 'purchase', 'sell',
  'craft', 'drop', 'award', 'reward', 'need', 'use', 'require', 'take', 'made', 'come',
  'about', 'into', 'up', 'out', 'here', 'this', 'these', 'those', 'be', 'been', 'being', 'also',
  'just', 'only', 'really', 'good', 'nice', 'cool', 'star', 'citizen',
};

/// The facet a named place filters [kind] on: where a commodity is found
/// (or, with [verb], bought or sold), where an item or ship is sold, what a
/// location or terminal is in. Null for a kind with no place.
ListFacet? placeFacetFor(ListKind kind, ListVerb? verb) => switch (kind) {
      ListKind.commodity => switch (verb) {
          ListVerb.sell => ListFacet.boughtAt,
          ListVerb.buy => ListFacet.soldAt,
          _ => ListFacet.place,
        },
      ListKind.item || ListKind.ship => ListFacet.soldAt,
      ListKind.location || ListKind.terminal => ListFacet.place,
      ListKind.blueprint || ListKind.mission || ListKind.manufacturer => null,
    };

/// [normalized] names something listable by a common noun.
bool namesListNoun(String normalized) => firstListNoun(normalizeName(normalized)) != null;
