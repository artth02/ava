/// Retrieval-side types for the lore RAG feature (`docs/lore-rag-plan.md` §3).
/// Pure domain — no Drift, no ONNX — so every parser/repository consumer here
/// is unit-testable against plain values.
library;

import '../../../core/trace/command_trace.dart';
import 'exploration.dart';
import 'lore_attribute.dart';

export 'exploration.dart' show ListRequest, ListResult, ListQuery, ListKind;
export 'lore_attribute.dart';

enum EntityKind { item, ship, commodity, location, blueprint }

/// A slot a multi-candidate answer can be disambiguated on.
enum Facet { size, grade, variant, ship }

enum QuestionKind {
  howToGet,
  describe,
  stats,
  loadout,
  identifyShip,
  whereToMine,

  /// Not a question: the pilot saying where they are ("I'm at Lorville") —
  /// [QuestionFrame.near] is the place.
  statesLocation,
  unknown,
}

/// How many mine sites an answer names before it summarises them instead —
/// past this, an overview ("in Pyro, Stanton and Nyx, on moons…") and an
/// offer to find the closest beat a list of names.
const int kMaxPlacesNamed = 5;

/// Terminals quoted per price side — spoken, three places is plenty.
const int kMaxTerminalsNamed = 3;

/// Blueprints told per answer (an item family can have many), and the
/// missions named per blueprint before "plus N more".
const int kMaxBlueprintsNamed = 3;
const int kMaxMissionsNamed = 5;

/// One step of a [PlacePath]: a `Locations` row as the answer needs it.
class PlaceNode {
  const PlaceNode({required this.id, required this.name, this.kind = ''});

  final String id;
  final String name;

  /// `Locations.kind` (`moon`, `asteroid_belt`, `station`, …); empty when
  /// unknown.
  final String kind;
}

/// Where something is: the place itself, then each parent up to its star
/// system, nearest first ("Magda", "Hurston", "Stanton").
class PlacePath {
  const PlacePath(List<PlaceNode> nodes)
      : _nodes = nodes,
        _names = null;

  /// Names only, for tests and hand-built contexts — the ids are the names,
  /// the kinds unknown.
  const PlacePath.named(List<String> names)
      : _nodes = const [],
        _names = names;

  static const none = PlacePath([]);

  final List<PlaceNode> _nodes;
  final List<String>? _names;

  List<PlaceNode> get nodes {
    final names = _names;
    return names == null ? _nodes : [for (final n in names) PlaceNode(id: n, name: n)];
  }

  bool get isEmpty => (_names ?? _nodes).isEmpty;
  List<String> get ids => [for (final n in nodes) n.id];
  List<String> get names => _names ?? [for (final n in _nodes) n.name];

  /// The place itself.
  PlaceNode? get place => nodes.firstOrNull;

  /// The root — a star system when the tree is complete.
  PlaceNode? get system => nodes.lastOrNull;
}

/// How a commodity is got at a site. Only [ship] has a yield share today
/// (Strata); the others come from the wiki's resource tables.
enum SiteMethod { ship, roc, hand, harvest, remains }

/// What a "closest spots" follow-up offers to narrow down, worded per
/// activity ("Heading out to mine it?" / "…the closest terminal").
enum OfferActivity { mine, collect, buy, sell, rent }

enum RankOrder { highest, lowest }

/// How coarse a place ranking is: single places ("best place to mine iron")
/// or whole star systems ("best system to mine iron").
enum PlaceLevel { site, system }

/// How many entries a ranked answer lists — a short, speakable top three.
const int kMaxRanked = 3;

/// Which terminal price a price ranking sorts on: what the pilot pays
/// ([ShopListing.priceBuy]) or what the terminal pays the pilot
/// ([ShopListing.priceSell]).
/// Which terminal price a question is about: what the pilot pays ([buy]),
/// is paid ([sell]) or pays to rent a ship ([rent]).
enum PriceSide { buy, sell, rent }

/// Superlatives about how big something is: a ship ranks by its length, an
/// item by its main stat (a bigger shield is a stronger one).
const kSizeSuperlatives = {'biggest', 'largest', 'smallest', 'longest', 'shortest'};

/// A superlative question — "fastest light fighter", "best place to mine
/// iron", "sell Agricium for the most". It ranks either places ([byPlace]:
/// [LoreAttribute.location] mine sites by yield, [LoreAttribute.price]
/// listings on [side]) or a set of things by one stat ("fastest ship",
/// "cheapest light fighter", "biggest ship").
class Ranking {
  const Ranking(
    this.attribute,
    this.order, {
    required this.word,
    this.implied = false,
    this.side,
    this.scopeWords = '',
    this.level = PlaceLevel.site,
    this.acrossThings = false,
    this.assumed = false,
  });

  /// Null when the superlative names no stat ("biggest ship", "best
  /// fighter"): the repository picks the main one for what's ranked
  /// ([filled]).
  final LoreAttribute? attribute;

  /// A price ranking across things ("cheapest light fighter"), not across
  /// the places that trade one thing.
  final bool acrossThings;

  /// [attribute] was picked by the repository, so the answer names it.
  final bool assumed;

  /// It ranks places, not things.
  bool get byPlace =>
      attribute == LoreAttribute.location || (attribute == LoreAttribute.price && !acrossThings);

  /// This ranking on [attribute], the stat the repository ranked by.
  Ranking filled(LoreAttribute attribute, {PriceSide? side}) => Ranking(
        attribute,
        order,
        word: word,
        implied: implied,
        side: side ?? this.side,
        scopeWords: scopeWords,
        level: level,
        acrossThings: true,
        assumed: true,
      );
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

  /// For a place ranking ([LoreAttribute.location] or [LoreAttribute.price]):
  /// single places, or whole systems ("best system to mine iron").
  final PlaceLevel level;

  /// "highest speed", "highest sell price", "highest yield by system" — for
  /// the trace.
  String get describe => '${order.name} ${switch (attribute) {
        LoreAttribute.price => '${side!.name} price',
        LoreAttribute.location => 'yield',
        null => 'main stat',
        final a => a.label,
      }}${level == PlaceLevel.system ? ' by system' : ''}';
}

/// "Which is faster, the Gladius or the Arrow?", "compare the Gladius and the
/// Hull C", "is the Arrow faster than the Gladius?": two or more named things
/// of one kind ([QuestionFrame.entityHits], in the order said) set side by
/// side. [attribute] is what they're compared on ("faster" -> speed), null
/// for a general comparison of their key stats.
class Comparison {
  const Comparison({this.attribute, this.order = RankOrder.highest, this.word, this.yesNo = false});

  final LoreAttribute? attribute;

  /// Which end wins: "faster" is [RankOrder.highest], "slower" or "lighter"
  /// [RankOrder.lowest].
  final RankOrder order;

  /// The comparative as the answer says it ("faster", "lighter"); null when
  /// the question named only the attribute ("which has more shields").
  final String? word;

  /// "Is the Arrow faster than the Gladius?": answered "Yes, …" or "No, …",
  /// about the first one named.
  final bool yesNo;

  /// "speed, faster" for the trace.
  String get describe => [attribute?.label ?? 'key stats', ?word, if (yesNo) 'yes/no'].join(', ');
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
    this.near,
    this.wantsNearest = false,
    this.followsUp = false,
    this.carried = false,
    this.onlyIn,
    this.listing,
    this.comparison,
    this.elliptical = false,
    this.carriedQuestion = false,
  });

  final String rawText;

  /// Set when the question sets two or more named things side by side.
  final Comparison? comparison;

  /// The utterance names something but asks nothing of its own, every other
  /// word only glue ("and the Arrow?", "no, I meant the Aurora MR", "what
  /// about in Nyx?"): in a conversation, it's the last question again about
  /// what it names.
  final bool elliptical;

  /// The question wasn't said: it was carried over from the last one, about
  /// what this utterance named ([elliptical]).
  final bool carriedQuestion;

  /// Set for a list question ("list me some blueprints", "what ships does
  /// Drake make?"): the answer is an overview of a set, not facts about one
  /// thing.
  final ListRequest? listing;

  /// "Can I only mine it in Pyro?": a yes/no question about whether every
  /// place is inside this one — answered "Yes, … only …" or "No, … also …".
  final EntityRef? onlyIn;

  /// The question names nothing to answer about but reads as a follow-up
  /// ("What's the best system then?", "what's its mass?"): it's about the
  /// conversation's last subject, when there is one.
  final bool followsUp;

  /// The subject in [entityHits] wasn't said: it was carried over from
  /// earlier in the conversation ([followsUp]).
  final bool carried;

  /// The place a place answer is relative to: named in the question ("mine
  /// iron near Hurston"), else where the pilot said they are. Answers list
  /// the closest places first and say so ("Closest to Lorville: …").
  final EntityRef? near;

  /// The question asked for the closest place ("closest", "nearest", "near
  /// me") — without [near] that needs the pilot's location first.
  final bool wantsNearest;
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
    String? rawText,
    List<EntityHit>? entityHits,
    Map<Facet, String>? slots,
    EntityRef? near,
    ListRequest? listing,
    bool? carriedQuestion,
    Ranking? ranking,
    bool dropRanking = false,
    Set<LoreAttribute>? attributes,
  }) =>
      QuestionFrame(
        listing: listing ?? this.listing,
        rawText: rawText ?? this.rawText,
        kind: kind,
        comparison: comparison,
        elliptical: elliptical,
        carriedQuestion: carriedQuestion ?? this.carriedQuestion,
        entityHits: entityHits ?? this.entityHits,
        slots: slots ?? this.slots,
        unknownFacets: unknownFacets,
        descriptors: descriptors,
        addressedShipId: addressedShipId,
        attributes: attributes ?? this.attributes,
        ranking: dropRanking ? null : ranking ?? this.ranking,
        priceSide: priceSide,
        near: near ?? this.near,
        wantsNearest: wantsNearest,
        followsUp: followsUp,
        carried: carried,
        onlyIn: onlyIn,
      );

  /// The answer lists places (mine sites, terminals) — the only answers a
  /// pilot's location reorders.
  bool get asksAboutPlaces =>
      wantsNearest ||
      askedAbout.contains(LoreAttribute.location) ||
      askedAbout.contains(LoreAttribute.price);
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
    this.path = PlacePath.none,
    this.priceBuy,
    this.priceSell,
    this.priceRent,
    this.itemId,
  });

  final String shopName;

  /// What it sells: an answer over several variants says which is where.
  final String? itemId;

  /// Where the terminal is ("Lorville", "Hurston", "Stanton").
  final PlacePath path;
  final double? priceBuy;
  final double? priceSell;
  final double? priceRent;

  /// This listing's price on [side], or null when the terminal doesn't do it.
  double? priceOn(PriceSide side) => switch (side) {
        PriceSide.buy => priceBuy,
        PriceSide.sell => priceSell,
        PriceSide.rent => priceRent,
      };

  /// Orders priced listings by what they ask or pay on [side]. Equal prices
  /// go by place name: the source lists terminals in no fixed order, and the
  /// same question must name the same place after every data refresh.
  static int Function(ShopListing, ShopListing) byPrice(PriceSide side, {required bool highestFirst}) =>
      (a, b) {
        final pa = a.priceOn(side)!, pb = b.priceOn(side)!;
        if (pa != pb) return highestFirst ? pb.compareTo(pa) : pa.compareTo(pb);
        final byPlace = (a.path.place?.name ?? a.shopName).compareTo(b.path.place?.name ?? b.shopName);
        return byPlace != 0 ? byPlace : a.shopName.compareTo(b.shopName);
      };
}

class MineSite {
  const MineSite({
    this.path = PlacePath.none,
    required this.note,
    this.relativeYield,
    this.method,
    this.alsoBy = const {},
  });

  /// The site and its parents ("Magda", "Hurston", "Stanton").
  final PlacePath path;
  final String note;

  /// How it's got there; null when the source didn't say.
  final SiteMethod? method;

  /// Other ways it's got at the same place (a belt mined by ship and by
  /// ROC is one place, listed once).
  final Set<SiteMethod> alsoBy;

  /// [method] and [alsoBy].
  Set<SiteMethod> get methods => {?method, ...alsoBy};

  /// Percent share of this ore among the site's rocks, when the source gives
  /// one — the answer lists the richest sites first.
  final double? relativeYield;
}

class LoreContext {
  const LoreContext({
    this.unmatched = const [],
    required this.frame,
    this.candidates = const [],
    this.missingFacets = const [],
    this.passages = const [],
    this.listings = const [],
    this.mineSites = const [],
    this.stockOnShips = const [],
    this.blueprints = const [],
    this.blueprintOverview,
    this.rankScope,
    this.origin,
    this.list,
    this.onlineData = true,
  });

  /// Words of a ranking question that named nothing to filter by: the answer
  /// says so, never drops them silently.
  final List<String> unmatched;

  /// Prices, shops and mining spots are installed. When they aren't, an answer
  /// missing one says it doesn't have it yet.
  final bool onlineData;

  /// A list question's set ([QuestionFrame.listing]): what matched, in
  /// order, and how it breaks down.
  final ListResult? list;

  /// Where [QuestionFrame.near] is, resolved — what place answers are
  /// ordered by (closest first). Null when the answer has no reference place.
  final PlacePath? origin;

  final QuestionFrame frame;
  final List<LoreCandidate> candidates;
  final List<Facet> missingFacets;
  final List<LorePassage> passages;
  final List<ShopListing> listings;
  final List<MineSite> mineSites;
  final List<String> stockOnShips;

  /// The blueprints that make the candidates (or are the candidates).
  final List<BlueprintInfo> blueprints;

  /// How many blueprints there are, for a blueprint question that named
  /// none.
  final BlueprintOverview? blueprintOverview;

  /// What a ranked answer ranked across ("light fighter", "size 3 laser
  /// repeater", "ship") — null when the question wasn't a ranking, or ranked
  /// one entity's places (mine sites, listings).
  final String? rankScope;

  bool get isEmpty =>
      list == null &&
      candidates.isEmpty &&
      passages.isEmpty &&
      listings.isEmpty &&
      mineSites.isEmpty &&
      blueprints.isEmpty &&
      blueprintOverview == null;

  /// The same list, showing the page from [from] ("more").
  LoreContext withListPage(int from) =>
      LoreContext(frame: frame, list: list!.atPage(from), onlineData: onlineData);

  /// The same retrieved facts answered relative to another place: [frame]
  /// names it ([QuestionFrame.near]) and [origin] is where it sits.
  LoreContext withOrigin(QuestionFrame frame, PlacePath origin) => LoreContext(
        frame: frame,
        candidates: candidates,
        missingFacets: missingFacets,
        passages: passages,
        listings: listings,
        mineSites: mineSites,
        stockOnShips: stockOnShips,
        blueprints: blueprints,
        blueprintOverview: blueprintOverview,
        rankScope: rankScope,
        origin: origin,
        list: list,
        onlineData: onlineData,
      );
}

/// A crafting blueprint, as an answer tells it: what it makes, whether a
/// pilot starts with it, the missions that can award it, and what crafting
/// takes.
class BlueprintInfo {
  const BlueprintInfo({
    required this.id,
    required this.name,
    required this.outputType,
    this.grade,
    this.outputItemId,
    this.craftSeconds,
    required this.defaultAvailable,
    this.ingredients = const [],
    this.drops = const [],
  });

  final String id;

  /// What it makes ("Killshot Rifle").
  final String name;
  final String outputType;
  final String? grade;
  final String? outputItemId;
  final int? craftSeconds;
  final bool defaultAvailable;
  final List<BlueprintIngredient> ingredients;

  /// Best chance first.
  final List<BlueprintDrop> drops;
}

/// What crafting takes: [quantityScu] of a resource, or [quantity] of an
/// item (exactly one is set).
class BlueprintIngredient {
  const BlueprintIngredient({required this.name, this.quantity, this.quantityScu});

  final String name;
  final int? quantity;
  final double? quantityScu;
}

/// A mission whose reward pool holds the blueprint. [dropChance] (0-1) is
/// the pool's, shared by its [poolSize] blueprints.
class BlueprintDrop {
  const BlueprintDrop({
    required this.missionTitle,
    this.giver,
    required this.illegal,
    required this.dropChance,
    required this.poolSize,
  });

  final String missionTitle;
  final String? giver;
  final bool illegal;
  final double dropChance;
  final int poolSize;
}

/// How many blueprints the corpus holds, and how many a pilot starts with.
class BlueprintOverview {
  const BlueprintOverview({required this.total, required this.defaultCount});

  final int total;
  final int defaultCount;
}

abstract interface class LoreRepository {
  /// Builds the entity index and the in-memory embedding matrix. Idempotent —
  /// safe to call more than once, only the first call does work.
  Future<void> warmUp();

  Future<Map<String, String>> corpusMeta();

  /// Sync, in-memory — resolves entity/family mentions in [text].
  List<EntityHit> resolveEntities(String text, {int limit = 5});

  /// Sync, in-memory — [locationId] and its parents, nearest first; empty
  /// for an unknown id.
  PlacePath placeOf(String locationId);

  /// [trace], when given, gets one step per part of the lookup (candidates,
  /// question embedding, vector search, places) so a turn's cost is visible.
  Future<LoreContext> retrieve(QuestionFrame frame, {TraceRecorder? trace});
}
