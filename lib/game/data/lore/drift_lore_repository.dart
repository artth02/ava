/// The [LoreRepository] implementation backed by [UniverseDatabase] — turns
/// a [QuestionFrame] (already carrying [QuestionFrame.entityHits] from
/// [resolveEntities]) into a [LoreContext] (`docs/lore-rag-plan.md` §3).
library;

import 'dart:convert';

import '../../../core/ml/text_embedder.dart';
import '../../../core/text/natural_join.dart';
import '../../domain/lore/lore_entities.dart';
import '../db/database.dart';
import 'chunk_vectors.dart';
import 'entity_index.dart';
import 'ingest/strata_mining_source.dart' show parseRelativeYield;

const _facetPriority = [Facet.size, Facet.grade, Facet.variant, Facet.ship];

class DriftLoreRepository implements LoreRepository {
  DriftLoreRepository(this._db, {TextEmbedder? embedder}) : _embedder = embedder;

  final UniverseDatabase _db;
  final TextEmbedder? _embedder;

  EntityIndex? _entityIndex;
  ChunkVectors? _vectors;
  Map<String, Location> _locationsById = const {};

  @override
  Future<void> warmUp() async {
    if (_entityIndex != null) return;
    final names = await _db.allEntityNames();
    _entityIndex = EntityIndex.build(names);
    _vectors = await ChunkVectors.load(_db.streamChunkVectors());
    final locations = await _db.allLocations();
    _locationsById = {for (final l in locations) l.id: l};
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
  Future<LoreContext> retrieve(QuestionFrame frame) async {
    final candidates = await _buildCandidates(frame);
    final missing = _missingFacets(frame, candidates);
    final passages = await _retrievePassages(frame, candidates);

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
    }

    return LoreContext(
      frame: frame,
      candidates: candidates,
      missingFacets: missing,
      passages: passages,
      listings: listings,
      mineSites: mineSites,
      stockOnShips: stockOnShips,
    );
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

    switch (topHit.ref.kind) {
      case EntityKind.item:
        // A family-only hit (ref.id == family, e.g. "laser repeater") wants
        // every size/grade in the family so disambiguation has something to
        // work with; a hit that named one exact item is already unambiguous.
        final items = topHit.ref.id == topHit.family
            ? await _db.itemsOfFamilyType(topHit.family!)
            : await _db.itemsByIds([topHit.ref.id]);
        return _applySlotFilter(await _itemCandidates(items), frame.slots);
      case EntityKind.ship:
        final ships = await _db.shipsByIds([topHit.ref.id]);
        return _shipCandidates(ships, includeLoadout: wantLoadout);
      case EntityKind.commodity:
        final commodities = await _db.commoditiesByIds([topHit.ref.id]);
        return _commodityCandidates(commodities);
      case EntityKind.location:
        final locations = await _db.locationsByIds([topHit.ref.id]);
        return _locationCandidates(locations);
    }
  }

  Future<List<LoreCandidate>> _itemCandidates(List<Item> rows) async {
    final mfrIds = rows.map((i) => i.manufacturerId).whereType<String>().toSet();
    final mfrNames = await _manufacturerNames(mfrIds);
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
            if (i.dps != null) LoreAttribute.dps.factKey: '${i.dps}',
            ..._itemSpecFacts(i.specsJson),
          },
          facetValues: {
            Facet.size: i.size?.toString(),
            Facet.grade: i.grade,
          },
        ),
    ];
  }

  Future<List<LoreCandidate>> _shipCandidates(List<Ship> rows,
      {required bool includeLoadout}) async {
    final mfrIds = rows.map((s) => s.manufacturerId).whereType<String>().toSet();
    final mfrNames = await _manufacturerNames(mfrIds);
    final out = <LoreCandidate>[];
    for (final s in rows) {
      final facts = <String, String>{
        'name': s.name,
        if (s.manufacturerId != null)
          LoreAttribute.manufacturer.factKey: mfrNames[s.manufacturerId] ?? s.manufacturerId!,
        'role': s.role,
        if (s.sizeClass != null) 'size class': s.sizeClass!,
        if (s.crewMin != null)
          LoreAttribute.crew.factKey: s.crewMax != null && s.crewMax != s.crewMin
              ? '${s.crewMin}-${s.crewMax}'
              : '${s.crewMin}',
        if (s.cargoScu != null && s.cargoScu! > 0)
          LoreAttribute.cargo.factKey: '${s.cargoScu!.toStringAsFixed(0)} SCU',
        if (s.hardpointSummary.isNotEmpty) 'hardpoints': s.hardpointSummary,
        ..._shipSpecFacts(s.specsJson),
      };
      if (includeLoadout) {
        final loadoutFact = await _loadoutFact(s.id);
        if (loadoutFact != null) facts[LoreAttribute.loadout.factKey] = loadoutFact;
      }
      out.add(LoreCandidate(
        ref: EntityRef(kind: EntityKind.ship, id: s.id, name: s.name),
        facts: facts,
      ));
    }
    return out;
  }

  /// Ship stats from the vehicle API, stashed in `specsJson` by `parseVehicle`
  /// (`star_citizen_wiki_source.dart`) and never read past storage until now
  /// — speed/shield/hull/quantum speed plus (already surfaced) the
  /// `emission`/`cross_section` radar-detectability numbers.
  Map<String, String> _shipSpecFacts(String specsJson) {
    final Map specs;
    try {
      specs = jsonDecode(specsJson) as Map;
    } catch (_) {
      return const {};
    }
    final facts = <String, String>{};
    final scm = specs['speed_scm'];
    final max = specs['speed_max'];
    if (scm != null && max != null) {
      facts[LoreAttribute.speed.factKey] = '$max m/s max, $scm cruise';
    }
    final shield = specs['shield_hp'];
    if (shield != null) facts[LoreAttribute.shield.factKey] = '$shield HP';
    final health = specs['health'];
    if (health != null) facts[LoreAttribute.hull.factKey] = '$health HP';
    final quantumSpeed = specs['quantum_speed'];
    if (quantumSpeed != null) facts[LoreAttribute.quantumSpeed.factKey] = '$quantumSpeed m/s';

    final ir = specs['emission_ir'];
    final emIdle = specs['emission_em_idle'];
    final emMax = specs['emission_em_max'];
    if (ir != null && emIdle != null && emMax != null) {
      facts[LoreAttribute.radarSignature.factKey] = 'IR $ir, EM $emIdle-$emMax';
    }
    final length = specs['cross_section_length'];
    final width = specs['cross_section_width'];
    final height = specs['cross_section_height'];
    if (length != null && width != null && height != null) {
      facts[LoreAttribute.radarCrossSection.factKey] = '${length}x${width}x$height';
    }
    return facts;
  }

  /// Item stats from the item API, stashed in `specsJson` by `parseItem` and
  /// never read past storage until now — `rpm`/`range` are only ever present
  /// for weapons (`parseItem` only writes them from the `vehicle_weapon`
  /// block), so no extra kind-gating is needed here.
  Map<String, String> _itemSpecFacts(String specsJson) {
    final Map specs;
    try {
      specs = jsonDecode(specsJson) as Map;
    } catch (_) {
      return const {};
    }
    final facts = <String, String>{};
    final mass = specs['mass'];
    if (mass != null) facts[LoreAttribute.mass.factKey] = '$mass kg';
    final rpm = specs['rpm'];
    if (rpm != null) facts[LoreAttribute.rateOfFire.factKey] = '$rpm rpm';
    final range = specs['range'];
    if (range != null) facts[LoreAttribute.range.factKey] = '$range m';
    final rarity = specs['rarity'];
    if (rarity != null) facts[LoreAttribute.rarity.factKey] = '$rarity';
    return facts;
  }

  /// "laser repeater" for a `KLWE:WeaponGun:LaserRepeater` gun — the weapon
  /// line `parseItem` keys the family on, which reads far better in an answer
  /// than the API's generic `type` ("WeaponGun" -> "gun"). Weapons only: for
  /// other kinds the family's last segment is a coarse `sub_type`.
  static String? _weaponClass(Item i) {
    if (i.kind != ItemKind.weaponGun.name) return null;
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

  /// Groups identical mounts ("4x Tormentor S3 Repeater (Klaus & Werner)")
  /// instead of listing every individual port path — a fully-loaded combat
  /// ship's raw loadout is 20-30 ports, unreadable as a flat dump (real user
  /// feedback: "no verbose answer but no short answer also").
  Future<String?> _loadoutFact(String shipId) async {
    final rows = await _db.loadoutOf(shipId);
    if (rows.isEmpty) return null;
    final items = await _db.itemsByIds(rows.map((r) => r.itemId).toSet());
    final byId = {for (final i in items) i.id: i};
    final mfrIds = items.map((i) => i.manufacturerId).whereType<String>().toSet();
    final mfrNames = await _manufacturerNames(mfrIds);

    final counts = <String, int>{};
    for (final r in rows) {
      final item = byId[r.itemId];
      final name = item?.name ?? r.itemId;
      final maker =
          item?.manufacturerId != null ? mfrNames[item!.manufacturerId] ?? item.manufacturerId : null;
      final label = maker != null ? '$name ($maker)' : name;
      counts[label] = (counts[label] ?? 0) + 1;
    }
    return naturalJoin([
      for (final e in counts.entries) e.value > 1 ? '${e.value}x ${e.key}' : e.key,
    ]);
  }

  List<LoreCandidate> _commodityCandidates(List<Commodity> rows) => [
        for (final c in rows)
          LoreCandidate(
            ref: EntityRef(kind: EntityKind.commodity, id: c.id, name: c.name),
            facts: {
              'name': c.name,
              'kind': c.kind,
              ..._commoditySpecFacts(c.specsJson),
            },
          ),
      ];

  /// Mining stats stashed in `specsJson` by `strataCommoditySpecs`
  /// (`strata_mining_source.dart`) and never read past storage until now —
  /// same "fetched but discarded" fix already applied to ships and items.
  /// Only present for actually-mineable commodities; a trade good's
  /// `specsJson` has none of these keys.
  Map<String, String> _commoditySpecFacts(String specsJson) {
    final Map specs;
    try {
      specs = jsonDecode(specsJson) as Map;
    } catch (_) {
      return const {};
    }
    final facts = <String, String>{};
    final signal = specs['scanner_signal'];
    if (signal != null) {
      facts[LoreAttribute.scannerSignal.factKey] = (signal as num).toStringAsFixed(0);
    }
    final instability = specs['mining_instability'];
    if (instability != null) facts[LoreAttribute.instability.factKey] = '$instability';
    final resistance = specs['mining_resistance'];
    if (resistance != null) facts[LoreAttribute.resistance.factKey] = '$resistance';
    return facts;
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
      QuestionFrame frame, List<LoreCandidate> candidates) async {
    final embedder = _embedder;
    final vectors = _vectors;
    if (embedder == null || vectors == null) return const [];

    final queryText = frame.kind == QuestionKind.identifyShip
        ? frame.descriptors.join(' ')
        : frame.rawText;
    if (queryText.trim().isEmpty) return const [];

    final query = await embedder.embed(queryText);
    final boostRefs = candidates.map((c) => c.ref.id).toSet();
    var hits = vectors.topK(query, boostRefs: boostRefs);
    if (frame.kind == QuestionKind.identifyShip) {
      hits = hits.where((h) => h.kind == 'ship').toList(growable: false);
    }
    if (hits.isEmpty) return const [];

    final chunks = await _db.chunksByIds(hits.map((h) => h.id));
    final byId = {for (final c in chunks) c.id: c};
    return [
      for (final h in hits)
        if (byId[h.id] case final chunk?)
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
          locationChain: _chainFor(r.locationId),
          priceBuy: r.priceBuy,
          priceSell: r.priceSell,
        ),
    ];
  }

  /// Richest sites first, one entry per place — the same belt can appear once
  /// per mining method (ship/ROC/hand), and the answer lists places, not
  /// methods.
  Future<List<MineSite>> _mineSites(List<String> commodityIds) async {
    final byPlace = <String, MineSite>{};
    for (final id in commodityIds) {
      for (final s in await _db.sitesFor(id)) {
        final site = MineSite(
          locationChain: _chainFor(s.locationId),
          note: s.note,
          relativeYield: parseRelativeYield(s.note),
        );
        final place = site.locationChain.isEmpty ? s.locationId : site.locationChain.first;
        final kept = byPlace[place];
        if (kept == null || (site.relativeYield ?? -1) > (kept.relativeYield ?? -1)) {
          byPlace[place] = site;
        }
      }
    }
    return byPlace.values.toList()
      ..sort((a, b) => (b.relativeYield ?? -1).compareTo(a.relativeYield ?? -1));
  }

  /// Nearest-first ancestor chain ("Levski", "Delamar", "Nyx") walked in
  /// memory over the cached [_locationsById] map — a few hundred rows, no
  /// per-call query.
  List<String> _chainFor(String? locationId) {
    final chain = <String>[];
    var id = locationId;
    var guard = 0;
    while (id != null && guard++ < 10) {
      final loc = _locationsById[id];
      if (loc == null) break;
      chain.add(loc.name);
      id = loc.parentId;
    }
    return chain;
  }
}
