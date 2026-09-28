/// The [LoreRepository] implementation backed by [UniverseDatabase] — turns
/// a [QuestionFrame] (already carrying [QuestionFrame.entityHits] from
/// [resolveEntities]) into a [LoreContext] (`docs/lore-rag-plan.md` §3).
library;

import '../../../core/ml/text_embedder.dart';
import '../../../core/text/natural_join.dart';
import '../../../core/text/normalize.dart';
import '../../../core/trace/command_trace.dart';
import '../../domain/lore/passage_relevance.dart';
import '../../domain/lore/lore_entities.dart';
import '../db/database.dart';
import 'chunk_vectors.dart';
import 'entity_index.dart';

const _facetPriority = [Facet.size, Facet.grade, Facet.variant, Facet.ship];

// Measure-backed facts per kind. An entity only gets the ones it has data
// for, so one list covers every item kind (a shield never has DPS).
const _itemMeasureFacts = [
  LoreAttribute.dps,
  LoreAttribute.mass,
  LoreAttribute.rateOfFire,
  LoreAttribute.range,
  LoreAttribute.rarity,
  LoreAttribute.alphaDamage,
  LoreAttribute.ammo,
  LoreAttribute.shield,
  LoreAttribute.shieldRegen,
  LoreAttribute.powerOutput,
  LoreAttribute.coolingRate,
  LoreAttribute.quantumSpeed,
  LoreAttribute.spoolTime,
  LoreAttribute.missileDamage,
  LoreAttribute.lockTime,
  LoreAttribute.lockRange,
  LoreAttribute.missileSpeed,
  LoreAttribute.tracking,
  LoreAttribute.radarSignature,
  LoreAttribute.temperature,
];
const _shipCrewFacts = [LoreAttribute.crew, LoreAttribute.cargo];
const _shipMeasureFacts = [
  LoreAttribute.speed,
  LoreAttribute.dps,
  LoreAttribute.alphaDamage,
  LoreAttribute.shield,
  LoreAttribute.shieldRegen,
  LoreAttribute.hull,
  LoreAttribute.quantumSpeed,
  LoreAttribute.spoolTime,
  LoreAttribute.radarSignature,
  LoreAttribute.radarCrossSection,
  LoreAttribute.mass,
  LoreAttribute.boostSpeed,
  LoreAttribute.agility,
  LoreAttribute.hydrogenFuel,
  LoreAttribute.quantumFuel,
  LoreAttribute.quantumRange,
  LoreAttribute.armor,
  LoreAttribute.insurance,
];
const _commodityMeasureFacts = [
  LoreAttribute.scannerSignal,
  LoreAttribute.instability,
  LoreAttribute.resistance,
  LoreAttribute.rarity,
];

/// Measures a lowest-first ranking keeps zero/negative values for — for every
/// other stat, 0 means "doesn't apply" (a parked ground vehicle's speed).
const _signedMeasures = {Measure.miningResistance, Measure.miningInstability};

const _kindPlural = {
  EntityKind.item: 'items',
  EntityKind.ship: 'ships',
  EntityKind.commodity: 'commodities',
  EntityKind.location: 'locations',
};

/// Role heads that read as a plural noun ("light fighters"); any other role
/// reads as `<role> ships` ("medium freight ships", "racing ships").
const _countableRoleHeads = {
  'fighter', 'bomber', 'gunship', 'dropship', 'interceptor', 'corvette',
  'frigate', 'destroyer', 'tank', 'carrier', 'pathfinder',
};

/// Scope words naming a whole kind (resolved in `_scopeFor`'s last step).
const _kindNouns = {
  'ship', 'vehicle', 'craft', 'spaceship', 'weapon', 'gun', 'missile', 'ore', 'mineral',
  'rock', 'commodity',
};

/// Everyday words for a role head ("freighter" means the "freight" roles).
const _roleHeadSynonyms = {
  'freighter': 'freight',
  'hauler': 'freight',
  'miner': 'mining',
  'racer': 'racing',
  'salvager': 'salvage',
};

/// What a loadout component is, after its name ("a Regulus power plant").
const _kLoadoutNouns = {
  'shield': 'shield',
  'powerPlant': 'power plant',
  'cooler': 'cooler',
  'quantumDrive': 'quantum drive',
};

String _article(String word) =>
    word.isNotEmpty && 'AEIOU'.contains(word[0].toUpperCase()) ? 'an' : 'a';

/// "CF-337 Panther Repeater" -> "CF-337 Panther Repeaters"; a name ending in
/// a code or numeral ("Repeater S3", "Ballista II") stays as it is.
String _pluralName(String name) {
  final last = name.split(' ').last;
  final isWord = RegExp(r'^[A-Za-z]+$').hasMatch(last) && !RegExp(r'^[IVX]+$').hasMatch(last);
  return isWord && !last.endsWith('s') ? '${name}s' : name;
}

String _singular(String w) =>
    w.length > 3 && w.endsWith('s') && !w.endsWith('ss') ? w.substring(0, w.length - 1) : w;

String _plural(String phrase) => phrase.endsWith('s') ? phrase : '${phrase}s';

String _rolePlural(String role) =>
    _countableRoleHeads.contains(role.split(' ').last) ? _plural(role) : '$role ships';

class DriftLoreRepository implements LoreRepository {
  DriftLoreRepository(this._db, {TextEmbedder? embedder}) : _embedder = embedder;

  final UniverseDatabase _db;
  final TextEmbedder? _embedder;

  EntityIndex? _entityIndex;
  ChunkVectors? _vectors;
  Map<String, Location> _locationsById = const {};

  /// Normalized role part -> ship ids: "Starter / Light Fighter" counts under
  /// both "starter" and "light fighter". Longest role first, for scope
  /// matching.
  Map<String, Set<String>> _shipsByRole = const {};
  List<String> _rolesLongestFirst = const [];

  @override
  Future<void> warmUp() async {
    if (_entityIndex != null) return;
    final names = await _db.allEntityNames();
    _entityIndex = EntityIndex.build(names);
    _vectors = await ChunkVectors.load(_db.streamChunkVectors());
    final locations = await _db.allLocations();
    _locationsById = {for (final l in locations) l.id: l};
    final byRole = <String, Set<String>>{};
    for (final s in await _db.shipRoles()) {
      for (final part in s.role.split('/')) {
        final role = normalizeName(part);
        if (role.isNotEmpty) (byRole[role] ??= {}).add(s.id);
      }
    }
    _shipsByRole = byRole;
    _rolesLongestFirst = byRole.keys.toList()
      ..sort((a, b) => b.split(' ').length.compareTo(a.split(' ').length));
  }

  @override
  Future<Map<String, String>> corpusMeta() => _db.corpusMeta();

  @override
  List<EntityHit> resolveEntities(String text, {int limit = 5}) {
    final index = _entityIndex;
    if (index == null) {
      throw StateError('DriftLoreRepository.warmUp() has not run yet.');
    }
    return index.resolve(text, limit: limit);
  }

  @override
  PlacePath placeOf(String locationId) {
    if (_entityIndex == null) {
      throw StateError('DriftLoreRepository.warmUp() has not run yet.');
    }
    return _pathFor(locationId);
  }

  /// The entity ids a group hit ([isGroupId]) stands for.
  List<String> _members(EntityHit hit) {
    final index = _entityIndex;
    if (index == null) throw StateError('DriftLoreRepository.warmUp() has not run yet.');
    return index.groupMembers(hit.ref.id);
  }

  @override
  Future<LoreContext> retrieve(QuestionFrame frame, {TraceRecorder? trace}) async {
    final ranking = frame.ranking;
    if (ranking != null && ranking.attribute.rankMeasure != null) {
      return _timed(trace, 'Rank', () => _rankedByMeasure(frame, ranking),
          detail: (ctx) => '${ctx.candidates.length} ranked');
    }
    final candidates = await _timed(trace, 'Candidates', () => _buildCandidates(frame),
        detail: (cs) => '${cs.length} found');
    final missing = _missingFacets(frame, candidates);
    final passages = await _retrievePassages(frame, candidates, trace);
    return _timed(trace, 'Places', () => _withPlaces(frame, candidates, missing, passages, ranking),
        detail: (ctx) => '${ctx.mineSites.length} sites, ${ctx.listings.length} listings, '
            '${ctx.blueprints.length} blueprints');
  }

  /// [body] as a [trace] step when there's a trace to record into.
  static Future<T> _timed<T>(TraceRecorder? trace, String label, Future<T> Function() body,
          {String Function(T result)? detail}) =>
      trace == null ? body() : trace.step(label, body, detail: detail);

  /// Where the candidates are sold, mined or carried, and the answer's
  /// reference place.
  Future<LoreContext> _withPlaces(QuestionFrame frame, List<LoreCandidate> candidates,
      List<Facet> missing, List<LorePassage> passages, Ranking? ranking) async {
    var listings = const <ShopListing>[];
    var stockOnShips = const <String>[];
    var mineSites = const <MineSite>[];

    final itemIds = [
      for (final c in candidates)
        if (c.ref.kind == EntityKind.item) c.ref.id,
    ];
    final commodityIds = [
      for (final c in candidates)
        if (c.ref.kind == EntityKind.commodity) c.ref.id,
    ];

    // Retrieve broadly, present narrowly: where-to-get data is fetched for
    // every item/commodity candidate regardless of how the question was
    // phrased (a few indexed queries), and the synthesizer decides what to
    // show from QuestionFrame.attributes. Gating this on QuestionKind lost
    // real data every time a phrasing missed the classifier regexes — found
    // live: "where iron is located?" classified as describe, fetched none of
    // Iron's 27 mine sites. Only the ship loadout stays gated (in
    // _buildCandidates) — the one expensive, verbose fact.
    if (itemIds.isNotEmpty) {
      listings = await _listingsFor(itemIds);
      stockOnShips = await _stockOnShips(itemIds);
    } else if (commodityIds.isNotEmpty) {
      listings = await _listingsFor(commodityIds);
      mineSites = await _mineSites(commodityIds);
    } else {
      // A ship's terminals: where it's sold and rented.
      final shipIds = [
        for (final c in candidates)
          if (c.ref.kind == EntityKind.ship) c.ref.id,
      ];
      if (shipIds.isNotEmpty) listings = await _listingsFor(shipIds);
    }

    // A place ranking reorders what was fetched: mine sites already come
    // richest first, listings are sorted on the asked price side.
    if (ranking?.attribute == LoreAttribute.price) {
      listings = _rankListings(listings, ranking!);
    } else if (ranking?.attribute == LoreAttribute.location &&
        ranking!.order == RankOrder.lowest) {
      mineSites = mineSites.reversed.toList();
    }

    // Blueprints, broadly too: those that make an item candidate, and a
    // blueprint named on its own (with any other sharing its name).
    final blueprints = await _blueprintsFor(
      itemIds: itemIds,
      names: [
        for (final c in candidates)
          if (c.ref.kind == EntityKind.blueprint) normalizeName(c.ref.name),
      ],
    );
    final counts = candidates.isEmpty && frame.askedAbout.contains(LoreAttribute.blueprint)
        ? await _db.blueprintCounts()
        : null;

    final near = frame.near;
    return LoreContext(
      frame: frame,
      candidates: candidates,
      missingFacets: missing,
      passages: passages,
      listings: listings,
      mineSites: mineSites,
      stockOnShips: stockOnShips,
      blueprints: blueprints,
      blueprintOverview: counts == null
          ? null
          : BlueprintOverview(total: counts.total, defaultCount: counts.defaultCount),
      origin: near == null ? null : _pathFor(near.id),
    );
  }

  /// Each blueprint making one of [itemIds] or named one of [names], with its
  /// ingredients and the missions that can award it (best chance first).
  Future<List<BlueprintInfo>> _blueprintsFor({
    required List<String> itemIds,
    required List<String> names,
  }) async {
    if (itemIds.isEmpty && names.isEmpty) return const [];
    final rows = {
      for (final b in [
        if (itemIds.isNotEmpty) ...await _db.blueprintsMaking(itemIds),
        if (names.isNotEmpty) ...await _db.blueprintsNamed(names),
      ])
        b.id: b,
    };
    if (rows.isEmpty) return const [];
    final ingredients = <String, List<BlueprintIngredient>>{};
    for (final i in await _db.ingredientsOf(rows.keys)) {
      (ingredients[i.blueprintId] ??= []).add(BlueprintIngredient(
          name: i.name, quantity: i.quantity, quantityScu: i.quantityScu));
    }
    final drops = <String, List<BlueprintDrop>>{};
    for (final (:drop, :mission) in await _db.dropsOf(rows.keys)) {
      (drops[drop.blueprintId] ??= []).add(BlueprintDrop(
        missionTitle: mission.title,
        giver: mission.giver,
        illegal: mission.illegal,
        dropChance: drop.dropChance,
        poolSize: drop.poolSize,
      ));
    }
    return [
      for (final b in rows.values)
        BlueprintInfo(
          id: b.id,
          name: b.name,
          outputType: b.outputType,
          grade: b.grade,
          outputItemId: b.outputItemId,
          craftSeconds: b.craftSeconds,
          defaultAvailable: b.defaultAvailable,
          ingredients: ingredients[b.id] ?? const [],
          drops: drops[b.id] ?? const [],
        ),
    ];
  }

  Future<List<LoreCandidate>> _blueprintCandidates(List<BlueprintRow> rows) async => [
        for (final b in rows)
          LoreCandidate(
            ref: EntityRef(kind: EntityKind.blueprint, id: b.id, name: b.name),
            facts: {
              'name': b.name,
              'type': b.outputType,
              if (b.grade != null) LoreAttribute.grade.factKey: b.grade!,
            },
          ),
      ];

  // ---- rankings ---------------------------------------------------------

  /// "Fastest light fighter": the top [kMaxRanked] of the scope by the
  /// attribute's [LoreAttribute.rankMeasure], in order, each carrying the
  /// value it was ranked on. Never asks "which size?" — the list is the
  /// answer.
  Future<LoreContext> _rankedByMeasure(QuestionFrame frame, Ranking ranking) async {
    final measure = ranking.attribute.rankMeasure!;
    final scope = await _scopeFor(frame, ranking);
    final descending = ranking.order == RankOrder.highest;
    final rows = scope.ids?.isEmpty ?? false
        ? const <({EntityKind kind, String id, double value})>[]
        : await _db.rankByMeasure(
            measure,
            descending: descending,
            limit: kMaxRanked,
            kind: scope.kind,
            within: scope.ids,
            positiveOnly: !descending && !_signedMeasures.contains(measure),
          );

    List<String> idsOf(EntityKind k) => [for (final r in rows) if (r.kind == k) r.id];
    final built = [
      ...await _itemCandidates(await _db.itemsByIds(idsOf(EntityKind.item))),
      ...await _shipCandidates(await _db.shipsByIds(idsOf(EntityKind.ship)),
          includeLoadout: false),
      ...await _commodityCandidates(await _db.commoditiesByIds(idsOf(EntityKind.commodity))),
    ];
    final byRef = {for (final c in built) (c.ref.kind, c.ref.id): c};
    final unit = measure.unit;
    final candidates = [
      for (final r in rows)
        if (byRef[(r.kind, r.id)] case final c?)
          LoreCandidate(
            ref: c.ref,
            facts: c.facts,
            facetValues: c.facetValues,
            measures: c.measures,
            // Printed the way answers print it ("98.7 Gm"); a composite
            // like speed has no one-measure format, so the bare value.
            rankValue: ranking.attribute.format({measure: MeasureValue.number(r.value)}) ??
                '${MeasureValue.number(r.value)}${unit == null ? '' : ' $unit'}',
          ),
    ];
    final kinds = rows.map((r) => r.kind).toSet();
    return LoreContext(
      frame: frame,
      candidates: candidates,
      rankScope: scope.label ?? (kinds.length == 1 ? _kindPlural[kinds.single] : null),
    );
  }

  /// What a measure ranking ranks across, from the question: a family hit
  /// narrowed by its slots ("size 3 laser repeater"), else a ship role named
  /// in [Ranking.scopeWords] ("light fighter"; a bare head noun such as
  /// "fighter" covers every fighter role), else a kind noun ("ship",
  /// "weapon", "ore"), else everything that has the measure.
  Future<({String? label, EntityKind? kind, List<String>? ids})> _scopeFor(
      QuestionFrame frame, Ranking ranking) async {
    final hit = frame.entityHits.firstOrNull;
    if (hit != null && isGroupId(hit.ref.id)) {
      // "Which Hornet is the fastest" ranks the series' own members.
      var ids = _members(hit);
      if (hit.ref.kind == EntityKind.item) {
        ids = [
          for (final c in _applySlotFilter(
              await _itemCandidates(await _db.itemsByIds(ids)), frame.slots))
            c.ref.id,
        ];
      }
      return (label: _plural(hit.ref.name), kind: hit.ref.kind, ids: ids);
    }
    if (hit != null && hit.family != null && hit.ref.id == hit.family) {
      final items = _applySlotFilter(
          await _itemCandidates(await _db.itemsOfFamilyType(hit.family!)), frame.slots);
      final size = frame.slots[Facet.size];
      return (
        label: _plural('${size == null ? '' : 'size $size '}${hit.ref.name}'),
        kind: EntityKind.item,
        ids: [for (final c in items) c.ref.id],
      );
    }

    final words = [
      for (final w in ranking.scopeWords.split(' '))
        if (w.isNotEmpty) _singular(w),
    ];
    final text = ' ${words.join(' ')} ';
    for (final role in _rolesLongestFirst) {
      final singularRole = role.split(' ').map(_singular).join(' ');
      if (text.contains(' $singularRole ')) {
        return (label: _rolePlural(role), kind: EntityKind.ship, ids: _shipsByRole[role]!.toList());
      }
    }
    for (final w in words) {
      // A kind noun is never a role head — "Medium Freight / Gun Ship" has a
      // "gun ship" part, and "fastest ship" must still mean every ship.
      if (_kindNouns.contains(w)) continue;
      final head = _roleHeadSynonyms[w] ?? w;
      final ids = {
        for (final e in _shipsByRole.entries)
          if (e.key.split(' ').last == head) ...e.value,
      };
      if (ids.isNotEmpty) return (label: _rolePlural(head), kind: EntityKind.ship, ids: ids.toList());
    }
    for (final w in words) {
      switch (w) {
        case 'ship' || 'vehicle' || 'craft' || 'spaceship':
          return (label: 'ships', kind: EntityKind.ship, ids: null);
        case 'weapon' || 'gun':
          return (
            label: 'weapons',
            kind: EntityKind.item,
            ids: await _db.itemIdsOfKind(ItemKind.weaponGun.name),
          );
        case 'missile':
          return (
            label: 'missiles',
            kind: EntityKind.item,
            ids: await _db.itemIdsOfKind(ItemKind.missile.name),
          );
        case 'ore' || 'mineral' || 'rock' || 'commodity':
          return (label: 'ores', kind: EntityKind.commodity, ids: null);
      }
    }
    return (label: null, kind: null, ids: null);
  }

  /// Best first on the asked side ([Ranking.side]); listings without a price
  /// on that side are dropped, and each place keeps only its best terminal.
  static List<ShopListing> _rankListings(List<ShopListing> all, Ranking ranking) {
    double? price(ShopListing l) => l.priceOn(ranking.side!);
    final priced = all.where((l) => price(l) != null).toList()
      ..sort((a, b) => ranking.order == RankOrder.highest
          ? price(b)!.compareTo(price(a)!)
          : price(a)!.compareTo(price(b)!));
    final seen = <String>{};
    return [
      for (final l in priced)
        if (seen.add(l.path.place?.id ?? l.shopName)) l,
    ];
  }

  // ---- candidates -----------------------------------------------------

  Future<List<LoreCandidate>> _buildCandidates(QuestionFrame frame) async {
    final topHit = frame.entityHits.isNotEmpty ? frame.entityHits.first : null;
    final wantLoadout = frame.askedAbout.contains(LoreAttribute.loadout);

    if (topHit == null) {
      final shipId = frame.addressedShipId;
      if (shipId == null) return const [];
      final ships = await _db.shipsByIds([shipId]);
      return _shipCandidates(ships, includeLoadout: wantLoadout);
    }

    final group = isGroupId(topHit.ref.id) ? _members(topHit) : null;
    switch (topHit.ref.kind) {
      case EntityKind.item:
        // A family-only hit (ref.id == family, e.g. "laser repeater") or a
        // group ("missile rack") wants every member so disambiguation has
        // something to work with; a hit that named one exact item is
        // already unambiguous.
        final items = group != null
            ? await _db.itemsByIds(group)
            : topHit.ref.id == topHit.family
                ? await _db.itemsOfFamilyType(topHit.family!)
                : await _db.itemsByIds([topHit.ref.id]);
        return _applySlotFilter(await _itemCandidates(items), frame.slots);
      case EntityKind.ship:
        // A series ("hornet") answers across every variant, name order.
        final ships = await _db.shipsByIds(group ?? [topHit.ref.id]);
        if (group != null) ships.sort((a, b) => a.name.compareTo(b.name));
        return _shipCandidates(ships, includeLoadout: wantLoadout);
      case EntityKind.commodity:
        final commodities = await _db.commoditiesByIds([topHit.ref.id]);
        return _commodityCandidates(commodities);
      case EntityKind.location:
        final locations = await _db.locationsByIds([topHit.ref.id]);
        return _locationCandidates(locations);
      case EntityKind.blueprint:
        return _blueprintCandidates(await _db.blueprintsByIds([topHit.ref.id]));
    }
  }

  Future<List<LoreCandidate>> _itemCandidates(List<Item> rows) async {
    final mfrIds = rows.map((i) => i.manufacturerId).whereType<String>().toSet();
    final mfrNames = await _manufacturerNames(mfrIds);
    final measures = await _db.attributesOf(EntityKind.item, rows.map((i) => i.id));
    return [
      for (final i in rows)
        LoreCandidate(
          ref: EntityRef(kind: EntityKind.item, id: i.id, name: i.name),
          facts: {
            'name': i.name,
            'type': i.type,
            if (i.subType != null) 'subtype': i.subType!,
            'class': ?_weaponClass(i),
            if (i.size != null) LoreAttribute.size.factKey: '${i.size}',
            if (i.grade != null) LoreAttribute.grade.factKey: i.grade!,
            if (i.manufacturerId != null)
              LoreAttribute.manufacturer.factKey:
                  mfrNames[i.manufacturerId] ?? i.manufacturerId!,
            ...measureFacts(measures[i.id] ?? const {}, _itemMeasureFacts),
          },
          facetValues: {
            Facet.size: i.size?.toString(),
            Facet.grade: i.grade,
          },
          measures: measures[i.id] ?? const {},
        ),
    ];
  }

  Future<List<LoreCandidate>> _shipCandidates(List<Ship> rows,
      {required bool includeLoadout}) async {
    final mfrIds = rows.map((s) => s.manufacturerId).whereType<String>().toSet();
    final mfrNames = await _manufacturerNames(mfrIds);
    final measures = await _db.attributesOf(EntityKind.ship, rows.map((s) => s.id));
    final out = <LoreCandidate>[];
    for (final s in rows) {
      final stats = measures[s.id] ?? const {};
      final facts = <String, String>{
        'name': s.name,
        if (s.manufacturerId != null)
          LoreAttribute.manufacturer.factKey: mfrNames[s.manufacturerId] ?? s.manufacturerId!,
        'role': s.role,
        if (s.sizeClass != null) 'size class': s.sizeClass!,
        ...measureFacts(stats, _shipCrewFacts),
        if (s.hardpointSummary.isNotEmpty) 'hardpoints': s.hardpointSummary,
        ...measureFacts(stats, _shipMeasureFacts),
      };
      if (includeLoadout) {
        final loadoutFact = await _loadoutFact(s.id);
        if (loadoutFact != null) facts[LoreAttribute.loadout.factKey] = loadoutFact;
      }
      out.add(LoreCandidate(
        ref: EntityRef(kind: EntityKind.ship, id: s.id, name: s.name),
        facts: facts,
        measures: stats,
      ));
    }
    return out;
  }

  /// "laser repeater" for a `KLWE:WeaponGun:LaserRepeater` gun — the weapon
  /// line `parseItem` keys the family on, which reads far better in an answer
  /// than the API's generic `type` ("WeaponGun" -> "gun"). Weapons only (a
  /// personal one's line is "sniper rifle"): for other kinds the family's
  /// last segment is a coarse `sub_type`.
  static String? _weaponClass(Item i) {
    if (i.kind != ItemKind.weaponGun.name && i.kind != ItemKind.fpsWeapon.name) return null;
    final parts = i.family.split(':');
    if (parts.length < 3 || parts.last == 'Generic') return null;
    final camel = parts.last;
    final buf = StringBuffer();
    for (var k = 0; k < camel.length; k++) {
      final ch = camel[k];
      if (k > 0 && ch.toUpperCase() == ch && ch.toLowerCase() != ch) buf.write(' ');
      buf.write(ch.toLowerCase());
    }
    return buf.toString();
  }

  /// A stock loadout as one short, speakable list, grouped in code (a small
  /// model miscounts if left to summarise): guns by name with counts,
  /// missiles and racks as totals, components by name + what they are —
  /// "2 CF-337 Panther Repeaters, a Mantis GT-220 Gatling, 6 missiles on 4
  /// racks, 2 AllStop shields and a Regulus power plant". Makers are left
  /// out; ask about one part for its details. Every row's item exists —
  /// `corpus_integrity.dart` drops stub rows at build time, so a miss here
  /// means a corrupt corpus and throws.
  Future<String?> _loadoutFact(String shipId) async {
    final rows = await _db.loadoutOf(shipId);
    if (rows.isEmpty) return null;
    final items = await _db.itemsByIds(rows.map((r) => r.itemId).toSet());
    final byId = {for (final i in items) i.id: i};

    final guns = <String, int>{};
    final parts = <String, ({String name, String noun, int count})>{};
    var missiles = 0;
    var racks = 0;
    for (final r in rows) {
      final item = byId[r.itemId] ??
          (throw StateError('Loadout of $shipId names unknown item ${r.itemId} — '
              'the corpus failed its build-time integrity check.'));
      if (item.kind == ItemKind.missile.name) {
        missiles++;
      } else if (item.kind == ItemKind.missileRack.name) {
        racks++;
      } else if (item.kind == ItemKind.weaponGun.name) {
        guns[item.name] = (guns[item.name] ?? 0) + 1;
      } else {
        final noun = _kLoadoutNouns[item.kind] ?? 'component';
        final key = '${item.name}|$noun';
        final seen = parts[key];
        parts[key] = (name: item.name, noun: noun, count: (seen?.count ?? 0) + 1);
      }
    }
    String counted(int n, String singular) => n == 1 ? '1 $singular' : '$n ${singular}s';
    // Stable, readable order: most-mounted guns first, components by kind.
    final gunOrder = guns.entries.toList()
      ..sort((a, b) => b.value != a.value ? b.value.compareTo(a.value) : a.key.compareTo(b.key));
    const nounOrder = ['shield', 'power plant', 'cooler', 'quantum drive', 'component'];
    final partOrder = parts.values.toList()
      ..sort((a, b) => nounOrder.indexOf(a.noun) != nounOrder.indexOf(b.noun)
          ? nounOrder.indexOf(a.noun).compareTo(nounOrder.indexOf(b.noun))
          : a.name.compareTo(b.name));
    return naturalJoin([
      for (final e in gunOrder)
        e.value == 1 ? '${_article(e.key)} ${e.key}' : '${e.value} ${_pluralName(e.key)}',
      if (missiles > 0)
        racks > 0
            ? '${counted(missiles, 'missile')} on ${counted(racks, 'rack')}'
            : counted(missiles, 'missile'),
      if (missiles == 0 && racks > 0) counted(racks, 'missile rack'),
      for (final p in partOrder)
        p.count == 1
            ? '${_article(p.name)} ${p.name} ${p.noun}'
            : '${p.count} ${p.name} ${p.noun}s',
    ]);
  }

  Future<List<LoreCandidate>> _commodityCandidates(List<Commodity> rows) async {
    final measures = await _db.attributesOf(EntityKind.commodity, rows.map((c) => c.id));
    return [
      for (final c in rows)
        LoreCandidate(
          ref: EntityRef(kind: EntityKind.commodity, id: c.id, name: c.name),
          facts: {
            'name': c.name,
            'kind': c.kind,
            ...measureFacts(measures[c.id] ?? const {}, _commodityMeasureFacts),
          },
          measures: measures[c.id] ?? const {},
        ),
    ];
  }

  List<LoreCandidate> _locationCandidates(List<Location> rows) => [
        for (final l in rows)
          LoreCandidate(
            ref: EntityRef(kind: EntityKind.location, id: l.id, name: l.name),
            facts: {'name': l.name, 'kind': l.kind},
          ),
      ];

  Future<Map<String, String>> _manufacturerNames(Set<String> ids) async {
    if (ids.isEmpty) return const {};
    final rows = await _db.manufacturersByIds(ids);
    return {for (final m in rows) m.id: m.name};
  }

  List<LoreCandidate> _applySlotFilter(
      List<LoreCandidate> raw, Map<Facet, String> slots) {
    if (slots.isEmpty) return raw;
    return raw
        .where((c) => slots.entries.every((e) => c.facetValues[e.key] == e.value))
        .toList(growable: false);
  }

  /// A facet is missing when two or more surviving candidates disagree on it
  /// and the question didn't already pin it down via [QuestionFrame.slots].
  List<Facet> _missingFacets(QuestionFrame frame, List<LoreCandidate> candidates) {
    if (candidates.length <= 1) return const [];
    final missing = <Facet>[];
    for (final facet in _facetPriority) {
      if (frame.slots.containsKey(facet)) continue;
      final values = candidates.map((c) => c.facetValues[facet]).toSet();
      if (values.length > 1) missing.add(facet);
    }
    return missing;
  }

  // ---- passages ---------------------------------------------------------

  Future<List<LorePassage>> _retrievePassages(
      QuestionFrame frame, List<LoreCandidate> candidates, TraceRecorder? trace) async {
    final embedder = _embedder;
    final vectors = _vectors;
    if (embedder == null || vectors == null) return const [];

    // Nothing named resolved: search on the subject words alone. The whole
    // question pulls toward its attribute words instead — found live:
    // "What's the Hornet's radar signature?" came back with a radar item.
    final subject = candidates.isEmpty
        ? matchAttributesWithRest(normalizeName(frame.rawText)).rest
        : '';
    final queryText = frame.kind == QuestionKind.identifyShip
        ? frame.descriptors.join(' ')
        : subject.isNotEmpty
            ? subject
            : frame.rawText;
    if (queryText.trim().isEmpty) return const [];

    final query = await _timed(trace, 'Embed question', () => embedder.embed(queryText),
        detail: (_) => '"$queryText"');
    final boostRefs = candidates.map((c) => c.ref.id).toSet();
    List<({int id, String kind, String? entityRef, double score})> search() =>
        vectors.topK(query, boostRefs: boostRefs);
    var hits = trace == null
        ? search()
        : trace.stepSync('Vector search', search, detail: (_) => '${vectors.length} chunks');
    if (frame.kind == QuestionKind.identifyShip) {
      hits = hits.where((h) => h.kind == 'ship').toList(growable: false);
    }
    if (hits.isEmpty) return const [];

    final chunks = await _db.chunksByIds(hits.map((h) => h.id));
    final byId = {for (final c in chunks) c.id: c};
    // Nothing named resolved: a passage is the whole answer, so it must be
    // about what was asked, not merely close to it ("what are my
    // blueprints?" once got the Code Blue Apparel article).
    final standsAlone = candidates.isEmpty && frame.kind != QuestionKind.identifyShip;
    return [
      for (final h in hits)
        if (byId[h.id] case final chunk?
            when !standsAlone || passageAnswers(title: chunk.title, question: frame.rawText))
          LorePassage(
            chunkId: chunk.id,
            title: chunk.title,
            body: chunk.body,
            sourceRef: chunk.sourceRef,
            license: chunk.license,
            score: h.score,
            kind: chunk.kind,
          ),
    ];
  }

  // ---- joins --------------------------------------------------------

  Future<List<String>> _stockOnShips(List<String> itemIds) async {
    final rows = await _db.shipsCarrying(itemIds);
    if (rows.isEmpty) return const [];
    final ships = await _db.shipsByIds(rows.map((r) => r.shipId).toSet());
    final nameById = {for (final s in ships) s.id: s.name};
    return rows.map((r) => nameById[r.shipId]).whereType<String>().toSet().toList();
  }

  Future<List<ShopListing>> _listingsFor(List<String> ids) async {
    final rows = await _db.listingsForItems(ids);
    return [
      for (final r in rows)
        ShopListing(
          shopName: r.shopName,
          path: r.locationId == null ? PlacePath.none : _pathFor(r.locationId!),
          priceBuy: r.priceBuy,
          priceSell: r.priceSell,
          priceRent: r.priceRent,
        ),
    ];
  }

  /// Richest sites first, one entry per place — the same belt can appear once
  /// per method (ship/ROC/hand), and the answer lists places, not methods:
  /// the richest row stands for the place, and the others' methods ride
  /// along ([MineSite.alsoBy]) so "mined by ship or ROC" stays true.
  Future<List<MineSite>> _mineSites(List<String> commodityIds) async {
    final byPlace = <String, List<MineableSiteRow>>{};
    for (final id in commodityIds) {
      for (final s in await _db.sitesFor(id)) {
        (byPlace[s.locationId] ??= []).add(s);
      }
    }
    final sites = [
      for (final rows in byPlace.values)
        () {
          final best = rows.reduce(
              (a, b) => (b.yieldPercent ?? -1) > (a.yieldPercent ?? -1) ? b : a);
          return MineSite(
            path: _pathFor(best.locationId),
            note: best.note,
            relativeYield: best.yieldPercent,
            method: best.method,
            alsoBy: {for (final r in rows) r.method}..remove(best.method),
          );
        }(),
    ];
    return sites..sort((a, b) => (b.relativeYield ?? -1).compareTo(a.relativeYield ?? -1));
  }

  /// Nearest-first ancestor path ("Magda", "Hurston", "Stanton") walked in
  /// memory over the cached [_locationsById] map — a few hundred rows, no
  /// per-call query. Stage 1's integrity check rejects parent cycles; the
  /// seen-set only keeps a hand-edited corpus from looping.
  PlacePath _pathFor(String locationId) {
    final nodes = <PlaceNode>[];
    final seen = <String>{};
    String? id = locationId;
    while (id != null && seen.add(id)) {
      final loc = _locationsById[id];
      if (loc == null) break;
      nodes.add(PlaceNode(id: loc.id, name: loc.name, kind: loc.kind));
      id = loc.parentId;
    }
    return PlacePath(nodes);
  }
}
