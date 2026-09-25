/// Retrieval-side types for the lore RAG feature (`docs/lore-rag-plan.md` §3).
/// Pure domain — no Drift, no ONNX — so every parser/repository consumer here
/// is unit-testable against plain values.
library;

import 'lore_attribute.dart';

export 'lore_attribute.dart';

enum EntityKind { item, ship, commodity, location }

/// A slot a multi-candidate answer can be disambiguated on.
enum Facet { size, grade, variant, ship }

enum QuestionKind {
  howToGet,
  describe,
  stats,
  loadout,
  identifyShip,
  whereToMine,
  unknown,
}

enum RankOrder { highest, lowest }

/// How many entries a ranked answer lists — a short, speakable top three.
const int kMaxRanked = 3;

/// Which terminal price a price ranking sorts on: what the pilot pays
/// ([ShopListing.priceBuy]) or what the terminal pays the pilot
/// ([ShopListing.priceSell]).
/// Which terminal price a question is about: what the pilot pays ([buy]),
/// is paid ([sell]) or pays to rent a ship ([rent]).
enum PriceSide { buy, sell, rent }

/// A superlative question — "fastest light fighter", "best place to mine
/// iron", "sell Agricium for the most". [attribute] is a rankable measure
/// ([LoreAttribute.rankMeasure] non-null) or a place attribute
/// ([LoreAttribute.location] ranks mine sites by yield, [LoreAttribute.price]
/// ranks listings on [side]).
class Ranking {
  const Ranking(
    this.attribute,
    this.order, {
    required this.word,
    this.implied = false,
    this.side,
    this.scopeWords = '',
  });

  final LoreAttribute attribute;
  final RankOrder order;

  /// The superlative as said ("fastest", "most") — the answer's heading
  /// reuses it.
  final String word;

  /// [word] names the attribute itself ("fastest"), vs a generic one that
  /// took it from the question ("most cargo").
  final bool implied;

  /// Set only for [LoreAttribute.price].
  final PriceSide? side;

  /// Normalized words left to name what's ranked ("light fighter", "ship"),
  /// resolved against the corpus by the repository; empty when the entity
  /// hit (a family) or nothing at all scopes it.
  final String scopeWords;

  /// "highest speed", "highest sell price", "highest yield" — for the trace.
  String get describe => '${order.name} ${switch (attribute) {
        LoreAttribute.price => '${side!.name} price',
        LoreAttribute.location => 'yield',
        _ => attribute.label,
      }}';
}

class EntityRef {
  const EntityRef({required this.kind, required this.id, required this.name});

  final EntityKind kind;
  final String id;
  final String name;

  @override
  String toString() => '${kind.name}:$id';

  @override
  bool operator ==(Object other) =>
      other is EntityRef &&
      other.kind == kind &&
      other.id == id &&
      other.name == name;

  @override
  int get hashCode => Object.hash(kind, id, name);
}

/// One match `EntityIndex.resolve` found in an utterance. A family-only hit
/// (e.g. "laser repeater" with no size) carries [family] and [ref].id equal
/// to that family string rather than a real entity id.
class EntityHit {
  const EntityHit({
    required this.ref,
    this.family,
    required this.score,
    required this.matchedText,
  });

  final EntityRef ref;
  final String? family;
  final double score;
  final String matchedText;
}

class QuestionFrame {
  const QuestionFrame({
    required this.rawText,
    required this.kind,
    this.entityHits = const [],
    this.slots = const {},
    this.unknownFacets = const {},
    this.descriptors = const [],
    this.addressedShipId,
    this.attributes = const {},
    this.ranking,
    this.priceSide,
  });

  final String rawText;
  final QuestionKind kind;
  final List<EntityHit> entityHits;

  /// Attributes the question's own words named ("mass", "where") — see
  /// [askedAbout] for what downstream code should read.
  final Set<LoreAttribute> attributes;

  /// Set for a superlative question ("fastest light fighter") — the answer
  /// is a ranked list, never a "which size?" follow-up.
  final Ranking? ranking;

  /// Which terminal price a price question is about ("sell Agricium" ->
  /// [PriceSide.sell], "rent a Cutlass" -> [PriceSide.rent]); null when no
  /// price was asked.
  final PriceSide? priceSide;

  /// [attributes] plus what [kind] alone implies ("where can I mine X" ->
  /// location), so a frame built without the parser means the same thing.
  /// Empty means a general "tell me about X". The answer leads with these.
  Set<LoreAttribute> get askedAbout => {
        ...attributes,
        ...switch (kind) {
          QuestionKind.whereToMine || QuestionKind.howToGet => const {LoreAttribute.location},
          QuestionKind.loadout => const {LoreAttribute.loadout},
          _ => const <LoreAttribute>{},
        },
      };

  /// Facet values already stated in the question, e.g. `{Facet.size: '3'}`.
  final Map<Facet, String> slots;

  /// Facets the pilot explicitly said they don't know ("not sure what size").
  final Set<Facet> unknownFacets;

  /// Free descriptive words left over once entities/slots are stripped —
  /// used to drive passage retrieval for `identifyShip`.
  final List<String> descriptors;

  /// Seeded when the call word itself was a ship name ("Gladius, what's your
  /// cargo?") — the subject even before any entity hit in the question body.
  final String? addressedShipId;

  /// Keeps [attributes] as parsed — prefer passing `entityHits` straight to
  /// `QuestionParser.parse`, which also keeps entity names ("Arbor MH1
  /// *Mining* Laser") from being read as attribute words.
  QuestionFrame withEntityHits(List<EntityHit> hits) => copyWith(entityHits: hits);

  QuestionFrame copyWith({
    List<EntityHit>? entityHits,
    Map<Facet, String>? slots,
  }) =>
      QuestionFrame(
        rawText: rawText,
        kind: kind,
        entityHits: entityHits ?? this.entityHits,
        slots: slots ?? this.slots,
        unknownFacets: unknownFacets,
        descriptors: descriptors,
        addressedShipId: addressedShipId,
        attributes: attributes,
        ranking: ranking,
        priceSide: priceSide,
      );
}

class LoreCandidate {
  const LoreCandidate({
    required this.ref,
    this.facts = const {},
    this.facetValues = const {},
    this.rankValue,
    this.measures = const {},
  });

  final EntityRef ref;

  /// Ordered display facts (label -> value), built from the DB row.
  final Map<String, String> facts;
  final Map<Facet, String?> facetValues;

  /// The raw stored stats [facts] were formatted from — what a group answer
  /// takes its ranges from ("IR 1,693-9,652" across the Hornets).
  final Map<Measure, MeasureValue> measures;

  /// The value a ranked answer sorted this candidate on ("1236 m/s") — set
  /// only in a [QuestionFrame.ranking] context.
  final String? rankValue;
}

class LorePassage {
  const LorePassage({
    required this.chunkId,
    required this.title,
    required this.body,
    required this.sourceRef,
    required this.license,
    required this.score,
    required this.kind,
  });

  final int chunkId;
  final String title;
  final String body;
  final String sourceRef;
  final String license;
  final double score;

  /// The source chunk's own `item|ship|location|commodity|prose`
  /// ([LoreChunks.kind]) — `prose` (galactapedia) is the one kind with no
  /// structured table behind it, so a zero-candidate answer that falls back
  /// to it is a genuine, by-design "this is the whole record," not a
  /// substituted near-miss the way an unmatched item/ship/commodity/location
  /// passage is.
  final String kind;
}

class ShopListing {
  const ShopListing({
    required this.shopName,
    this.locationChain = const [],
    this.priceBuy,
    this.priceSell,
    this.priceRent,
  });

  final String shopName;
  final List<String> locationChain;
  final double? priceBuy;
  final double? priceSell;
  final double? priceRent;

  /// This listing's price on [side], or null when the terminal doesn't do it.
  double? priceOn(PriceSide side) => switch (side) {
        PriceSide.buy => priceBuy,
        PriceSide.sell => priceSell,
        PriceSide.rent => priceRent,
      };
}

class MineSite {
  const MineSite({this.locationChain = const [], required this.note, this.relativeYield});

  final List<String> locationChain;
  final String note;

  /// Percent share of this ore among the site's rocks, when the source gives
  /// one — the answer lists the richest sites first.
  final double? relativeYield;
}

class LoreContext {
  const LoreContext({
    required this.frame,
    this.candidates = const [],
    this.missingFacets = const [],
    this.passages = const [],
    this.listings = const [],
    this.mineSites = const [],
    this.stockOnShips = const [],
    this.rankScope,
  });

  final QuestionFrame frame;
  final List<LoreCandidate> candidates;
  final List<Facet> missingFacets;
  final List<LorePassage> passages;
  final List<ShopListing> listings;
  final List<MineSite> mineSites;
  final List<String> stockOnShips;

  /// What a ranked answer ranked across ("light fighter", "size 3 laser
  /// repeater", "ship") — null when the question wasn't a ranking, or ranked
  /// one entity's places (mine sites, listings).
  final String? rankScope;

  bool get isEmpty =>
      candidates.isEmpty && passages.isEmpty && listings.isEmpty && mineSites.isEmpty;
}

abstract interface class LoreRepository {
  /// Builds the entity index and the in-memory embedding matrix. Idempotent —
  /// safe to call more than once, only the first call does work.
  Future<void> warmUp();

  Future<Map<String, String>> corpusMeta();

  /// Sync, in-memory — resolves entity/family mentions in [text].
  List<EntityHit> resolveEntities(String text, {int limit = 5});

  Future<LoreContext> retrieve(QuestionFrame frame);
}
