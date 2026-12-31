/// The ask/answer/teach dialogue state machine (`docs/lore-rag-plan.md` §4).
/// Deterministic — [LoreSession.decide] never guesses at truth, it only
/// decides *how* to phrase what [LoreContext] already found; the LLM (or
/// template) synthesizer downstream never picks the facts, only the words.
library;

import '../../../core/text/normalize.dart';
import 'exploration.dart';
import 'lore_entities.dart';
import 'lore_reply.dart';
import 'question_parser.dart';

sealed class LoreSessionState {
  const LoreSessionState();
}

class Idle extends LoreSessionState {
  const Idle();
}

class AwaitingSlot extends LoreSessionState {
  const AwaitingSlot({
    required this.frame,
    required this.context,
    required this.facet,
    required this.options,
    required this.askedAt,
    required this.attempts,
  });

  final QuestionFrame frame;
  final LoreContext context;
  final Facet facet;
  final List<String> options;
  final DateTime askedAt;
  final int attempts;
}

/// Waiting for the pilot to say where they are — after an [Answer] that
/// offered the closest spots ([optional]: the pilot may just move on), or
/// before answering a "closest" question that can't be answered without it.
class AwaitingLocation extends LoreSessionState {
  const AwaitingLocation({
    required this.frame,
    required this.context,
    required this.askedAt,
    required this.attempts,
    required this.optional,
  });

  final QuestionFrame frame;
  final LoreContext context;
  final DateTime askedAt;
  final int attempts;
  final bool optional;
}

/// A list answer ([LoreContext.list]) is showing: "more" pages on, and
/// naming one of its types, makers, givers… (or a place) narrows it. Optional,
/// like a closest-spots offer: anything else drops it.
class Browsing extends LoreSessionState {
  const Browsing({required this.frame, required this.context, required this.askedAt});

  final QuestionFrame frame;

  /// The list and the page just shown.
  final LoreContext context;
  final DateTime askedAt;
}

class Answered extends LoreSessionState {
  const Answered({required this.frame, required this.context, required this.at});

  final QuestionFrame frame;
  final LoreContext context;
  final DateTime at;
}

sealed class LoreDecision {
  const LoreDecision();
}

class Answer extends LoreDecision {
  const Answer(this.context, {this.offer});
  final LoreContext context;

  /// Set when the answer summarised more places than it named: it ends by
  /// offering the closest ones once the pilot says where they are.
  final OfferActivity? offer;
}

/// "Where are you?" — a "closest" question with no known location.
class AskLocation extends LoreDecision {
  const AskLocation(this.context);
  final LoreContext context;
}

/// The pilot said where they are ("I'm at Lorville") — acknowledged, and
/// remembered for later place answers.
class Noted extends LoreDecision {
  const Noted(this.frame, this.location, this.path);
  final QuestionFrame frame;
  final EntityRef location;
  final PlacePath path;
}

class Ask extends LoreDecision {
  const Ask(this.facet, this.options, this.context);
  final Facet facet;
  final List<String> options;
  final LoreContext context;
}

class Teach extends LoreDecision {
  const Teach(this.facet, this.context);
  final Facet facet;
  final LoreContext context;
}

class NotFound extends LoreDecision {
  const NotFound(this.frame);
  final QuestionFrame frame;
}

sealed class SessionStep {
  const SessionStep();
}

class SlotFilled extends SessionStep {
  const SlotFilled(this.frame);
  final QuestionFrame frame;
}

class FacetUnknown extends SessionStep {
  const FacetUnknown(this.frame);
  final QuestionFrame frame;
}

class NewQuestion extends SessionStep {
  const NewQuestion(this.text);
  final String text;
}

class Cancelled extends SessionStep {
  const Cancelled();
}

class Unparsed extends SessionStep {
  const Unparsed(this.attempts);
  final int attempts;
}

/// The pilot named a place while [AwaitingLocation] — answer [frame] again,
/// relative to [location], from the [context] already retrieved for it
/// (only the reference place changes, so nothing is looked up twice).
class LocationGiven extends SessionStep {
  const LocationGiven(this.frame, this.location, this.context);
  final QuestionFrame frame;
  final EntityRef location;
  final LoreContext context;
}

/// "No" / "not now" to a location offer or ask.
class Declined extends SessionStep {
  const Declined();
}

/// "Yes" with no place — the offer becomes a plain "where are you?".
class Affirmed extends SessionStep {
  const Affirmed(this.context);
  final LoreContext context;
}

/// "More" while [Browsing]: the next page of the same list ([context]'s page
/// moved on).
class ListPaged extends SessionStep {
  const ListPaged(this.context);
  final LoreContext context;
}

/// A follow-up named something the list can narrow by ("helmets", "from
/// Vaughn", "in Pyro"): [frame] carries the narrowed query.
class ListNarrowed extends SessionStep {
  const ListNarrowed(this.frame);
  final QuestionFrame frame;
}

/// The utterance has nothing to do with the pending offer — the offer is
/// dropped and the utterance handled as if nothing were pending.
class NotForMe extends SessionStep {
  const NotForMe(this.text);
  final String text;
}

final _declinePattern = RegExp(
  r"^\W*(?:no|nope|nah|not now|not really|no thanks|no thank you|i'?m (?:good|fine))\b",
  caseSensitive: false,
);
final _affirmPattern = RegExp(
  r'^\W*(?:yes|yeah|yep|yup|sure|ok|okay|affirmative|please)\b',
  caseSensitive: false,
);

/// "More", "next", "what else", "keep going", "show me more": the next page.
final _morePattern = RegExp(
  r'^\W*(?:(?:yes|yeah|sure|ok|okay)\W+)?(?:(?:show|give|tell|list)(?: me)? )?'
  r'(?:more|next|what else|keep going|go on|continue|the rest|others|the others|another \w+)\b',
  caseSensitive: false,
);

/// The narrowing a follow-up names while [Browsing]: one of the list's own
/// phrases ([ListResult.narrowers], longest first), else a place, when the
/// list can be narrowed by one. Null for anything else.
FacetValue? listNarrowing(String utterance, List<EntityHit> hits, ListResult list) {
  final text = ' ${singularWords(normalizeName(utterance))} ';
  final phrases = list.narrowers.keys.toList()
    ..sort((a, b) => b.split(' ').length.compareTo(a.split(' ').length));
  for (final p in phrases) {
    if (text.contains(' $p ')) return list.narrowers[p];
  }
  final place = hits.where((h) => h.ref.kind == EntityKind.location).firstOrNull;
  final facet = list.placeFacet;
  if (place != null && facet != null) return FacetValue(facet, {place.ref.id}, place.ref.name);
  return null;
}

/// English explainers for [Teach] — read out (or shown) when the pilot says
/// they don't know a facet rather than picking one.
const Map<Facet, String> kFacetExplainers = {
  Facet.size: 'Weapon size must match the hardpoint size. Check the '
      "ship's loadout in the mobiGlas Vehicle Loadout Manager.",
  Facet.grade: 'Grade is the component quality tier: A is best, D is the '
      'stock baseline. Higher grades usually cost more and weigh more.',
  Facet.variant: 'Some ships ship in more than one variant. Check which one '
      'you own in mobiGlas before I can be specific.',
  Facet.ship: "I need to know which ship you mean. Say its name and I'll "
      'pick it up from there.',
};

/// Most distinct values an attribute may take across a family before the
/// answer stops being a short comparison and asking "which size?" is better.
const int kMaxComparisonGroups = 6;

/// How long an answer's subject stays the one a follow-up that names
/// nothing is about ("What's the best system then?").
const Duration kSubjectMemory = Duration(minutes: 10);

/// How long after a lore turn the pilot can reply or follow up without the
/// call word ("I'm in Nyx", "where can I find it?").
const Duration kUnaddressedWindow = Duration(minutes: 2);

/// True when [frame] asks for a specific fact and that fact's values across
/// [LoreContext.candidates] collapse to a short list ("mass of a laser
/// repeater" -> six sizes, six weights) — answering all of them beats making
/// the pilot pick a size first. Place-only questions ("where do I buy a laser
/// repeater") still ask: eleven shop lists is not a short answer.
bool answersAcrossVariants(QuestionFrame frame, LoreContext ctx) {
  final factAttrs = frame.askedAbout.where((a) => a.isFact).toList();
  if (factAttrs.isEmpty || ctx.candidates.length <= 1) return false;
  for (final attr in factAttrs) {
    final values = {for (final c in ctx.candidates) attr.valueIn(c.facts)};
    // Not a fact the candidates carry (where it's sold, its price: those
    // are listings): nothing to compare, and every variant's identity line
    // isn't an answer. Found live: "where can I buy a sniper rifle" read
    // out all 38 rifles.
    if (values.every((v) => v == null)) return false;
    if (values.length > kMaxComparisonGroups) return false;
  }
  return true;
}

/// The activity a "closest spots" offer is about, or null when [ctx]'s
/// answer names every place it has (nothing to narrow), [frame] already has
/// a reference place, or the places have no location tree to compare.
/// Mirrors what the answer shows: mine sites for a where question, else the
/// asked price side's terminals.
OfferActivity? offerFor(QuestionFrame frame, LoreContext ctx) {
  if (frame.near != null || frame.ranking != null) return null;
  final asked = frame.askedAbout;
  if (asked.contains(LoreAttribute.location) && ctx.mineSites.isNotEmpty) {
    if (ctx.mineSites.length <= kMaxPlacesNamed) return null;
    if (ctx.mineSites.every((m) => m.path.isEmpty)) return null;
    const gathered = {SiteMethod.harvest, SiteMethod.remains};
    return ctx.mineSites.every((m) => m.methods.isNotEmpty && m.methods.every(gathered.contains))
        ? OfferActivity.collect
        : OfferActivity.mine;
  }
  if (!asked.contains(LoreAttribute.price) && !asked.contains(LoreAttribute.location)) {
    return null;
  }
  final side = frame.priceSide ?? PriceSide.buy;
  final places = {
    for (final l in ctx.listings)
      if (l.priceOn(side) != null && !l.path.isEmpty) l.path.ids.first,
  };
  if (places.length <= kMaxTerminalsNamed) return null;
  return switch (side) {
    PriceSide.buy => OfferActivity.buy,
    PriceSide.sell => OfferActivity.sell,
    PriceSide.rent => OfferActivity.rent,
  };
}

/// One-line "what the pipeline understood" for the trace dialog —
/// `about: mass · entity: CF-337 Panther Repeater (item) · intent: describe`,
/// plus `· also matched: …` for every further entity hit and `· rank:
/// highest speed · scope: light fighters` for a ranking.
String understandingOf(LoreDecision decision) {
  if (decision case Noted(:final location)) {
    return 'about: pilot location · noted: ${location.name}';
  }
  final (frame, ctx) = switch (decision) {
    Answer(:final context) => (context.frame, context),
    Ask(:final context) => (context.frame, context),
    AskLocation(:final context) => (context.frame, context),
    Teach(:final context) => (context.frame, context),
    NotFound(:final frame) => (frame, null),
    Noted(:final frame) => (frame, null),
  };
  final candidates = ctx?.candidates ?? const <LoreCandidate>[];
  final asked = frame.askedAbout;
  final about = asked.isEmpty
      ? 'general'
      : (asked.map((a) => a.label).toSet().toList()..sort()).join(', ');
  final top = frame.entityHits.firstOrNull;
  final entity = switch (candidates.length) {
    _ when frame.comparison != null && candidates.length > 1 =>
      candidates.map((c) => c.ref.name).join(' vs '),
    0 => top == null ? 'none found' : '${top.ref.name} (no record)',
    1 => '${candidates.single.ref.name} (${candidates.single.ref.kind.name})',
    // A family or group hit ("laser repeater", "Hornet") names what the
    // candidates are; a ranking's candidates are just its top few.
    _ when frame.ranking == null && top != null && top.family != null && top.ref.id == top.family =>
      '${top.ref.name} (${candidates.length} variants)',
    _ => '${candidates.length} candidates',
  };
  // Every other name the question's words matched — a stray one ("range" ->
  // the Ranger) also blanks those words out of attribute matching.
  final others = frame.entityHits.skip(1).map((h) => '${h.ref.name} ("${h.matchedText}")');
  final also = others.isEmpty || frame.comparison != null ? '' : ' · also matched: ${others.join(', ')}';
  final ranking = frame.ranking;
  final rank = ranking == null ? '' : ' · rank: ${ranking.describe}';
  final scope = ctx?.rankScope == null ? '' : ' · scope: ${ctx!.rankScope}';
  final near = frame.near == null ? '' : ' · near: ${frame.near!.name}';
  final only = frame.onlyIn == null ? '' : ' · only in: ${frame.onlyIn!.name}';
  final carried = [
    if (frame.carried && top != null) ' · carried: ${top.ref.name} (from earlier)',
    if (frame.carriedQuestion) ' · question: carried from earlier',
    if (frame.comparison case final c?) ' · compare: ${c.describe}',
  ].join();
  final follow = switch (decision) {
    Answer(offer: final _?) => ' · follow-up: closest spots',
    AskLocation() => ' · asked: pilot location',
    _ => '',
  };
  if (ctx?.list case final list?) {
    final sort = list.query.sortKey == null ? '' : ' · sort: ${list.query.sortKey}';
    final page = list.paging ? ' · page from ${list.from + 1}' : '';
    return 'intent: list · set: ${list.namesNothing ? 'nothing named' : '${list.total} ${list.label}'}'
        '$sort$page$also';
  }
  return 'about: $about · entity: $entity$also · intent: ${frame.kind.name}$carried$rank$scope$near$only$follow';
}

class LoreSession {
  LoreSession({
    DateTime Function() now = DateTime.now,
    this.timeout = const Duration(seconds: 90),
    this.maxAsks = 2,
    this.historyLength = 6,
  }) : _now = now;

  final DateTime Function() _now;
  final Duration timeout;
  final int maxAsks;
  final int historyLength;

  LoreSessionState _state = const Idle();
  final List<LoreTurn> _history = [];

  /// How many times this session has already asked about the *current*
  /// pending question — reset whenever a fresh [decide] starts a new ask.
  int _asksForCurrentQuestion = 0;

  /// Where the pilot last said they are — kept for the app session until
  /// they name another place, and named in every answer it reorders
  /// ("Closest to Lorville: …"), so a stale one is obvious.
  EntityRef? _pilotLocation;

  /// What the conversation is about: the last answer's subject, for a
  /// follow-up that names none ("What's the best system then?").
  EntityHit? _lastSubject;
  DateTime? _lastSubjectAt;

  /// The place the last answer was about or relative to, apart from
  /// [_lastSubject] (which is never a place: "iron near Hurston" stays about
  /// iron): what "there" and "this planet" point back at.
  EntityHit? _lastPlace;
  DateTime? _lastPlaceAt;

  /// What the last answer named, in its order: a comparison's subjects, a
  /// ranking's entries, a list's page — what "the second one" points at.
  List<EntityHit> _mentioned = const [];
  DateTime? _mentionedAt;

  /// The last question answered, for one that only names something new
  /// ("and the Arrow?").
  QuestionFrame? _lastQuestion;
  DateTime? _lastQuestionAt;

  /// When the pilot closed the conversation ("that's all"): speech without
  /// the call word isn't taken as part of it any more.
  DateTime? _endedAt;

  LoreSessionState get state => _expireIfNeeded();

  bool _fresh(DateTime? at) => at != null && _now().difference(at) <= kSubjectMemory;

  /// The last answer's subject while it's fresh ([kSubjectMemory]); null
  /// after that, so a question from much later isn't read against it.
  EntityHit? get lastSubject => _fresh(_lastSubjectAt) ? _lastSubject : null;

  /// The last answer's place while it's fresh ([kSubjectMemory]), for "what do
  /// we have there?" and "what does this planet have?".
  EntityHit? get lastPlace => _fresh(_lastPlaceAt) ? _lastPlace : null;

  /// What the last answer named, in order, while fresh; empty otherwise.
  List<EntityHit> get mentioned => _fresh(_mentionedAt) ? _mentioned : const [];

  /// The last question answered, while fresh.
  QuestionFrame? get lastQuestion => _fresh(_lastQuestionAt) ? _lastQuestion : null;

  /// The [ordinal] entry of [mentioned] ("the second one": 1, "the last
  /// one": -1), or null when the last answer named fewer.
  EntityHit? mentionedAt(int ordinal) {
    final named = mentioned;
    final i = ordinal < 0 ? named.length + ordinal : ordinal;
    return i >= 0 && i < named.length ? named[i] : null;
  }

  /// "That's all": the conversation is over until the next lore turn.
  void endConversation() => _endedAt = _now();
  bool get isPending {
    final s = _expireIfNeeded();
    return s is AwaitingSlot || s is AwaitingLocation || s is Browsing;
  }

  /// An optional offer is waiting (closest spots, or more of a list) —
  /// unlike a slot ask, anything that isn't for it drops it.
  bool get hasOffer {
    final s = _expireIfNeeded();
    return (s is AwaitingLocation && s.optional) || s is Browsing;
  }

  EntityRef? get pilotLocation => _pilotLocation;
  List<LoreTurn> get history => List.unmodifiable(_history);

  /// The last turn was at most [window] ago: a conversation is going on.
  bool talkedWithin(Duration window) =>
      _history.isNotEmpty &&
      _now().difference(_history.last.at) <= window &&
      !(_endedAt != null && !_endedAt!.isBefore(_history.last.at));

  void rememberLocation(EntityRef location) {
    if (location.kind != EntityKind.location) {
      throw ArgumentError.value(location, 'location', 'not a location');
    }
    _pilotLocation = location;
  }

  LoreSessionState _expireIfNeeded() {
    final s = _state;
    final askedAt = switch (s) {
      AwaitingSlot(:final askedAt) => askedAt,
      AwaitingLocation(:final askedAt) => askedAt,
      Browsing(:final askedAt) => askedAt,
      _ => null,
    };
    if (askedAt != null && _now().difference(askedAt) > timeout) {
      _state = const Idle();
    }
    return _state;
  }

  /// Whether a pending clarification takes [utterance] — routing asks this
  /// before anything else runs. A slot ask or a required "where are you?"
  /// takes every utterance (the existing re-prompt logic handles noise); an
  /// optional offer only takes a place, a yes/no or a cancel, so "landing
  /// gear down" after an offer still runs the command.
  bool claims(String utterance, List<EntityHit> hits) {
    final s = _expireIfNeeded();
    return switch (s) {
      AwaitingSlot() => true,
      AwaitingLocation(optional: false) => true,
      AwaitingLocation() => hits.any((h) => h.ref.kind == EntityKind.location) ||
          isCancelWord(utterance) ||
          _declinePattern.hasMatch(utterance) ||
          _affirmPattern.hasMatch(utterance),
      Browsing(:final context) => _morePattern.hasMatch(utterance) ||
          listNarrowing(utterance, hits, context.list!) != null ||
          isCancelWord(utterance) ||
          _declinePattern.hasMatch(utterance),
      _ => false,
    };
  }

  /// [claims] for speech with no call word, which may be meant for someone
  /// else: a pending ask only takes what actually answers it (one of a slot
  /// ask's options, a place for a "where are you?"), never chatter, and a
  /// spoken yes/no/cancel needs the call word.
  bool claimsUnaddressed(String utterance, List<EntityHit> hits) {
    final s = _expireIfNeeded();
    return switch (s) {
      AwaitingSlot(:final facet, :final options) =>
        _matchOption(utterance, facet, options) != null,
      AwaitingLocation() => hits.any((h) => h.ref.kind == EntityKind.location),
      Browsing(:final context) =>
        _morePattern.hasMatch(utterance) || listNarrowing(utterance, hits, context.list!) != null,
      _ => false,
    };
  }

  /// Pure decision over [frame]/[ctx] — see the table in `docs/lore-rag-plan.md` §4.
  LoreDecision decide(QuestionFrame frame, LoreContext ctx) {
    // A ranking or a list is its own answer — even an empty one says
    // honestly what it couldn't find, instead of a generic "nothing on that".
    // A ranking retrieval gave up on is gone from [ctx]'s frame: with nothing
    // else found, that's an honest "not found", not an empty answer.
    if (ctx.frame.ranking != null || ctx.list != null) return Answer(ctx);
    // Each side of a comparison is one named thing: nothing to ask.
    if (frame.comparison != null && ctx.candidates.length >= 2) return Answer(ctx);
    if (ctx.isEmpty) return NotFound(frame);
    // "Closest place to mine iron" can't be answered without knowing where
    // the pilot is.
    if (frame.wantsNearest &&
        frame.near == null &&
        (ctx.mineSites.isNotEmpty || ctx.listings.isNotEmpty)) {
      return AskLocation(ctx);
    }
    if (ctx.candidates.length <= 1) return Answer(ctx, offer: offerFor(frame, ctx));
    if (ctx.missingFacets.isEmpty) {
      // Several variants of a family or group: the answer goes variant by
      // variant and asks for one, no "closest terminal" offer on top.
      final hit = frame.entityHits.firstOrNull;
      final variants = hit != null && hit.family != null && hit.ref.id == hit.family;
      return Answer(ctx, offer: variants ? null : offerFor(frame, ctx));
    }
    if (answersAcrossVariants(frame, ctx)) return Answer(ctx);

    final facet = ctx.missingFacets.first;
    if (frame.unknownFacets.contains(facet)) return Teach(facet, ctx);

    if (_asksForCurrentQuestion < maxAsks) {
      final options = ctx.candidates
          .map((c) => c.facetValues[facet])
          .whereType<String>()
          .toSet()
          .toList(growable: false);
      // Sizes in order ("1, 2, 3, 10", not the order the variants came in).
      if (options.every((o) => int.tryParse(o) != null)) {
        options.sort((a, b) => int.parse(a).compareTo(int.parse(b)));
      }
      return Ask(facet, options, ctx);
    }

    // Asks exhausted for this question — answer across every variant rather
    // than loop forever.
    return Answer(ctx);
  }

  /// Only meaningful while [isPending]. Classifies [utterance] against the
  /// pending clarification and advances local ask-count bookkeeping. [hits]
  /// are [utterance]'s resolved entities — a location among them answers a
  /// pending "where are you?".
  SessionStep accept(String utterance, QuestionParser parser,
      {List<EntityHit> hits = const []}) {
    final s = _expireIfNeeded();
    if (s is AwaitingLocation) return _acceptLocation(s, utterance, hits);
    if (s is Browsing) return _acceptBrowsing(s, utterance, hits);
    if (s is! AwaitingSlot) {
      return Unparsed(0);
    }

    if (isCancelWord(utterance)) {
      _state = const Idle();
      _asksForCurrentQuestion = 0;
      return const Cancelled();
    }

    if (hasUnknownMarker(utterance)) {
      return FacetUnknown(s.frame);
    }

    final slotValue = _matchOption(utterance, s.facet, s.options);
    if (slotValue != null) {
      final merged = <Facet, String>{...s.frame.slots, s.facet: slotValue};
      return SlotFilled(s.frame.copyWith(slots: merged));
    }

    if (isQuestionShaped(utterance)) {
      return NewQuestion(utterance);
    }

    final attempts = s.attempts + 1;
    _state = AwaitingSlot(
      frame: s.frame,
      context: s.context,
      facet: s.facet,
      options: s.options,
      askedAt: s.askedAt,
      attempts: attempts,
    );
    return Unparsed(attempts);
  }

  SessionStep _acceptLocation(AwaitingLocation s, String utterance, List<EntityHit> hits) {
    final place = hits.where((h) => h.ref.kind == EntityKind.location).firstOrNull;
    if (place != null) {
      _state = const Idle();
      return LocationGiven(s.frame, place.ref, s.context);
    }
    if (isCancelWord(utterance) || _declinePattern.hasMatch(utterance)) {
      _state = const Idle();
      return const Declined();
    }
    if (_affirmPattern.hasMatch(utterance)) return Affirmed(s.context);
    if (isQuestionShaped(utterance)) {
      _state = const Idle();
      return NewQuestion(utterance);
    }
    if (s.optional) {
      _state = const Idle();
      return NotForMe(utterance);
    }
    final attempts = s.attempts + 1;
    _state = AwaitingLocation(
      frame: s.frame,
      context: s.context,
      askedAt: s.askedAt,
      attempts: attempts,
      optional: false,
    );
    return Unparsed(attempts);
  }

  SessionStep _acceptBrowsing(Browsing s, String utterance, List<EntityHit> hits) {
    final list = s.context.list!;
    _state = const Idle();
    if (isCancelWord(utterance) || _declinePattern.hasMatch(utterance)) return const Declined();
    if (_morePattern.hasMatch(utterance)) return ListPaged(s.context.withListPage(list.nextFrom));
    if (listNarrowing(utterance, hits, list) case final value?) {
      return ListNarrowed(QuestionFrame(
        rawText: utterance,
        kind: s.frame.kind,
        listing: ListRequest(query: list.query.narrowed(value)),
      ));
    }
    if (isQuestionShaped(utterance)) return NewQuestion(utterance);
    return NotForMe(utterance);
  }

  /// A bare answer ("three", "S3", "3") carries no "size"/"grade" keyword of
  /// its own for [QuestionParser]'s slot regex to anchor on — prefixing the
  /// facet's keyword lets the same regex resolve it without a second parser.
  String? _matchOption(String utterance, Facet facet, List<String> options) {
    final prefix = switch (facet) {
      Facet.size => 'size',
      Facet.grade => 'grade',
      Facet.variant || Facet.ship => null,
    };
    if (prefix != null) {
      final parsed = const QuestionParser().parse('$prefix $utterance').slots[facet];
      if (parsed != null && options.contains(parsed)) return parsed;
    }

    final n = utterance.toLowerCase();
    for (final o in options) {
      if (n.contains(o.toLowerCase())) return o;
    }
    return null;
  }

  /// Applies [decision] to session state and appends the turn to [history].
  void commit(LoreDecision decision, LoreReply reply) {
    final now = _now();
    switch (decision) {
      case Answer(:final context, :final offer):
        _remember(context, now);
        final list = context.list;
        if (list != null) {
          // A list has no one subject; it stays open for "more" or a
          // narrowing while there's either left.
          final open = list.total > 0 && (list.nextFrom < list.total || list.narrowers.isNotEmpty);
          _state = open
              ? Browsing(frame: context.frame, context: context, askedAt: now)
              : Answered(frame: context.frame, context: context, at: now);
          _asksForCurrentQuestion = 0;
          break;
        }
        // What it was about: the subject named (or carried), else the top
        // of a ranking ("fastest light fighter", then "what's its mass?").
        final named = context.frame.entityHits
            .where((h) => h.ref.kind != EntityKind.location)
            .firstOrNull;
        final ranked = context.frame.ranking == null ? null : context.candidates.firstOrNull;
        final subject = named ??
            (ranked == null ? null : EntityHit(ref: ranked.ref, score: 1, matchedText: ''));
        if (subject != null) {
          _lastSubject = subject;
          _lastSubjectAt = now;
        }
        final placeRef =
            context.frame.entityHits.where((h) => h.ref.kind == EntityKind.location).firstOrNull?.ref ??
                context.frame.near;
        if (placeRef != null) {
          _lastPlace = EntityHit(ref: placeRef, score: 1, matchedText: '');
          _lastPlaceAt = now;
        }
        _state = offer == null
            ? Answered(frame: context.frame, context: context, at: now)
            : AwaitingLocation(
                frame: context.frame,
                context: context,
                askedAt: now,
                attempts: 0,
                optional: true,
              );
        _asksForCurrentQuestion = 0;
      case AskLocation(:final context):
        _state = AwaitingLocation(
          frame: context.frame,
          context: context,
          askedAt: now,
          attempts: 0,
          optional: false,
        );
      case Noted():
        _state = const Idle();
        _asksForCurrentQuestion = 0;
      case Ask(:final facet, :final options, :final context):
        _asksForCurrentQuestion++;
        _state = AwaitingSlot(
          frame: context.frame,
          context: context,
          facet: facet,
          options: options,
          askedAt: now,
          attempts: 0,
        );
      case Teach():
        // Teaching doesn't itself advance the ask count — the pilot still
        // owes an answer to the same facet next turn.
        break;
      case NotFound():
        _state = const Idle();
        _asksForCurrentQuestion = 0;
    }

    final question = switch (decision) {
      Answer(:final context) => context.frame.rawText,
      Ask(:final context) => context.frame.rawText,
      AskLocation(:final context) => context.frame.rawText,
      Teach(:final context) => context.frame.rawText,
      NotFound(:final frame) => frame.rawText,
      Noted(:final frame) => frame.rawText,
    };
    _history.add(LoreTurn(question: question, reply: reply, at: now));
    while (_history.length > historyLength) {
      _history.removeAt(0);
    }
  }

  /// What an answer leaves for the next turn to point back at: the things it
  /// named, in order ([mentioned]), and the question itself ([lastQuestion]).
  void _remember(LoreContext context, DateTime now) {
    EntityHit hitOf(EntityRef ref) => EntityHit(ref: ref, score: 1, matchedText: '');
    final frame = context.frame;
    final list = context.list;
    final List<EntityHit> named;
    if (list != null) {
      final kind = switch (list.query.kind) {
        ListKind.item => EntityKind.item,
        ListKind.ship => EntityKind.ship,
        ListKind.commodity => EntityKind.commodity,
        ListKind.blueprint => EntityKind.blueprint,
        ListKind.location => EntityKind.location,
        _ => null,
      };
      named = kind == null
          ? const []
          : [for (final e in list.page) hitOf(EntityRef(kind: kind, id: e.id, name: e.name))];
    } else if (frame.ranking != null && !frame.ranking!.byPlace) {
      named = [for (final c in context.candidates.take(kMaxRanked)) hitOf(c.ref)];
    } else if (frame.comparison != null) {
      named = [for (final c in context.candidates) hitOf(c.ref)];
    } else {
      named = const [];
    }
    if (named.isNotEmpty) {
      _mentioned = named;
      _mentionedAt = now;
    }
    if (list == null) {
      _lastQuestion = frame;
      _lastQuestionAt = now;
    }
  }

  void cancel() {
    _state = const Idle();
    _asksForCurrentQuestion = 0;
  }

  void reset() {
    _state = const Idle();
    _asksForCurrentQuestion = 0;
    _history.clear();
    _pilotLocation = null;
    _lastSubject = null;
    _lastSubjectAt = null;
    _lastPlace = null;
    _lastPlaceAt = null;
    _mentioned = const [];
    _mentionedAt = null;
    _lastQuestion = null;
    _lastQuestionAt = null;
    _endedAt = null;
  }
}
