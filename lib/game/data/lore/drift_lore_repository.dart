/// The [LoreRepository] implementation backed by [UniverseDatabase] — turns
/// a [QuestionFrame] (already carrying [QuestionFrame.entityHits] from
/// [resolveEntities]) into a [LoreContext] (`docs/lore-rag-plan.md` §3).
library;

import '../../../core/ml/text_embedder.dart';
import '../../../core/text/natural_join.dart';
import '../../../core/text/normalize.dart';
import '../../../core/trace/command_trace.dart';
import '../../domain/lore/passage_relevance.dart';
import '../../domain/lore/place_guide.dart';
import '../../domain/lore/exploration.dart';
import '../../domain/lore/lore_entities.dart';
import '../../domain/lore/question_parser.dart' show listHits;
import '../db/database.dart';
import 'blueprint_infos.dart';
import 'chunk_vectors.dart';
import 'entity_index.dart';
import 'exploration_loader.dart';
import 'passage_pieces.dart';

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
  LoreAttribute.damageReduction,
  LoreAttribute.gforce,
  LoreAttribute.radiation,
  LoreAttribute.carryCapacity,
  LoreAttribute.precision,
  LoreAttribute.projectileSpeed,
  LoreAttribute.weaponModifiers,
  LoreAttribute.zoom,
];
const _shipCrewFacts = [LoreAttribute.crew, LoreAttribute.cargo];
const _shipMeasureFacts = [
  LoreAttribute.length,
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


/// Role heads that read as a plural noun ("light fighters"); any other role
/// reads as `<role> ships` ("medium freight ships", "racing ships").
const _countableRoleHeads = {
  'fighter', 'bomber', 'gunship', 'dropship', 'interceptor', 'corvette',
  'frigate', 'destroyer', 'tank', 'carrier', 'pathfinder',
};

/// Facets each kind breaks down and narrows by, in the order an overview
/// uses them.
const _kListFacets = {
  ListKind.item: [ListFacet.type, ListFacet.maker, ListFacet.size, ListFacet.grade],
  ListKind.ship: [ListFacet.role, ListFacet.maker],
  ListKind.commodity: [ListFacet.type, ListFacet.method],
  ListKind.blueprint: [ListFacet.type, ListFacet.giver, ListFacet.maker, ListFacet.start],
  ListKind.location: [ListFacet.type],
  ListKind.mission: [ListFacet.giver, ListFacet.illegal],
  ListKind.terminal: <ListFacet>[],
  ListKind.manufacturer: [ListFacet.makes],
};

/// The kinds a list request that names no kind is tried as, by its words.
const _kImplicitKinds = [
  ListKind.ship, ListKind.item, ListKind.commodity, ListKind.location, ListKind.manufacturer,
  ListKind.mission, ListKind.terminal, ListKind.blueprint,
];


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


String _plural(String phrase) => phrase.endsWith('s') ? phrase : '${phrase}s';

String _rolePlural(String role) =>
    _countableRoleHeads.contains(role.split(' ').last) ? _plural(role) : '$role ships';

class DriftLoreRepository implements LoreRepository {
  DriftLoreRepository(this._db,
      {TextEmbedder? embedder, PlaceGuide places = const PlaceGuide.none()})
      : _embedder = embedder,
        _bundledGuide = places,
        _guide = places;

  final UniverseDatabase _db;
  final TextEmbedder? _embedder;

  /// The app's own copy of the place lines, for data that carries none.
  final PlaceGuide _bundledGuide;
  PlaceGuide _guide;

  /// The guide's line by location id, and the locations another one stands
  /// for ("Pyro II" is Monox).
  final Map<String, String> _placeLines = {};
  final Set<String> _replacedPlaces = {};

  EntityIndex? _entityIndex;
  ChunkVectors? _vectors;

  /// Everything a list question can list, built on the first one.
  ExplorationIndex? _exploration;
  Map<String, Location> _locationsById = const {};


  @override
  Future<void> warmUp() async {
    if (_entityIndex != null) return;
    final names = await _db.allEntityNames();
    final locations = await _db.allLocations();
    _locationsById = {for (final l in locations) l.id: l};
    // The lines the data carries are newer than the ones this app came with.
    final stored = (await _db.corpusMeta())[PlaceGuide.metaKey];
    _guide = stored == null ? _bundledGuide : PlaceGuide.fromJson(stored);
    _entityIndex = EntityIndex.build(_withPlaceNames(names));
    _vectors = await ChunkVectors.load(_db.streamChunkVectors());

  }

  /// [names] with what the place guide adds: the places the data doesn't
  /// list, their other names, and numbered places said with a digit or a
  /// word ("Nyx 1", "Nyx one").
  List<EntityName> _withPlaceNames(List<EntityName> names) {
    final byName = {for (final l in _locationsById.values) l.nameNorm: l};
    final extra = <EntityName>[];
    EntityName said(Location l, String nameNorm) => EntityName(
        id: l.id, name: l.name, nameNorm: nameNorm, kind: EntityKind.location.name, fuzzy: false);

    for (final note in _guide.notes) {
      final norm = normalizeName(note.name);
      var place = byName[norm];
      if (place == null) {
        // A place of the guide's own; one the data merely lacks today
        // (a partial database) is left alone.
        final parent = note.parent == null ? null : byName[normalizeName(note.parent!)];
        if (parent == null) continue;
        place = Location(
            id: 'guide:$norm',
            name: note.name,
            nameNorm: norm,
            kind: note.kind!,
            parentId: parent.id);
        _locationsById[place.id] = place;
        byName[norm] = place;
        extra.add(EntityName(
            id: place.id, name: place.name, nameNorm: norm, kind: EntityKind.location.name));
      }
      _placeLines[place.id] = note.line;
      for (final alias in note.aliases.map(normalizeName)) {
        final other = byName[alias];
        if (other != null) _replacedPlaces.add(other.id);
        extra.add(said(place, alias));
        extra.addAll([for (final form in numberedForms(alias)) said(place, form)]);
      }
    }
    final aliased = {for (final e in extra) e.nameNorm};
    for (final l in _locationsById.values) {
      for (final form in numberedForms(l.nameNorm)) {
        if (!aliased.contains(form)) extra.add(said(l, form));
      }
    }
    return [
      for (final n in names)
        if (n.kind != EntityKind.location.name || !_replacedPlaces.contains(n.id)) n,
      ...extra,
    ];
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
    if (frame.listing case final request?) {
      final index = _exploration ??= await _timed<ExplorationIndex>(
          trace, 'Index', () => loadExplorationIndex(_db),
          detail: (i) => '${ListKind.values.fold<int>(0, (n, k) => n + i.all(k).length)} things');
      return _timed(trace, 'List', () async => _listed(frame, request, index),
          detail: (ctx) => '${ctx.list?.total ?? 0} found');
    }
    if (frame.comparison != null) {
      final compared = await _timed(trace, 'Compare', () => _compared(frame),
          detail: (cs) => cs == null ? 'not one thing each' : '${cs.length} compared');
      if (compared != null) return LoreContext(frame: frame, candidates: compared, onlineData: _db.hasOnlineData);
    }
    final ranking = frame.ranking;
    if (ranking != null && !ranking.byPlace) {
      final index = _exploration ??= await _timed<ExplorationIndex>(
          trace, 'Index', () => loadExplorationIndex(_db),
          detail: (i) => '${ListKind.values.fold<int>(0, (n, k) => n + i.all(k).length)} things');
      final ranked = await _timed(trace, 'Rank', () => _rankThings(frame, ranking, index),
          detail: (ctx) => '${ctx?.candidates.length ?? 0} ranked');
      if (ranked != null) return ranked;
      // Nothing to rank it by: it's answered as a plain question, without
      // the stat the ranking read into it.
      return retrieve(
          frame.copyWith(dropRanking: true, attributes: {
            for (final a in frame.attributes)
              if (a != ranking.attribute) a,
          }),
          trace: trace);
    }
    var candidates = await _timed(trace, 'Candidates', () => _buildCandidates(frame),
        detail: (cs) => '${cs.length} found');
    var passages = await _retrievePassages(frame, candidates, trace);
    // "How did the Siege of Tiber end?" names an article and only contains the
    // system Tiber: the article answers, not the place.
    final article = _articleOverPlaces(frame, candidates, passages);
    if (article != null) {
      candidates = const [];
      passages = [article, ...passages.where((p) => p.chunkId != article.chunkId)];
    }
    final missing = _missingFacets(frame, candidates);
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
    if (ranking != null && ranking.attribute == LoreAttribute.price) {
      listings = _rankListings(listings, ranking);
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
      onlineData: _db.hasOnlineData,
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
    return loadBlueprintInfos(_db, [
      if (itemIds.isNotEmpty) ...await _db.blueprintsMaking(itemIds),
      if (names.isNotEmpty) ...await _db.blueprintsNamed(names),
    ]);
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

  // ---- lists: "list me some blueprints" -----------------------------------

  /// A list question's set: the request resolved into a query (unless a
  /// follow-up brought one already), run, and summarised.
  LoreContext _listed(QuestionFrame frame, ListRequest request, ExplorationIndex index) {
    final resolved = request.query == null ? _listQuery(frame, request, index) : null;
    final query = request.query ?? resolved?.query;
    if (query == null) {
      return LoreContext(
      onlineData: _db.hasOnlineData,
        frame: frame,
        list: const ListResult(
            query: ListQuery(ListKind.item), label: '', entries: [], namesNothing: true),
      );
    }
    final unmatched = resolved?.unmatched ?? const <String>[];
    final placeFacet = placeFacetFor(query.kind, request.verb);
    // Things of one name listed once (the corpus holds a ship twice when
    // it flies in two modes, a part once per ship it's built for).
    List<Explorable> distinct(List<Explorable> all) {
      final seen = <String>{};
      return [for (final e in all) if (seen.add(e.name)) e];
    }

    var matches = distinct(index.run(query));
    // "… by speed" that nothing has, or the kind's own key stat.
    final sortKey = _listSortKey(query, request, matches);
    final sorted = query.sortedBy(sortKey);
    if (sortKey != query.sortKey) matches = distinct(index.run(sorted));

    final facets = _kListFacets[query.kind] ?? const <ListFacet>[];
    final open = [for (final f in facets) if (!sorted.filters.containsKey(f)) f];
    ListFacet? breakdownFacet;
    var breakdown = const <({String value, String label, int count})>[];
    for (final f in open) {
      final rows = index.breakdown(matches, f);
      if (rows.length > 1) {
        breakdownFacet = f;
        breakdown = rows;
        break;
      }
    }
    final next = [
      for (final f in open)
        if (f != ListFacet.start && index.breakdown(matches, f).length > 1) f,
    ].take(2).toList();
    final starts = query.kind == ListKind.blueprint && !sorted.filters.containsKey(ListFacet.start)
        ? matches.where((e) => e.facets.containsKey(ListFacet.start)).length
        : 0;

    // Nothing: say what the same list without its last filter has.
    ({String label, int total})? broader;
    if (matches.isEmpty && sorted.filters.isNotEmpty) {
      final wider = sorted.without(sorted.filters.keys.last);
      broader = (label: _listLabel(wider, request.verb), total: distinct(index.run(wider)).length);
    }

    return LoreContext(
      onlineData: _db.hasOnlineData,
      frame: frame,
      list: ListResult(
        query: sorted,
        label: _listLabel(sorted, request.verb),
        entries: [
          for (final e in matches)
            ListEntry(
              id: e.id,
              name: e.name,
              keyText: sortKey == null ? null : listKeyText(sortKey, e.sort[sortKey]),
            ),
        ],
        sortHeading: sortKey == null || !matches.any((e) => e.sort[sortKey] != null)
            ? null
            : listSortHeading(sortKey),
        breakdownFacet: breakdownFacet,
        breakdown: [
          for (final r in breakdown.take(kBreakdownShown)) (label: r.label, count: r.count),
        ],
        nextFacets: next,
        narrowers: index.narrowersFor(query.kind, matches, facets.toSet()),
        startCount: starts == 0 ? null : starts,
        unmatched: unmatched,
        broader: broader,
        placeFacet: placeFacet,
        overview: request.kinds,
      ),
    );
  }

  /// What a list request asks for, or null when it names nothing listable.
  /// The kind comes from its first kind noun, else its verb ("what can I
  /// *mine*"), else a family or group it names, else the first kind whose
  /// phrases it uses; filters from its words, its family/group hit, its
  /// size/grade slots, the place it names and an ingredient.
  ({ListQuery query, List<String> unmatched})? _listQuery(
      QuestionFrame frame, ListRequest request, ExplorationIndex index) {
    final hits = listHits(frame.entityHits);
    bool isSet(EntityHit h) => h.family != null && h.ref.id == h.family;
    // "Laser repeaters": a family said in the plural, resolved in the singular.
    final setHit = hits.where(isSet).firstOrNull ??
        resolveEntities(singularWords(request.words)).where(isSet).firstOrNull;
    final place = hits.where((h) => h.ref.kind == EntityKind.location).firstOrNull?.ref ?? frame.near;
    final words = request.words;

    var kind = switch (request.verb) {
      ListVerb.craft => ListKind.blueprint,
      ListVerb.mine => ListKind.commodity,
      ListVerb.sell when request.kind == null => ListKind.commodity,
      _ => request.kind,
    };
    kind ??= switch (setHit?.ref.kind) {
      EntityKind.ship => ListKind.ship,
      EntityKind.item => ListKind.item,
      _ => null,
    };
    kind ??= request.verb == ListVerb.buy ? ListKind.item : null;
    kind ??= _kImplicitKinds.where((k) => index.names(k, words)).firstOrNull;
    if (kind == null) return null;

    var query = ListQuery(kind);
    final found = index.resolve(kind, words);
    for (final v in found.values) {
      query = query.narrowed(v);
    }
    if (setHit != null) {
      final label = _plural(setHit.ref.name);
      if (isGroupId(setHit.ref.id)) {
        query = query.narrowed(FacetValue(ListFacet.member, _members(setHit).toSet(), label));
      } else {
        // A family hit names the line across makers ("WeaponGun:LaserRepeater");
        // a thing's family is one maker's ("KLWE:WeaponGun:LaserRepeater").
        final families = {
          for (final f in index.valuesOf(kind, ListFacet.family))
            if (f == setHit.family || f.endsWith(':${setHit.family}')) f,
        };
        query = query.narrowed(FacetValue(ListFacet.family, families, label));
      }
    }
    if (kind == ListKind.item || kind == ListKind.blueprint) {
      if (frame.slots[Facet.size] case final size?) {
        query = query.narrowed(FacetValue(ListFacet.size, {size}, 'size $size'));
      }
      if (frame.slots[Facet.grade] case final grade?) {
        query = query.narrowed(FacetValue(ListFacet.grade, {grade}, 'grade $grade'));
      }
    }
    if (place != null) {
      if (placeFacetFor(kind, request.verb) case final facet?) {
        query = query.narrowed(FacetValue(facet, {place.id}, place.name));
      }
    }
    if (kind == ListKind.blueprint) {
      // "Blueprints that need Hadanite": what it's made from.
      for (final h in hits) {
        if (!isSet(h) && (h.ref.kind == EntityKind.commodity || h.ref.kind == EntityKind.item)) {
          query = query.narrowed(
              FacetValue(ListFacet.ingredient, {normalizeName(h.ref.name)}, h.ref.name));
        }
      }
    }
    // A role or category word the data has none of ("Drake bombers" with no
    // bomber roles) is a filter nothing passes, not a word to drop.
    for (final w in found.rest) {
      if (kListKindNouns.containsKey(w) || firstListNoun(w) == null) continue;
      // A stat word ("ships with shields") is not a category of ship.
      if (index.names(kind, w) || (kind == ListKind.ship && kAttributeWords.contains(w))) continue;
      query = kind == ListKind.ship
          ? query.narrowed(FacetValue(ListFacet.role, const {}, w))
          : query.narrowed(FacetValue(ListFacet.type, const {}, w.endsWith('s') ? w : '${w}s'));
    }
    // Words that named nothing, besides filler and the list nouns themselves.
    final unmatched = [
      for (final w in found.rest)
        if (!kListFillerWords.contains(w) &&
            !kListKindNouns.containsKey(w) &&
            !kShipRoleHeads.contains(w) &&
            firstListNoun(w) == null &&
            !RegExp(r'^\d+$').hasMatch(w) &&
            !kAttributeWords.contains(w))
          w,
    ];
    return (query: query, unmatched: unmatched);
  }

  /// "… by speed" when anything listed has it; else the kind's key stat: a
  /// weapon's DPS, a shield's HP, a fighter's DPS, a freighter's cargo, any
  /// other ship's speed, an ore's yield where the pilot asked, a trade
  /// good's best price. Null when the list has no one stat in common.
  String? _listSortKey(ListQuery query, ListRequest request, List<Explorable> matches) {
    final asked = request.sortKey;
    if (asked != null && matches.any((e) => e.sort.containsKey(asked))) return asked;
    String? common(Map<String, String> keyOf) {
      final keys = {
        for (final e in matches)
          for (final t in e.facets[ListFacet.type] ?? const <String>{}) keyOf[t],
      };
      return keys.length == 1 ? keys.single : null;
    }

    switch (query.kind) {
      case ListKind.item:
        return common(kItemKeyMeasure);
      case ListKind.blueprint:
        return common(kBlueprintKeyMeasure);
      case ListKind.ship:
        final roles = {for (final e in matches) ...?e.facets[ListFacet.role]};
        bool all(RegExp r) => roles.isNotEmpty && roles.every(r.hasMatch);
        if (all(RegExp(r'fighter|bomber|gunship|interceptor|combat|frigate|destroyer|corvette'))) {
          return 'dps';
        }
        if (all(RegExp(r'freight|cargo|hauling|transport'))) return 'cargoScu';
        return 'speedMax';
      case ListKind.commodity:
        final at = query.filters[ListFacet.place];
        if (at != null && at.length == 1) return yieldKey(at.single);
        return kSortSellPrice;
      case ListKind.mission:
        return kSortBlueprints;
      case ListKind.manufacturer:
        return kSortProducts;
      case ListKind.location || ListKind.terminal:
        return null;
    }
  }

  /// "Drake ships", "size 3 laser repeaters", "helmet blueprints from
  /// Vaughn missions", "ores in Pyro".
  String _listLabel(ListQuery q, ListVerb? verb) {
    final l = q.labels;
    final core = switch (q.kind) {
      ListKind.item => l[ListFacet.type] ?? l[ListFacet.family] ?? l[ListFacet.member] ?? 'items',
      ListKind.blueprint =>
        '${l[ListFacet.type] ?? l[ListFacet.family] ?? l[ListFacet.member] ?? ''} blueprints'.trim(),
      ListKind.ship => l[ListFacet.role] == null
          ? l[ListFacet.member] ?? 'ships'
          : _rolePlural(l[ListFacet.role]!),
      ListKind.commodity => l[ListFacet.type] ?? 'commodities',
      ListKind.location => l[ListFacet.type] ?? 'places',
      ListKind.mission => 'missions',
      ListKind.terminal => 'terminals',
      ListKind.manufacturer => 'manufacturers',
    };
    final before = [
      if (q.kind == ListKind.mission) ?l[ListFacet.illegal],
      if (q.kind == ListKind.mission) ?l[ListFacet.giver],
      ?l[ListFacet.maker],
      ?l[ListFacet.size],
      ?l[ListFacet.grade],
    ];
    final after = [
      if (l[ListFacet.place] case final p?) q.kind == ListKind.terminal ? 'at $p' : 'in $p',
      if (l[ListFacet.soldAt] case final p?) 'sold at $p',
      if (l[ListFacet.boughtAt] case final p?) 'you can sell at $p',
      ?l[ListFacet.method],
      if (q.kind == ListKind.blueprint)
        if (l[ListFacet.giver] case final g?) 'from $g missions',
      ?l[ListFacet.start],
      if (l[ListFacet.ingredient] case final i?) 'that need $i',
      if (l[ListFacet.makes] case final m?) 'that make $m',
    ];
    return [...before, core, ...after].join(' ');
  }

  // ---- rankings ---------------------------------------------------------

  /// "Fastest Drake ship": the top [kMaxRanked] of the set the question's
  /// words name — filtered exactly as a list question's — by one stat, in
  /// order, each carrying the value it was ranked on. Never asks "which
  /// size?" — the ranking is the answer. A superlative with no stat named
  /// ("biggest ship") gets the set's main one, filled into the frame so the
  /// answer can name it. Null when there's nothing to rank it by.
  Future<LoreContext?> _rankThings(
      QuestionFrame frame, Ranking ranking, ExplorationIndex index) async {
    final words = ranking.scopeWords.replaceAll(RegExp(r'\bcraft\b'), 'ship');
    // A place narrows a ranking when the question says it, never when it's
    // only where the pilot is; and only where it means something: what an
    // ore is found in, or where a price applies.
    final said = ' ${normalizeName(frame.rawText)} ';
    final near = frame.near;
    final scoped = frame.copyWith(entityHits: [
      for (final h in frame.entityHits)
        if (h.ref.kind != EntityKind.location) h,
    ]);
    var resolved = _listQuery(scoped, ListRequest(words: words, kind: firstListNoun(words)?.kind), index);
    final place = frame.entityHits.where((h) => h.ref.kind == EntityKind.location).firstOrNull?.ref ??
        (near != null && said.contains(' ${normalizeName(near.name)} ') ? near : null);
    if (resolved != null && place != null) {
      final kind = resolved.query.kind;
      if (kind == ListKind.commodity || ranking.attribute == LoreAttribute.price) {
        if (placeFacetFor(kind, null) case final facet?) {
          resolved = (
            query: resolved.query.narrowed(FacetValue(facet, {place.id}, place.name)),
            unmatched: resolved.unmatched,
          );
        }
      }
    }
    final query = resolved?.query;
    var pool = query != null
        ? index.run(query)
        : [
            for (final k in const [ListKind.ship, ListKind.item, ListKind.commodity]) ...index.all(k),
          ];
    final unmatched = resolved?.unmatched ??
        [
          for (final w in singularWords(words).split(' '))
            if (w.isNotEmpty && !kListFillerWords.contains(w) && !kAttributeWords.contains(w)) w,
        ];

    // "The fastest way to earn credits" names no set: nothing to rank.
    if (query == null && unmatched.isNotEmpty) return null;
    final by = _rankStat(ranking, query, pool);
    if (by == null) return null;
    final (:key, :stat) = by;
    // The game gives a rarity to the refined commodity, not the raw ore, so
    // "rarest ore" ranks every commodity that has one.
    if (stat == LoreAttribute.rarity && query?.kind == ListKind.commodity) {
      pool = index.run(query!.without(ListFacet.type));
    }
    final descending = ranking.order == RankOrder.highest;
    final measure = Measure.values.where((m) => m.name == key).firstOrNull;
    // A stat of zero ranks nothing ("0 SCU" among the best haulers), and a
    // lowest-first ranking starts above it.
    final signed = _signedMeasures.contains(measure);
    final ranked = [
      for (final e in pool)
        if (e.sort[key] case final v? when signed || (descending ? v != 0 : v > 0))
          (thing: e, value: v),
    ]..sort((a, b) {
        final byValue = descending ? b.value.compareTo(a.value) : a.value.compareTo(b.value);
        return byValue != 0 ? byValue : a.thing.name.compareTo(b.thing.name);
      });
    // Things of one name ranked once, as a list names them once.
    final seen = <String>{};
    final rows = [
      for (final r in ranked)
        if (seen.add(r.thing.name)) r,
    ].take(kMaxRanked).toList();

    List<String> idsOf(ListKind k) => [for (final r in rows) if (r.thing.kind == k) r.thing.id];
    final built = [
      ...await _itemCandidates(await _db.itemsByIds(idsOf(ListKind.item))),
      ...await _shipCandidates(await _db.shipsByIds(idsOf(ListKind.ship)), includeLoadout: false),
      ...await _commodityCandidates(await _db.commoditiesByIds(idsOf(ListKind.commodity))),
    ];
    final byId = {for (final c in built) c.ref.id: c};
    String printed(double value) {
      if (key == kSortBuyPrice || key == kSortRentPrice || key == kSortSellPrice) {
        return '${formatMeasureNumber(value)} aUEC';
      }
      if (key == kSortRarity) return kRarityOrder[value.toInt() - 1];
      // Printed the way answers print it ("98.7 Gm"); a composite like
      // speed has no one-measure format, so the bare value.
      final number = MeasureValue.number(value);
      return stat.format({measure!: number}) ??
          '$number${measure.unit == null ? '' : ' ${measure.unit}'}';
    }

    final candidates = [
      for (final r in rows)
        if (byId[r.thing.id] case final c?)
          LoreCandidate(
            ref: c.ref,
            facts: c.facts,
            facetValues: c.facetValues,
            measures: c.measures,
            rankValue: printed(r.value),
          ),
    ];
    final kinds = rows.map((r) => r.thing.kind).toSet();
    final filled = ranking.attribute == stat
        ? null
        : ranking.filled(stat, side: key == kSortSellPrice ? PriceSide.sell : null);
    return LoreContext(
      onlineData: _db.hasOnlineData,
      frame: filled == null
          ? frame
          : frame.copyWith(ranking: filled, attributes: {...frame.attributes, stat}),
      candidates: candidates,
      unmatched: unmatched,
      rankScope: query != null
          ? _listLabel(query, null)
          : switch (kinds.length == 1 ? kinds.single : null) {
              ListKind.ship => 'ships',
              ListKind.item => 'items',
              ListKind.commodity => 'commodities',
              _ => null,
            },
    );
  }

  /// The sort key [ranking] ranks [pool] on, and the attribute that names
  /// it: the one asked, the one [pool] has that means the same ("HP" of a
  /// shield generator), else the set's main stat.
  ({String key, LoreAttribute stat})? _rankStat(
      Ranking ranking, ListQuery? query, List<Explorable> pool) {
    final kind = query?.kind;
    bool has(String key) => pool.any((e) => e.sort.containsKey(key));
    ({String key, LoreAttribute stat}) of(LoreAttribute a) => (key: a.rankMeasure!.name, stat: a);
    final asked = ranking.attribute;
    switch (asked) {
      case LoreAttribute.price:
        final key = switch (ranking.side!) {
          PriceSide.buy => kSortBuyPrice,
          PriceSide.sell => kSortSellPrice,
          PriceSide.rent => kSortRentPrice,
        };
        return (key: key, stat: LoreAttribute.price);
      case LoreAttribute.rarity:
        return (key: kSortRarity, stat: LoreAttribute.rarity);
      case final a?:
        if (has(a.rankMeasure!.name)) return of(a);
        final same = switch (a) {
          LoreAttribute.hull => LoreAttribute.shield,
          LoreAttribute.dps => LoreAttribute.missileDamage,
          LoreAttribute.speed => LoreAttribute.missileSpeed,
          LoreAttribute.length => LoreAttribute.mass,
          _ => null,
        };
        if (same != null && has(same.rankMeasure!.name)) return of(same);
        // "Best armor" names what's ranked, not the ship stat of that name.
        final isCategory = kListCategories.any((c) => c.nouns.any(a.phrases.contains));
        if (!isCategory) return of(a);
      case null:
        break;
    }
    switch (kind) {
      case ListKind.ship:
        // How big: its length, or its mass in game data that has no lengths.
        if (kSizeSuperlatives.contains(ranking.word)) {
          return of(has(Measure.length.name) ? LoreAttribute.length : LoreAttribute.mass);
        }
        // The roles asked for; a mining ship's other roles don't count.
        final roles = query?.filters[ListFacet.role] ??
            {for (final e in pool) ...?e.facets[ListFacet.role]};
        bool all(RegExp r) => roles.isNotEmpty && roles.every(r.hasMatch);
        if (all(RegExp(r'freight|cargo|hauling|transport|mining|salvage'))) {
          return of(LoreAttribute.cargo);
        }
        return of(all(RegExp(r'racing')) ? LoreAttribute.speed : LoreAttribute.dps);
      case ListKind.item:
        final types = {for (final e in pool) ...?e.facets[ListFacet.type]};
        if (types.isNotEmpty && types.every((t) => t.startsWith('Char_Armor_'))) {
          return of(LoreAttribute.damageReduction);
        }
        final keys = {for (final t in types) kItemKeyMeasure[t]};
        if (keys.length != 1 || keys.single == null) return null;
        final stat =
            LoreAttribute.values.where((a) => a.rankMeasure?.name == keys.single).firstOrNull;
        return stat == null ? null : of(stat);
      case ListKind.commodity:
        return (key: kSortSellPrice, stat: LoreAttribute.price);
      case ListKind.blueprint ||
            ListKind.location ||
            ListKind.mission ||
            ListKind.terminal ||
            ListKind.manufacturer ||
            null:
        return null;
    }
  }

  /// Best first on the asked side ([Ranking.side]); listings without a price
  /// on that side are dropped, and each place keeps only its best terminal.
  static List<ShopListing> _rankListings(List<ShopListing> all, Ranking ranking) {
    final side = ranking.side!;
    final priced = all.where((l) => l.priceOn(side) != null).toList()
      ..sort(ShopListing.byPrice(side, highestFirst: ranking.order == RankOrder.highest));
    final seen = <String>{};
    return [
      for (final l in priced)
        if (seen.add(l.path.place?.id ?? l.shopName)) l,
    ];
  }

  // ---- candidates -----------------------------------------------------

  /// One candidate per thing a comparison names, in the order said; null
  /// when one of them isn't a single thing (a group, a family, no record).
  Future<List<LoreCandidate>?> _compared(QuestionFrame frame) async {
    final out = <LoreCandidate>[];
    final seen = <EntityRef>{};
    for (final hit in frame.entityHits.where((h) => h.ref.kind != EntityKind.location)) {
      if (!seen.add(hit.ref)) continue;
      final one = await _buildCandidates(
          QuestionFrame(rawText: frame.rawText, kind: frame.kind, entityHits: [hit], attributes: frame.attributes));
      if (one.length != 1) return null;
      out.add(one.single);
    }
    return out.length >= 2 ? out : null;
  }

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
        return _locationCandidates([?_locationsById[topHit.ref.id]]);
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
        LoreAttribute.size.factKey: ?_dimensions(stats),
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

  /// "21 m long, 17.5 m wide and 5.5 m high": how big a ship is.
  static String? _dimensions(Map<Measure, MeasureValue> stats) {
    final long = stats[Measure.length], wide = stats[Measure.width], high = stats[Measure.height];
    return long == null || wide == null || high == null
        ? null
        : '$long m long, $wide m wide and $high m high';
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

  Future<List<LoreCandidate>> _locationCandidates(List<Location> rows) async => [
        for (final l in rows)
          LoreCandidate(
            ref: EntityRef(kind: EntityKind.location, id: l.id, name: l.name),
            facts: {
              'name': l.name,
              'kind': l.kind,
              'about': ?_placeLines[l.id],
              'there': ?await _whatIsThere(l),
            },
          ),
      ];

  /// What a pilot finds at [place], from the game data: "It has Lorville and
  /// 4 moons. You can mine Aphorite, Tin and Aluminum there." Null when the
  /// data lists nothing.
  Future<String?> _whatIsThere(Location place) async {
    final inside = [
      for (final l in _locationsById.values)
        if (l.parentId == place.id &&
            !_replacedPlaces.contains(l.id) &&
            !_guide.uncounted.contains(l.nameNorm))
          l,
    ];
    int count(String kind) => inside.where((l) => l.kind == kind).length;
    String? counted(int n, String noun) => n == 0 ? null : '$n $noun${n == 1 ? '' : 's'}';

    final has = <String>[
      ...switch (place.kind) {
        'system' => [
            ?counted(count('planet'), 'planet'),
            ?counted(count('asteroid_belt'), 'asteroid belt'),
          ],
        'planet' => [
            for (final l in inside)
              if (l.kind == 'landingzone') l.name,
            ?counted(count('moon'), 'moon'),
          ],
        'moon' => [?counted(count('outpost'), 'outpost')],
        _ => const <String>[],
      },
    ];
    final ores = await _db.oresAt(place.id, limit: 3);
    final sold = await _db.soldAt(place.id);
    final sentences = [
      if (has.isNotEmpty) 'It has ${naturalJoin(has)}.',
      if (ores.isNotEmpty) 'You can mine ${naturalJoin(ores)} there.',
      if (sold.isNotEmpty) 'Shops there sell ${naturalJoin(sold)}.',
    ];
    return sentences.isEmpty ? null : sentences.join(' ');
  }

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
    // More than the five kept: a long article is several chunks, and its pieces
    // must not crowd the other articles out before they are collapsed to one.
    List<({int id, String kind, String? entityRef, double score})> search() =>
        vectors.topK(query, k: kPassageSearch, boostRefs: boostRefs);
    var hits = trace == null
        ? search()
        : trace.stepSync('Vector search', search, detail: (_) => '${vectors.length} chunks');
    if (frame.kind == QuestionKind.identifyShip) {
      hits = hits.take(kPassagesKept).where((h) => h.kind == 'ship').toList(growable: false);
    }
    if (hits.isEmpty) return const [];

    final found = await _db.chunksByIds(hits.map((h) => h.id));
    final byId = {for (final c in found) c.id: c};
    hits = onePiecePerArticle(hits, byId).take(kPassagesKept).toList(growable: false);
    final chunks = [for (final h in hits) ?byId[h.id]];
    // Nothing named resolved: a passage is the whole answer, so it must be
    // about what was asked, not merely close to it ("what are my
    // blueprints?" once got the Code Blue Apparel article).
    final standsAlone = candidates.isEmpty && frame.kind != QuestionKind.identifyShip;
    final titles = [for (final c in chunks) c.title];
    bool named(String title, double score) =>
        passageAnswers(title: title, question: frame.rawText) ||
        passageShortName(
            title: title,
            question: frame.rawText,
            others: titles.where((t) => t != title),
            score: score);
    final passages = [
      for (final h in hits)
        if (byId[h.id] case final chunk? when !standsAlone || named(chunk.title, h.score))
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
    // "How did it end?": the embedder scores a question by the article's title
    // words, so the opening piece or a late battle wins, not the ending. What an
    // article says last is where it ended: the closing sentences of the best piece
    // and the one after it. (Measured: docs/rag-book-review.md.)
    if (passages.isNotEmpty && passages.first.kind == 'prose' && asksHowItEnded(frame.descriptors)) {
      final first = passages.first;
      final nextRef = nextPieceRef(first.sourceRef);
      final next = nextRef == null ? null : await _db.pieceOf(first.title, nextRef);
      passages[0] = LorePassage(
        chunkId: first.chunkId,
        title: first.title,
        body: closingSentences(next == null ? first.body : '${first.body}\n${next.body}', kClosingSentences),
        sourceRef: first.sourceRef,
        license: first.license,
        score: first.score,
        kind: first.kind,
      );
    }
    return passages;
  }

  /// The prose passage whose whole title the question says, when every
  /// candidate is a place named only by part of it ([articleNamedOverPlace]).
  LorePassage? _articleOverPlaces(
      QuestionFrame frame, List<LoreCandidate> candidates, List<LorePassage> passages) {
    if (candidates.isEmpty || passages.isEmpty) return null;
    if (candidates.any((c) => c.ref.kind != EntityKind.location)) return null;
    final names = [for (final c in candidates) c.ref.name];
    for (final p in passages) {
      if (p.kind == 'prose' &&
          articleNamedOverPlace(title: p.title, question: frame.rawText, placeNames: names)) {
        return p;
      }
    }
    return null;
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
          itemId: r.itemId,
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
